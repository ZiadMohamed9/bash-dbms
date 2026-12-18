#!/usr/bin/env bash

DB_DIR="$SCRIPT_DIR/databases"

if [[ ! -d "$DB_DIR" ]]; then
  mkdir "$DB_DIR"
fi
