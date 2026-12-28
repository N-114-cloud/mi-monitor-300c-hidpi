#!/bin/bash
set -eu
cd "$(dirname "$0")/Build"
if [[ -f original.json ]]; then
  echo '上次快照仍在，请先用 ./Preview after 检查当前设置，再移走 original.json。'
  exit 1
fi
./Preview preflight
rc=0
./Preview preview || rc=$?
for i in {1..10}; do
  sleep 0.7
  if ./Preview after; then
    mv original.json "original-$(date +%s).json"
    exit "$rc"
  fi
done
echo '未确认原模式已恢复。请核对系统显示器设置。' >&2
exit 1
