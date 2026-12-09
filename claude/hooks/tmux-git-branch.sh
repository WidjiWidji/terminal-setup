#!/bin/sh
# tmux status-right: git branch of the active pane's folder (empty outside a repo). $1 = path.
b=$(git -C "$1" branch --show-current 2>/dev/null) || exit 0
[ -n "$b" ] || b=$(git -C "$1" rev-parse --short HEAD 2>/dev/null) || exit 0
[ -n "$b" ] && printf '#[fg=#3b3b3a]│ #[fg=#c792ea]\356\202\240 %.30s ' "$b"
