#!/bin/sh
# Sets up (or updates) the FocusFlow AI backend on the VPS. Run as root from /opt/focusflow after cloning the
# repo into ./app (see deploy/README.md). Writes .env with new random secrets the first time only, then builds and
# starts the containers. It never touches other apps: it only joins the network of the server's Traefik.
set -eu
umask 022
cd "$(dirname "$0")/../.."
[ -d app/.git ] || { echo "Run this from /opt/focusflow, with the repo cloned into ./app"; exit 1; }

# Read how Traefik serves an existing HTTPS app (network, entry point, certificate resolver, host suffix).
labels_of() { docker inspect -f '{{range $k, $v := .Config.Labels}}{{$k}}={{$v}}{{"\n"}}{{end}}' "$1" 2>/dev/null; }
ref=''
for c in $(docker ps -q); do
  if labels_of "$c" | grep -q 'tls.certresolver=' && ! labels_of "$c" | grep -q 'com.docker.compose.project=focusflow$'; then
    ref=$c
    break
  fi
done
if [ -z "$ref" ]; then
  echo "Could not find an app that Traefik serves with HTTPS. Please send this output to Claude:"
  docker network ls
  docker ps --format '{{.Names}}  {{.Image}}  {{.Networks}}'
  exit 1
fi
ref_labels=$(labels_of "$ref")
ref_name=$(docker inspect -f '{{.Name}}' "$ref" | tr -d /)
resolver=$(printf '%s\n' "$ref_labels" | sed -n 's/^traefik\.http\.routers\.[^.]*\.tls\.certresolver=//p' | head -1)
entry=$(printf '%s\n' "$ref_labels" | sed -n 's/^traefik\.http\.routers\.[^.]*\.entrypoints=//p' | head -1 | cut -d, -f1)
ref_host=$(printf '%s\n' "$ref_labels" | sed -n 's/^traefik\.http\.routers\.[^.]*\.rule=.*Host(`\([^`]*\)`.*/\1/p' | head -1)
net=$(printf '%s\n' "$ref_labels" | sed -n 's/^traefik\.docker\.network=//p' | head -1)
nets_of() { docker inspect -f '{{range $k, $v := .NetworkSettings.Networks}}{{$k}} {{end}}' "$1" 2>/dev/null; }
tr=$(docker ps --format '{{.Names}} {{.Image}}' | awk 'tolower($2) ~ /traefik/ {print $1; exit}')
tr_nets=''
[ -z "$tr" ] || tr_nets=$(nets_of "$tr")
if [ -z "$net" ] && [ -n "$tr" ]; then
  for n in $(nets_of "$ref"); do
    if printf ' %s ' "$tr_nets" | grep -q " $n "; then net=$n; break; fi
  done
  if [ -z "$net" ] && printf ' %s ' "$tr_nets" | grep -q ' host '; then net=host; fi
  [ -n "$net" ] || net=$(printf '%s\n' "$tr_nets" | awk '{print $1}')
fi
for v in net resolver entry; do
  eval "val=\$$v"
  [ -n "$val" ] || { echo "Could not read the Traefik $v from $ref_name. Its labels:"; printf '%s\n' "$ref_labels" | grep traefik; exit 1; }
done
if [ "$net" = host ]; then files=compose.yml; else files=compose.yml:compose.edge.yml; fi
echo "Using the same Traefik set-up as $ref_name: network $net, entry point $entry, certificates $resolver."

suffix=${FF_DOMAIN:-${ref_host#*.}}
[ -n "$suffix" ] || suffix=$(hostname -f)
api_host=${FF_API_HOST:-ff-api.$suffix}
admin_host=${FF_ADMIN_HOST:-ff-admin.$suffix}

cp app/deploy/compose.yml app/deploy/compose.edge.yml .

if [ ! -f .env ]; then
  r() { openssl rand -hex "$1"; }
  pw=$(r 24)
  (umask 077 && cat > .env) <<ENV
COMPOSE_FILE=$files
TRAEFIK_NETWORK=$net
TRAEFIK_ENTRYPOINT=$entry
TRAEFIK_RESOLVER=$resolver
API_HOST=$api_host
ADMIN_HOST=$admin_host
FF_ENV=prod
FF_LOG_LEVEL=INFO
POSTGRES_PASSWORD=$pw
FF_DATABASE_URL=postgresql+psycopg://focusflow:$pw@db:5432/focusflow
FF_JWT_SECRET=$(r 32)
FF_CORS_ORIGINS=["https://$admin_host"]
# Ollama Cloud key from ollama.com/settings/keys. Type it here yourself; never paste it in chat.
FF_OLLAMA_API_KEY=
FF_OLLAMA_BASE_URL=https://ollama.com
FF_OPENROUTER_API_KEY=
ENV
  echo "Wrote .env with new random secrets."
fi

# .env files written before the admin site existed get its host and CORS origin added once.
grep -q '^ADMIN_HOST=' .env || echo "ADMIN_HOST=$admin_host" >> .env

release=$(git -C app rev-parse --short HEAD)
if grep -q '^FF_RELEASE=' .env; then
  sed -i "s/^FF_RELEASE=.*/FF_RELEASE=$release/" .env
else
  echo "FF_RELEASE=$release" >> .env
fi

if ! docker compose up -d --build; then
  echo
  echo "Start-up failed. Last lines from each container:"
  for svc in db api jobs admin; do echo "--- $svc"; docker compose logs --no-color --tail=25 "$svc" 2>&1; done
  exit 1
fi

. ./.env
echo "Waiting for https://$API_HOST/healthz ..."
a=''
for i in $(seq 1 36); do
  a=$(curl -fsS "https://$API_HOST/healthz" 2>/dev/null || true)
  case "$a" in *'"status":"ok"'*) break ;; esac
  sleep 5
done
echo
echo "FocusFlow API:  https://$API_HOST   -> ${a:-no answer yet}"
case "$a" in
  *'"status":"ok"'*) ;;
  *)
    inside=$(docker compose exec -T api python -c "import urllib.request;print(urllib.request.urlopen('http://127.0.0.1:8000/healthz',timeout=4).read().decode())" 2>/dev/null || true)
    echo "Inside the container: ${inside:-no answer}"
    echo "If the line above says ok but HTTPS doesn't, Traefik may have lost its Docker connection."
    echo "That happened once before on this server; 'docker restart $tr' fixed it (it briefly pauses other apps)."
    ;;
esac
b=''
for i in $(seq 1 24); do
  b=$(curl -fsS "https://$ADMIN_HOST/healthz" 2>/dev/null || true)
  [ "$b" = ok ] && break
  sleep 5
done
echo "Admin site:     https://$ADMIN_HOST   -> ${b:-no answer yet}"
grep -q '^FF_OLLAMA_API_KEY=.\+' .env || echo "AI coach: add your key to FF_OLLAMA_API_KEY in /opt/focusflow/.env, then run this script again."
