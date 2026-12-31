# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Changed
- LiteLLM now ships with an empty model registry — no models are pre-configured. Register the providers you want in `config/litellm_config.yaml` or the LiteLLM UI.

## [0.4.1] - Unreleased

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
