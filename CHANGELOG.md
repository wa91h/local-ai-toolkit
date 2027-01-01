# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Changed
- LiteLLM now ships with an empty model registry — no models are pre-configured. Register the providers you want in `config/litellm_config.yaml` or the LiteLLM UI.

## [0.6.0] - Unreleased

### ⚠️ Breaking
- PostgreSQL moved from 16 to 19, which cannot read a database created by 0.5.1 or older. Nothing is deleted for you: PostgreSQL refuses to start until you choose.
  - **Docker Compose:** `./setup.sh` shows the commands to start with a new database, or to stay on 0.5.1.
  - **Helm:** set `postgresql.image.tag: 16-alpine` to keep your data, or start with a new database as described in `docs/kubernetes.md`.
  - A new database means setting up LiteLLM models and keys, and n8n, again. Open WebUI chats are kept.
- External databases are not affected.

### Changed
- App versions are pinned instead of following the newest build: LiteLLM 1.116.0, n8n 3.7.9, Open WebUI 0.14.3.

### Fixed
- Helm: data volumes are kept when you uninstall, as the documentation said. They were deleted.

## [0.5.1] - 2027-01-01

### Security and privacy
- Docker Compose: the services only answer on your own computer. They were open to the whole network. Set `BIND_ADDRESS=0.0.0.0` in `.env` to allow other devices.
- LiteLLM no longer saves the text of prompts and answers in PostgreSQL. Opt in with `store_prompts_in_spend_logs` (Docker Compose) or `litellm.storePrompts` (Helm).
- LiteLLM no longer runs in debug mode, which wrote prompts to the logs and over a thousand lines at startup. Opt in with `LITELLM_LOG=DEBUG` (Docker Compose) or `litellm.logLevel` (Helm).

### Fixed
- Helm: LiteLLM restarts when its configuration changes. Before, changes were only picked up after a manual restart.

### Upgrading
- Run `./setup.sh`. If you use the toolkit from other devices, or through a reverse proxy running in a container, read `docs/configuration.md` first.
- Text saved by versions 0.4.0 to 0.5.0 stays in the database until you erase it: see "Prompts and logs" in `docs/configuration.md`.

## [0.5.0] - 2027-01-01

### Added
- `./setup.sh`: one command that generates all secrets, starts the stack, and connects and tests a first model.
- Open WebUI is connected to LiteLLM automatically with its own limited key: `OPENWEBUI_API_KEY` in Docker Compose, `openwebui.litellmKey` in Helm.
- `LITELLM_PORT`, `N8N_PORT` and `OPENWEBUI_PORT` in `.env`.
- Documentation pages under `docs/`, and a shorter README.

### Changed
- Docker Compose creates its own network, so `docker network create ai-toolkit` is no longer needed.
- `.env.dist` no longer contains example keys, and Compose refuses to start while a LiteLLM key is empty. The old example key `sk-******` worked as a real admin key.

### Fixed
- The chart README pointed to an OCI registry where the chart is not published.

### Upgrading from 0.4.x with Docker Compose
- Run `./setup.sh`. It keeps your settings and data, and replaces the admin key if it is still the public example value.
- Open WebUI keeps the connection it was first started with. If the chat shows no models, paste `OPENWEBUI_API_KEY` from `.env` under **Settings → Connections**.
- If you attached your own containers to the `ai-toolkit` network, attach them to `local-ai-toolkit_default` instead (the prefix is your folder's name). Remove references to `ai-toolkit` from any override file.

## [0.4.1] - 2026-12-31

### Added
- `n8n.encryptionKey` Helm value, passed to the main n8n pod and the queue-mode workers. Existing installs that set it must reuse the key n8n already generated.
- `postgresql.podSecurityContext` Helm value.

### Fixed
- Helm: the bundled PostgreSQL crashed on startup because the image needs root to switch users and the chart drops all capabilities. It now runs directly as the unprivileged `postgres` user. Data stays in the same place on the volume.
- Helm: n8n queue-mode workers exited because no encryption key was set. Queue mode now requires `n8n.encryptionKey`.
- Helm: `litellm.enabled: false` still required the LiteLLM keys, and left Open WebUI, Ingress and the install notes pointing at a missing service.
- Docker Compose: the n8n editor did not load on `http://localhost:5678` because it was hard-wired to the `/n8n/` sub-path. It is now served at the root; set `N8N_PATH`, `N8N_EDITOR_BASE_URL` and `N8N_WEBHOOK_URL` in `.env` to use a sub-path behind a reverse proxy.
- `.env` is now ignored by git.

## [0.1.3] - 2026-04-26

### Added
- Healthchecks for `postgres`, `litellm`, and `n8n` services
- `depends_on` conditions so `litellm` and `n8n` wait for Postgres to be healthy, and `openwebui` waits for LiteLLM
- Open WebUI auto-configured to connect to LiteLLM via environment variables (`OPENAI_API_BASE_URL`, `OPENAI_API_KEY`)
- GitHub Actions workflow to validate `docker-compose.yml` syntax on every push and PR
- `CONTRIBUTING.md` with guidelines for adding models and reporting issues
- Troubleshooting section and architecture diagram in README

## [0.1.2] - 2026-04-24

### Added
- Additional model catalog entries

## [0.1.1] - 2026-03-24

### Added
- Additional model catalog entries

## [0.1.0] - 2026-02-25

### Added
- Initial stack: LiteLLM, n8n, Open WebUI, PostgreSQL via Docker Compose
- Pre-configured model catalog
- Shared PostgreSQL instance with automatic database initialization (`init_db.sh`)
- External `ai-toolkit` Docker network for inter-container communication
- JSON log rotation (`max-size: 5m`) on all services
- `restart: unless-stopped` policy on all services
