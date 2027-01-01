# Configuration

Docker Compose reads its settings from `.env`. After a change, run `docker compose up -d` or `./setup.sh` again. Running setup again is safe: it keeps the values you set.

## Setup options

```bash
./setup.sh             # create .env, start everything, connect a first model
./setup.sh --yes       # same, without questions
./setup.sh --no-start  # only create or complete .env
```

To add a first model without questions:
```bash
MODEL=openai/<model name> MODEL_API_KEY=... ./setup.sh --yes
```

## Setup by hand

```bash
cp .env.dist .env      # then fill in every empty value
docker compose up -d
docker compose ps
```

## Choose services

Edit `COMPOSE_PROFILES` in `.env`:
```dotenv
COMPOSE_PROFILES=litellm,n8n,openwebui   # everything (default)
COMPOSE_PROFILES=litellm,openwebui       # without n8n
COMPOSE_PROFILES=litellm                 # gateway only
```
PostgreSQL always runs. Open WebUI needs LiteLLM.

## Network access

The services only answer on your own computer. To reach them from other devices on your network, set this in `.env` and run `./setup.sh`:
```dotenv
BIND_ADDRESS=0.0.0.0
```
There is no HTTPS by default, so passwords and chats then cross your network unencrypted. Create your Open WebUI and n8n accounts first: each gives the admin role to its first visitor.

## App versions

LiteLLM, n8n and Open WebUI are pinned to versions tested together, so an update on their side cannot break your setup. New releases of this project bring newer versions: see [Update](../README.md#update).

To run another version, set it in `docker-compose.override.yml`, then run `docker compose up -d`:
```yaml
services:
  n8n:
    image: docker.n8n.io/n8nio/n8n:<version>
```
Going back to an older version may not work once an app has updated its database.

## Ports

Change `LITELLM_PORT`, `N8N_PORT` or `OPENWEBUI_PORT` in `.env`.

## Models

LiteLLM ships with no models. Any [provider LiteLLM supports](https://docs.litellm.ai/docs/providers) works, including your own OpenAI-compatible server.

**In the dashboard (easiest).** Open http://localhost:4000/ui, log in as `admin` with your `LITELLM_MASTER_KEY`, and add it under **Models**. It is stored in PostgreSQL.

**In a file.** Add entries to `config/litellm_config.yaml`, then run `docker compose restart litellm`:
```yaml
model_list:
  - model_name: my-model
    litellm_params:
      model: openai/<model name>
      api_key: os.environ/OPENAI_API_KEY
```
Pass the provider key to the container with a `docker-compose.override.yml` next to `docker-compose.yml`, and put the value in `.env`:
```yaml
services:
  litellm:
    environment:
      - OPENAI_API_KEY=${OPENAI_API_KEY}
```

## Prompts and logs

LiteLLM records usage (model, tokens, cost), but not the text of prompts and answers. To debug a problem you can turn these on, in `.env` and `config/litellm_config.yaml`:

| Setting | Effect |
| --- | --- |
| `LITELLM_LOG=DEBUG` | Detailed logs, **including prompts** |
| `store_prompts_in_spend_logs: true` | Saves prompts and answers in PostgreSQL, readable by LiteLLM admins |

Then run `docker compose up -d --force-recreate litellm`. Turn them off again the same way.

Versions 0.4.0 to 0.5.0 saved this text by default. To erase what was saved and keep the usage figures:
```bash
docker compose exec postgres psql -U postgres -d litellm -c \
  "UPDATE \"LiteLLM_SpendLogs\" SET messages = '{}', response = '{}', proxy_server_request = '{}';"
```
Replace `postgres` after `-U` if you changed `POSTGRES_USER`. This cannot be undone. Chat history in Open WebUI is stored separately and is not affected.

## Open WebUI's key

`OPENWEBUI_API_KEY` is a limited LiteLLM key, created on startup by the `openwebui-key` service. It can call models but cannot use the admin API.

Open WebUI saves its connection on first start and ignores later changes to `.env`. If you change the key, also paste the new one in Open WebUI under **Settings → Connections**, on `http://litellm:4000`.

## Use LiteLLM from n8n

1. In the LiteLLM dashboard, create a key under **Virtual Keys**.
2. In n8n, create an **OpenAI** credential with that key and the base URL `http://litellm:4000/v1`.

## Call the API directly

```bash
curl http://localhost:4000/v1/models -H "Authorization: Bearer <a LiteLLM key>"
```

## n8n behind a reverse proxy sub-path

n8n is served at the root of `http://localhost:5678`. If a proxy publishes it under a sub-path such as `/n8n/` and strips that prefix, set `N8N_PATH`, `N8N_EDITOR_BASE_URL` and `N8N_WEBHOOK_URL` in `.env` (examples in `.env.dist`).

## Connect another container

The services share the project's default network and reach each other by name, for example `http://litellm:4000`. Add your own container to the same project in `docker-compose.override.yml`, or attach a running one:
```bash
docker network connect local-ai-toolkit_default <container>
```

## Database

One PostgreSQL 19 instance holds two databases, `n8n` and `litellm`, created by `config/init_db.sh` on first start.

To delete **all data** (chats, workflows, models, keys) and start over:
```bash
docker compose down -v
./setup.sh
```

## Useful commands

```bash
docker compose ps                  # status of each service
docker compose logs -f litellm     # follow the logs of one service
docker compose restart litellm     # reload after changing its config file
docker compose down                # stop, keep the data
```
