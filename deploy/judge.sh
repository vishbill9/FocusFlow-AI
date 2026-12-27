#!/bin/sh
# Creates (or refreshes) the synthetic judge account with 7 made-up sessions.
# Prints the password only when it is new; add --new-password to set a new one.
# Run from /opt/focusflow:  sh app/deploy/judge.sh [--new-password]
set -eu
cd "$(dirname "$0")/../.."
docker compose exec -T api python -m app.seed judge "$@"
