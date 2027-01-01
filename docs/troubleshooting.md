# Troubleshooting

Start with `docker compose ps` and `docker compose logs <service>`.

## The chat shows no models

1. Check that LiteLLM has a model: open http://localhost:4000/ui → **Models**.
2. Refresh the chat page.
3. If you upgraded from 0.4.x or changed `OPENWEBUI_API_KEY`, Open WebUI still uses its old connection. Open **Settings → Connections**, edit `http://litellm:4000`, and paste `OPENWEBUI_API_KEY` from `.env` as the key.

## I can't open it from another device

The services only answer on your own computer by default. See [Network access](configuration.md#network-access).

## A reverse proxy in another container gets no answer

Ports are bound to `127.0.0.1`, which other containers cannot reach. Put the proxy on the project's network and use `http://openwebui:8080`, `http://litellm:4000` or `http://n8n:5678` (see [Connect another container](configuration.md#connect-another-container)).

## Port already in use

Change `LITELLM_PORT`, `N8N_PORT` or `OPENWEBUI_PORT` in `.env`, then run `./setup.sh` again.

## "required variable … is missing a value"

`.env` is missing or incomplete. Run `./setup.sh` to generate the missing values.

## The `openwebui-key` container has exited

That is expected: it creates Open WebUI's LiteLLM key and stops. If Open WebUI did not start, see what went wrong with `docker compose logs openwebui-key`.

## n8n or LiteLLM can't connect to the database

`POSTGRES_USER` and `POSTGRES_PASSWORD` must match the values used when the database was first created. Put the old values back, or [start over](configuration.md#database). Use only letters and digits in the password: LiteLLM receives it inside a URL.

## "Your database comes from version 0.5.1 or older"

Version 0.6.0 moved from PostgreSQL 16 to 19, which cannot read the old data. Setup shows the commands to start with a new database, or to stay on 0.5.1. If you ran `docker compose up -d` directly, PostgreSQL stops with a message about existing data: run `./setup.sh` to see the same options.

## Models stopped working after changing `LITELLM_SALT_KEY`

That key encrypts the provider keys stored in LiteLLM. Put the old value back, or add your models again.

## A Kubernetes pod is stuck in `Pending`

The cluster probably has no default StorageClass. List them with `kubectl get storageclass`, then set `persistence.storageClass` for each service in your values file.
