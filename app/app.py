"""CloudNotes - a small Flask app used for the CSE363 Azure bonus.

* Notes are stored in SQLite under /data, which is a bind mount of the
  Azure Managed Data Disk (/mnt/appdata) attached to the VM, so the data
  survives container restarts, VM reboots and can be recovered from a snapshot.
* The /files page lists blobs in an Azure Storage container using the VM's
  system-assigned managed identity (RBAC role: Storage Blob Data Reader),
  so no keys or passwords are stored in the app.
"""
import os
import socket
import sqlite3
import datetime
import xml.etree.ElementTree as ET

import requests
from flask import Flask, render_template, request, redirect, url_for, jsonify

DATA_DIR = os.environ.get("DATA_DIR", "/data")
DB_PATH = os.path.join(DATA_DIR, "notes.db")
STORAGE_ACCOUNT = os.environ.get("STORAGE_ACCOUNT", "")
CONTAINER = os.environ.get("BLOB_CONTAINER", "appfiles")
IMDS = "http://169.254.169.254/metadata"

app = Flask(__name__)


def db():
    os.makedirs(DATA_DIR, exist_ok=True)
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    conn.execute(
        "CREATE TABLE IF NOT EXISTS notes ("
        "id INTEGER PRIMARY KEY AUTOINCREMENT, text TEXT NOT NULL, created TEXT NOT NULL)"
    )
    return conn


def vm_metadata():
    """Read VM details from the Azure Instance Metadata Service (IMDS)."""
    try:
        r = requests.get(
            f"{IMDS}/instance/compute?api-version=2021-02-01",
            headers={"Metadata": "true"},
            timeout=2,
        )
        c = r.json()
        return {
            "name": c.get("name"),
            "location": c.get("location"),
            "vmSize": c.get("vmSize"),
            "os": f"{c.get('storageProfile', {}).get('imageReference', {}).get('offer', '')} "
                  f"{c.get('storageProfile', {}).get('imageReference', {}).get('sku', '')}",
            "resourceGroup": c.get("resourceGroupName"),
        }
    except Exception as exc:  # running outside Azure
        return {"error": str(exc)}


def managed_identity_token(resource="https://storage.azure.com/"):
    r = requests.get(
        f"{IMDS}/identity/oauth2/token",
        params={"api-version": "2018-02-01", "resource": resource},
        headers={"Metadata": "true"},
        timeout=3,
    )
    r.raise_for_status()
    return r.json()["access_token"]


def list_blobs():
    token = managed_identity_token()
    url = f"https://{STORAGE_ACCOUNT}.blob.core.windows.net/{CONTAINER}?restype=container&comp=list"
    r = requests.get(
        url,
        headers={"Authorization": f"Bearer {token}", "x-ms-version": "2023-11-03"},
        timeout=5,
    )
    r.raise_for_status()
    root = ET.fromstring(r.content)
    blobs = []
    for b in root.iter("Blob"):
        props = b.find("Properties")
        blobs.append({
            "name": b.findtext("Name"),
            "size": int(props.findtext("Content-Length") or 0),
            "modified": props.findtext("Last-Modified"),
        })
    return blobs


@app.route("/", methods=["GET", "POST"])
def index():
    conn = db()
    if request.method == "POST":
        text = (request.form.get("text") or "").strip()
        if text:
            conn.execute(
                "INSERT INTO notes (text, created) VALUES (?, ?)",
                (text[:500], datetime.datetime.utcnow().strftime("%Y-%m-%d %H:%M:%S UTC")),
            )
            conn.commit()
        return redirect(url_for("index"))
    notes = conn.execute("SELECT * FROM notes ORDER BY id DESC").fetchall()
    conn.close()
    return render_template(
        "index.html",
        notes=notes,
        meta=vm_metadata(),
        container_host=socket.gethostname(),
        db_path=DB_PATH,
    )


@app.route("/delete/<int:note_id>", methods=["POST"])
def delete(note_id):
    conn = db()
    conn.execute("DELETE FROM notes WHERE id = ?", (note_id,))
    conn.commit()
    conn.close()
    return redirect(url_for("index"))


@app.route("/files")
def files():
    error, blobs = None, []
    try:
        blobs = list_blobs()
    except Exception as exc:
        error = str(exc)
    return render_template(
        "files.html", blobs=blobs, error=error,
        account=STORAGE_ACCOUNT, container=CONTAINER, meta=vm_metadata(),
    )


@app.route("/health")
def health():
    conn = db()
    count = conn.execute("SELECT COUNT(*) FROM notes").fetchone()[0]
    conn.close()
    return jsonify(status="ok", notes=count, db=DB_PATH, vm=vm_metadata())


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
