# Terminal + Claude Code multi-agent setup

The Ghostty theme and layout, tmux pane and tab indicators, and Claude Code hooks, packaged to install on any machine.
There's no machine-specific data or conversation history in here.

| Path | What it is |
|---|---|
| `ghostty/config.ghostty` | Dracula+ (#1c1c1c), 0.80 opacity + blur, padding, FiraCode Nerd Font, no bell effects, split keybinds |
| `tmux/tmux.conf` | Top status bar, per-pane state bars (red NEEDS APPROVAL, gold YOUR TURN, green WORKING), faint tint on inactive panes, emoji tab titles (🔐 🔔 ⏳), vi copy mode, OSC52 clipboard |
| `claude/hooks/agent-state.sh` | Claude Code hook that sets each pane's state. Also handles background ("fleet") sessions that have no `TMUX_PANE` |
| `claude/hooks/tmux-agent-count.sh`, `tmux-next-waiting.sh` | Status-bar agent counts; `prefix j` jumps to the next agent that needs you |
| `claude/hooks-settings.json` | The `hooks` block that gets merged into `~/.claude/settings.json` |
| `install.sh`, `bootstrap.sh` | Installer and one-line downloader |
| `shell/helpers.sh` | `dsk` (remote tmux), `dsk-sync`, `loc`, `wt` (git worktree + claude) |
| `windows/windows-terminal.json` | The same look for Windows Terminal |

## Install

**New machine, nothing installed (macOS, Linux):**
```sh
curl -fsSL https://raw.githubusercontent.com/WidjiWidji/terminal-setup/main/bootstrap.sh | sh
```
This downloads the repo to `~/.terminal-setup` and runs `install.sh`. The installer installs:
- **macOS:** Homebrew if it's missing, then tmux, jq, Ghostty and FiraCode Nerd Font.
- **Linux:** tmux, jq, git, curl and unzip through apt, dnf, pacman or zypper; the Nerd Font into `~/.local/share/fonts`; and Ghostty through pacman or snap. On other distros, the installer prints the Ghostty install link.
- **Everywhere:** Claude Code, if it isn't installed yet.

Then it installs the configs and merges the hooks.

**A host you only ssh into** (tmux and hooks, no Ghostty and no font):
```sh
curl -fsSL https://raw.githubusercontent.com/WidjiWidji/terminal-setup/main/bootstrap.sh | sh -s -- --remote
```

**Windows:** Ghostty has no Windows build. Use WSL2 and Windows Terminal:
1. Install [FiraCode Nerd Font](https://github.com/ryanoasis/nerd-fonts/releases/latest/download/FiraCode.zip) on Windows.
2. Merge `windows/windows-terminal.json` into the Windows Terminal settings (Settings → Open JSON file).
3. In a WSL shell, run the one-liner above. WSL is detected automatically, so Ghostty is skipped.

**Update later:** re-run the one-liner. It pulls the latest version and re-applies it.

Other installer flags: `--no-deps` copies only the configs. Every file the installer replaces is first backed up as `*.bak.<timestamp>`, and your other `settings.json` settings are kept. Set `export REMOTE_HOST=<ssh alias>` in your shell rc to use `dsk`.

## Notes
- Restart running Claude sessions after installing so they load the hooks. A Ghostty opacity change needs a full app restart on macOS.
- Hook debug: `touch /tmp/agent-state.debug`, then read `/tmp/agent-state.log`.
- Linux Ghostty: `background-blur` only works on some compositors (e.g. KDE). The `macos-*` keys are ignored there.
