# AI Local Toolkit

Your own AI chat, LLM gateway and workflow automation, running on your machine with one command.

![Open WebUI connected to a model through LiteLLM](docs/images/chat.png)

| Service | What it's for | Address |
| --- | --- | --- |
| **[Open WebUI](https://github.com/open-webui/open-webui)** | Chat with your models | http://localhost:3000 |
| **[LiteLLM](https://github.com/BerriAI/litellm)** | One API and dashboard for every model provider | http://localhost:4000/ui |
| **[n8n](https://github.com/n8n-io/n8n)** | Automate tasks with visual workflows | http://localhost:5678 |

All three share one PostgreSQL database.

## Quick Start

You need [Docker](https://docs.docker.com/get-docker/) with the Compose plugin, and an API key from a model provider (OpenAI, Anthropic, Gemini, Groq, Mistral, …) or your own model server. On Windows, use [WSL](https://learn.microsoft.com/windows/wsl/install).

**1. Get the project**
```bash
git clone https://github.com/wa91h/local-ai-toolkit.git
cd local-ai-toolkit
```

**2. Run the setup**
```bash
./setup.sh
```
It generates your passwords and keys, starts everything, and offers to connect a first model. The first run downloads several GB.

**3. Chat**

Open http://localhost:3000, create your account, and start chatting. The first account becomes the admin.

Stop with `docker compose down`, start again with `docker compose up -d`. Your data is kept.

## Update

```bash
git pull
./setup.sh
```
Your settings and data are kept, unless the [changelog](CHANGELOG.md) says otherwise. Check it first.

## Add more models

Open http://localhost:4000/ui and log in as `admin`. The password is `LITELLM_MASTER_KEY` in your `.env` file. Models you add under **Models** appear in the chat; refresh the page if needed.

To keep models in a file instead, see [Configuration](docs/configuration.md#models).

## How it fits together

```
┌─────────────┐              ┌─────────────┐
│  Open WebUI │              │     n8n     │
└──────┬──────┘              └──────┬──┬───┘
       │                            │  │
       │    OpenAI-compatible API   │  │ workflow storage
       └─────────────┬──────────────┘  │
                     ▼                 ▼
              ┌────────────┐    ┌────────────┐
              │  LiteLLM   │───▶│ PostgreSQL │
              └────────────┘    └────────────┘
```

Open WebUI gets its own limited LiteLLM key automatically. It can call models but cannot use the admin API, and the master key is never given to it. n8n is not connected to LiteLLM for you: see [Use LiteLLM from n8n](docs/configuration.md#use-litellm-from-n8n).

## Documentation

- [Configuration](docs/configuration.md): manual setup, choosing services, ports, models, n8n, database
- [Kubernetes](docs/kubernetes.md): install with Helm
- [Troubleshooting](docs/troubleshooting.md)
- [Production checklist](docs/production.md)
- [Changelog](CHANGELOG.md) · [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md)

> **Private by default.** The services only answer on your own computer, and the text of your chats is not written to LiteLLM's logs or usage records. Open WebUI keeps your chat history, as you'd expect. To use the toolkit from other devices, see [Network access](docs/configuration.md#network-access).

> **⚠️ Not ready for the internet as is.** There is no HTTPS and no backup by default. Read the [production checklist](docs/production.md) before exposing it to the internet or storing sensitive data.
