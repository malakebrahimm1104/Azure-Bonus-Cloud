#!/usr/bin/env bash
# Runs ON the Azure VM (sudo). Prepares the managed data disk and installs Docker.
set -euo pipefail

echo "== 1. Find the managed data disk attached at LUN 0"
DEV=$(readlink -f /dev/disk/azure/scsi1/lun0 2>/dev/null || true)
if [ -z "$DEV" ] || [ ! -b "$DEV" ]; then
  # fallback: the only 4G disk without partitions
  DEV=/dev/$(lsblk -dn -o NAME,SIZE,TYPE | awk '$2=="4G" && $3=="disk"{print $1; exit}')
fi
echo "data disk = $DEV"
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINT

echo "== 2. Create an ext4 file system (only if the disk is empty)"
if ! blkid "$DEV" >/dev/null 2>&1; then
  mkfs.ext4 -q -L appdata "$DEV"
fi

echo "== 3. Mount it permanently at /mnt/appdata (fstab by UUID, nofail)"
mkdir -p /mnt/appdata
UUID=$(blkid -s UUID -o value "$DEV")
grep -q "$UUID" /etc/fstab || echo "UUID=$UUID /mnt/appdata ext4 defaults,nofail 0 2" >> /etc/fstab
systemctl daemon-reload
mount -a
chown 1000:1000 /mnt/appdata      # uid of the non-root user inside the container
df -h /mnt/appdata

echo "== 4. Install Docker Engine + Compose plugin from the Ubuntu repositories"
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq docker.io docker-compose-v2 >/dev/null
systemctl enable --now docker
usermod -aG docker azureuser
docker --version
docker compose version
