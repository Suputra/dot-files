# Dotfiles

Personal dotfiles. All config files live at the top level of this repo, mirroring their paths relative to `~`.

## Install

```bash
./install.sh
```

Copies everything into `~`, backing up existing files to `~/.dotfiles-backup/<timestamp>/`.

## Update

```bash
./update.sh
```

Copies dotfiles from `~` back into this repo, overwriting the checked-in versions.

## Files managed

- `.zshrc`, `.zprofile`, `.profile`, `.bashrc`, `.bash_logout`
- `.gitconfig`, `.gitignore_global`
- `.tmux.conf`
- `.claude.json`, `.claude/settings.json`
- `.codex/config.toml`, `.codex/skills/`
- `.ssh/config`
- `.config/ghostty/`

## Tools

`install.sh` also ensures `uv` and `npm` are installed if missing.
