# claude-code within container(s) or isolated environment

Runs **Claude Code** (`claude` CLI) inside a Kubernetes Pod or container. 
You can build your own container or use default debian one where
claude client will be installed via official install script. You can also
use ollamge (open-source) models instread of Anthropic ones.

---

## Quick Start

This repository provides the `claude-helm, claude-docker, claude-apptainer` scripts 
to launch Claude AI inside a Kubernetes container using Helm, docker or
apptainer containers, respectively. To run either script you need to have
values file (there is an example provided in this repository and see procedure
below to create your own one):

```
# using docker CLI
claude-docker <environment>
claude-docker <values-file>

# using apptainer CLI
claude-apptainer <environment>
claude-apptainer <values-file>

# using helm chart
claude-helm <environment>
claude-helm <values-file>
```


### Steps

1. **Clone the repository**
   ```bash
   git clone git@github.com:vkuznet/claude-code-chart.git
   cd claude-code-chart
   ```

2. **Create your local values file**
   ```bash
   cp values.yaml values-local.yaml
   ```

3. **Edit `values-local.yaml`** — add your Anthropic credentials and any local
   paths you want to mount into the container.

4. **Deploy**

   Pass either a short environment name (the script resolves it to
   `values-<name>.yaml` in the repo directory) or an explicit file path:

   ```bash
   # by environment name
   ./claude-helm local
   ./claude-helm cornell

   # by explicit file
   ./claude-helm values-local.yaml
   ./claude-helm /path/to/values-local.yaml
   ```

   The script will:
   - Install the Helm chart into the `claude` namespace
   - Wait for the pod to become ready
   - Attach your terminal to the running container
   - Automatically uninstall the chart when you detach or exit

### Overriding the chart directory

By default the script uses its own directory as the chart root. If you need to
run it from a different location, set `CLAUDE_CHART_DIR`:

```bash
CLAUDE_CHART_DIR=/path/to/claude-code-chart claude-helm local
```

---

## Build custom image

```
# we can build custom claude image using provided Dockerfile
# or you may use veknet/claudi-cli:latest image from docker hub

# step 0: obtain github token from your repo (see settings)

# step 1: login to your github repo with token credentials
echo `cat ~/private/github-token` | docker login ghcr.io -u <username> --password-stdin

# step 2: build your image
docker build -t ghcr.io/<username>/claude-cli:latest .

# step 3: upload your image to your GHCR area
docker push ghcr.io/<username>/claude-cli:latest
```

---

## Quick start

```bash
# create claude namespace and create the Secret with your URL/token
kubectl create namespace claude
kubectl create secret generic claude-anthropic \
  --namespace claude \
  --from-literal=ANTHROPIC_AUTH_TOKEN=sk-ant-… \
  --from-literal=ANTHROPIC_BASE_URL=https://api.ai.../

# Install the chart, pointing at your pre-existing secret
helm install claude-code ./claude-code \
  --namespace claude \
  -f values-local.yaml \
  --set anthropic.existingSecret=claude-anthropic

# Attach interactively
kubectl attach -it -n claude claude-code-claude-code
```

#### Run ollama with claude:
The provided Dockerfile (image) also provides ollama CLI which
you can use to start local ollama server and run ollama with claude
model. For instance, here is a recipe to run ollama claude with
gpt-oss model.


```
# start ollama server
nohup ollama serve 2>&1 1>& ollama.log < /dev/null &

# pull some models
ollama pull gpt-oss:20b-cloud
ollama run opencoder
ollama list

# if ollama ask to login in for a specific model
# you may use
ollama singin

# run ollama with claude
ollama launch claude --model gpt-oss:20b-cloud
```

For more openly available models please visit
[ollama library](https://ollama.com/library/) and select your favorite one.

---

## Key values

| Value | Default | Description |
|---|---|---|
| `anthropic.existingSecret` | `""` | Name of a pre-existing Secret (recommended) |
| `anthropic.inlineSecret.*` | — | Credentials created as a chart Secret (dev only) |
| `models.model` | `anthropic.claude-sonnet-4-5` | Primary model |
| `models.smallFastModel` | `anthropic.claude-haiku-4-5` | Background/fast model |
| `flags.disableExperimentalBetas` | `true` | Required for most gateways |
| `flags.disableTelemetry` | `true` | Prevents Statsig A/B data leakage |
| `prompt` | `""` | Non-interactive prompt; empty = interactive shell |
| `mounts` | `[]` | List of `{hostPath, containerPath, permission}` |
| `restartPolicy` | `Never` | `Never` for one-shot, `Always` for persistent pod |

### Mount permissions

```yaml
mounts:
  - hostPath: /home/user/project   # absolute path on the Kubernetes node
    containerPath: /workspace/project
    permission: rw                 # rw = read-write, ro = read-only
  - hostPath: /data/reference
    containerPath: /workspace/reference
    permission: ro
```

### Non-interactive (CI / scripted) use

```yaml
prompt: "Explain the main function in /workspace/project/main.go"
restartPolicy: Never
```

Stream the output:

```bash
kubectl logs -n claude claude-code-claude-code -f
```

---

### Example

```
# ──────────────────────────────────────────────────────────────────────────────
# values-local.yaml  –  AI gateway example
# Usage:
#   helm install claude-code ./claude-code \
#     -f values-local.yaml \
#     --namespace claude \
#     --create-namespace
# ──────────────────────────────────────────────────────────────────────────────

image:
  tag: lts-slim
# if we use plain debian image, see image.tag, then we can install Claude in it
#installClaude: true

customImage: ghcr.io/<username>/claude-cli:latest

anthropic:
  # Prefer creating the Secret outside Helm (kubectl create secret …)
  # and referencing it here.  Example below uses inline for convenience.
  existingSecret: ""
  inlineSecret:
    ANTHROPIC_AUTH_TOKEN: ...
    ANTHROPIC_BASE_URL:   ...

ollama:
  secrets:
    OLLAMA_API_KEY: sldkfjlskdfj

models:
  model:              "kimi"
  defaultOpusModel:   "kimi"
  defaultSonnetModel: "gemma"
  defaultHaikuModel:  "gpt-oss"
  smallFastModel:     "qwen3-small"
  # setup env to override hardcoded claude settings
  env:
    ANTHROPIC_MODEL: "gpt-oss"
    ANTHROPIC_DEFAULT_OPUS_MODEL: "kimi"
    ANTHROPIC_DEFAULT_SONNET_MODEL: "gemma"
    ANTHROPIC_DEFAULT_HAIKU_MODEL: "gpt-oss"
    ANTHROPIC_SMALL_FAST_MODEL: "qwen3-small"
    CLAUDE_CODE_SUBAGENT_MODEL: "qwen3"


flags:
  disableExperimentalBetas: true   # required for gateway compat
  disableTelemetry: true

# Optional: set a prompt for non-interactive / CI use.
# Leave empty ("") for an interactive session.
prompt: ""
# prompt: "Review the code in /workspace/project and suggest improvements"

# Directories to mount into the container.
# permission: rw  →  read-write
# permission: ro  →  read-only
mounts:
  - hostPath: /path/GIT
    containerPath: /work/cms
    permission: ro

namespace: claude

resources:
  requests:
    cpu: "500m"
    memory: "512Mi"
  limits:
    cpu: "2"
    memory: "15Gi"

# restartPolicy: Never   # one-shot (default)
# restartPolicy: Always  # keep restarting (long-running interactive pod)
restartPolicy: Never

```

---

## Production credential management

Never commit tokens to version control.  Preferred patterns:

```bash
# Option A – kubectl
kubectl create secret generic claude-anthropic \
  --from-literal=ANTHROPIC_AUTH_TOKEN=sk-ant-… \
  --from-literal=ANTHROPIC_BASE_URL=https://…

# Option B – sealed-secrets
kubeseal --format yaml < plain-secret.yaml > sealed-secret.yaml

# Option C – external-secrets (Vault, AWS SM, etc.)
# Create an ExternalSecret CR that syncs into the namespace.
```

Then reference it:

```yaml
anthropic:
  existingSecret: claude-anthropic
```
