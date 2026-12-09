#!/bin/sh
# Jump to the next Claude pane needing you (any session): ✋ approve first, then 💬 done. Bound to prefix j.
cur=$(tmux display -p '#{session_name}:#{window_index}.#{pane_index}')
all=$(tmux list-panes -a -F '#{@claude} #{session_name}:#{window_index}.#{pane_index}')
pick() { printf '%s\n' "$all" | awk -v s="$1" '$1==s{print $2}'; }
list=$(pick approve); [ -z "$list" ] && list=$(pick done)
[ -z "$list" ] && { tmux display "no agents need you"; exit 0; }
next=$(printf '%s\n' "$list" | awk -v c="$cur" 'f{print;exit} $0==c{f=1}')
[ -z "$next" ] && next=$(printf '%s\n' "$list" | head -1)
tmux switch-client -t "$next" \; select-pane -t "$next"
