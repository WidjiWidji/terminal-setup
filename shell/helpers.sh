# Terminal + Claude workflow helpers (zsh/bash). Sourced from ~/.zshrc or ~/.bashrc by install.sh.
# Set REMOTE_HOST to your ssh alias (in ~/.ssh/config) before sourcing to use `dsk`.
: "${REMOTE_HOST:=}"
# drop same-named aliases from older setups, or zsh fails to parse the functions below
unalias dsk dsk-sync loc wt 2>/dev/null

# Attach to (or create) a tmux session on the remote host, with UTF-8 forced.
dsk() {
  [ -n "$REMOTE_HOST" ] || { echo "set REMOTE_HOST in your shell rc first"; return 1; }
  ssh "$REMOTE_HOST" -t "LANG=en_US.UTF-8 tmux -u new -A -s ${1:-main}"
}
# Push the tmux config to the remote host.
dsk-sync() { [ -n "$REMOTE_HOST" ] && scp ~/.tmux.conf "$REMOTE_HOST":~/.tmux.conf; }
# Local tmux session.
loc() { tmux -u new -A -s "${1:-local}"; }
# New git worktree + branch, then start Claude in it.
wt() { local d="../$(basename "$PWD")-$1"; git worktree add "$d" -b "$1" 2>/dev/null || git worktree add "$d" "$1"; cd "$d" && claude; }

# ssh would forward TERM=xterm-ghostty, which most machines don't know
# ("'xterm-ghostty': unknown terminal type", no colors, clear fails).
# In Ghostty: use `ghostty +ssh`, which installs the terminfo or falls back to xterm-256color.
# Elsewhere (e.g. a hop from a remote host): send xterm-256color.
ssh() {
  if [ "$TERM" != xterm-ghostty ]; then command ssh "$@"; return; fi
  _g="${GHOSTTY_BIN_DIR:+$GHOSTTY_BIN_DIR/ghostty}"
  [ -x "$_g" ] || _g=$(command -v ghostty 2>/dev/null)
  [ -x "$_g" ] || _g=/Applications/Ghostty.app/Contents/MacOS/ghostty
  if [ -x "$_g" ]; then "$_g" +ssh -- "$@"; else TERM=xterm-256color command ssh "$@"; fi
}
