# ──────────────────────────────────────────────────────────────────────────────
# Personal ~/.zshenv
# By Jordan Bayles (bayles.jordan@gmail.com)
#
# Environment variables loaded before .zshrc
# This file is sourced for all shell sessions (login, interactive, non-interactive)
# ──────────────────────────────────────────────────────────────────────────────

# ──────────────────────────────────────────────────────────────────────────────
# Editor and Terminal
# ──────────────────────────────────────────────────────────────────────────────
export EDITOR="vim"
export VISUAL="vim"
# Over SSH, fall back to xterm-256color if this host has no terminfo for the
# client's TERM (e.g. xterm-ghostty), and assume truecolor since ssh doesn't
# forward COLORTERM by default. Locally, keep what the terminal sets.
if [[ -n "$SSH_CONNECTION" ]]; then
  infocmp "$TERM" &>/dev/null || export TERM=xterm-256color
  export COLORTERM="${COLORTERM:-truecolor}"
fi

# ──────────────────────────────────────────────────────────────────────────────
# Google/Chromium Development
# ──────────────────────────────────────────────────────────────────────────────

# Skip GCE authentication for git if on a Cloudtop.
if hostname | grep -q -- '\.c\.googlers\.com$'; then
  export SKIP_GCE_AUTH_FOR_GIT=1
fi

if [ -d /usr/local/src ]; then
  export REPO_DIR="/usr/local/src/"
fi

# Make personal tools and depot_tools visible to non-interactive zsh too
# (scripts, agents). .zshrc rebuilds the full PATH for interactive shells.
export PATH="$HOME/bin:$HOME/.local/bin:/usr/local/src/depot_tools:$PATH"

# Machine-specific env vars and secrets (untracked). No output here: .zshenv
# runs for every zsh, including scripts.
[ -f ~/.zshenv.local ] && source ~/.zshenv.local
