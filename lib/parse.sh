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

# sql_tokenize LINE
# Split an SQL statement into the array TOKENS:
#   INSERT INTO users VALUES (1, 'Mohamed Mostafa', 30);
#   ->  INSERT | INTO | users | VALUES | ( | 1 | , | Mohamed Mostafa | , | 30 | ) | ;
#   SELECT * FROM users WHERE name=''
#   ->  SELECT | * | FROM | users | WHERE | name | = | (empty)
# Spaces and tabs separate tokens. ( ) , = ; are tokens of their own, even
# with no spaces around them. Quotes group words and are removed. Fails when
# a quote is left open.
sql_tokenize() {
  local line=$1 token="" quote="" in_word=0 ch i

  TOKENS=()

  for ((i = 0; i < ${#line}; i++)); do
    ch=${line:i:1}

    if [[ -n "$quote" ]]; then
      if [[ "$ch" == "$quote" ]]; then quote=""; else token+=$ch; fi
    elif [[ "$ch" == '"' || "$ch" == "'" ]]; then
      quote=$ch
      in_word=1
    elif [[ "$ch" == ' ' || "$ch" == $'\t' || "$ch" == [\(\),=\;] ]]; then
      if ((in_word)); then
        TOKENS+=("$token")
        token="" in_word=0
      fi
      if [[ "$ch" == [\(\),=\;] ]]; then TOKENS+=("$ch"); fi
    else
      token+=$ch
      in_word=1
    fi
  done

  if [[ -n "$quote" ]]; then
    fail "Unmatched quote."
    return 1
  fi
  ((in_word)) && TOKENS+=("$token")

  return 0
}
