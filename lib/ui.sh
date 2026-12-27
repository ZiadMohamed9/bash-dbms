#!/usr/bin/env bash
#
# Screen and input helpers shared by the menus.
#

# Colours only on a terminal, and never when NO_COLOR is set.
if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
  GREEN=$'\e[32m' RED=$'\e[31m' DIM=$'\e[2m' BOLD=$'\e[1m' RESET=$'\e[0m'
else
  GREEN="" RED="" DIM="" BOLD="" RESET=""
fi

# print_ok MESSAGE / print_fail MESSAGE
print_ok() {
  printf "\n  %s✓ %s%s\n\n" "$GREEN" "$1" "$RESET"
}

print_fail() {
  printf "\n  %s✗ %s%s\n\n" "$RED" "$1" "$RESET"
}

# ui_screen TITLE [PART...]
# Clear the screen (on a terminal) and print a header like "ShellDB › shop".
ui_screen() {
  local title=$1 part
  shift
  for part in "$@"; do title+=" › $part"; done

  [[ -t 1 ]] && clear
  printf '%s━━━━━━━━━━ %s ━━━━━━━━━━%s\n\n' "$BOLD" "$title" "$RESET"
}

# ui_pause
# Wait for ENTER so the result stays on screen before the next clear.
ui_pause() {
  [[ -t 0 ]] || return 0
  read -rp "  ${DIM}Press ENTER to continue…${RESET}" _
}

# ui_confirm QUESTION
# Ask a y/N question. Succeeds only on y or Y.
ui_confirm() {
  local answer
  read -rp "$1 [y/N] ❯ " answer && [[ "$answer" =~ ^[Yy]$ ]]
}

# ask_menu ITEM...
# Print the ITEMs numbered, one per line, and read a choice into CHOICE
# (1 = first item). Asks again on a wrong number; returns 1 on CTRL+D.
ask_menu() {
  local i

  for ((i = 1; i <= $#; i++)); do
    printf '  %d) %s\n' "$i" "${!i}"
  done
  printf '\n'

  while true; do
    read -rp "${APP_PROMPT:-❯ }" CHOICE || return 1
    [[ "$CHOICE" =~ ^[0-9]+$ ]] && ((CHOICE >= 1 && CHOICE <= $#)) && return 0
    print_fail "Enter a number from 1 to $#."
  done
}

# print_grid ITEM...
# Print the ITEMs in as many columns as fit the terminal width.
print_grid() {
  local item width=0 cols i

  for item in "$@"; do
    ((${#item} > width)) && width=${#item}
  done
  width=$((width + 4))

  cols=$((($(tput cols 2>/dev/null || echo 80) - 2) / width))
  ((cols < 1)) && cols=1

  for ((i = 0; i < $#; i++)); do
    ((i % cols == 0)) && printf '  '
    printf '%-*s' "$width" "${@:i+1:1}"
    (((i + 1) % cols == 0 || i + 1 == $#)) && printf '\n'
  done
}

# choose_name TITLE ITEM...
# Show the ITEMs numbered in a grid and read a number or a name.
# Sets CHOSEN. Returns 1 on ENTER or CTRL+D.
choose_name() {
  local title=$1 answer item i
  shift
  local -a numbered=()

  CHOSEN=""
  for ((i = 1; i <= $#; i++)); do
    numbered+=("$i) ${!i}")
  done

  printf '%s%s%s\n' "$BOLD" "$title" "$RESET"
  print_grid "${numbered[@]}"
  printf '\n'

  while true; do
    read -rp "Number or name (ENTER to cancel) ❯ " answer && [[ -n "$answer" ]] || return 1

    if [[ "$answer" =~ ^[0-9]+$ ]] && ((answer >= 1 && answer <= $#)); then
      CHOSEN=${!answer}
      return 0
    fi

    for item in "$@"; do
      [[ "$item" == "$answer" ]] && { CHOSEN=$item; return 0; }
    done

    print_fail "No such choice: $answer"
  done
}

# print_box
# Read ":"-separated lines on stdin (a header, then rows) and draw them as a
# table with borders.
print_box() {
  local -a lines=() cells=() widths=()
  local line ncols r c value top mid bottom dashes row

  mapfile -t lines
  ((${#lines[@]} > 0)) || return 0

  # `read -a` drops one trailing empty field ("2:" gives just "2"), so each
  # line gets an extra ":" first.
  IFS=: read -ra cells <<<"${lines[0]}:"
  ncols=${#cells[@]}

  for line in "${lines[@]}"; do
    IFS=: read -ra cells <<<"$line:"
    for ((c = 0; c < ncols; c++)); do
      value=${cells[c]:-}
      ((${#value} > ${widths[c]:-0})) && widths[c]=${#value}
    done
  done

  top="┌" mid="├" bottom="└"
  for ((c = 0; c < ncols; c++)); do
    printf -v dashes '%*s' "$((widths[c] + 2))" ''
    dashes=${dashes// /─}
    if ((c < ncols - 1)); then
      top+="$dashes┬" mid+="$dashes┼" bottom+="$dashes┴"
    else
      top+="$dashes┐" mid+="$dashes┤" bottom+="$dashes┘"
    fi
  done

  printf '  %s\n' "$top"
  for ((r = 0; r < ${#lines[@]}; r++)); do
    IFS=: read -ra cells <<<"${lines[r]}:"
    row="│"
    for ((c = 0; c < ncols; c++)); do
      value=${cells[c]:-}
      printf -v value '%s%*s' "$value" "$((widths[c] - ${#value}))" ''
      row+=" $value │"
    done
    printf '  %s\n' "$row"
    ((r == 0)) && printf '  %s\n' "$mid"
  done
  printf '  %s\n' "$bottom"
}
