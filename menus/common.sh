#!/usr/bin/env bash

#
# Helpers shared by every menu.
#

# print_error STATUS SUBJECT
# Show the message for STATUS in the menu's error style.
print_error() {
  printf "\n  ✗ %s\n\n" "$(error_message "$1" "$2")"
}

# print_cancelled
# Tell the user the current action was cancelled.
print_cancelled() {
  printf "\n  Cancelled.\n\n"
}

# choose_item NOUN ITEM...
# Show ITEMs as a numbered list and let the user pick one by number.
# NOUN names what is listed ("database", "table").
# Sets CHOSEN on success. Returns 1 when there is nothing to choose or the
# user backs out (ENTER or CTRL+D), so callers can simply `|| return 0`.
choose_item() {
  local noun=$1
  shift
  local -a items=("$@")
  local i option

  CHOSEN="" # never hand back a choice from an earlier call

  if [[ "${#items[@]}" -eq 0 ]]; then
    printf "\n  ✗ No %ss found.\n\n" "$noun"
    return 1
  fi

  printf "\nAvailable %ss\n\n" "$noun"
  {
    printf "  #\t%s Name\n" "${noun^}"

    for ((i = 0; i < ${#items[@]}; i++)); do
      printf "  %d\t%s\n" "$((i + 1))" "${items[i]}"
    done
  } | column -t -s $'\t'

  printf "\nEnter the number of the %s to select it, or press ENTER to cancel.\n" "$noun"

  while true; do
    if ! read -rp "${noun^} number ❯ " option || [[ -z "$option" ]]; then
      printf "\n"
      return 1
    fi

    if [[ "$option" =~ ^[1-9][0-9]*$ ]] && ((option <= ${#items[@]})); then
      CHOSEN="${items[option - 1]}"
      return 0
    fi

    printf "\n! Invalid selection. Please try again.\n\n"
  done
}
