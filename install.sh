#!/data/data/com.termux/files/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CORE_PACKAGES=(git openssh fish neovim curl)
OPTIONAL_PACKAGES=(starship unzip file clang lldb gdb cmake ninja make binutils llvm pkg-config python python-pip uv ruff)
FONT_URL="https://githubusercontent.com"

log()  { printf "\033[1;36m[RAVENSBJORN]\033[0m %s\n" "$1"; }
warn() { printf "\033[1;33m[WARN]\033[0m %s\n" "$1"; }

retry_cmd() {
  local attempts=3
  local count=1
  until "$@"; do
    if (( count >= attempts )); then
      return 1
    fi
    warn "Attempt $count failed ($*). Retrying in 2s..."
    sleep 2
    ((count++))
  done
}

# 1. Adapt script shebangs dynamically to whatever $PREFIX NewTermux uses
if command -v termux-fix-shebang >/dev/null 2>&1; then
  termux-fix-shebang "$REPO_DIR/install.sh"
fi

log "Environment: HOME=$HOME | PREFIX=${PREFIX:-unknown} | SHELL=${SHELL:-unknown}"

# 2. Detect active package manager (pkg, apt-get, or pacman) for future fork compatibility
install_pkg() {
  local pkg_name="$1"
  if command -v pkg >/dev/null 2>&1; then
    DEBIAN_FRONTEND=noninteractive retry_cmd pkg install -y "$pkg_name"
  elif command -v apt-get >/dev/null 2>&1; then
    DEBIAN_FRONTEND=noninteractive retry_cmd apt-get install -y \
      -o Dpkg::Options::="--force-confdef" \
      -o Dpkg::Options::="--force-confold" "$pkg_name"
  elif command -v pacman >/dev/null 2>&1; then
    retry_cmd pacman -S --noconfirm --needed "$pkg_name"
  else
    warn "No supported package manager found for $pkg_name"
    return 1
  fi
}

log "Updating package repositories non-interactively..."
if command -v apt-get >/dev/null 2>&1; then
  retry_cmd apt-get update -y || warn "Index update had warnings; continuing..."
  DEBIAN_FRONTEND=noninteractive retry_cmd apt-get upgrade -y \
    -o Dpkg::Options::="--force-confdef" \
    -o Dpkg::Options::="--force-confold" || warn "Upgrade skipped; continuing..."
elif command -v pacman >/dev/null 2>&1; then
  retry_cmd pacman -Syu --noconfirm || warn "Pacman sync had warnings; continuing..."
fi

log "Installing core packages..."
for p in "${CORE_PACKAGES[@]}"; do
  command -v "$p" >/dev/null 2>&1 && { log "$p already present."; continue; }
  install_pkg "$p" || warn "Could not install core package: $p"
done

log "Installing optional packages (non-fatal if renamed in future builds)..."
for p in "${OPTIONAL_PACKAGES[@]}"; do
  command -v "$p" >/dev/null 2>&1 && { log "$p already present."; continue; }
  install_pkg "$p" || warn "Optional package $p unavailable in this build; skipping."
done

# 3. Symlink ~/.termux configs safely
log "Linking ~/.termux UI & keyboard configuration..."
mkdir -p "$HOME/.termux"
ln -sfn "$REPO_DIR/termux/colors.properties" "$HOME/.termux/colors.properties"
ln -sfn "$REPO_DIR/termux/termux.properties" "$HOME/.termux/termux.properties"

# 4. Download & verify real TrueType font header (00 01 00 00) so HTML errors never break UI
is_valid_ttf() {
  [ -s "$1" ] && [ "$(od -An -tx1 -N4 "$1" 2>/dev/null | tr -d ' ')" = "00010000" ]
}

if ! is_valid_ttf "$HOME/.termux/font.ttf"; then
  log "Downloading verified JetBrainsMono Nerd Font..."
  rm -f "$HOME/.termux/font.ttf"
  if retry_cmd curl -fL --retry 3 --connect-timeout 15 "$FONT_URL" -o "$HOME/.termux/font.ttf" && is_valid_ttf "$HOME/.termux/font.ttf"; then
    log "Nerd Font verified and installed."
  else
    rm -f "$HOME/.termux/font.ttf"
    warn "Font download failed or invalid; keeping NewTermux default font."
  fi
fi

# 5. Link Fish & Starship safely
log "Linking Fish & Starship configurations..."
mkdir -p "$HOME/.config/fish"
ln -sfn "$REPO_DIR/fish/config.fish" "$HOME/.config/fish/config.fish"
ln -sfn "$REPO_DIR/fish/functions" "$HOME/.config/fish/functions"
ln -sfn "$REPO_DIR/starship/starship.toml" "$HOME/.config/starship.toml"

# 6. Reload NewTermux / Termux UI if supported
if command -v termux-reload-settings >/dev/null 2>&1; then
  log "Reloading NewTermux UI settings..."
  termux-reload-settings || true
fi

# 7. Set Fish as default login shell safely
if command -v fish >/dev/null 2>&1 && [ "$(basename "${SHELL:-}")" != "fish" ]; then
  log "Setting Fish as default shell..."
  chsh -s fish || warn "chsh failed; add 'exec fish' to ~/.bashrc if needed."
fi

log "Environment ready! Restart NewTermux or run 'fish' now."

# Restore Tide prompt variables, completions & conf.d
mkdir -p "$HOME/.config/fish/conf.d" "$HOME/.config/fish/completions"
cp -f "$REPO_DIR/fish/fish_variables" "$HOME/.config/fish/fish_variables"
cp -rf "$REPO_DIR/fish/conf.d/"* "$HOME/.config/fish/conf.d/" 2>/dev/null || true
cp -rf "$REPO_DIR/fish/completions/"* "$HOME/.config/fish/completions/" 2>/dev/null || true

# Ensure core Python testing and REPL tools are installed
if command -v pip >/dev/null 2>&1; then
  pip install -q --upgrade pytest ipython 2>/dev/null || true
fi
