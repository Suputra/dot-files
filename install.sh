#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_DIR="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"

log() { printf '%s\n' "$*"; }

backup_and_copy() {
  local rel="$1"
  local src="$DOTFILES_DIR/$rel"
  local dst="$HOME/$rel"
  [ -e "$src" ] || return 0
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    mkdir -p "$(dirname "$BACKUP_DIR/$rel")"
    cp -a "$dst" "$BACKUP_DIR/$rel"
  fi
  mkdir -p "$(dirname "$dst")"
  cp -a "$src" "$dst"
  log "  $rel"
}

backup_and_sync() {
  local rel="$1"
  local src="$DOTFILES_DIR/$rel"
  local dst="$HOME/$rel"
  [ -d "$src" ] || return 0
  if [ -d "$dst" ]; then
    mkdir -p "$BACKUP_DIR/$rel"
    cp -a "$dst/." "$BACKUP_DIR/$rel/"
  fi
  mkdir -p "$dst"
  rsync -a --delete "$src/" "$dst/"
  log "  $rel/"
}

log "Installing dotfiles from $DOTFILES_DIR"
mkdir -p "$BACKUP_DIR"

for f in \
  .zshrc .zprofile .bashrc .bash_logout \
  .gitconfig .gitignore_global .tmux.conf \
  .claude.json .ssh/config .claude/settings.json .codex/config.toml; do
  backup_and_copy "$f"
done

for d in .config/ghostty .codex/skills; do
  backup_and_sync "$d"
done

# macOS: Ghostty app config lives in Application Support
if [ "$(uname -s)" = "Darwin" ] && [ -f "$DOTFILES_DIR/.config/ghostty/config" ]; then
  app="$HOME/Library/Application Support/com.mitchellh.ghostty"
  mkdir -p "$app"
  if [ -f "$app/config" ]; then
    mkdir -p "$BACKUP_DIR/.ghostty-app"
    cp -a "$app/config" "$BACKUP_DIR/.ghostty-app/config"
  fi
  cp -a "$DOTFILES_DIR/.config/ghostty/config" "$app/config"
  log "  ghostty app config"
fi

# Ensure tools are available
if ! command -v uv >/dev/null 2>&1; then
  log "Installing uv..."
  curl -LsSf https://astral.sh/uv/install.sh | sh
fi

if ! command -v npm >/dev/null 2>&1; then
  log "Installing Node.js/npm..."
  if command -v brew >/dev/null 2>&1; then
    brew install node
  elif command -v apt-get >/dev/null 2>&1; then
    sudo apt-get update && sudo apt-get install -y nodejs npm
  else
    log "  warning: could not install npm (no brew or apt-get found)"
  fi
fi

log "Done. Backups at $BACKUP_DIR"
