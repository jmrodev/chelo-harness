#!/usr/bin/env bash
# install.sh — Instalador de chelo-harness para Linux y macOS
set -euo pipefail

echo "🛡️  Instalando Chelo-Harness..."

BIN_DIR="$HOME/.local/bin"
LIB_DIR="$HOME/.local/lib/chelo"
AGENTS_DIR="$HOME/.local/share/chelo/agents"

mkdir -p "$BIN_DIR" "$LIB_DIR" "$AGENTS_DIR"

BASE_URL="https://raw.githubusercontent.com/jmrodev/chelo-harness/main"

# Descargar ejecutable principal
curl -fsSL "$BASE_URL/bin/chelo-harness" -o "$BIN_DIR/chelo-harness"
chmod +x "$BIN_DIR/chelo-harness"

# Descargar librería de canales y ui dashboard
curl -fsSL "$BASE_URL/lib/chelo_channels.py" -o "$LIB_DIR/chelo_channels.py"
curl -fsSL "$BASE_URL/lib/ui_dashboard.py" -o "$LIB_DIR/ui_dashboard.py"

# Descargar roles de agentes confinados
for agent in lead-architect story-agent spec-architect qa-tester frontend-dev backend-dev git-agent; do
  curl -fsSL "$BASE_URL/agents/${agent}.md" -o "$AGENTS_DIR/${agent}.md" 2>/dev/null || true
done

echo "✓ Chelo-Harness instalado en $BIN_DIR/chelo-harness"
echo ""

# Detección de arquitectura y SO
OS="$(uname -s | tr '[:upper:]' '[:lower:]')"
ARCH="$(uname -m)"
case "$ARCH" in
  x86_64) ARCH_ALT="amd64" ;;
  aarch64|arm64) ARCH_ALT="arm64" ;;
  *) ARCH_ALT="amd64" ;;
esac

# Prism publica assets con etiquetas desfasadas: el tag v5.15.11 entrega un binario
# que se identifica como 5.15.10. Fijamos ambos para comparar de forma consistente.
PRISM_TAG="5.15.11"
PRISM_VERSION="5.15.10"

# --- Helpers: detectar binarios rotos y comparar versiones ---

# Ruta efectiva de un comando: PATH primero, luego ~/.local/bin.
resolve_bin() {
  local name="$1"
  if command -v "$name" >/dev/null 2>&1; then
    command -v "$name"
  elif [ -x "$BIN_DIR/$name" ]; then
    printf '%s\n' "$BIN_DIR/$name"
  fi
}

# 0 solo si el binario existe Y arranca (detecta librerías faltantes / ABI incompatible).
bin_works() {
  [ -n "${1:-}" ] && [ -x "$1" ] && "$1" --version >/dev/null 2>&1
}

# Primera versión X.Y(.Z) que reporte el binario, o vacío.
bin_version() {
  [ -n "${1:-}" ] && [ -x "$1" ] || return 0
  "$1" --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?' | head -n1 || true
}

# 0 si $1 < $2. Portable (sin depender de 'sort -V', que no existe en macOS viejo).
version_lt() {
  [ -n "${1:-}" ] && [ -n "${2:-}" ] || return 1
  printf '%s %s\n' "$1" "$2" | awk '
    function norm(v,   a,n,i) {
      n=split(v,a,"."); while (n<3) { a[++n]=0 }
      return a[1]*1000000 + a[2]*1000 + a[3]
    }
    { exit (norm($1) < norm($2)) ? 0 : 1 }
  '
}

# Elimina una copia local rota que ocultaría el binario bueno del sistema.
drop_broken_local() {
  local name="$1"
  if [ -e "$BIN_DIR/$name" ] && ! bin_works "$BIN_DIR/$name"; then
    echo "   (quitando $BIN_DIR/$name roto para no tapar la versión del sistema)"
    rm -f "$BIN_DIR/$name"
  fi
}

install_hurl() {
  echo "📦 Instalando/Reparando Hurl..."
  HURL_VERSION="${HURL_VERSION:-8.0.1}"
  TMP_DIR="$(mktemp -d)"

  # 1. Paquete nativo. En distros rolling (Arch/Manjaro) el binario oficial pide
  #    libxml2.so.2 y el sistema ya trae libxml2.so.16 => falla al ejecutar.
  if command -v pacman >/dev/null 2>&1 && pacman -Si hurl >/dev/null 2>&1; then
    echo "   (usando paquete de la distro: hurl)"
    if [ "$(id -u)" -eq 0 ]; then
      pacman -S --noconfirm --needed hurl || true
    elif command -v sudo >/dev/null 2>&1; then
      sudo pacman -S --noconfirm --needed hurl || true
    fi
    drop_broken_local hurl
    if bin_works "$(resolve_bin hurl)"; then
      rm -rf "$TMP_DIR"
      echo "  ✓ Hurl listo (paquete de la distro)"
      return 0
    fi
  fi

  # 2. Debian/Ubuntu: .deb oficial (arrastra la libxml2 compatible como dependencia)
  if [ -f /etc/debian_version ] && command -v apt >/dev/null 2>&1; then
    DEB_URL="https://github.com/Orange-OpenSource/hurl/releases/download/${HURL_VERSION}/hurl_${HURL_VERSION}_${ARCH_ALT}.deb"
    if curl -fsSL -o "$TMP_DIR/hurl.deb" "$DEB_URL" 2>/dev/null; then
      if [ "$(id -u)" -eq 0 ]; then
        apt install -y "$TMP_DIR/hurl.deb" || true
      elif command -v sudo >/dev/null 2>&1; then
        sudo apt install -y "$TMP_DIR/hurl.deb" || true
      fi
      drop_broken_local hurl
      if bin_works "$(resolve_bin hurl)"; then
        rm -rf "$TMP_DIR"
        echo "  ✓ Hurl listo (.deb oficial)"
        return 0
      fi
    fi
  fi

  # 3. Fallback: binario oficial en ~/.local/bin
  if [ "$OS" = "linux" ]; then
    echo "   (instalando binario en $BIN_DIR/hurl)"
    if curl -fsSL "https://github.com/Orange-OpenSource/hurl/releases/download/${HURL_VERSION}/hurl-${HURL_VERSION}-${ARCH}-unknown-linux-gnu.tar.gz" | tar -xz -C "$TMP_DIR"; then
      cp "$TMP_DIR/hurl-${HURL_VERSION}-${ARCH}-unknown-linux-gnu/bin/hurl" "$BIN_DIR/hurl"
      chmod +x "$BIN_DIR/hurl"
    fi
  fi

  rm -rf "$TMP_DIR"
  if bin_works "$BIN_DIR/hurl"; then
    echo "  ✓ Hurl listo ($BIN_DIR/hurl)"
    return 0
  fi

  echo "  ⚠ Hurl quedó instalado pero no arranca: falta una librería compatible (p. ej. libxml2)." >&2
  echo "    Instalala con tu gestor (sudo pacman -S libxml2 / sudo apt install libxml2) y reintentá." >&2
  return 0
}

install_prism() {
  echo "📦 Instalando Prism $PRISM_VERSION standalone en $BIN_DIR..."
  PRISM_URL="https://github.com/stoplightio/prism/releases/download/v${PRISM_TAG}/prism-cli-linux"
  if [ "$OS" = "darwin" ]; then
    PRISM_URL="https://github.com/stoplightio/prism/releases/download/v${PRISM_TAG}/prism-cli-macos"
  fi
  if curl -fsSL "$PRISM_URL" -o "$BIN_DIR/prism"; then
    chmod +x "$BIN_DIR/prism"
    if bin_works "$BIN_DIR/prism"; then
      echo "  ✓ Prism $PRISM_VERSION instalado ($BIN_DIR/prism)."
      return 0
    fi
  fi
  echo "  ⚠ No se pudo verificar Prism $PRISM_VERSION." >&2
  return 0
}

install_gh() {
  echo "📦 Instalando binario oficial de GitHub CLI (gh) en $BIN_DIR..."
  GH_VERSION="2.103.0"
  TMP_DIR="$(mktemp -d)"
  curl -fsSL "https://github.com/cli/cli/releases/download/v${GH_VERSION}/gh_${GH_VERSION}_linux_${ARCH_ALT}.tar.gz" | tar -xz -C "$TMP_DIR"
  cp "$TMP_DIR/gh_${GH_VERSION}_linux_${ARCH_ALT}/bin/gh" "$BIN_DIR/gh"
  chmod +x "$BIN_DIR/gh"
  rm -rf "$TMP_DIR"
  echo "  ✓ gh instalado correctamente."
}

install_opencode() {
  echo "📦 Instalando OpenCode CLI en el sistema..."
  curl -fsSL https://opencode.ai/install | bash
  echo "  ✓ OpenCode instalado."
}

# Si se pasa el flag --upgrade o no existen, instala/actualiza las binarias oficiales
UPGRADE_ALL=false
if [ "${1:-}" = "--upgrade" ] || [ "${1:-}" = "update" ]; then
  UPGRADE_ALL=true
fi

echo "Resolviendo y asegurando dependencias profesionales:"

# 1. Hurl — no basta con que exista: si está roto (libs/ABI), se reinstala
HURL_BIN="$(resolve_bin hurl)"
if [ "$UPGRADE_ALL" = true ] || [ -z "$HURL_BIN" ] || ! bin_works "$HURL_BIN"; then
  install_hurl
else
  echo "  ✓ Hurl detectado y funcional ($HURL_BIN)"
fi

# 2. GitHub CLI (gh)
if [ "$UPGRADE_ALL" = true ] || (! command -v gh >/dev/null 2>&1 && [ ! -x "$BIN_DIR/gh" ]); then
  install_gh
else
  echo "  ✓ GitHub CLI (gh) detectado"
fi

# 3. OpenCode
if [ -x "$HOME/.opencode/bin/opencode" ] || [ -x "$BIN_DIR/opencode" ] || command -v opencode >/dev/null 2>&1; then
  echo "  ✓ OpenCode detectado en disco (omitiendo descarga)"
elif [ "$UPGRADE_ALL" = true ] || ! command -v opencode >/dev/null 2>&1; then
  install_opencode
fi

# 4. Prism (Offline Standalone) — actualiza si la versión instalada es menor a la fijada
PRISM_BIN="$(resolve_bin prism)"
PRISM_INSTALLED=""
if [ -n "$PRISM_BIN" ] && bin_works "$PRISM_BIN"; then
  PRISM_INSTALLED="$(bin_version "$PRISM_BIN")"
fi
if [ "$UPGRADE_ALL" = true ] || [ -z "$PRISM_INSTALLED" ] || version_lt "$PRISM_INSTALLED" "$PRISM_VERSION"; then
  install_prism
  if [ -x "$BIN_DIR/prism" ] && bin_works "$BIN_DIR/prism"; then
    ACTIVE_PRISM="$(resolve_bin prism)"
    if [ "$ACTIVE_PRISM" != "$BIN_DIR/prism" ]; then
      echo "   ⚠ $ACTIVE_PRISM tiene prioridad en PATH sobre $BIN_DIR/prism; agregá ~/.local/bin al inicio del PATH."
    fi
  fi
else
  echo "  ✓ Prism CLI detectado ($PRISM_INSTALLED)"
fi

install_agy() {
  # Verificar si la CPU soporta la instrucción obligatoria pclmulqdq requerida por Antigravity
  if grep -m 1 flags /proc/cpuinfo 2>/dev/null | grep -q -w "pclmulqdq"; then
    echo "📦 Instalando Google Antigravity CLI (agy) oficial..."
    curl -fsSL https://antigravity.google/cli/install.sh | bash
    echo "  ✓ Antigravity CLI instalado."
  else
    echo "  ○ Antigravity CLI omitido (la CPU no cuenta con la instrucción de hardware pclmul requerida)."
  fi
}

# 5. Antigravity (AGY)
if ! command -v agy >/dev/null 2>&1 && [ ! -x "$BIN_DIR/agy" ]; then
  install_agy
else
  echo "  ✓ Antigravity CLI detectado"
fi

install_claude() {
  echo "📦 Instalando Claude Code CLI (motor de agente opcional)..."
  curl -fsSL https://claude.ai/install.sh | bash
  echo "  ✓ Claude Code instalado."
}

# 6. Claude Code (opcional: el harness lo usa si AGY/OpenCode no están presentes)
if ! command -v claude >/dev/null 2>&1 && [ ! -x "$BIN_DIR/claude" ]; then
  echo "  ○ Claude Code no detectado. Instalarlo ahora es opcional (el arnés funciona con AGY u OpenCode)."
  if [ "${CHELO_INSTALL_CLAUDE:-0}" = "1" ]; then
    install_claude
  else
    echo "    → Para instalarlo después: curl -fsSL https://claude.ai/install.sh | bash"
  fi
else
  echo "  ✓ Claude Code detectado"
fi
echo ""
echo "🚀 ¡Listo! Ejecutá 'chelo-harness' en cualquier repositorio Git para arrancar."
