#!/usr/bin/env bash
set -e

# Point workspace resolution to the persistent volume
# (resolveDefaultAgentWorkspaceDir uses OPENCLAW_HOME, not OPENCLAW_STATE_DIR)
export OPENCLAW_HOME=/data

mkdir -p /data/.openclaw /data/.openclaw/workspace

# Always copy config (repo is source of truth)
cp /app/openclaw.railway.json /data/.openclaw/openclaw.json

# Seed workspace from repo only if .seed marker exists in the image
if [ -f /app/workspace/.seed ]; then
  echo "[entrypoint] .seed marker found — copying workspace files to volume..."
  cp /app/workspace/*.md /data/.openclaw/workspace/ 2>/dev/null || true
  echo "[entrypoint] Workspace updated from repo."
fi

exec node dist/index.js gateway --allow-unconfigured --bind lan --port 8080
