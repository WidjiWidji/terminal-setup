#!/bin/sh
# tmux status-right: "→ <where>" for the pane prefix j would jump to (an agent that needs you
# in another window or session); empty when nothing outside the current window is waiting.
# $1 = current "session:window" (passed in by the status format).
tmux list-panes -a -F '#{@claude}	#{session_name}	#{window_index}' 2>/dev/null | awk -F'\t' -v cur="$1" '
  { split(cur, c, ":") }
  $2 ":" $3 == cur { next }
  $1 == "approve" && !a { a = ($2 == c[1]) ? $2 ":" $3 : $2 }
  $1 == "done"    && !d { d = ($2 == c[1]) ? $2 ":" $3 : $2 }
  END { if (a) printf "#[fg=#ff5555,bold]\357\201\241 %s  #[default]", a
        else if (d) printf "#[fg=#ffcb6b,bold]\357\201\241 %s  #[default]", d }'
