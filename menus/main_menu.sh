#!/usr/bin/env bash

main_menu() {
  clear
  cat <<'EOF'
╔════════════════════════════════════════════╗
║                                            ║
║                 ShellDB                    ║
║                                            ║
║         DATABASE MANAGEMENT SYSTEM         ║
║                                            ║
║    Your data. Your shell. Your control.    ║
║                                            ║
╚════════════════════════════════════════════╝
EOF

  echo
  echo "  Version: $APP_VERSION"
  echo "  Built with Bash"
  echo
  echo "  Welcome, ShellDB is ready!"
  echo
  echo "━━━━━━━━━━━━━━━━━ MAIN MENU ━━━━━━━━━━━━━━━━━"
  echo

  local options=(
    "Exit"
  )
  local option

  while true; do
    for ((i = 0; i < ${#options[@]}; i++)); do
      printf "%d) %s\n" "$((i + 1))" "${options[$i]}"
    done
    printf "\n"

    read -rp "$APP_PROMPT" option || break # if user pressed CTRL+D, break the loop

    case "$option" in
    1) break ;;
    *)
      printf "\n! Invalid selection. Please try again.\n\n"
      ;;
    esac
  done

  printf "\nGoodbye!\n"
}
