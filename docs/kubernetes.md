# Kubernetes

Install the stack on any cluster with the Helm chart. You need Kubernetes 1.21+ and [Helm](https://helm.sh/docs/intro/install/) 3.8+.

## Install

**1. Add the chart repository**
```bash
helm repo add ai-toolkit https://wa91h.github.io/local-ai-toolkit
helm repo update
```

**2. Write your settings**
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

**3. Install**
```bash
helm install ai-toolkit ai-toolkit/ai-toolkit \
  --namespace ai-toolkit --create-namespace \
  -f my-values.yaml
```

**4. Open the services**
```bash
kubectl port-forward -n ai-toolkit svc/ai-toolkit-openwebui 3000:8080
kubectl port-forward -n ai-toolkit svc/ai-toolkit-litellm 4000:4000
kubectl port-forward -n ai-toolkit svc/ai-toolkit-n8n 5678:5678
```
Each command keeps running, so use one terminal per service. Add a model at http://localhost:4000/ui (user `admin`, password: your `litellm.masterKey`), then chat at http://localhost:3000.

To install from a clone of this repository, replace `ai-toolkit/ai-toolkit` with `./helm/ai-toolkit`.

## Options

Every setting is listed in the [chart README](../helm/ai-toolkit/README.md) and explained in [`values.yaml`](../helm/ai-toolkit/values.yaml), including Ingress, an external database, and n8n queue mode.

To skip a service:
```yaml
n8n:
  enabled: false
```
If you disable LiteLLM but keep Open WebUI, point it at your own endpoint by setting `OPENAI_API_BASE_URL` in `openwebui.extraEnv`.

## Upgrade

```bash
helm repo update
helm upgrade ai-toolkit ai-toolkit/ai-toolkit -n ai-toolkit -f my-values.yaml
```
Read the [changelog](../CHANGELOG.md) first.

**From 0.5.1 or older:** the bundled database moved from PostgreSQL 16 to 19, which cannot read the old data. To keep your data, stay on PostgreSQL 16:
```yaml
postgresql:
  image:
    tag: 16-alpine
```
To start with a new database instead, delete the old one. This deletes your LiteLLM models, keys and usage, and your n8n account, workflows and credentials:
```bash
kubectl delete -n ai-toolkit deploy/ai-toolkit-postgresql pvc/ai-toolkit-postgresql
helm upgrade ai-toolkit ai-toolkit/ai-toolkit -n ai-toolkit -f my-values.yaml
```

**Open WebUI key:** if Open WebUI was already running before you set `openwebui.litellmKey`, paste that key in Open WebUI under **Settings → Connections** too, because it keeps the connection it first started with.

## Uninstall

```bash
helm uninstall ai-toolkit -n ai-toolkit
```
Your data volumes are kept. To delete them and **all data**:
```bash
kubectl delete pvc -n ai-toolkit -l app.kubernetes.io/instance=ai-toolkit
```
