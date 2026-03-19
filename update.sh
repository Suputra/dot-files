#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

log() { printf '%s\n' "$*"; }

update_file() {
  local rel="$1"
  local src="$HOME/$rel"
  local dst="$DOTFILES_DIR/$rel"
  if [ ! -f "$src" ]; then
    log "  $rel: not found, skipping"
    return 0
  fi
  mkdir -p "$(dirname "$dst")"
  if [ -f "$dst" ] && cmp -s "$src" "$dst"; then
    log "  $rel: unchanged"
    return 0
  fi
  cp -a "$src" "$dst"
  log "  $rel: updated"
}

update_dir() {
  local rel="$1"
  local src="$HOME/$rel"
  local dst="$DOTFILES_DIR/$rel"
  if [ ! -d "$src" ]; then
    log "  $rel/: not found, skipping"
    return 0
  fi
  mkdir -p "$dst"
  rsync -a --delete "$src/" "$dst/"
  log "  $rel/: synced"
}

log "Updating dotfiles to $DOTFILES_DIR"

for f in \
  .zshrc .zprofile .profile .bashrc .bash_logout \
  .gitconfig .gitignore_global .tmux.conf .npmrc \
  .claude.json .ssh/config .claude/settings.json .codex/config.toml; do
  update_file "$f"
done

for d in .config/ghostty .config/opencode .config/uv .config/fish .codex/skills; do
  update_dir "$d"
done

# macOS: pull Ghostty app config back
if [ "$(uname -s)" = "Darwin" ]; then
  app_cfg="$HOME/Library/Application Support/com.mitchellh.ghostty/config"
  if [ -f "$app_cfg" ]; then
    mkdir -p "$DOTFILES_DIR/.config/ghostty"
    cp -a "$app_cfg" "$DOTFILES_DIR/.config/ghostty/config"
    log "  ghostty app config: synced"
  fi
fi

log "Done"
