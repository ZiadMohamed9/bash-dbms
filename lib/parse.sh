#!/usr/bin/env bash
#
# Splitting one typed line into words, for prompts that take several values
# at once (e.g. a row to insert).
#

# split_words LINE
# Split LINE on spaces and tabs into the array WORDS. Quotes group words:
#   1 "Mohamed Mostafa" 30   ->  1 | Mohamed Mostafa | 30
#   2 '' 25                  ->  2 | (empty) | 25
#   it"'"s                   ->  it's   (quotes can sit inside a word)
# There are no backslash escapes: put a quote inside the other kind of
# quotes. Fails when a quote is left open.
split_words() {
  local line=$1 word="" quote="" in_word=0 ch i

  WORDS=()

  for ((i = 0; i < ${#line}; i++)); do
    ch=${line:i:1}

    if [[ -n "$quote" ]]; then
      if [[ "$ch" == "$quote" ]]; then quote=""; else word+=$ch; fi
    elif [[ "$ch" == '"' || "$ch" == "'" ]]; then
      quote=$ch
      in_word=1
    elif [[ "$ch" == ' ' || "$ch" == $'\t' ]]; then
      if ((in_word)); then
        WORDS+=("$word")
        word="" in_word=0
      fi
    else
      word+=$ch
      in_word=1
    fi
  done

  if [[ -n "$quote" ]]; then
    fail "Unmatched quote."
    return 1
  fi
  ((in_word)) && WORDS+=("$word")

  return 0
}
