#!/usr/bin/env bash
# Create .env with random keys, and the data folders.
set -euo pipefail
cd "$(dirname "$0")"

if [[ -e .env ]]; then
  echo ".env already exists, so nothing was changed."
  exit 0
fi

command -v openssl >/dev/null || { echo "Please install openssl first." >&2; exit 1; }

uid=$(id -u)
gid=$(id -g)
# The gateway should not run as root, even if this script does.
if ((uid == 0)); then
  uid=1000
  gid=1000
fi

umask 077
mkdir -p data/objects data/accounts
if ((EUID == 0)); then
  chown "$uid:$gid" data data/objects data/accounts
fi

access_key=$(openssl rand -hex 10)
secret_key=$(openssl rand -hex 32)

cat >.env <<EOF
S3_ACCESS_KEY=$access_key
S3_SECRET_KEY=$secret_key
S3_UID=$uid
S3_GID=$gid
S3_BIND=127.0.0.1
S3_PORT=7070
S3_IMAGE_TAG=v1.12.0
EOF

echo "Created .env and data/. Next: docker compose up -d --wait"
