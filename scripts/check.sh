#!/bin/sh
# One command for every local check. CI runs the same steps (.github/workflows/).
# Needs: uv + a Postgres URL in FF_DATABASE_URL for the backend, Node 22 for admin, Flutter for the app.
# Parts whose tools are missing are skipped with a note, so the script still checks the rest.
set -eu
cd "$(dirname "$0")/.."
ran=0

if command -v uv >/dev/null 2>&1 && [ -n "${FF_DATABASE_URL:-}" ]; then
  echo "== backend"
  (cd backend && uv run ruff check . && uv run ruff format --check . && uv run mypy app && uv run pytest -q)
  ran=$((ran + 1))
else
  echo "== backend skipped (needs uv and FF_DATABASE_URL)"
fi

if command -v npm >/dev/null 2>&1; then
  echo "== admin"
  (cd admin && npm ci --no-audit --no-fund && npm run typecheck && npm run build)
  if [ "${RUN_E2E:-0}" = 1 ]; then (cd admin && npm run test:e2e); fi
  ran=$((ran + 1))
else
  echo "== admin skipped (needs Node 22)"
fi

if command -v flutter >/dev/null 2>&1; then
  echo "== app"
  flutter pub get && flutter analyze --no-fatal-infos && flutter test
  ran=$((ran + 1))
else
  echo "== app skipped (needs Flutter)"
fi

[ "$ran" -gt 0 ] || { echo "Nothing was checked."; exit 1; }
echo "All checks that could run passed ($ran of 3 parts)."
