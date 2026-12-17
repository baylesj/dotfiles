#!/usr/bin/env bash
set -euo pipefail

links_only=0
case "${1:-}" in
-h | --help)
	cat <<'EOF'
Usage: ./configure.sh [--links-only]

Symlink dotfiles and bin/ from this repository into $HOME, link ghostty/ to
~/.config/ghostty, merge claude/settings.json into ~/.claude/settings.json,
and install or update oh-my-zsh, Powerlevel10k, zsh plugins, CLI packages,
and vim plugins.

Options:
  --links-only  Only create symlinks and merge claude/settings.json.
EOF
	exit 0
	;;
--links-only)
	links_only=1
	;;
"") ;;
*)
	echo "Usage: $0 [--links-only] [-h|--help]" >&2
	exit 2
	;;
esac

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
root="$(git -C "$script_dir" rev-parse --show-toplevel)"
home_real="$(cd -- "$HOME" && pwd -P)"
if [ -z "$root" ] || [ "$root" = "$HOME" ] || [ "$root" = "$home_real" ] || [ "$root" = "/" ]; then
	echo "Error: Refusing to run with invalid dotfiles root: '$root'" >&2
	exit 1
fi
cd "$root"

shopt -s nullglob
for f in .[[:lower:]]* bin; do
	case "$f" in
	.git | .github)
		continue
		;;
	esac

	rf="$root/$f"
	hf="$HOME/$f"

	if [ ! -e "$rf" ]; then
		continue
	fi

	if [ -L "$hf" ] && [ "$(readlink "$hf")" = "$rf" ]; then
		echo "$f already linked correctly"
		continue
	fi

	# Remove broken symlinks directly instead of overwriting a real backup.
	if [ -L "$hf" ] && [ ! -e "$hf" ]; then
		echo "Removing broken symlink $hf -> $(readlink "$hf")..."
		rm -f "$hf"
	elif [ -e "$hf" ] || [ -L "$hf" ]; then
		echo "Backing up $hf to $hf~..."
		rm -rf "$hf~"
		if ! mv "$hf" "$hf~"; then
			echo "Error: Failed to move $hf to $hf~. Skipping $f." >&2
			continue
		fi
	fi

	echo "Linking $f..."
	ln -s "$rf" "$hf"
done
shopt -u nullglob

# Link the Ghostty config directory (config.ghostty + themes/)
if [ -L "$HOME/.config" ] && [ ! -e "$HOME/.config" ]; then
	echo "Removing broken symlink $HOME/.config -> $(readlink "$HOME/.config")..."
	rm -f "$HOME/.config"
fi
mkdir -p "$HOME/.config"
if [ -d "$HOME/.config/ghostty" ] && [ ! -L "$HOME/.config/ghostty" ]; then
	echo "Backing up $HOME/.config/ghostty to $HOME/.config/ghostty~..."
	rm -rf "$HOME/.config/ghostty~"
	mv "$HOME/.config/ghostty" "$HOME/.config/ghostty~"
fi
echo "Linking ghostty..."
ln -sfn "$root/ghostty" "$HOME/.config/ghostty"

# Claude Code: merge claude/settings.json into ~/.claude/settings.json. Merged
# rather than symlinked, because that file also holds machine-local
# permissions and hooks, which this keeps. Keys from the repo win.
echo "Merging Claude Code settings..."
if [ -L "$HOME/.claude" ] && [ ! -e "$HOME/.claude" ]; then
	echo "Removing broken symlink $HOME/.claude -> $(readlink "$HOME/.claude")..."
	rm -f "$HOME/.claude"
fi
mkdir -p "$HOME/.claude"
python3 - "$root/claude/settings.json" "$HOME/.claude/settings.json" <<'PY'
import json, os, sys

src, dst = sys.argv[1], os.path.realpath(sys.argv[2])
with open(src) as f:
    wanted = json.load(f)
try:
    with open(dst) as f:
        current = json.load(f)
except FileNotFoundError:
    current = {}


def merge(base, over):
    for key, value in over.items():
        if isinstance(value, dict) and isinstance(base.get(key), dict):
            merge(base[key], value)
        else:
            base[key] = value


merge(current, wanted)
tmp = dst + ".tmp"
with open(tmp, "w") as f:
    json.dump(current, f, indent=2)
    f.write("\n")
os.replace(tmp, dst)
PY

if [ "$links_only" -eq 1 ]; then
	exit 0
fi

if [ -d "$HOME/.oh-my-zsh" ]; then
	echo "Updating oh my zsh..."
	git -C "$HOME/.oh-my-zsh" pull
else
	echo "Installing oh-my-zsh..."
	git clone https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh"
fi

# Install/Update Powerlevel10k
P10K_DIR="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/powerlevel10k"
if [ -d "$P10K_DIR" ]; then
	echo "Updating Powerlevel10k..."
	git -C "$P10K_DIR" pull
else
	echo "Installing Powerlevel10k..."
	git clone --depth=1 https://github.com/romkatv/powerlevel10k.git "$P10K_DIR"
fi

# Install packages
if [[ "$(uname)" == "Darwin" ]]; then
	if ! command -v brew >/dev/null 2>&1; then
		echo "Installing Homebrew..."
		/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
	fi
	echo "Installing packages with Homebrew..."
	brew install fzf bat eza fd ripgrep git-delta nodejs shfmt
	brew install --cask ghostty

	# Fonts; see FONTS.md. font-sf-mono is omitted because its .pkg needs sudo.
	echo "Installing fonts with Homebrew..."
	brew install --cask \
		font-atkinson-hyperlegible font-atkinson-hyperlegible-next font-atkinson-hyperlegible-mono \
		font-fira-code font-jetbrains-mono font-cascadia-code font-monaspace font-iosevka \
		font-victor-mono font-maple-mono font-recursive font-lilex font-hasklig font-commit-mono \
		font-geist-mono font-intel-one-mono font-0xproto font-martian-mono font-ibm-plex-mono \
		font-source-code-pro font-hack font-meslo-lg font-ubuntu-mono font-inconsolata \
		font-roboto-mono font-red-hat-mono font-space-mono font-anonymous-pro font-mononoki \
		font-fantasque-sans-mono font-comic-mono font-symbols-only-nerd-font
elif [ -f /etc/debian_version ]; then
	echo "Installing packages with apt..."
	sudo apt update
	sudo apt install -y vim fzf bat eza fd-find ripgrep git-delta nodejs shfmt

	# Create symlinks for bat and fd
	if [ -x /usr/bin/fdfind ] && [ ! -e /usr/local/bin/fd ]; then
		sudo ln -sf /usr/bin/fdfind /usr/local/bin/fd
	fi
	if [ -x /usr/bin/batcat ] && [ ! -e /usr/local/bin/bat ]; then
		sudo ln -sf /usr/bin/batcat /usr/local/bin/bat
	fi
else
	echo "Please install the following packages manually: vim, fzf, bat, eza, fd, ripgrep"
	if ! command -v fzf >/dev/null 2>&1; then
		echo "Installing fzf from git..."
		git clone --depth 1 https://github.com/junegunn/fzf.git "$HOME/.fzf"
		"$HOME/.fzf/install" --all
	fi
fi

# Install zsh plugins
ZSH_CUSTOM="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"

# zsh-autosuggestions
if [ ! -d "$ZSH_CUSTOM/plugins/zsh-autosuggestions" ]; then
	echo "Installing zsh-autosuggestions..."
	git clone https://github.com/zsh-users/zsh-autosuggestions "$ZSH_CUSTOM/plugins/zsh-autosuggestions"
fi

# zsh-syntax-highlighting
if [ ! -d "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting" ]; then
	echo "Installing zsh-syntax-highlighting..."
	git clone https://github.com/zsh-users/zsh-syntax-highlighting.git "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting"
fi

# Install/update vim plugins (vim-plug bootstraps itself from .vimrc)
echo "Installing vim plugins..."
vim -Es -u "$HOME/.vimrc" +'PlugUpdate --sync' +qa || true
