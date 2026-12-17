# Follow the logical path shown by the prompt, including symlink names.
# Return only ancestors, nearest first, in the caller's local reply array.
_dotdotdot_ancestors() {
  local dir=$PWD
  reply=()
  while [[ $dir != / ]]; do
    dir=${dir:h}
    reply+=("$dir")
  done
}

_dotdotdot_complete_up() {
  (( CURRENT == 2 )) || return 1
  local -a reply
  local -aU names
  _dotdotdot_ancestors
  names=("${reply[@]:t}")
  names=("${(@)names:#}")
  compadd -a names
}
compdef _dotdotdot_complete_up up

up() {
  if (( $# > 1 )) || [[ $# == 1 && -z $1 ]]; then
    print -u2 'Usage: up [ancestor-name]'
    return 2
  fi
  local -a reply matches
  local dir target
  _dotdotdot_ancestors
  for dir in "${reply[@]}"; do
    if (( $# == 0 )) || [[ ${dir:t} == "$1" ]]; then
      matches+=("$dir")
    fi
  done
  if (( ! ${#matches} )); then
    print -u2 -r -- "up: no matching ancestor${1:+ named $1}"
    return 1
  fi
  if (( $# && ${#matches} == 1 )); then
    target=$matches[1]
  else
    target="$(printf '%s\0' "${matches[@]}" |
      fzf --read0 --print0 --no-multi --no-sort --no-height --layout=reverse --prompt='up> ')" || return 1
    target=${target%$'\0'}
  fi
  builtin cd -- "$target"
}
