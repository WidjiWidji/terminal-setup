#!/bin/sh
# Install the Ghostty + tmux + Claude Code agent-indicator setup, starting from a bare machine.
#
#   ./install.sh               everything: dependencies, Ghostty, font, configs, hooks
#   ./install.sh --remote      skip Ghostty + font (a host you only ssh into, or WSL)
#   ./install.sh --no-deps     only copy configs (assume tools are already installed)
#
# Works on macOS, Linux (apt / dnf / pacman / zypper) and WSL. Every file it replaces is
# backed up first as <file>.bak.<timestamp>.
set -e
cd "$(dirname "$0")"
REPO=$(pwd)
ts=$(date +%Y%m%d%H%M%S)
REMOTE=0; DEPS=1
for a in "$@"; do case "$a" in --remote) REMOTE=1 ;; --no-deps) DEPS=0 ;; esac; done

OS=$(uname)
WSL=0; grep -qi microsoft /proc/version 2>/dev/null && WSL=1 && REMOTE=1

say()  { printf '\033[1;35m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mWARNING:\033[0m %s\n' "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }
backup() { [ -e "$1" ] && cp "$1" "$1.bak.$ts" && echo "    backed up $1"; return 0; }
SUDO=""; [ "$(id -u)" != 0 ] && have sudo && SUDO=sudo

# ---------------------------------------------------------------- dependencies
pkg_install() {   # Linux: install packages with whichever manager exists
  if   have apt-get; then $SUDO apt-get update -qq && $SUDO apt-get install -y "$@"
  elif have dnf;     then $SUDO dnf install -y "$@"
  elif have pacman;  then $SUDO pacman -S --needed --noconfirm "$@"
  elif have zypper;  then $SUDO zypper install -y "$@"
  else warn "no supported package manager; install manually: $*"; return 1; fi
}

install_font_linux() {
  d="$HOME/.local/share/fonts/FiraCodeNerdFont"
  if fc-list 2>/dev/null | grep -qi "FiraCode Nerd Font"; then return; fi
  say "Installing FiraCode Nerd Font"
  mkdir -p "$d"; tmp=$(mktemp -d)
  curl -fsSL -o "$tmp/FiraCode.zip" https://github.com/ryanoasis/nerd-fonts/releases/latest/download/FiraCode.zip
  unzip -oq "$tmp/FiraCode.zip" -d "$d"; rm -rf "$tmp"
  fc-cache -f "$d" >/dev/null 2>&1 || true
}

install_ghostty_linux() {
  have ghostty && return
  say "Installing Ghostty"
  if have pacman; then $SUDO pacman -S --needed --noconfirm ghostty && return; fi
  if have snap; then $SUDO snap install ghostty --classic && return; fi
  warn "Couldn't install Ghostty automatically on this distro."
  warn "See https://ghostty.org/docs/install/binary, then re-run: ./install.sh --no-deps"
}

if [ "$DEPS" = 1 ]; then
  if [ "$OS" = Darwin ]; then
    if ! have brew; then
      say "Installing Homebrew"
      /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
      [ -x /opt/homebrew/bin/brew ] && eval "$(/opt/homebrew/bin/brew shellenv)"
      [ -x /usr/local/bin/brew ] && eval "$(/usr/local/bin/brew shellenv)"
    fi
    say "Installing tmux, jq"
    brew install tmux jq
    if [ "$REMOTE" = 0 ]; then
      say "Installing Ghostty + FiraCode Nerd Font"
      [ -d /Applications/Ghostty.app ] || brew install --cask ghostty
      brew list --cask font-fira-code-nerd-font >/dev/null 2>&1 || brew install --cask font-fira-code-nerd-font
    fi
  else
    say "Installing tmux, jq, git, curl, unzip"
    pkg_install tmux jq git curl unzip || true
    if [ "$REMOTE" = 0 ]; then
      have fc-list || pkg_install fontconfig || true
      install_font_linux
      install_ghostty_linux
    fi
  fi
  if ! have claude && ! [ -x "$HOME/.local/bin/claude" ]; then
    say "Installing Claude Code"
    curl -fsSL https://claude.ai/install.sh | bash || warn "Claude Code install failed; see https://docs.claude.com/en/docs/claude-code/setup"
  fi
fi

# tmux 3.3+ is needed for pane-border-indicators / allow-passthrough
if have tmux; then
  v=$(tmux -V | sed 's/[^0-9.]//g'); maj=${v%%.*}; min=${v#*.}; min=${min%%.*}
  [ "$maj" -lt 3 ] || { [ "$maj" = 3 ] && [ "${min:-0}" -lt 3 ]; } && warn "tmux $v is older than 3.3; some lines in ~/.tmux.conf will error. Upgrade tmux if you can."
fi

# ---------------------------------------------------------------- configs
if [ "$REMOTE" = 0 ]; then
  if [ "$OS" = Darwin ]; then G="$HOME/Library/Application Support/com.mitchellh.ghostty"
  else G="${XDG_CONFIG_HOME:-$HOME/.config}/ghostty"; fi
  mkdir -p "$G"; backup "$G/config.ghostty"
  if [ "$OS" = Darwin ]; then cp ghostty/config.ghostty "$G/config.ghostty"
  else grep -v '^keybind = global:' ghostty/config.ghostty > "$G/config.ghostty"; fi   # global keybinds are macOS-only
  say "Ghostty config -> $G/config.ghostty"
  have ghostty && { ghostty +validate-config || warn "Ghostty reported config issues (above)"; }
fi

backup "$HOME/.tmux.conf"; cp tmux/tmux.conf "$HOME/.tmux.conf"; say "tmux config -> ~/.tmux.conf"
[ -n "$TMUX" ] && tmux source-file "$HOME/.tmux.conf" || true

mkdir -p "$HOME/.claude/hooks"; cp claude/hooks/*.sh "$HOME/.claude/hooks/"; chmod +x "$HOME/.claude/hooks/"*.sh
S="$HOME/.claude/settings.json"; [ -f "$S" ] || echo '{}' > "$S"; backup "$S"
if have jq; then
  # add our hooks to each event (replacing older copies of ours); other hooks and settings are kept
  jq -s '.[1].hooks as $n | .[0] | .hooks = (reduce ($n | keys[]) as $k (.hooks // {};
      .[$k] = (((.[$k] // []) | map(select([.hooks[]?.command] | any(test("agent-state.sh")) | not))) + $n[$k])))' \
    "$S" claude/hooks-settings.json > "$S.tmp" && mv "$S.tmp" "$S"
  say "Claude hooks merged into ~/.claude/settings.json"
else warn "jq missing; hooks not merged into $S"; fi

line=". \"$REPO/shell/helpers.sh\""
for rc in "$HOME/.zshrc" "$HOME/.bashrc"; do
  [ -f "$rc" ] || continue
  grep -qF "$line" "$rc" || printf '\n# terminal-setup helpers (dsk, loc, wt)\n# export REMOTE_HOST=my-ssh-alias\n%s\n' "$line" >> "$rc"
done
say "Shell helpers sourced from ~/.zshrc / ~/.bashrc (set REMOTE_HOST there to use 'dsk')"

# UTF-8 locale so tmux renders Nerd Font / emoji glyphs instead of '_'
for rc in "$HOME/.zshenv" "$HOME/.profile"; do
  [ -f "$rc" ] || [ "$rc" = "$HOME/.zshenv" ] || continue
  grep -q 'LC_CTYPE=en_US.UTF-8' "$rc" 2>/dev/null || printf 'export LANG=en_US.UTF-8\nexport LC_CTYPE=en_US.UTF-8\n' >> "$rc"
done

echo
say "Done."
[ "$WSL" = 1 ] && echo "    WSL: install the FiraCode Nerd Font on Windows and merge windows/windows-terminal.json into Windows Terminal settings."
echo "    Open a new terminal (Ghostty), run 'loc' for a local tmux session, then 'claude'."
