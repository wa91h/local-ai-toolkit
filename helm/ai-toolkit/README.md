# ai-toolkit

A Helm chart for the **AI Local Toolkit** — a self-hosted AI stack bundling an LLM gateway, workflow automation, and a chat UI backed by PostgreSQL.

## Services

| Service | Description | Default port |
|---|---|---|
| **LiteLLM** | OpenAI-compatible LLM API gateway | 4000 |
| **n8n** | Visual workflow automation | 5678 |
| **Open WebUI** | ChatGPT-like interface | 8080 |
| **PostgreSQL** | Shared database (LiteLLM + n8n) | 5432 |

## Prerequisites

- Kubernetes 1.21+
- Helm 3.8+

## Installing the chart

```bash
helm repo add ai-toolkit https://wa91h.github.io/local-ai-toolkit
helm repo update
```

```yaml
# my-values.yaml — keep it private, it holds your keys
litellm:
  masterKey: sk-...     # admin key and dashboard password
  saltKey: sk-...       # encrypts stored provider keys, never change it

openwebui:
  litellmKey: sk-...    # limited key for Open WebUI, created for you

postgresql:
  auth:
    password: ...       # letters and digits only
```

Generate each key with `echo "sk-$(openssl rand -hex 24)"`, using a different one each time.

```bash
helm install ai-toolkit ai-toolkit/ai-toolkit \
  --namespace ai-toolkit --create-namespace \
  -f my-values.yaml
```

## Parameters

### Global

| Parameter | Description | Default |
|---|---|---|
| `timezone` | IANA timezone for n8n schedules | `UTC` |
| `postgresql.enabled` | Deploy the bundled PostgreSQL instance | `true` |
| `litellm.enabled` | Deploy LiteLLM | `true` |
| `n8n.enabled` | Deploy n8n | `true` |
| `openwebui.enabled` | Deploy Open WebUI | `true` |

### LiteLLM

| Parameter | Description | Default |
|---|---|---|
| `litellm.masterKey` | LiteLLM master API key (required when `litellm.enabled`) | `""` |
| `litellm.saltKey` | LiteLLM salt key for hashing (required when `litellm.enabled`) | `""` |
| `litellm.extraModels` | Raw `model_list` YAML appended to the LiteLLM config | `""` |
| `litellm.extraEnv` | Extra env vars for the LiteLLM container (e.g. provider API keys) | `[]` |
| `litellm.logLevel` | `INFO`, `DEBUG` or `ERROR`. `DEBUG` also logs prompts | `INFO` |
| `litellm.storePrompts` | Save the text of prompts and answers in PostgreSQL | `false` |
| `litellm.image.tag` | Image tag | `v1.116.0` |
| `litellm.resources` | CPU/memory resource requests and limits | see values.yaml |
| `litellm.service.port` | Service port | `4000` |

### n8n

| Parameter | Description | Default |
|---|---|---|
| `n8n.image.tag` | Image tag | `3.7.9` |
| `n8n.encryptionKey` | Key encrypting stored credentials (required in queue mode, see below) | `""` |
| `n8n.queueMode.enabled` | Run executions in separate worker pods (needs Redis) | `false` |
| `n8n.persistence.enabled` | Enable persistent storage | `true` |
| `n8n.persistence.size` | PVC size | `1Gi` |
| `n8n.resources` | CPU/memory resource requests and limits | see values.yaml |
| `n8n.service.port` | Service port | `5678` |

#### Queue mode

Workers must share the main pod's encryption key, so `n8n.encryptionKey` is required:

```yaml
redis:
  enabled: true

n8n:
  encryptionKey: ...   # new install: openssl rand -hex 32
  queueMode:
    enabled: true
```

If n8n is already running, reuse the key it generated on first start. n8n refuses to start with a different one:

```bash
kubectl exec deploy/ai-toolkit-n8n -n ai-toolkit -- cat /home/node/.n8n/config
```

### Open WebUI

| Parameter | Description | Default |
|---|---|---|
| `openwebui.litellmKey` | Limited LiteLLM key for Open WebUI, created automatically. Must start with `sk-` | `""` |
| `openwebui.image.tag` | Image tag | `v0.14.3` |
| `openwebui.persistence.enabled` | Enable persistent storage | `true` |
| `openwebui.persistence.size` | PVC size | `2Gi` |
| `openwebui.resources` | CPU/memory resource requests and limits | see values.yaml |
| `openwebui.service.port` | Service port | `8080` |

### PostgreSQL

| Parameter | Description | Default |
|---|---|---|
| `postgresql.auth.database` | Default database name | `postgres` |
| `postgresql.auth.username` | Database username | `postgres` |
| `postgresql.auth.password` | Database password (required) | `""` |
| `postgresql.image.tag` | PostgreSQL image tag. Set `16-alpine` to keep a database from chart 0.5.1 or older | `19-alpine` |
| `postgresql.podSecurityContext` | Pod security settings. UID/GID 70 is for Alpine images; use 999 with Debian-based tags | see values.yaml |
| `postgresql.persistence.enabled` | Enable persistent storage | `true` |
| `postgresql.persistence.size` | PVC size | `5Gi` |

### External database

To use an external PostgreSQL instead of the bundled one:

```yaml
postgresql:
  enabled: false

externalDatabase:
  host: my-db.example.com
  port: 5432
  username: postgres
  password: secret
  database: postgres
```

The chart creates the `n8n` and `litellm` databases if they are missing, so this user must be allowed to create databases. Otherwise create both first.

### Ingress

```yaml
ingress:
  enabled: true
  className: nginx
  annotations:
    cert-manager.io/cluster-issuer: letsencrypt-prod
  hosts:
    litellm: litellm.example.com
    n8n: n8n.example.com
    openwebui: chat.example.com
  tls:
    - secretName: ai-toolkit-tls
      hosts:
        - litellm.example.com
        - n8n.example.com
        - chat.example.com
```

## Accessing services without Ingress

```bash
kubectl port-forward -n ai-toolkit svc/ai-toolkit-litellm 4000:4000
kubectl port-forward -n ai-toolkit svc/ai-toolkit-n8n 5678:5678
kubectl port-forward -n ai-toolkit svc/ai-toolkit-openwebui 3000:8080
```

## Upgrading

```bash
helm repo update
helm upgrade ai-toolkit ai-toolkit/ai-toolkit -n ai-toolkit -f my-values.yaml
```

## Uninstalling

```bash
helm uninstall ai-toolkit -n ai-toolkit
```

> PersistentVolumeClaims are **not** deleted automatically. Remove them manually if you want to purge all data:
> ```bash
> kubectl delete pvc -n ai-toolkit -l app.kubernetes.io/instance=ai-toolkit
> ```

## Models

The chart ships no LiteLLM models. Register the providers you want via
`litellm.extraModels`, or at runtime in the LiteLLM UI.

## Source

[https://github.com/wa91h/local-ai-toolkit](https://github.com/wa91h/local-ai-toolkit)
