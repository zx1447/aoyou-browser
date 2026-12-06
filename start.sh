#!/bin/sh
# 遨游中文浏览器内核启动脚本
DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
EXE=$(find "$DIR" -maxdepth 2 -name 'chrome-headless-shell' -type f | head -n 1)
export LANG=zh_CN.UTF-8 LC_ALL=zh_CN.UTF-8
exec "$EXE" --headless --no-sandbox --disable-gpu --disable-dev-shm-usage \
  --lang=zh-CN --accept-lang=zh-CN,zh "$@"
