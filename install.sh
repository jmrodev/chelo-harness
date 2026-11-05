#!/usr/bin/env bash
# ==============================================================================
# Chelo-Harness One-Line Installer
# Usage: curl -fsSL https://raw.githubusercontent.com/jmrodev/chelo-harness/main/install.sh | bash
# ==============================================================================
set -euo pipefail

REPO_URL="https://github.com/jmrodev/chelo-harness.git"
INSTALL_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/chelo-harness"
BIN_DIR="${HOME}/.local/bin"

echo "🛡️  Instalando Chelo-Harness (MCP Server)..."

mkdir -p "$BIN_DIR"

# 1. Asegurar clon / actualización en XDG_DATA_HOME
if [ -d "$INSTALL_DIR/.git" ]; then
    echo "📦 Actualizando repositorio existente en $INSTALL_DIR..."
    git -C "$INSTALL_DIR" pull --ff-only
else
    echo "📦 Clonando repositorio en $INSTALL_DIR..."
    rm -rf "$INSTALL_DIR"
    git clone --depth 1 "$REPO_URL" "$INSTALL_DIR"
fi

# 2. Instalar herramienta en ~/.local/bin/chelo-mcp
if command -v uv >/dev/null 2>&1; then
    echo "⚡ Usando uv para instalar chelo-mcp..."
    uv tool install --force "$INSTALL_DIR"
elif command -v pipx >/dev/null 2>&1; then
    echo "🐍 Usando pipx para instalar chelo-mcp..."
    pipx install --force "$INSTALL_DIR"
else
    echo "🔗 Creando wrapper ligero en $BIN_DIR/chelo-mcp..."
    cat << 'EOF' > "$BIN_DIR/chelo-mcp"
#!/usr/bin/env bash
exec python3 "${XDG_DATA_HOME:-$HOME/.local/share}/chelo-harness/lib/chelo_mcp.py" "$@"
EOF
    chmod +x "$BIN_DIR/chelo-mcp"
fi

# 3. Verificar si ~/.local/bin está en el PATH
if [[ ":$PATH:" != *":$BIN_DIR:"* ]]; then
    echo "⚠️  Nota: Asegúrate de tener '$BIN_DIR' en tu PATH (ej. en tu ~/.bashrc, ~/.zshrc o config.fish)."
fi

echo "✅ Chelo-Harness instalado correctamente:"
echo "   Binario: $BIN_DIR/chelo-mcp"
echo "   Comando MCP listo para AGY, OpenCode y Claude Code."
