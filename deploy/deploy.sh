#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

SEED=false
for arg in "$@"; do
  case "$arg" in --seed) SEED=true ;; esac
done

echo "=== Railway Deploy ==="

# Backup current workspace via SSH before deploying
BACKUP_NAME="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="workspace-backups/$BACKUP_NAME"
echo "Backing up workspace to $BACKUP_DIR..."
mkdir -p "$BACKUP_DIR"
if ./deploy/pull-workspace.sh "$BACKUP_DIR"; then
  # Zip the backup and remove the loose folder
  (cd workspace-backups && zip -rq "$BACKUP_NAME.zip" "$BACKUP_NAME" && rm -rf "$BACKUP_NAME")
  echo "Backup saved: workspace-backups/$BACKUP_NAME.zip"
else
  rm -rf "$BACKUP_DIR"
  echo "Warning: backup failed (first deploy?)"
fi

# Seed workspace if --seed flag passed
if [ "$SEED" = true ]; then
  if [ -d workspace ] && ls workspace/*.md >/dev/null 2>&1; then
    touch workspace/.seed
    echo "Workspace flagged for seeding on boot."
  else
    echo "Warning: --seed but no .md files in workspace/. Skipping."
  fi
fi

railway up --no-gitignore

# Clean up seed flag
if [ -f workspace/.seed ]; then
  rm workspace/.seed
  echo "Removed workspace/.seed."
fi

echo "Deploy complete."
