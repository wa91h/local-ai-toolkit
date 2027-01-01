# Contributing

Contributions are welcome — bug reports, new model configurations, and documentation improvements included.

## Getting Started

1. Fork the repository and create a branch from `main`
2. Follow the [Quick Start](README.md#quick-start) to get the stack running locally
3. Make your changes, test them locally, then open a pull request

## What to Contribute

### Adding or updating models

Add entries to `config/litellm_config.yaml` and verify they work:
```bash
docker compose restart litellm
curl http://localhost:4000/v1/models -H "Authorization: Bearer $LITELLM_MASTER_KEY"
```

### Changing service configuration

Edit `docker-compose.yml`. After changes, validate the syntax before opening a PR:
```bash
./setup.sh --no-start
docker compose config --quiet
```

### Updating app versions

Versions are pinned in two places that must match: `docker-compose.yml` and `helm/ai-toolkit/values.yaml`. Use stable releases only, run a full setup with the new versions, and list them in the changelog.

### Documentation

The README stays short; details go in `docs/`. Keep `docs/troubleshooting.md` up to date when adding new services or configuration options.

## Pull Request Guidelines

- Keep PRs focused — one change per PR
- For new model additions, include the model name and provider in the PR title (e.g. `feat: add gpt-4o via OpenAI`)
- Update the [CHANGELOG](CHANGELOG.md) under `Unreleased`

## Reporting Issues

Open a GitHub issue with:
- Your OS and Docker version (`docker --version`, `docker compose version`)
- The relevant service logs (`docker compose logs <service>`)
- Your `.env` with secrets redacted
