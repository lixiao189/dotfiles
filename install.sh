#!/usr/bin/env bash
# Bootstrap a macOS machine from ~/.dotfiles. Safe to re-run.
set -euo pipefail

DOTFILES="${DOTFILES:-$HOME/.dotfiles}"

link() { # link <source> <target>
    mkdir -p "$(dirname "$2")"
    if [[ -e "$2" && ! -L "$2" ]]; then
        local backup="${2}.bak.$(date +%Y%m%d%H%M%S)"
        mv "$2" "$backup"
        echo "backed up existing $2 -> $backup"
        case "$2" in
            "$HOME/.zprofile") echo "  move machine-local login settings from $backup to ~/.zprofile.local" ;;
            "$HOME/.zshrc")    echo "  move machine-local interactive settings from $backup to ~/.zshrc.local" ;;
        esac
    fi
    ln -sfn "$1" "$2"
    echo "linked $2 -> $1"
}

install_packages() {
    if ! command -v brew >/dev/null; then
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
        if [[ -x /opt/homebrew/bin/brew ]]; then
            eval "$(/opt/homebrew/bin/brew shellenv)"
        elif [[ -x /usr/local/bin/brew ]]; then
            eval "$(/usr/local/bin/brew shellenv)"
        fi
    fi

    brew install git neovim ripgrep fd fzf lazygit tree-sitter \
        font-jetbrains-mono-nerd-font
    brew install --cask wezterm ghostty kitty squirrel-app font-sf-mono font-symbols-only-nerd-font
}

install_packages_if_darwin() {
    [[ $(uname) == Darwin ]] || { echo "only macOS is supported" >&2; exit 1; }
    install_packages
}

link_configs() {
    link "$DOTFILES/nvim"          ~/.config/nvim
    link "$DOTFILES/ghostty"       ~/.config/ghostty
    link "$DOTFILES/kitty"         ~/.config/kitty
    link "$DOTFILES/mpv"           ~/.config/mpv
    link "$DOTFILES/wezterm.lua"   ~/.wezterm.lua
    link "$DOTFILES/zsh/zshrc"     ~/.zshrc
    link "$DOTFILES/zsh/zprofile"  ~/.zprofile
}

setup_rime() {
    local ice=~/.local/share/rime-ice
    [[ -d $ice ]] || git clone --depth 1 https://github.com/iDvel/rime-ice.git "$ice"
    mkdir -p ~/Library/Rime
    rsync -a --exclude .git "$ice"/ ~/Library/Rime/
    link "$DOTFILES/rime/default.custom.yaml"  ~/Library/Rime/default.custom.yaml
    link "$DOTFILES/rime/squirrel.custom.yaml" ~/Library/Rime/squirrel.custom.yaml
}

install_packages_if_darwin
link_configs
setup_rime
# zsh plugins (zinit) bootstrap themselves on first shell start.
