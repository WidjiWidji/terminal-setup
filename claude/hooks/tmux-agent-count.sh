#!/bin/sh
# tmux status-right: colored nerd-font counts of agents needing you across all sessions (empty when none).
tmux list-panes -a -F '#{@claude}' | awk '
  $1=="approve"{a++} $1=="done"{d++} $1=="working"{w++}
  END{ s="";
    if(a) s=s"#[fg=#ff5555,bold] "a"  ";
    if(d) s=s"#[fg=#ffcb6b,bold] "d"  ";
    if(w) s=s"#[fg=#50fa7b] "w"  ";
    if(s!="") printf "%s#[default]", s }'
