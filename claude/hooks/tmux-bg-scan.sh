#!/bin/sh
# tmux status-right (runs every status-interval): count each Claude pane's background
# shells / monitors, store it in the pane option @claude_bg, and print a global count.
# Claude runs every Bash/Monitor command as a child "zsh|bash -c source …/shell-snapshots/…".
# The foreground one is flagged by agent-state.sh (@claude_fg, PreToolUse→PostToolUse);
# everything else still alive is running in the background.
panes=$(tmux list-panes -a -F '#{pane_id} #{pane_pid} #{?@claude_fg,1,0} #{@claude_bg}' 2>/dev/null) || exit 0
ps -A -o pid= -o ppid= -o args= 2>/dev/null | awk -v panes="$panes" '
  BEGIN { n = split(panes, L, "\n")
          for (i = 1; i <= n; i++) { split(L[i], f, " "); root[f[2]] = f[1]; fg[f[1]] = f[3]; old[f[1]] = f[4] } }
  { par[$1] = $2; if ($3 ~ /(^|\/)(zsh|bash|sh)$/ && $4 == "-c" && $5 == "source" && $6 ~ /shell-snapshots\/snapshot-/) sh[$1] = 1 }
  END {
    for (p in sh) {                       # skip nested shells: only count direct children of claude
      if (par[p] in sh) continue
      q = p; for (k = 0; k < 30 && q > 1; k++) { if (q in root) { c[root[q]]++; break }; q = par[q] }
    }
    tot = 0
    for (r in root) { id = root[r]; v = c[id] - fg[id]; if (v < 0) v = 0
      if (v "" != old[id] "" && !(v == 0 && old[id] == "")) {
        if (v) printf "tmux set -p -t %s @claude_bg %d\n", id, v | "sh"
        else   printf "tmux set -p -u -t %s @claude_bg\n", id | "sh" }
      tot += v }
    if (tot) printf "#[fg=#8be9fd]\357\200\223 %d  #[default]", tot
  }'
