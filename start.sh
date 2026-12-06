#!/bin/sh
# 遨游中文浏览器内核启动脚本
DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
EXE=$(find "$DIR" -maxdepth 2 -name 'chrome-headless-shell' -type f | head -n 1)
export LANG=zh_CN.UTF-8 LC_ALL=zh_CN.UTF-8
# 自带共享库（libatk/libnss3 等），服务器无需 apt 安装
if [ -d "$DIR/libs" ]; then
  LD_LIBRARY_PATH="$DIR/libs${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
  export LD_LIBRARY_PATH
fi
exec "$EXE" --headless --no-sandbox --disable-setuid-sandbox --disable-gpu --disable-dev-shm-usage \
  --lang=zh-CN --accept-lang=zh-CN,zh "$@"
