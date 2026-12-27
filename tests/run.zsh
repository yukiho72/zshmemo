#!/usr/bin/env zsh
# Usage: zsh -f tests/run.zsh
# Drives real interactive shells through zsh/zpty. Everything lives in a temp dir.

emulate -R zsh
setopt extended_glob
zmodload zsh/zpty zsh/zselect || exit 1

ROOT=${0:A:h:h}
T=$(mktemp -d) || exit 1
trap 'zpty -d 2>/dev/null; rm -rf -- "$T"' EXIT
integer passed=0 failed=0

check() {  # check <label> <actual> <expected>
  if [[ "$2" == "$3" ]]; then
    (( ++passed ))
  else
    (( ++failed ))
    print -r -- "FAIL: $1"
    print -r -- "  expected: ${(qqqq)3}"
    print -r -- "  actual:   ${(qqqq)2}"
  fi
}

has() {  # has <label> <text> <part>
  if [[ "$2" == *"$3"* ]]; then
    (( ++passed ))
  else
    (( ++failed ))
    print -r -- "FAIL: $1"
    print -r -- "  missing: ${(qqqq)3}"
    print -r -- "  in:      ${(qqqq)2}"
  fi
}

drain() { local x; while zpty -r -t S x 2>/dev/null; do :; done }

wait_change() {  # wait_change <file> <old size>
  local -a st; integer i
  zmodload -F zsh/stat b:zstat
  for (( i = 0; i < 500; i++ )); do
    drain
    zstat -A st +size "$1" 2>/dev/null && (( st[1] > $2 )) && return 0
    zselect -t 1
  done
  print -r -- "TIMEOUT waiting for $1"; (( ++failed )); return 1
}

size() { local -a st; zstat -A st +size "$1" 2>/dev/null; REPLY=${st[1]:-0} }

start() {  # start <extra .zshrc lines>
  zmodload -F zsh/stat b:zstat
  zpty -d S 2>/dev/null
  rm -rf -- $T/home; mkdir -p $T/home/memos
  : > $T/tick; : > $T/buf
  {
    print -r -- "HISTFILE=$T/home/hist HISTSIZE=1000 SAVEHIST=1000 PS1='> '"
    print -r -- "MEMOFILES_DIR=$T/home/memos"
    print -r -- "bindkey -e"
    print -r -- "precmd() { print -n x >> $T/tick }"
    print -r -- "dumpbuf() { print -r -- \"\$BUFFER\" > $T/buf.new; command mv $T/buf.new $T/buf; print -n x >> $T/bufs }"
    print -r -- "zle -N dumpbuf; bindkey '^X^T' dumpbuf"
    if [[ "$1" == *@PLUGIN@* ]]; then
      print -r -- "${1//@PLUGIN@/source $ROOT/zshmemo.plugin.zsh}"
    else
      print -r -- "$1"
      print -r -- "source $ROOT/zshmemo.plugin.zsh"
    fi
  } > $T/home/.zshrc
  : > $T/bufs
  zpty -b S "env -u MEMOFILES_DIR -u XDG_DATA_HOME HOME=$T/home ZDOTDIR=$T/home TERM=xterm EDITOR=true zsh -d -i"
  wait_change $T/tick 0
}

run() {  # type a command line and wait for the next prompt
  size $T/tick; local old=$REPLY
  zpty -w -n S "$1"$'\r'
  wait_change $T/tick $old
}

out() { run "$1 >| $T/out 2>&1"; REPLY=$(<$T/out) }

keys() {  # press keys, return the edit buffer, then clear the line
  size $T/bufs; local old=$REPLY
  zpty -w -n S "$1"$'\x18\x14'
  wait_change $T/bufs $old
  REPLY=$(<$T/buf)
  size $T/tick; old=$REPLY; zpty -w -n S $'\x03'; wait_change $T/tick $old; REPLY=$(<$T/buf)
}

memo() { local f=$T/home/memos/$1; shift; print -rl -- "$@" > $f }

UP=$'\e[A'

# ------------------------------------------------------------------ loading
start
out '@'
check 'no memos' "$REPLY" "No memos yet. Use @@ to create one.
To copy the sample memos, run:
  mkdir -p \"\$MEMOFILES_DIR\" && cp $ROOT/memofiles/* \"\$MEMOFILES_DIR\"/"

memo disk 'df -h' 'free -h'
memo docker 'docker ps --format "table {{.Names}}\t{{.Status}}"' '' 'echo $HOME `date` !x %d \n'
memo git 'git status'
memo github 'gh pr list'
memo 'my memo' 'echo spaced'
print -rn -- $'crlf one\r\ncrlf two' > $T/home/memos/win
: > $T/home/memos/zero
mkdir $T/home/memos/subdir

run '@ docker'
keys "$UP";       check 'up x1 = first line'  "$REPLY" 'docker ps --format "table {{.Names}}\t{{.Status}}"'
keys "$UP$UP";    check 'up x2 = second line' "$REPLY" 'echo $HOME `date` !x %d \n'
keys "$UP$UP$UP"; check 'up x3 = the load'    "$REPLY" '@ docker'

out '@ docker'
check 'memo is shown verbatim' "$REPLY" 'docker ps --format "table {{.Names}}\t{{.Status}}"
echo $HOME `date` !x %d \n'

out '@ win'; check 'CRLF and missing final newline' "$REPLY" $'crlf one\ncrlf two'
keys "$UP"; check 'CR is not in history' "$REPLY" 'crlf one'

out '@ zero'; check 'empty memo' "$REPLY" "Memo 'zero' is empty."

out '@ git';  check 'exact match wins' "$REPLY" 'git status'
out '@ do';   has   'single prefix match loads' "$REPLY" 'docker ps'
out '@ d';    check 'prefix list' "$REPLY" $'*** memo list (matches: 2) ***\ndisk\ndocker'
keys "$UP";    check 'list up x1' "$REPLY" '@ disk'
keys "$UP$UP"; check 'list up x2' "$REPLY" '@ docker'
out '@ d di'; check 'overlapping prefixes' "$REPLY" $'*** memo list (matches: 2) ***\ndisk\ndocker'
out '@';      has   'list skips directories' "$REPLY" '(matches: 7)'
out '@ m w';  keys "$UP"; check 'names with spaces are quoted' "$REPLY" "@ 'my memo'"
run "@ 'my memo'"; keys "$UP"; check 'names with spaces load' "$REPLY" 'echo spaced'
out '@ nope'; check 'no match' "$REPLY" "No memo matches 'nope'. Use @ to list all memos."

run '@v git';    keys "$UP"; check '@v leaves history alone'   "$REPLY" '@v git'
run '@ -v git';  keys "$UP"; check '@ -v leaves history alone' "$REPLY" '@ -v git'
out '@v git';    check '@v shows the memo' "$REPLY" 'git status'

out '@ ../x';   check 'slash rejected'    "$REPLY" 'error: Invalid characters in argument.'
out '@ ..';     check 'dotdot rejected'   "$REPLY" 'error: Invalid characters in argument.'
out "@ 'd*'";   check 'wildcard rejected' "$REPLY" 'error: Wildcards (*, ?, [, ]) are not allowed.'
out '@ git -v'; has   'late option rejected' "$REPLY" "error: Invalid option '-v'."

# ------------------------------------------------------------------ editing
out '@@';       check '@@ usage'            "$REPLY" 'usage: @@ memoname'
out '@@ a/b';   check '@@ slash'            "$REPLY" "error: Memo name cannot contain '/'."
out '@@ -x';    check '@@ dash'             "$REPLY" "error: Memo name cannot start with '-'."
out "@@ ''";    check '@@ empty name'       "$REPLY" 'error: Invalid memo name.'
print -r -- $'#!/bin/sh\nfor a; do echo "[$a]"; done' > $T/home/ed; chmod +x $T/home/ed
run "EDITOR='$T/home/ed --wait'"
out "@@ 'new one'"; check 'EDITOR with options' "$REPLY" "[--wait]"$'\n'"[$T/home/memos/new one]"
cp $T/home/ed "$T/home/my ed"
run "EDITOR='\"$T/home/my ed\" --wait'"
out '@@ quoted'; check 'EDITOR with a quoted path' "$REPLY" "[--wait]"$'\n'"[$T/home/memos/quoted]"
run "EDITOR='$T/home/my\\ ed --wait'"
out '@@ escaped'; check 'EDITOR with an escaped space' "$REPLY" "[--wait]"$'\n'"[$T/home/memos/escaped]"

# ---------------------------------------------------------------- appending
run 'echo "keep  this" \n'
out '@+ log'
check '@+ previous' "$REPLY" $'+ echo "keep  this" \\n\nappended 1 line.'
out '@+ log2'; has '@+ skips its own runs' "$REPLY" '+ echo "keep  this" \n'
check '@+ file content' "$(<$T/home/memos/log)" 'echo "keep  this" \n'

run "print -r -- \$HISTCMD > $T/num; : numbered"
run ': something else'
out "@+ log $(<$T/num)"; has '@+ by number' "$REPLY" '; : numbered'
check '@+ appends' "${#${(f)"$(<$T/home/memos/log)"}}" 2
print -rn -- 'no newline' > $T/home/memos/bare
run ': tail'; run '@+ bare'
check '@+ repairs missing newline' "$(<$T/home/memos/bare)" $'no newline\n: tail'

out '@+';         has   '@+ usage' "$REPLY" '@+ memoname history-number'
out '@+ log abc'; check '@+ bad number' "$REPLY" 'error: History number must be a positive integer.'
out '@+ log 99999'; has '@+ out of range' "$REPLY" 'error: History entry 99999 out of range (available: 1 - '
size $T/tick; old=$REPLY
zpty -w -n S $'echo "a\r'; zselect -t 20; zpty -w -n S $'b"\r'; wait_change $T/tick $old
out '@+ log'; has '@+ rejects multi-line' "$REPLY" 'error: Cannot append a multi-line command'
check '@+ failure leaves memo alone' "${#${(f)"$(<$T/home/memos/log)"}}" 2

# --------------------------------------------------------------- completion
comp='autoload -Uz compinit; compinit -u -d $HOME/dump'
for order in $'@COMP@\n@PLUGIN@' $'@PLUGIN@\n@COMP@'; do
  start "${order/@COMP@/$comp}"
  memo disk 'df -h'; memo docker 'docker ps'; memo 'my memo' 'x'
  for c in '@' '@@' '@+' '@v' '@ -v'; do
    keys "$c do"$'\t'; check "complete '$c' (${order[1,5]}...)" "$REPLY" "$c docker "
  done
  keys $'@ my\t';       check 'complete quotes names' "$REPLY" '@ my\ memo '
  keys $'@ disk do\t';  check 'complete second prefix' "$REPLY" '@ disk docker '
  keys $'@@ disk do\t'; check '@@ takes one name' "$REPLY" '@@ disk do'
done

# ----------------------------------------------- hostile and common options
start "alias mkdir='echo BAD' tail='echo BAD' print='echo BAD' local='echo BAD'; alias -g -- -r=BAD
@PLUGIN@
unalias print local -- -r
setopt ksh_arrays sh_word_split no_clobber glob_dots extended_glob ksh_glob null_glob no_unset warn_create_global"
memo disk 'df -h' 'free -h'; : > $T/home/memos/.hidden
run '@ disk';  keys "$UP"; check 'odd options: load' "$REPLY" 'df -h'
out '@ d';     check 'odd options: single match' "$REPLY" $'df -h\nfree -h'
memo dock x;   out '@'; check 'odd options: list' "$REPLY" $'*** memo list (matches: 2) ***\ndisk\ndock'
run ': kept';  out '@+ fresh'; check 'odd options: append' "$REPLY" $'+ : kept\nappended 1 line.'
out '[[ -o ksharrays && -o shwordsplit && -o aliases && ! -o clobber ]] && echo same'
check 'user options are untouched' "$REPLY" 'same'
out 'echo $PATH'; has 'PATH is untouched' "$REPLY" '/bin'

start 'setopt share_history hist_ignore_all_dups hist_ignore_space hist_reduce_blanks'
memo disk 'df -h' 'free -h'
run 'df -h >/dev/null'; run '@ disk'; run '@ disk'
keys "$UP";       check 'share_history: up x1' "$REPLY" 'df -h'
keys "$UP$UP";    check 'share_history: up x2' "$REPLY" 'free -h'
keys "$UP$UP$UP"; check 'share_history: up x3' "$REPLY" '@ disk'
run ': mine'; run '@+ log'; check 'share_history: @+' "$(<$T/home/memos/log)" ': mine'
print -r -- ': 1999999999:0;echo other terminal' >> $T/home/hist
run ': two'; run '@+ log2'; check 'share_history: @+ after an import' "$(<$T/home/memos/log2)" ': two'

# ------------------------------------------------------- default memo folder
start 'unset MEMOFILES_DIR
@PLUGIN@'
out 'echo $MEMOFILES_DIR'; check 'default folder' "$REPLY" "$T/home/.local/share/zshmemo/memofiles"
run ': first'; run '@+ a'
check 'default folder is created' "$(<$T/home/.local/share/zshmemo/memofiles/a)" ': first'

mkdir "$T/my plugin"; cp -r $ROOT/zshmemo.plugin.zsh $ROOT/_zshmemo $ROOT/memofiles "$T/my plugin"
run "source '$T/my plugin/zshmemo.plugin.zsh'"
run "MEMOFILES_DIR='$T/home/new memos'"
out '@'; run "${${(f)REPLY}[3]}"
out '@'; check 'suggested command copies the samples' "$REPLY" $'*** memo list (matches: 5) ***\ndisk\ndocker\ngit\nmemo\nnet'

print -r -- "passed: $passed, failed: $failed"
(( failed == 0 ))
