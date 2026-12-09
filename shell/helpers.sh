# Terminal + Claude workflow helpers (zsh/bash). Sourced from ~/.zshrc or ~/.bashrc by install.sh.
# Set REMOTE_HOST to your ssh alias (in ~/.ssh/config) before sourcing to use `dsk`.
: "${REMOTE_HOST:=}"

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

# On a host you ssh'd into: onward ssh hops would forward TERM=xterm-ghostty, which most
# other machines don't know ("'xterm-ghostty': unknown terminal type", no colors).
# Send xterm-256color instead. (Locally, Ghostty's own ssh integration handles this.)
if [ -n "$SSH_CONNECTION" ]; then
  ssh() { if [ "$TERM" = xterm-ghostty ]; then TERM=xterm-256color command ssh "$@"; else command ssh "$@"; fi; }
fi
