#!/bin/sh
# Claude Code hook: track agent state per tmux pane (@claude) + ring bell when it needs you.
#   approve  ✋  permission prompt / question            (Notification: permission_prompt, ...)
#   done     💬  finished its turn, your move             (Stop, Notification: idle_prompt)
#   bg           idle, but background shells/monitors run   (Stop while tmux-bg-scan.sh counts any)
#   working      busy                                     (UserPromptSubmit, PostToolUse, PreCompact)
#   (clear)      session ended                            (SessionEnd)
#   @claude_fg   a foreground Bash command is running     (PreToolUse → PostToolUse; see tmux-bg-scan.sh)

in=$(cat)

# Ignore non-interactive Claude runs (claude -p / --print) started by another agent or script.
# They inherit TMUX_PANE, and their Stop/SessionEnd would otherwise flip the parent pane's state.
pp=$PPID; pa=""
for _ in 1 2 3 4 5; do
  pc=$(ps -o comm= -p "$pp" 2>/dev/null)
  case "${pc##*/}" in claude) pa=$(ps -o args= -p "$pp" 2>/dev/null); break ;; esac
  pp=$(ps -o ppid= -p "$pp" 2>/dev/null | tr -d ' '); [ -z "$pp" ] && break
done
case " $pa " in *" --print "*|*" -p "*) exit 0 ;; esac
ev=$(printf '%s' "$in" | jq -r '.hook_event_name // empty' 2>/dev/null)
nt=$(printf '%s' "$in" | jq -r '.notification_type // empty' 2>/dev/null)
tn=$(printf '%s' "$in" | jq -r '.tool_name // empty' 2>/dev/null)

# Foreground-command flag for tmux-bg-scan.sh: a Bash call that isn't run_in_background
# is "foreground" until it returns; every other live Claude shell counts as background.
if [ -n "$TMUX_PANE" ]; then
  case "$ev" in
    PreToolUse)
      [ "$tn" = Bash ] && [ "$(printf '%s' "$in" | jq -r '.tool_input.run_in_background // false' 2>/dev/null)" != true ] &&
        tmux set -p -t "$TMUX_PANE" @claude_fg 1 2>/dev/null
      exit 0 ;;
    PostToolUse|PostToolUseFailure) [ "$tn" = Bash ] && tmux set -p -u -t "$TMUX_PANE" @claude_fg 2>/dev/null ;;
    Stop|SessionEnd|UserPromptSubmit) tmux set -p -u -t "$TMUX_PANE" @claude_fg 2>/dev/null ;;
  esac
fi
[ "$ev" = PreToolUse ] && exit 0

case "$ev" in
  Stop) state=done ;;
  Notification)
    case "$nt" in
      permission_prompt|worker_permission_prompt|agent_needs_input|elicitation_dialog) state=approve ;;
      idle_prompt|"") state=done ;;
      *) exit 0 ;;   # auth_success, elicitation_complete, plugin, etc. — not "needs you"
    esac ;;
  UserPromptSubmit|PostToolUse|PreCompact) state=working ;;
  PostCompact)
    # manual /compact returns to the prompt → your turn; auto-compact happens mid-turn → still working
    [ "$(printf '%s' "$in" | jq -r '.trigger // empty' 2>/dev/null)" = manual ] && state=done || state=working ;;
  SessionEnd) state=clear ;;
  *) exit 0 ;;
esac

# Background ("fleet") sessions run inside the Claude daemon, which drops TMUX_PANE.
# Find the pane by matching the session's name to the pane title Claude sets ("✳ <name>").
if [ -z "$TMUX_PANE" ] && command -v tmux >/dev/null 2>&1 && tmux list-panes -a >/dev/null 2>&1; then
  sid=$(printf '%s' "$in" | jq -r '.session_id // empty' 2>/dev/null)
  tp=$(printf '%s' "$in" | jq -r '.transcript_path // empty' 2>/dev/null)
  names=$( {
    [ -n "$sid" ] && jq -r --arg s "${sid%%-*}" '.workers[$s].dispatch.seed.name // empty' ~/.claude/daemon/roster.json 2>/dev/null
    [ -f "$tp" ] && grep -h '"type":"custom-title"' "$tp" | tail -1 | jq -r '.customTitle // empty' 2>/dev/null
    [ -f "$tp" ] && grep -h '"type":"ai-title"' "$tp" | tail -1 | jq -r '.aiTitle // empty' 2>/dev/null
  } | grep -v '^$')
  if [ -n "$names" ]; then
    TMUX_PANE=$(tmux list-panes -a -F '#{pane_id}	#{pane_title}' 2>/dev/null | awk -F'\t' -v names="$names" '
      BEGIN { n = split(names, a, "\n"); for (i = 1; i <= n; i++) want[a[i]] = 1 }
      { t = $2; sub(/^[^A-Za-z0-9_]+/, "", t); if (t in want) { c++; p = $1 } }
      END { if (c == 1) print p }')
  fi
fi

ring=0
[ -n "$AGENT_STATE_DEBUG" ] || [ -f /tmp/agent-state.debug ] && echo "$(date +%T) pane=$TMUX_PANE ev=$ev nt=$nt -> $state (prev=$(tmux display -p -t "$TMUX_PANE" "#{@claude}" 2>/dev/null))" >> /tmp/agent-state.log
if [ -n "$TMUX_PANE" ]; then
  prev=$(tmux display -p -t "$TMUX_PANE" '#{@claude}' 2>/dev/null)
  # don't downgrade ✋ to 💬 on the 60s idle reminder
  [ "$state" = done ] && [ "$prev" = approve ] && [ "$ev" = Notification ] && exit 0
  # idle, but background shells/monitors still running → BACKGROUND (you can prompt; no bell).
  # tmux-bg-scan.sh re-sends Stop when they finish, which then lands as YOUR TURN + bell.
  [ "$state" = done ] && [ -n "$(tmux display -p -t "$TMUX_PANE" '#{@claude_bg}' 2>/dev/null)" ] && state=bg
  [ "$state" = "$prev" ] && exit 0
  if [ "$state" = clear ]; then tmux set -p -u -t "$TMUX_PANE" @claude
  else tmux set -p -t "$TMUX_PANE" @claude "$state"; fi
  # Option E tint: inactive panes that need you get a state-colored bg; active pane stays plain.
  case "$state" in
    approve|done|working|bg)
      # active pane uses bg=terminal (no painted cells; "default" would inherit the tint) so Ghostty's background-opacity shows
      # through fully; painted cells stack their opacity on the window's and look near-opaque.
      tint=$(tmux show -gv "@tint_$state" 2>/dev/null)
      if [ -n "$tint" ]; then
        tmux set -p -t "$TMUX_PANE" window-style "fg=#7f7f7c,bg=$tint" \; set -p -t "$TMUX_PANE" window-active-style "fg=#f8f8f2,bg=terminal"
      fi ;;
    *) tmux set -p -u -t "$TMUX_PANE" window-style \; set -p -u -t "$TMUX_PANE" window-active-style 2>/dev/null ;;
  esac
  tmux refresh-client -S >/dev/null 2>&1
  t=$(tmux display -p -t "$TMUX_PANE" '#{pane_tty}' 2>/dev/null)
else
  # Hooks have no controlling tty; walk up to the process that owns the terminal.
  p=$PPID
  for _ in 1 2 3 4 5 6; do
    tty=$(ps -o tty= -p "$p" 2>/dev/null | tr -d ' ')
    case "$tty" in ''|'?'|'??') p=$(ps -o ppid= -p "$p" | tr -d ' '); [ -z "$p" ] && break ;; *) t="/dev/$tty"; break ;; esac
  done
fi

case "$state" in approve|done) [ -n "$t" ] && [ -w "$t" ] && printf '\a' > "$t" ;; esac
exit 0
