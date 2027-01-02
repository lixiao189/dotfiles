# Completion system: must be sourced after fpath-modifying plugins (e.g. zsh-completions)
# and before widget-wrapping plugins (e.g. zsh-autosuggestions, zsh-syntax-highlighting).

autoload -Uz compinit

() {
  local cache=${_zsh_cache:-${XDG_CACHE_HOME:-$HOME/.cache}/zsh}
  local dump=$cache/zcompdump
  [[ -d $cache ]] || mkdir -p "$cache"

  # Rebuild if missing or older than 24 hours; otherwise trust the dump (-C).
  # Refresh mtime after a full audit because compinit -i skips rewriting an unchanged dump.
  if [[ ! -f $dump || -n $dump(#qN.mh+24) ]]; then
    compinit -i -d "$dump" && [[ -f $dump ]] && touch "$dump"
  else
    compinit -C -i -d "$dump"
  fi
  # Keep a compiled .zwc copy up to date for faster dump loading.
  [[ -s $dump && (! -s ${dump}.zwc || $dump -nt ${dump}.zwc) ]] && zcompile "$dump"
}

zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*'
# Override distro LS_COLORS (e.g. Linux /etc/profile.d/colorls.sh 256-color defaults)
# and match BSD LSCOLORS so macOS ls -G, Linux GNU ls, and zsh completion share the
# terminal's 16-color theme. Machine-local overrides still win in ~/.zshrc.local.
export LS_COLORS='di=34:ln=36:so=35:pi=33:ex=32:bd=33;40:cd=33;40:su=37;41:sg=30;43:tw=30;42:ow=34;42:*.tar=01;31:*.gz=01;31:*.zip=01;31:*.jpg=35:*.png=35:*.mp4=35'
export LSCOLORS='exgxfxdxcxdadahbadacec'
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}
zstyle ':completion:*' group-name ''
zstyle ':completion:*' verbose yes
zstyle ':completion:*:descriptions' format '%F{8}-- %d --%f'
zstyle ':completion:*:warnings' format '%F{red}no matches%f'
zstyle ':completion:*' use-cache yes
zstyle ':completion:*' cache-path ${_zsh_cache:-${XDG_CACHE_HOME:-$HOME/.cache}/zsh}/zcompcache
zstyle ':completion:*' special-dirs true
zstyle ':completion:*' squeeze-slashes true
zstyle ':completion:*:*:kill:*:processes' list-colors '=(#b) #([0-9]#)*=0=01;31'
zstyle ':completion:*:*:*:users' ignored-patterns '_*'

zmodload zsh/complist
bindkey -M menuselect '^[[Z' reverse-menu-complete
bindkey -M menuselect 'h' vi-backward-char
bindkey -M menuselect 'j' vi-down-line-or-history
bindkey -M menuselect 'k' vi-up-line-or-history
bindkey -M menuselect 'l' vi-forward-char
