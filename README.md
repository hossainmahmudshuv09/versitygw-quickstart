# versitygw-quickstart

Turn a folder into S3-compatible storage with the open source [Versity S3 Gateway](https://github.com/versity/versitygw). Run it with Docker Compose on one machine, or on Kubernetes with plain manifests.

Good for home labs, development, CI jobs and learning the S3 API.

## Option 1: Docker Compose

You need Docker with the Compose plugin, `openssl`, and a Linux filesystem that supports extended attributes, such as ext4 or XFS.

```bash
./setup.sh              # creates .env with random keys, and the data folders
docker compose up -d --wait
./smoke-test.sh         # optional, needs the AWS CLI
```

The S3 endpoint is `http://127.0.0.1:7070`. Your keys are in `.env`.

```bash
set -a; . ./.env; set +a
export AWS_ACCESS_KEY_ID="$S3_ACCESS_KEY" AWS_SECRET_ACCESS_KEY="$S3_SECRET_KEY" AWS_DEFAULT_REGION=us-east-1

aws --endpoint-url http://127.0.0.1:7070 s3 mb s3://photos
aws --endpoint-url http://127.0.0.1:7070 s3 cp cat.jpg s3://photos/
ls data/objects/photos      # a bucket is a folder, an object is a file
```

Stop it with `docker compose down`. Your files stay in `data/`.

## Option 2: Kubernetes

You need a cluster with a default StorageClass whose volumes support extended attributes.

```bash
kubectl apply -f kubernetes/namespace.yaml

kubectl -n s3-quickstart create secret generic s3-root \
  --from-literal=access-key="$(openssl rand -hex 10)" \
  --from-literal=secret-key="$(openssl rand -hex 32)"

kubectl apply -k kubernetes/
kubectl -n s3-quickstart rollout status deployment/s3
```

Inside the cluster the endpoint is `http://s3.s3-quickstart.svc:7070`. A NetworkPolicy blocks other namespaces until you allow them:

```bash
kubectl label namespace my-app s3-access=allowed
```

This needs a network plugin that enforces NetworkPolicy. To try it from your own machine:

```bash
kubectl -n s3-quickstart port-forward service/s3 7070:7070
```

## Settings

| Where | Setting | Default |
|---|---|---|
| `.env` | `S3_BIND` | `127.0.0.1`, this machine only |
| `.env` | `S3_PORT` | `7070` |
| `.env` | `S3_IMAGE_TAG` | `v1.12.0` |
| `kubernetes/storage.yaml` | Volume size | `10Gi` |

## Before you use it for real data

- **Add TLS.** Traffic is plain HTTP, which is why it listens on this machine only. Put a reverse proxy or an Ingress with a certificate in front before you open it to a network.
- **Do not hand out the root keys.** Create one account per application.
- **Back it up.** It runs as a single copy. Object metadata is stored in extended attributes, so use a tool that keeps them, for example `tar --xattrs`.
- **Change files through S3 only.** Editing files in `data/objects` directly can leave wrong metadata behind.

## What is already locked down

The container runs as a normal user with a read-only root filesystem, no Linux capabilities and no privilege escalation. The Kubernetes namespace enforces the `restricted` Pod Security Standard.

## Troubleshooting

| Problem | Check |
|---|---|
| Container keeps restarting | `docker compose logs s3`. Often the filesystem has no extended attributes. |
| `permission denied` | The `data` folder must belong to the user in `.env` (`S3_UID` and `S3_GID`) |
| `SignatureDoesNotMatch` | Wrong secret key, or the clock is wrong |
| Bucket name ends up in the hostname | Turn on path-style addressing in your client |
| Pod stays `Pending` | `kubectl -n s3-quickstart get pvc`. The cluster needs a default StorageClass. |

## License

MIT. This is an independent project and is not affiliated with Versity Software.
