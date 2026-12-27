# ==============================================================================
# zshmemo - plain-text command memos that load into your zsh history
# Copyright (c) 2026 yukiho72
# Licensed under the MIT License.
# ==============================================================================

# Parse this file with known options so that user aliases cannot leak into the
# functions below. The original options are restored at the end.
'builtin' 'local' '-a' '_zshmemo_opts'
[[ ! -o 'aliases'         ]] || _zshmemo_opts+=('aliases')
[[ ! -o 'sh_glob'         ]] || _zshmemo_opts+=('sh_glob')
[[ ! -o 'no_brace_expand' ]] || _zshmemo_opts+=('no_brace_expand')
'builtin' 'setopt' 'no_aliases' 'no_sh_glob' 'brace_expand'

zmodload zsh/parameter

# The folder this file is in.
typeset -g _zshmemo_root="${${(%):-%x}:A:h}"

function _zshmemo_say {
  emulate -L zsh
  if [[ -t 1 ]]; then
    builtin print -r -- $'\e[1;33m'"$*"$'\e[m'
  else
    builtin print -r -- "$*"
  fi
}

function _zshmemo_error {
  _zshmemo_say "error: $*" >&2
  return 1
}

function _zshmemo_init_dir {
  emulate -L zsh
  # Sets a global on purpose: users refer to $MEMOFILES_DIR at the prompt too.
  : ${MEMOFILES_DIR:=${XDG_DATA_HOME:-$HOME/.local/share}/zshmemo/memofiles}
}

function _zshmemo_load {
  emulate -L zsh
  _zshmemo_init_dir

  local save_history=1 arg
  if [[ "$1" == -v ]]; then
    save_history=0
    shift
  fi

  for arg in "$@"; do
    if [[ "$arg" == -* ]]; then
      _zshmemo_error "Invalid option '$arg'. (-v is only accepted as the first argument.)"
      return 1
    elif [[ "$arg" == */* || "$arg" == . || "$arg" == .. ]]; then
      _zshmemo_error 'Invalid characters in argument.'
      return 1
    elif [[ "$arg" == *[*?\[\]]* ]]; then
      _zshmemo_error 'Wildcards (*, ?, [, ]) are not allowed.'
      return 1
    fi
  done

  # An exact name wins over prefixes. (N-.) keeps regular files only.
  local -aU files
  if (( $# == 0 )); then
    files=("$MEMOFILES_DIR"/*(N-.))
  elif (( $# == 1 )) && [[ -f "$MEMOFILES_DIR/$1" ]]; then
    files=("$MEMOFILES_DIR/$1")
  else
    for arg in "$@"; do
      files+=("$MEMOFILES_DIR/$arg"*(N-.))
    done
  fi

  local -a entries
  local line

  if (( $#files == 0 )); then
    if (( $# == 0 )); then
      _zshmemo_say 'No memos yet. Use @@ to create one.'
      local -a samples=("$_zshmemo_root"/memofiles/*(N.))
      if (( $#samples )); then
        _zshmemo_say 'To copy the sample memos, run:'
        _zshmemo_say "  mkdir -p \"\$MEMOFILES_DIR\" && cp ${(q-)_zshmemo_root}/memofiles/* \"\$MEMOFILES_DIR\"/"
      fi
    else
      local query="$*"
      (( $#query > 40 )) && query="${query[1,40]}..."
      _zshmemo_say "No memo matches '$query'. Use @ to list all memos."
    fi
    return 1
  elif (( $#files == 1 )); then
    entries=("${(@f)$(<$files[1])}")
    entries=("${(@)entries%$'\r'}")
    entries=("${(@)entries:#}")
    (( $#entries )) || _zshmemo_say "Memo '${files[1]:t}' is empty."
    for line in "${(@)entries}"; do
      _zshmemo_say "$line"
    done
  else
    local -a names=("${(@)files:t}")
    _zshmemo_say "*** memo list (matches: $#files) ***"
    if [[ -t 1 ]]; then
      builtin print -n $'\e[1;33m'
      builtin print -rc -- "${(@)names}"
      builtin print -n $'\e[m'
    else
      builtin print -rl -- "${(@)names}"
    fi
    for line in "${(@)names}"; do
      entries+=("@ ${(q-)line}")
    done
  fi

  # Push in reverse so that the first Up recalls the first line.
  if (( save_history )); then
    for line in "${(@Oa)entries}"; do
      builtin print -rs -- "$line"
    done
  fi
  return 0
}

function _zshmemo_check_name {
  emulate -L zsh
  if [[ "$1" == */* ]]; then
    _zshmemo_error "Memo name cannot contain '/'."
  elif [[ "$1" == -* ]]; then
    _zshmemo_error "Memo name cannot start with '-'."
  elif [[ -z "$1" || "$1" == . || "$1" == .. ]]; then
    _zshmemo_error 'Invalid memo name.'
  elif [[ "$1" == *[*?\[\]]* ]]; then
    _zshmemo_error 'Wildcards (*, ?, [, ]) are not allowed.'
  fi
}

function _zshmemo_make_dir {
  emulate -L zsh
  command mkdir -p -- "$MEMOFILES_DIR" 2>/dev/null ||
    _zshmemo_error "Failed to create directory $MEMOFILES_DIR"
}

function _zshmemo_edit {
  emulate -L zsh
  _zshmemo_init_dir

  if (( $# != 1 )); then
    _zshmemo_say 'usage: @@ memoname'
    return 1
  fi
  _zshmemo_check_name "$1" && _zshmemo_make_dir || return 1

  # Split $EDITOR like a command line, so that options ("code --wait") and quoted
  # paths with spaces both work.
  local -a editor=("${(@Q)${(z)${EDITOR:-vi}}}")
  $editor "$MEMOFILES_DIR/$1"
}

# Set REPLY to the number of the latest entry that is not an @+ run.
function _zshmemo_previous_number {
  emulate -L zsh
  setopt extended_glob
  local -i number found
  # HISTCMD is this command itself. Numbers can have gaps when duplicates are
  # removed, so count only the entries that exist.
  for (( number = HISTCMD - 1; number > 0 && found < 20; number-- )); do
    (( ${+history[$number]} )) || continue
    (( ++found ))
    [[ "${history[$number]##[[:space:]]#}" == @+* ]] && continue
    REPLY=$number
    return 0
  done
  _zshmemo_error 'No previous history entry found.'
}

function _zshmemo_append {
  emulate -L zsh
  setopt extended_glob
  _zshmemo_init_dir

  if (( $# < 1 || $# > 2 )); then
    _zshmemo_say 'usage:'
    _zshmemo_say '  @+ memoname'
    _zshmemo_say '  @+ memoname history-number'
    return 1
  fi
  _zshmemo_check_name "$1" || return 1

  local REPLY
  if (( $# == 1 )); then
    _zshmemo_previous_number || return 1
  elif [[ "$2" != [1-9][0-9]# ]]; then
    _zshmemo_error 'History number must be a positive integer.'
    return 1
  elif (( ! ${+history[$2]} )); then
    local -a numbers=(${(kon)history})
    _zshmemo_error "History entry $2 out of range (available: $numbers[1] - $numbers[-1])."
    return 1
  else
    REPLY=$2
  fi

  local entry="$history[$REPLY]" memo="$MEMOFILES_DIR/$1"
  if [[ "$entry" == *$'\n'* ]]; then
    _zshmemo_error "Cannot append a multi-line command (history entry $REPLY)."
    return 1
  fi

  _zshmemo_make_dir || return 1
  # Keep one command per line even if the file lacks a final newline.
  if [[ -s "$memo" && -n "$(command tail -c 1 -- "$memo")" ]]; then
    builtin print >> "$memo" || return 1
  fi
  builtin print -r -- "$entry" >> "$memo" || return 1
  _zshmemo_say "+ $entry"
  _zshmemo_say 'appended 1 line.'
}

function @  { _zshmemo_load "$@" }
function @v { _zshmemo_load -v "$@" }
function @@ { _zshmemo_edit "$@" }
function @+ { _zshmemo_append "$@" }

_zshmemo_init_dir

# If compinit runs later, it finds _zshmemo through fpath.
(( ${fpath[(Ie)$_zshmemo_root]} )) || fpath+=("$_zshmemo_root")
if (( ${+functions[compdef]} )); then
  autoload -Uz _zshmemo
  compdef _zshmemo @ @@ @+ @v
fi

(( ${#_zshmemo_opts} )) && setopt ${_zshmemo_opts[@]}
'builtin' 'unset' '_zshmemo_opts'
