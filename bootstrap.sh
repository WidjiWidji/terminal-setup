#!/bin/sh
# One-line installer:
#   curl -fsSL https://raw.githubusercontent.com/WidjiWidji/terminal-setup/main/bootstrap.sh | sh
#   curl -fsSL https://raw.githubusercontent.com/WidjiWidji/terminal-setup/main/bootstrap.sh | sh -s -- --remote
set -e
DIR="$HOME/.terminal-setup"
if command -v git >/dev/null 2>&1; then
  if [ -d "$DIR/.git" ]; then git -C "$DIR" pull --ff-only
  else git clone --depth 1 https://github.com/WidjiWidji/terminal-setup.git "$DIR"; fi
else
  mkdir -p "$DIR"
  curl -fsSL https://github.com/WidjiWidji/terminal-setup/archive/refs/heads/main.tar.gz | tar -xz -C "$DIR" --strip-components 1
fi
exec sh "$DIR/install.sh" "$@"
