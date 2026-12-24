#!/usr/bin/env bash

#
# Output formatting shared by the menus. Pure output: no input, no state.
#

# print_rows
# Read TSV from stdin (a header line, then rows) and print it as a boxed
# table:
#
#   +----+---------+
#   | id | name    |
#   +----+---------+
#   | 1  | Mohamed |
#   +----+---------+
#
# Prints nothing for empty input. Empty fields keep their column (unlike
# `column -t`, which merges them with the next field).
print_rows() {
  awk -F '\t' '
    {
      lines[NR] = $0
      for (i = 1; i <= NF; i++)
        if (length($i) > width[i]) width[i] = length($i)
      if (NF > cols) cols = NF
    }

    function border(   i, line) {
      line = "+"
      for (i = 1; i <= cols; i++)
        line = line sprintf("%s+", dashes(width[i] + 2))
      print line
    }

    function dashes(n,   s) {
      s = ""
      while (n-- > 0) s = s "-"
      return s
    }

    function row(text,   i, n, fields, line) {
      n = split(text, fields, "\t")
      line = "|"
      for (i = 1; i <= cols; i++)
        line = line sprintf(" %-*s |", width[i], (i <= n ? fields[i] : ""))
      print line
    }

    END {
      if (NR == 0) exit
      border()
      row(lines[1])
      border()
      for (r = 2; r <= NR; r++) row(lines[r])
      if (NR > 1) border()
    }
  '
}
