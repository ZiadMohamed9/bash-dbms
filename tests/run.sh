#!/usr/bin/env bash
#
# Runs every tests/test_*.sh in its own process.
# Exits non-zero if any file fails, or if no test file is found at all.
# The exit code is what `git rebase --exec` and CI read.

TESTS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

shopt -s nullglob
test_files=("$TESTS_DIR"/test_*.sh)

if [[ "${#test_files[@]}" -eq 0 ]]; then
  echo "run.sh: no test files found in $TESTS_DIR" >&2
  exit 1
fi

failed_files=()

for file in "${test_files[@]}"; do
  printf '\n== %s\n' "${file##*/}"
  bash "$file" || failed_files+=("${file##*/}")
done

printf '\n'

if [[ "${#failed_files[@]}" -gt 0 ]]; then
  printf 'FAILED: %s\n' "${failed_files[*]}"
  exit 1
fi

printf 'All %d test file(s) passed.\n' "${#test_files[@]}"
