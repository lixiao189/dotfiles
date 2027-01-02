alias v=nvim

# GNU ls wants --color, BSD ls wants -G. $OSTYPE is a zsh builtin, no fork.
if [[ $OSTYPE == darwin* ]]; then alias ls='ls -G'; else alias ls='ls --color=auto'; fi
alias ll='ls -lh'
alias l='ls -lah'
alias la='ls -lAh'
alias -- -='cd -'
alias ..='cd ..'
alias ...='cd ../..'
alias grep='grep --color=auto'

# yazi: cd into the directory yazi was in when it exited.
y() {
  local tmp cwd
  tmp=$(mktemp "${TMPDIR:-/tmp}/yazi-cwd.XXXXXX") || return
  yazi "$@" --cwd-file="$tmp"
  cwd=$(<"$tmp")
  [[ -n $cwd && $cwd != $PWD ]] && builtin cd -- "$cwd"
  rm -f -- "$tmp"
}
