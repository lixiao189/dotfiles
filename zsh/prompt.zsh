# user@host ~/path branch[*][ ↑N][:action] (venv) ✦jobs exit >, or a red # for root

autoload -Uz add-zsh-hook vcs_info

setopt PROMPT_SUBST

# Show the venv name ourselves instead of letting activate rewrite PROMPT.
export VIRTUAL_ENV_DISABLE_PROMPT=1

zstyle ':vcs_info:*' enable git
zstyle ':vcs_info:*' check-for-changes false
zstyle ':vcs_info:git:*' formats ' %F{magenta}%b%m%f'
zstyle ':vcs_info:git:*' actionformats ' %F{magenta}%b%m%f:%F{red}%a%f'
zstyle ':vcs_info:git*+set-message:*' hooks git-status

# Append (via %m) '*' for any uncommitted change (staged, unstaged or
# untracked) and ' ↑N' for commits the upstream doesn't have yet.
# Uses a single git invocation instead of separate status + rev-list calls.
+vi-git-status() {
  local line dirty=0 ahead=0
  while IFS= read -r line; do
    if [[ $line == '# branch.ab '* ]]; then
      ahead=${${line#\# branch.ab +}%% *}
    elif [[ $line != '#'* ]]; then
      dirty=1
      break
    fi
  done < <(command git status --porcelain=v2 --branch 2>/dev/null)

  (( dirty )) && hook_com[misc]+='*'
  (( ahead )) && hook_com[misc]+=" ↑${ahead}"
  return 0   # a non-zero return would skip the remaining hooks
}

_prompt_precmd() {
  local rc=$?
  _prompt_venv=${VIRTUAL_ENV:+" %F{cyan}(${VIRTUAL_ENV:t})%f"}
  vcs_info
  # Terminal title: cwd (and command while running, see preexec below).
  print -Pn '\e]2;%~\a'
  return $rc
}
# No -P here: with PROMPT_SUBST it would re-evaluate ${...}/$(...) in the typed command.
_prompt_title_preexec() {
  local cmd=${1//[[:cntrl:]]/} dir=${(%):-%~}
  print -rn -- $'\e]2;'"${cmd[1,40]} — $dir"$'\a'
}

# Report cwd to the terminal (OSC 7), percent-encoded.
_prompt_osc7() {
  [[ -t 1 && $ZSH_SUBSHELL == 0 ]] || return 0
  setopt localoptions extendedglob no_multibyte
  local c hex url
  for c in ${(s::)PWD}; do
    if [[ $c == [A-Za-z0-9/._~-] ]]; then url+=$c
    else printf -v hex '%%%02X' "'$c"; url+=$hex; fi
  done
  print -n "\e]7;file://${HOST}${url}\e\\"
}

add-zsh-hook preexec _prompt_title_preexec
add-zsh-hook precmd  _prompt_precmd
add-zsh-hook chpwd   _prompt_osc7
_prompt_osc7   # report initial directory on shell startup

PROMPT2='%F{8}...%f '

PROMPT='%B%F{blue}%n@%m%f%b %B%3~%b${vcs_info_msg_0_}'
PROMPT+='${_prompt_venv}'
PROMPT+='%(1j. %F{yellow}✦%j%f.)'
PROMPT+='%(?.. %F{red}%?%f)'
PROMPT+=' %(!.%F{red}#.%(?.%F{green}.%F{red})>)%f '   # root always warns in red
