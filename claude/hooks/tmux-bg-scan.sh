#!/bin/sh
# tmux status-right (runs every status-interval): count each Claude pane's background
# shells / monitors, store it in the pane option @claude_bg, and print a global count.
# Claude runs every Bash/Monitor command as a child "zsh|bash -c source …/shell-snapshots/…".
# The foreground one is flagged by agent-state.sh (@claude_fg, PreToolUse→PostToolUse);
# everything else still alive is running in the background.
# An idle pane with background work shows BACKGROUND (@claude=bg); when the work ends
# we re-send Stop to agent-state.sh so it becomes YOUR TURN and rings.
H="$HOME/.claude/hooks/agent-state.sh"
panes=$(tmux list-panes -a -F '#{pane_id}	#{pane_pid}	#{?@claude_fg,1,0}	#{@claude_bg}	#{@claude}' 2>/dev/null) || exit 0
export panes H   # via ENVIRON: BSD awk rejects newlines in -v values
ps -A -o pid= -o ppid= -o args= 2>/dev/null | awk '
  BEGIN { hook = ENVIRON["H"]; n = split(ENVIRON["panes"], L, "\n")
          for (i = 1; i <= n; i++) { split(L[i], f, "\t"); id = f[1]; root[f[2]] = id
            fg[id] = f[3]; old[id] = f[4]; st[id] = f[5] } }
  { par[$1] = $2
    if ($3 ~ /(^|\/)(zsh|bash|sh)$/ && $4 == "-c" && $5 == "source" && $6 ~ /shell-snapshots\/snapshot-/) sh[$1] = 1 }
  END {
    for (p in sh) {                       # skip nested shells: only count the outermost
      if (par[p] in sh) continue
      q = p; for (k = 0; k < 30 && q > 1; k++) { if (q in root) { c[root[q]]++; break }; q = par[q] }
    }
    tot = 0
    for (r in root) { id = root[r]; v = c[id] - fg[id]; if (v < 0) v = 0
      if (v "" != old[id] "" && !(v == 0 && old[id] == "")) {
        if (v) system("tmux set -p -t " id " @claude_bg " v)
        else   system("tmux set -p -u -t " id " @claude_bg") }
      if ((v && st[id] == "done") || (!v && st[id] == "bg"))
        system("echo \"{\\\"hook_event_name\\\":\\\"Stop\\\"}\" | TMUX_PANE=" id " " hook " >/dev/null 2>&1")
      tot += v }
    if (tot) printf "#[fg=#8be9fd]\357\200\223 %d  #[default]", tot
  }'
