#!/bin/sh
# Fetches the test framework into .deps/ (idempotent).
set -e
cd "$(dirname "$0")/.."
if [ ! -d .deps/mini.nvim ]; then
  mkdir -p .deps
  git clone --depth 1 https://github.com/echasnovski/mini.nvim .deps/mini.nvim
fi
