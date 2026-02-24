#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

TARGET="${1:-workspace}"
mkdir -p "$TARGET"

# Railway SSH quirks: can't directly `cat` files from certain paths.
# Workaround: base64-encode a node script that recursively copies workspace
# files to /tmp/ws/, then cat each one back. Skips dotfiles/dotdirs (.git, etc).
COPIER='IyEvdXNyL2Jpbi9lbnYgbm9kZQpjb25zdCBmcz1yZXF1aXJlKCJmcyIpO2NvbnN0IHA9cmVxdWlyZSgicGF0aCIpOwpjb25zdCBkaXJzPVsiL2RhdGEvLm9wZW5jbGF3L3dvcmtzcGFjZSIsIi9yb290Ly5vcGVuY2xhdy93b3Jrc3BhY2UiXTsKY29uc3QgZHN0PSIvdG1wL3dzIjsKZnVuY3Rpb24gY3BSKHNyYyxkZXN0KXsKZnMubWtkaXJTeW5jKGRlc3Qse3JlY3Vyc2l2ZTp0cnVlfSk7CmZvcihjb25zdCBlIG9mIGZzLnJlYWRkaXJTeW5jKHNyYyx7d2l0aEZpbGVUeXBlczp0cnVlfSkpewpjb25zdCBzPXAuam9pbihzcmMsZS5uYW1lKSxkPXAuam9pbihkZXN0LGUubmFtZSk7CmlmKGUubmFtZS5zdGFydHNXaXRoKCIuIikpY29udGludWU7CmlmKGUuaXNEaXJlY3RvcnkoKSl7Y3BSKHMsZCl9CmVsc2V7ZnMuY29weUZpbGVTeW5jKHMsZCk7Y29uc29sZS5sb2cocC5yZWxhdGl2ZShkc3QsZCkpfQp9fQpsZXQgc3JjPW51bGw7CmZvcihjb25zdCBkIG9mIGRpcnMpe3RyeXtpZihmcy5zdGF0U3luYyhkKS5pc0RpcmVjdG9yeSgpKXtzcmM9ZDticmVha319Y2F0Y2goZSl7fX0KaWYoIXNyYyl7Y29uc29sZS5sb2coIk5PX1dPUktTUEFDRSIpO3Byb2Nlc3MuZXhpdCgwKX0KY29uc29sZS5sb2coIlNSQzoiK3NyYyk7CmNwUihzcmMsZHN0KTs='

echo "Pulling workspace files via SSH..."

# Stage 1: recursively copy workspace to /tmp/ws/ inside the container
COPY_OUTPUT=$(railway ssh "echo $COPIER | base64 -d > /tmp/copier.js && node /tmp/copier.js" 2>/dev/null) || true

if echo "$COPY_OUTPUT" | grep -q "NO_WORKSPACE"; then
  echo "No workspace directory found on Railway."
  exit 1
fi

if [ -z "$COPY_OUTPUT" ]; then
  echo "Error: SSH command failed. Is the service running?"
  exit 1
fi

echo "$COPY_OUTPUT" | head -1  # print source path

# Stage 2: parse file list from copier output (skip the SRC: line) and cat each
found=0
while IFS= read -r relpath; do
  relpath="${relpath%$'\r'}"  # strip CR from Railway SSH PTY
  [[ "$relpath" == SRC:* ]] && continue
  [[ -z "$relpath" ]] && continue

  # Create subdirectories as needed
  dir=$(dirname "$relpath")
  [ "$dir" != "." ] && mkdir -p "$TARGET/$dir"

  # Write directly to file (variable capture mangles multi-line + CRLF content)
  if railway ssh "cat /tmp/ws/$relpath" > "$TARGET/$relpath" 2>/dev/null; then
    # Strip \r from Railway SSH PTY output
    sed -i '' $'s/\r$//' "$TARGET/$relpath" 2>/dev/null || true
    if [ -s "$TARGET/$relpath" ]; then
      echo "  OK  $relpath"
      found=$((found + 1))
    else
      rm -f "$TARGET/$relpath"
      echo "  --  $relpath (empty)"
    fi
  else
    rm -f "$TARGET/$relpath"
    echo "  --  $relpath (failed)"
  fi
done <<< "$COPY_OUTPUT"

echo "Done. $found file(s) saved to $TARGET/"
