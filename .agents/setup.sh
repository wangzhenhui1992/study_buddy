#!/usr/bin/env bash
# Idempotent, non-interactive dev-environment setup for study_buddy.
# Invoked from the repo root by .agents/environment.json on every new cloud VM.
# Installs agent tooling: ECC, rtk, OpenSpec CLI, context-mode (MCP server).
set -euo pipefail

ECC_VERSION="2.2.3"
RTK_VERSION="v1.4.0"
OPENSPEC_VERSION="2.5.0"
CONTEXT_MODE_VERSION="2.2.25"

BIN="$HOME/.local/bin"
mkdir -p "$BIN"
export PATH="$BIN:$PATH"

# Make ~/.local/bin visible to future non-interactive shells (run_command sources ~/.bashrc).
sed -i '/case \$- in/,/esac/d' "$HOME/.bashrc" 2>/dev/null || true
grep -qxF 'export PATH="$HOME/.local/bin:$PATH"' "$HOME/.bashrc" 2>/dev/null \
  || echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.bashrc"

log() { printf '[setup] %s\n' "$*"; }

# --- ECC (Everything Claude Code): rules/workflows/skills/agents into .agents/ ---
log "ECC ${ECC_VERSION}"
npx -y "ecc-universal@${ECC_VERSION}" install --profile minimal --target antigravity \
  > /tmp/ecc-install.log 2>&1 || { tail -40 /tmp/ecc-install.log; exit 1; }

# --- rtk (Rust Token Killer): binary only; .agents/plugins/rtk is committed ---
if ! rtk --version 2>/dev/null | grep -qx "rtk ${RTK_VERSION#v}"; then
  log "rtk ${RTK_VERSION}"
  curl -fsSL "https://raw.githubusercontent.com/rtk-ai/rtk/refs/tags/${RTK_VERSION}/install.sh" \
    | RTK_VERSION="$RTK_VERSION" RTK_INSTALL_DIR="$BIN" sh
fi
rtk --version

# --- OpenSpec CLI: project skills + openspec/ are committed ---
if [ "$(openspec --version 2>/dev/null || true)" != "$OPENSPEC_VERSION" ]; then
  log "OpenSpec ${OPENSPEC_VERSION}"
  npm i -g "@fission-ai/openspec@${OPENSPEC_VERSION}" --no-fund --no-audit
fi
openspec --version

# --- context-mode: needs Node >= 24.15; keep the default Node untouched ---
export NVM_DIR="${NVM_DIR:-/opt/nvm}"
# shellcheck disable=SC1091
. "$NVM_DIR/nvm.sh" --no-use
N24_NODE="$(nvm which 24 2>/dev/null || true)"
if [ -z "$N24_NODE" ] || [ ! -x "$N24_NODE" ]; then
  log "Node 24 via nvm"
  nvm install 24 --no-progress >/dev/null
  N24_NODE="$(nvm which 24)"
fi
N24_BIN="$(dirname "$N24_NODE")"
if [ "$(PATH="$N24_BIN:$PATH" "$N24_BIN/context-mode" --version 2>/dev/null || true)" != "$CONTEXT_MODE_VERSION" ]; then
  log "context-mode ${CONTEXT_MODE_VERSION}"
  PATH="$N24_BIN:$PATH" npm i -g "context-mode@${CONTEXT_MODE_VERSION}" --no-fund --no-audit
fi
cat > "$BIN/context-mode" <<'WRAPPER'
#!/usr/bin/env bash
# context-mode needs Node >= 24.15; run it with nvm's Node 24 without changing the default Node.
N24=$(ls -d /opt/nvm/versions/node/v24.* 2>/dev/null | sort -V | tail -1)
[ -n "$N24" ] || { echo "context-mode: Node 24 not installed (nvm install 24)" >&2; exit 1; }
export PATH="$N24/bin:$PATH"
exec "$N24/bin/context-mode" "$@"
WRAPPER
chmod +x "$BIN/context-mode"
context-mode --version

log "done"
