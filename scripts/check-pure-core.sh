#!/bin/sh
# Principle V: the core must not touch the editor, files, the clock or the process.
cd "$(dirname "$0")/.."
hits=$(grep -nE '(^|[^A-Za-z_])(vim\.|io\.|os\.time|os\.date|os\.clock)' lua/session_tracker/core/*.lua 2>/dev/null)
if [ -n "$hits" ]; then
  echo "core/ must stay pure, found:"
  echo "$hits"
  exit 1
fi
echo "core/ is pure"
