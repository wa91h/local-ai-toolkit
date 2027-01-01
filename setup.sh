#!/usr/bin/env bash
# One-command setup for the Docker Compose stack.
#
#   ./setup.sh             create .env, start everything, connect a first model
#   ./setup.sh --yes       same, without questions
#   ./setup.sh --no-start  only create or complete .env
#
# To add a first model without questions, set MODEL and MODEL_API_KEY:
#   MODEL=openai/<model name> MODEL_API_KEY=... ./setup.sh --yes
#
# Safe to run again: values you already set in .env are kept.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"

ASK=true
START=true
for arg in "$@"; do
  case "$arg" in
    -y | --yes) ASK=false ;;
    --no-start) START=false ;;
    -h | --help) sed -n '2,11s/^# \{0,1\}//p' "$0"; exit 0 ;;
    *) echo "Unknown option: $arg (try --help)" >&2; exit 2 ;;
  esac
done
[ -t 0 ] || ASK=false

say() { printf '%s\n' "$*"; }
ok() { printf '  ✓ %s\n' "$*"; }
warn() { printf '  ! %s\n' "$*" >&2; }
die() { printf '\n✗ %s\n' "$*" >&2; exit 1; }

# ── .env helpers ─────────────────────────────────────────────────────────────

# Reads a value the way Compose does: without quotes or a trailing comment.
get() {
  sed -n "s/^$1=//p" .env | tail -n 1 |
    sed -e 's/[[:space:]][[:space:]]*#.*$//' -e 's/[[:space:]]*$//' -e "s/^[\"']//" -e "s/[\"']\$//"
}

# Replaces the line in place, or adds it if .env comes from an older version.
put() {
  local tmp
  tmp=$(mktemp .env.XXXXXX)
  KEY="$1" VALUE="$2" awk '
    index($0, ENVIRON["KEY"] "=") == 1 { if (!done) print ENVIRON["KEY"] "=" ENVIRON["VALUE"]; done = 1; next }
    { print }
    END { if (!done) print ENVIRON["KEY"] "=" ENVIRON["VALUE"] }
  ' .env > "$tmp"
  chmod 600 "$tmp"
  mv "$tmp" .env
}

secret() {
  if command -v openssl > /dev/null 2>&1; then
    openssl rand -hex 24
  else
    od -An -N24 -tx1 /dev/urandom | tr -d ' \n'
  fi
}

# Empty, or still the example value shipped by this project.
is_unset() { case "$1" in '' | *'***'* | '<'*'>') return 0 ;; *) return 1 ;; esac; }

enabled() { case ",$(get COMPOSE_PROFILES | tr -d ' ')," in *",$1,"*) return 0 ;; *) return 1 ;; esac; }

port() {
  local value
  value=$(get "$1")
  printf '%s' "${value:-$2}"
}

local_timezone() {
  local zone=''
  if [ -L /etc/localtime ]; then
    zone=$(readlink /etc/localtime | sed -n 's#.*zoneinfo/##p')
  elif [ -r /etc/timezone ]; then
    zone=$(head -n 1 /etc/timezone)
  fi
  printf '%s' "${zone:-UTC}"
}

# ── 1. Requirements ──────────────────────────────────────────────────────────

if $START; then
  say "Checking requirements"
  command -v docker > /dev/null 2>&1 || die "Docker is not installed. Get it from https://docs.docker.com/get-docker/"
  docker compose version > /dev/null 2>&1 || die "The Docker Compose plugin is missing. See https://docs.docker.com/compose/install/"
  docker info > /dev/null 2>&1 || die "Docker is not running, or you are not allowed to use it. Start Docker and try again."
  command -v curl > /dev/null 2>&1 || die "curl is not installed."
  ok "Docker is ready"
fi

# ── 2. Settings ──────────────────────────────────────────────────────────────

say "Preparing .env"
if [ -f .env ]; then
  chmod 600 .env
  ok "Keeping your existing .env"
else
  (umask 077 && cp .env.dist .env)
  put TZ "$(local_timezone)"
  ok "Created .env"
fi

if is_unset "$(get POSTGRES_PASSWORD)"; then
  put POSTGRES_PASSWORD "$(secret)"
  ok "Generated the database password"
fi

if is_unset "$(get LITELLM_MASTER_KEY)"; then
  put LITELLM_MASTER_KEY "sk-$(secret)"
  ok "Generated the LiteLLM admin key"
fi

salt=$(get LITELLM_SALT_KEY)
if [ -z "$salt" ]; then
  put LITELLM_SALT_KEY "sk-$(secret)"
  ok "Generated the LiteLLM encryption key"
elif is_unset "$salt"; then
  # Provider keys already stored in the database are encrypted with this value.
  warn "LITELLM_SALT_KEY is still the public example value. Changing it makes provider"
  warn "keys saved in LiteLLM unreadable, so it was kept. If you saved none, empty it"
  warn "in .env and run ./setup.sh again."
fi

new_openwebui_key=false
if is_unset "$(get OPENWEBUI_API_KEY)"; then
  new_openwebui_key=true
  put OPENWEBUI_API_KEY "sk-$(secret)"
  ok "Generated a limited key for Open WebUI"
fi

if is_unset "$(get TZ)"; then
  put TZ "$(local_timezone)"
fi

# Before 0.5.1 every service was open to the whole network.
now_local_only=false
if [ -z "$(get BIND_ADDRESS)" ]; then
  put BIND_ADDRESS 127.0.0.1
  now_local_only=true
fi

if enabled openwebui && ! enabled litellm; then
  die "Open WebUI needs LiteLLM. Add litellm to COMPOSE_PROFILES in .env, or remove openwebui."
fi

if ! $START; then
  say "Done. Start the stack with: docker compose up -d"
  exit 0
fi

# A service bound to one specific address does not answer on localhost.
HOST=localhost
case "$(get BIND_ADDRESS)" in '' | 127.0.0.1 | 0.0.0.0) ;; *) HOST=$(get BIND_ADDRESS) ;; esac
LITELLM_URL="http://$HOST:$(port LITELLM_PORT 4000)"
N8N_URL="http://$HOST:$(port N8N_PORT 5678)"
OPENWEBUI_URL="http://$HOST:$(port OPENWEBUI_PORT 3000)"

project=$(docker compose config 2> /dev/null | sed -n 's/^name: //p')

# Open WebUI saves its connection on first start and ignores .env afterwards.
paste_key=false
if $new_openwebui_key && enabled openwebui; then
  if docker volume inspect "${project}_openwebui-data" > /dev/null 2>&1; then paste_key=true; fi
fi

# ── 3. Start ─────────────────────────────────────────────────────────────────

# PostgreSQL cannot read data created by another major version. Up to 0.5.1 the
# database was PostgreSQL 16 and lived at the top of its volume.
volume="${project}_postgres-data"
if docker volume inspect "$volume" > /dev/null 2>&1 &&
  docker run --rm -v "$volume:/v:ro" --entrypoint sh postgres:19-alpine \
    -c '[ -s /v/PG_VERSION ] && [ ! -s /v/19/docker/PG_VERSION ]'; then
  die "Your database comes from version 0.5.1 or older, which this version cannot read.
  Nothing was changed. You can either:
  - Start with a new database. This deletes your LiteLLM models, keys and usage, and
    your n8n account, workflows and credentials. Open WebUI chats are kept:
      docker compose down
      docker volume rm $volume
      ./setup.sh
  - Or keep your data by staying on 0.5.1:
      git checkout 0.5.1"
fi

say "Starting services (the first run downloads several GB)"
if ! docker compose up -d; then
  die "Docker could not start everything; the reason is shown above.
  - Port already in use? Change LITELLM_PORT, N8N_PORT or OPENWEBUI_PORT in .env.
  - Something else? Look at: docker compose logs
  Then run ./setup.sh again."
fi

wait_for() { # name, url, compose service
  local tries=0
  until curl -fsS -o /dev/null --max-time 5 "$2" 2> /dev/null; do
    tries=$((tries + 1))
    [ "$tries" -lt 90 ] || die "$1 did not start in time. Look at: docker compose logs $3"
    sleep 2
  done
  ok "$1 is ready"
}

if enabled litellm; then wait_for "LiteLLM" "$LITELLM_URL/health/liveliness" litellm; fi
if enabled n8n; then wait_for "n8n" "$N8N_URL/healthz" n8n; fi
if enabled openwebui; then wait_for "Open WebUI" "$OPENWEBUI_URL/health" openwebui; fi

# ── 4. First model ───────────────────────────────────────────────────────────

# The master key goes through stdin so it never shows up in the process list.
litellm_get() {
  printf 'header = "Authorization: Bearer %s"\n' "$(get LITELLM_MASTER_KEY)" |
    curl -sS --max-time 20 -K - "$LITELLM_URL$1"
}
# The body goes through a private file for the same reason. Sets STATUS and RESPONSE.
STATUS=''
RESPONSE=''
litellm_post() { # path, body
  local file
  file=$(mktemp "${TMPDIR:-/tmp}/setup.XXXXXX")
  printf '%s' "$2" > "$file"
  RESPONSE=$(printf 'header = "Authorization: Bearer %s"\n' "$(get LITELLM_MASTER_KEY)" |
    curl -sS -w '\n%{http_code}' --max-time 60 -K - \
      -H 'Content-Type: application/json' --data-binary "@$file" "$LITELLM_URL$1") || true
  rm -f "$file"
  STATUS=${RESPONSE##*$'\n'}
}

has_model=false
if enabled litellm; then
  case "$(litellm_get /v1/models || true)" in *'"id"'*) has_model=true ;; esac
fi

valid_model() {
  case "$1" in
    *[!A-Za-z0-9._:/@-]*) warn "The model name contains characters that are not allowed." ;;
    ?*/?*) return 0 ;;
    *) warn "Write it as provider/model, for example openai/<model name>." ;;
  esac
  return 1
}

add_model() { # provider/model, api key
  local name=${1#*/} id
  case "$2" in '' | *[!A-Za-z0-9._:/+=@~-]*) warn "The API key is empty or contains unexpected characters."; return 1 ;; esac

  litellm_post /model/new "$(printf '{"model_name":"%s","litellm_params":{"model":"%s","api_key":"%s"}}' "$name" "$1" "$2")"
  if [ "$STATUS" != 200 ]; then
    warn "LiteLLM did not accept the model (HTTP $STATUS). You can add it at $LITELLM_URL/ui instead."
    return 1
  fi
  id=$(printf '%s' "$RESPONSE" | sed -n 's/.*"model_id": *"\([^"]*\)".*/\1/p' | head -n 1)

  say "  Testing $name..."
  litellm_post /v1/chat/completions "$(printf '{"model":"%s","messages":[{"role":"user","content":"Say hi"}]}' "$name")"
  case "$STATUS" in
    200) ok "$name is connected and answered a test message" ;;
    400 | 401 | 403 | 404)
      # Do not leave a model that cannot work in the chat's model list.
      if [ -n "$id" ]; then litellm_post /model/delete "$(printf '{"id":"%s"}' "$id")"; fi
      warn "The provider refused it, so it was not saved. Check the model name and API key."
      return 1
      ;;
    *) warn "$name was added, but the test failed (HTTP $STATUS). See: docker compose logs litellm" ;;
  esac
  has_model=true
}

if enabled litellm && ! $has_model; then
  if [ -n "${MODEL:-}" ]; then
    if valid_model "$MODEL"; then add_model "$MODEL" "${MODEL_API_KEY:-}" || true; fi
  elif $ASK; then
    say ""
    say "Connect a first model? You need an API key from a provider such as OpenAI,"
    say "Anthropic, Gemini, Groq or Mistral. Press Enter to skip and do it later."
    while ! $has_model; do
      printf '  Model, as provider/model: '
      read -r model || break
      [ -n "$model" ] || break
      valid_model "$model" || continue
      printf '  API key (hidden): '
      read -rs key || break
      printf '\n'
      add_model "$model" "$key" || true
    done
  fi
fi

# ── 5. What to do next ───────────────────────────────────────────────────────

say ""
say "Your AI toolkit is running:"
say ""
if enabled openwebui; then
  say "  Chat         $OPENWEBUI_URL"
  say "               Create your account: the first one becomes the admin."
fi
if enabled n8n; then
  say "  Automation   $N8N_URL"
  say "               Create the owner account on first visit."
fi
if enabled litellm; then
  say "  Models       $LITELLM_URL/ui"
  say "               Log in as admin. The password is LITELLM_MASTER_KEY in .env."
fi
if $now_local_only; then
  say ""
  say "Changed: the services now only answer on this computer. To use them from other"
  say "devices on your network, set BIND_ADDRESS=0.0.0.0 in .env and run ./setup.sh again."
fi
if $paste_key; then
  say ""
  say "One manual step: Open WebUI was already set up, and it keeps the connection it"
  say "was first started with. If the chat shows no models, open Settings > Connections,"
  say "edit http://litellm:4000 and paste OPENWEBUI_API_KEY from .env as the key."
fi
if enabled litellm && ! $has_model; then
  say ""
  say "Next: no model is connected yet, so the chat has nothing to talk to."
  say "Add one at $LITELLM_URL/ui under Models, or run ./setup.sh again."
fi
say ""
say "Keep .env private and back it up: it holds all your keys."
