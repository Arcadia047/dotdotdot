# Shared Rosé Pine palette resolved directly from macOS system appearance.
typeset -g _DOTDOTDOT_PALETTE_FILE="${${(%):-%x}:A:h}/../theme/palette.tsv"

_dotdotdot_system_theme() {
  local appearance
  appearance=$(/usr/bin/defaults read -g AppleInterfaceStyle 2>/dev/null)
  [[ "$appearance" == Dark ]] && print dark || print light
}

_dotdotdot_theme_mode() {
  case "${DOTFILES_THEME_FORCE:-}" in
    dark|light) print -r -- "$DOTFILES_THEME_FORCE" ;;
    *) _dotdotdot_system_theme ;;
  esac
}

_dotdotdot_load_theme_palette() {
  typeset -g DOTFILES_THEME="$(_dotdotdot_theme_mode)"
  export DOTFILES_THEME
  export COLORFGBG="$([[ "$DOTFILES_THEME" == dark ]] && print '15;0' || print '0;15')"
  typeset -gA DOTDOTDOT_COLORS
  local role main dawn
  DOTDOTDOT_COLORS=()
  while read -r role main dawn; do
    [[ "$role" != \#* && -n "$role" ]] || continue
    if [[ "$DOTFILES_THEME" == dark ]]; then
      DOTDOTDOT_COLORS[$role]="$main"
    else
      DOTDOTDOT_COLORS[$role]="$dawn"
    fi
  done < "$_DOTDOTDOT_PALETTE_FILE"
}

_dotdotdot_apply_shell_theme() {
  typeset -g ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE="fg=$DOTDOTDOT_COLORS[subtle]"
  # Remember existing fzf flags once; never accumulate color arguments on reload.
  if (( ! ${+_DOTDOTDOT_FZF_BASE_OPTS} )); then
    typeset -gx _DOTDOTDOT_FZF_BASE_OPTS="${FZF_DEFAULT_OPTS:-}"
  fi
  export FZF_DEFAULT_OPTS="$_DOTDOTDOT_FZF_BASE_OPTS --color=bg:$DOTDOTDOT_COLORS[base],bg+:$DOTDOTDOT_COLORS[overlay],fg:$DOTDOTDOT_COLORS[text],fg+:$DOTDOTDOT_COLORS[text],hl:$DOTDOTDOT_COLORS[pine],hl+:$DOTDOTDOT_COLORS[pine],info:$DOTDOTDOT_COLORS[subtle],prompt:$DOTDOTDOT_COLORS[iris],pointer:$DOTDOTDOT_COLORS[rose],marker:$DOTDOTDOT_COLORS[love],spinner:$DOTDOTDOT_COLORS[iris],header:$DOTDOTDOT_COLORS[subtle],border:$DOTDOTDOT_COLORS[muted]"
  zstyle ':completion:*:descriptions' format "%F{$DOTDOTDOT_COLORS[subtle]}-- %d --%f"
  zstyle ':completion:*:messages' format "%F{$DOTDOTDOT_COLORS[iris]}-- %d --%f"
  zstyle ':completion:*:warnings' format "%F{$DOTDOTDOT_COLORS[love]}-- no matches found --%f"
  if (( ${+ZSH_HIGHLIGHT_STYLES} )); then
    # Ordinary arguments follow the terminal foreground across live appearance changes.
    ZSH_HIGHLIGHT_STYLES[default]='none'
    ZSH_HIGHLIGHT_STYLES[unknown-token]="fg=$DOTDOTDOT_COLORS[love]"
    ZSH_HIGHLIGHT_STYLES[reserved-word]="fg=$DOTDOTDOT_COLORS[pine]"
    ZSH_HIGHLIGHT_STYLES[command]="fg=$DOTDOTDOT_COLORS[pine]"
    ZSH_HIGHLIGHT_STYLES[builtin]="fg=$DOTDOTDOT_COLORS[pine]"
    ZSH_HIGHLIGHT_STYLES[alias]="fg=$DOTDOTDOT_COLORS[pine]"
    ZSH_HIGHLIGHT_STYLES[function]="fg=$DOTDOTDOT_COLORS[pine]"
    local kind
    for kind in suffix-alias precommand autodirectory; do
      ZSH_HIGHLIGHT_STYLES[$kind]="fg=$DOTDOTDOT_COLORS[pine],underline"
    done
    for kind in global-alias arg0; do
      ZSH_HIGHLIGHT_STYLES[$kind]="fg=$DOTDOTDOT_COLORS[pine]"
    done
    for kind in globbing history-expansion; do
      ZSH_HIGHLIGHT_STYLES[$kind]="fg=$DOTDOTDOT_COLORS[iris]"
    done
    for kind in command-substitution-delimiter process-substitution-delimiter back-quoted-argument-delimiter; do
      ZSH_HIGHLIGHT_STYLES[$kind]="fg=$DOTDOTDOT_COLORS[iris]"
    done
    for kind in dollar-quoted-argument redirection; do
      ZSH_HIGHLIGHT_STYLES[$kind]="fg=$DOTDOTDOT_COLORS[gold]"
    done
    for kind in rc-quote dollar-double-quoted-argument back-double-quoted-argument back-dollar-quoted-argument; do
      ZSH_HIGHLIGHT_STYLES[$kind]="fg=$DOTDOTDOT_COLORS[foam]"
    done
    ZSH_HIGHLIGHT_STYLES[path]='underline'
    ZSH_HIGHLIGHT_STYLES[single-quoted-argument]="fg=$DOTDOTDOT_COLORS[gold]"
    ZSH_HIGHLIGHT_STYLES[double-quoted-argument]="fg=$DOTDOTDOT_COLORS[gold]"
    ZSH_HIGHLIGHT_STYLES[comment]="fg=$DOTDOTDOT_COLORS[subtle]"
  fi
}

_dotdotdot_refresh_theme() {
  local mode="$(_dotdotdot_theme_mode)"
  [[ "$mode" != "${_DOTDOTDOT_APPLIED_THEME:-}" ]] || return 0
  _dotdotdot_load_theme_palette
  _dotdotdot_apply_shell_theme
  typeset -g _DOTDOTDOT_APPLIED_THEME="$mode"
  # The prompt reads this palette on each configuration reload.
  if (( $+functions[p10k] )) && [[ -r "$HOME/.p10k.zsh" ]]; then
    source "$HOME/.p10k.zsh"
  fi
}

_dotdotdot_load_theme_palette
[[ "$ZSH_EVAL_CONTEXT" != toplevel ]] || print -r -- "$DOTFILES_THEME"
