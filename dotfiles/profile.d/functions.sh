#!/bin/sh

# shellcheck disable=SC1091
reload() {
  [ -n "$ZSH_VERSION" ] && . "$HOME/.zshrc"
  [ -n "$BASH" ] && . "$HOME/.profile"
}
alias r='reload'

executable() {
  chmod +x "$@"
}

search() {
  find . -type f -print0 | xargs -0 grep -l "$1"
}

# Empty the Trash on all mounted volumes and the main disk, and delete
# Apple System Log (.asl) files to free space.
# Uses find instead of globs so zsh doesn't fail on "no matches found",
# and keeps ~/.Trash itself, deleting only what's inside it.
emptytrash() {
  sudo find /Volumes -mindepth 2 -maxdepth 2 -name .Trashes -exec rm -rfv {} +
  sudo find "$HOME/.Trash" -mindepth 1 -maxdepth 1 -exec rm -rfv {} +
  sudo find /private/var/log/asl -maxdepth 1 -name '*.asl' -exec rm -fv {} +
}
