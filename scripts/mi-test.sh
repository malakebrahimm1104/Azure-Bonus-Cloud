#!/usr/bin/env bash
# Runs ON the VM. Uses the VM's managed identity (no keys) to test what it can and cannot do.
SA="$1"; CONT="$2"
# 1. ask the Instance Metadata Service for an OAuth token for Azure Storage
T=$(curl -s -H Metadata:true \
  "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https://storage.azure.com/" \
  | python3 -c 'import sys,json; print(json.load(sys.stdin)["access_token"])')
echo "token received: ${#T} characters"
# 2. READ (allowed by Storage Blob Data Reader)
curl -s -o /dev/null -w "READ  : list blobs in $CONT  -> HTTP %{http_code}\n" \
  -H "Authorization: Bearer $T" -H "x-ms-version: 2023-11-03" \
  "https://$SA.blob.core.windows.net/$CONT?restype=container&comp=list"
# 3. WRITE (must be denied: the role has no write data action)
curl -s -o /tmp/w.xml -w "WRITE : upload hack.txt       -> HTTP %{http_code}\n" -X PUT \
  -H "Authorization: Bearer $T" -H "x-ms-version: 2023-11-03" -H "x-ms-blob-type: BlockBlob" \
  --data "hacked" "https://$SA.blob.core.windows.net/$CONT/hack.txt"
grep -o "<Code>[^<]*</Code>" /tmp/w.xml
# 4. DELETE (must be denied)
curl -s -o /tmp/d.xml -w "DELETE: delete hello.txt      -> HTTP %{http_code}\n" -X DELETE \
  -H "Authorization: Bearer $T" -H "x-ms-version: 2023-11-03" \
  "https://$SA.blob.core.windows.net/$CONT/hello.txt"
grep -o "<Code>[^<]*</Code>" /tmp/d.xml
