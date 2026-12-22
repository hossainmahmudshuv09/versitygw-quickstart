#!/usr/bin/env bash
# Upload, download, compare and delete one file, then try without keys.
set -euo pipefail
cd "$(dirname "$0")"

command -v aws >/dev/null || { echo "Please install the AWS CLI first." >&2; exit 1; }
[[ -f .env ]] || { echo "Run ./setup.sh first." >&2; exit 1; }

set -a
# shellcheck source=/dev/null
. ./.env
set +a

endpoint=${S3_ENDPOINT:-http://127.0.0.1:${S3_PORT:-7070}}
export AWS_ACCESS_KEY_ID=$S3_ACCESS_KEY
export AWS_SECRET_ACCESS_KEY=$S3_SECRET_KEY
export AWS_DEFAULT_REGION=us-east-1
# Ignore any AWS profile that is set up on this machine.
export AWS_CONFIG_FILE=/dev/null AWS_SHARED_CREDENTIALS_FILE=/dev/null
unset AWS_PROFILE AWS_SESSION_TOKEN

bucket="smoke-test-$(openssl rand -hex 4)"
work=$(mktemp -d)

s3() { aws --endpoint-url "$endpoint" "$@"; }

cleanup() {
  s3 s3 rb "s3://$bucket" --force >/dev/null 2>&1 || true
  rm -r -- "$work"
}
trap cleanup EXIT

head -c 1048576 /dev/urandom >"$work/up"

s3 s3 mb "s3://$bucket" >/dev/null
echo "ok   create bucket"
s3 s3 cp "$work/up" "s3://$bucket/folder/file" >/dev/null
echo "ok   upload"
s3 s3 cp "s3://$bucket/folder/file" "$work/down" >/dev/null
cmp "$work/up" "$work/down"
echo "ok   download matches"

if s3 --no-sign-request s3api list-objects-v2 --bucket "$bucket" >/dev/null 2>&1; then
  echo "FAIL the bucket can be read without keys" >&2
  exit 1
fi
echo "ok   access without keys is refused"

s3 s3 rm "s3://$bucket/folder/file" >/dev/null
echo "ok   delete"
echo "All checks passed."
