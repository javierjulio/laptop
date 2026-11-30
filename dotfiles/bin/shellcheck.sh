#!/bin/bash

set -e
set -o pipefail

# Scan executable scripts under the current directory.
lint_scripts() {
  local file_path file_type status=0
  while IFS= read -r -d '' file_path; do
    file_type=$(file -b "$file_path")
    if [[ "$file_type" == *zsh* ]]; then
      # ShellCheck doesn't support zsh, so only check syntax.
      zsh -n "$file_path" && echo "[OK]: successfully syntax checked $file_path" || status=1
    elif [[ "$file_type" == *shell* ]]; then
      shellcheck -x "$file_path" && echo "[OK]: successfully linted $file_path" || status=1
    fi
  done
  return "$status"
}

find . \( -name node_modules -o -path './tmp' -o -path './.git' -o -path './vendor' -o -path './log' \) -type d -prune -o \
  -type f \( -perm -100 -o -perm -010 -o -perm -001 \) -print0 |
  lint_scripts
