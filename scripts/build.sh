#!/bin/sh
set -eu
PLATFORM="$1"   # linux64 | linux-arm64
case "$PLATFORM" in
  linux64) DEB_ARCH=amd64; TRIPLET=x86_64-linux-gnu; APT_URI=http://archive.ubuntu.com/ubuntu ;;
  linux-arm64) DEB_ARCH=arm64; TRIPLET=aarch64-linux-gnu; APT_URI=http://ports.ubuntu.com/ubuntu-ports ;;
  *) echo "unknown platform: $PLATFORM" >&2; exit 1 ;;
esac
JSON=$(curl -fsSL https://googlechromelabs.github.io/chrome-for-testing/last-known-good-versions-with-downloads.json)
VERSION=$(printf '%s' "$JSON" | python3 -c "import json,sys;print(json.load(sys.stdin)['channels']['Stable']['version'])")
URL="https://storage.googleapis.com/chrome-for-testing-public/$VERSION/$PLATFORM/chrome-headless-shell-$PLATFORM.zip"
FONT_URL="https://raw.githubusercontent.com/notofonts/noto-cjk/523d033d6cb47f4a80c58a35753646f5c3608a78/Sans/OTF/SimplifiedChinese/NotoSansCJKsc-Regular.otf"
FONT_SHA256="2c76254f6fc379fddfce0a7e84fb5385bb135d3e399294f6eeb6680d0365b74b"
rm -rf dist pkg && mkdir -p dist pkg/fonts pkg/libs
curl -fsSL "$URL" -o /tmp/shell.zip
unzip -q /tmp/shell.zip -d pkg
curl -fsSL "$FONT_URL" -o pkg/fonts/NotoSansCJKsc-Regular.otf
echo "$FONT_SHA256  pkg/fonts/NotoSansCJKsc-Regular.otf" | sha256sum -c -

# ---- 收集 Chromium 运行所需共享库到 pkg/libs（用户服务器不能 apt 安装）----
# 用 Ubuntu 22.04 (jammy) 的库，glibc 要求低；双架构分别取对应 .deb。
# 不打包 glibc/libstdc++ 等系统核心库，避免与宿主冲突。
APT_TMP=$(mktemp -d)
mkdir -p "$APT_TMP/lists/partial" "$APT_TMP/cache/archives/partial" "$APT_TMP/debs" "$APT_TMP/root"
cat > "$APT_TMP/sources.list" <<EOF
deb [arch=$DEB_ARCH] $APT_URI jammy main universe
deb [arch=$DEB_ARCH] $APT_URI jammy-updates main universe
deb [arch=$DEB_ARCH] $APT_URI jammy-security main universe
EOF
APT_OPTS="-o Dir::Etc::sourcelist=$APT_TMP/sources.list -o Dir::Etc::sourceparts=- -o Dir::State::lists=$APT_TMP/lists -o Dir::Cache=$APT_TMP/cache -o APT::Architecture=$DEB_ARCH -o Acquire::AllowInsecureRepositories=false"
# shellcheck disable=SC2086
apt-get $APT_OPTS update -qq
PKGS="libatk1.0-0 libatk-bridge2.0-0 libatspi2.0-0 libxcomposite1 libxdamage1
libnss3 libnspr4 libcups2 libdrm2 libxkbcommon0 libxfixes3 libxrandr2 libgbm1
libasound2 libpango-1.0-0 libcairo2 libglib2.0-0 libdbus-1-3 libexpat1 libxcb1
libx11-6 libxext6 libxi6 libxtst6 libxshmfence1 libwayland-client0 libudev1
libicu70 libpng16-16 libssl3 libelf1 libwayland-server0 libwayland-egl1 libwayland-cursor0"
# 递归依赖，只取 lib* 包，排除系统核心库
# shellcheck disable=SC2086
ALL_PKGS=$(apt-cache $APT_OPTS depends --recurse --no-recommends --no-suggests \
  --no-conflicts --no-breaks --no-replaces --no-enhances $PKGS 2>/dev/null \
  | grep -E '^[a-z0-9]' | sed 's/:.*//' | sort -u | grep '^lib' \
  | grep -vE '^(libc6|libgcc-s1|libstdc\+\+6|libcrypt1|libc-bin|libselinux1|libsystemd0)$' || true)
echo "downloading libs for $PLATFORM ($DEB_ARCH):"
echo "$ALL_PKGS" | tr '\n' ' '; echo
cd "$APT_TMP/debs"
for p in $ALL_PKGS; do
  # 指定 jammy 版本下载，避免 apt 按 runner 已装的更新版本找源失败
  # shellcheck disable=SC2086
  VER=$(apt-cache $APT_OPTS madison "$p:$DEB_ARCH" 2>/dev/null | head -n 1 | awk '{print $3}')
  if [ -n "$VER" ]; then
    # shellcheck disable=SC2086
    apt-get $APT_OPTS download "$p:$DEB_ARCH=$VER" >/dev/null 2>&1 || echo "warn: download failed $p=$VER"
  else
    echo "warn: no jammy version for $p"
  fi
done
cd - >/dev/null
for deb in "$APT_TMP"/debs/*.deb; do dpkg-deb -x "$deb" "$APT_TMP/root"; done
# 拷贝 .so（解引用符号链接，按 soname 文件名平铺到 pkg/libs）
find "$APT_TMP/root/usr/lib/$TRIPLET" "$APT_TMP/root/lib/$TRIPLET" -maxdepth 2 \
  \( -name '*.so' -o -name '*.so.*' \) 2>/dev/null | while read -r f; do
  base=$(basename "$f")
  # 只保留 soname 形式（.so / .so.N），跳过 .so.N.x.y 版本文件避免重复
  case "$base" in
    *.so|*.so.[0-9]) ;;
    *) continue ;;
  esac
  case "$base" in
    libc.so*|libm.so*|libdl.so*|libpthread.so*|librt.so*|ld-linux*|libstdc++.so*|libgcc_s.so*|libcrypt.so*|libselinux.so*|libsystemd.so*) continue ;;
  esac
  if [ -e "$f" ]; then cp -L "$f" "pkg/libs/$base" 2>/dev/null || true; fi
done
rm -rf "$APT_TMP"
echo "bundled libs: $(ls pkg/libs | wc -l) files, $(du -sh pkg/libs | cut -f1)"
ls pkg/libs
for need in libatk-1.0.so.0 libatk-bridge-2.0.so.0 libatspi.so.0 libXcomposite.so.1 libXdamage.so.1 libnss3.so libnspr4.so; do
  test -f "pkg/libs/$need" || { echo "missing bundled lib: $need" >&2; exit 1; }
done
if [ "$PLATFORM" = linux64 ]; then
  if LD_LIBRARY_PATH="$PWD/pkg/libs" ldd "pkg/chrome-headless-shell-$PLATFORM/chrome-headless-shell" | grep 'not found'; then
    echo "ldd still has missing libs" >&2; exit 1
  fi
  LD_LIBRARY_PATH="$PWD/pkg/libs" "pkg/chrome-headless-shell-$PLATFORM/chrome-headless-shell" --version
else
  readelf -h pkg/libs/libatk-1.0.so.0 | grep -i 'machine.*aarch64' >/dev/null \
    || { echo "arm64 lib arch mismatch" >&2; exit 1; }
fi

cp shell-config.json start.sh pkg/
printf '{"version":"%s","platform":"%s","source":"chrome-for-testing","locale":"zh-CN","libs":true}\n' "$VERSION" "$PLATFORM" > pkg/VERSION.json
test -f "pkg/chrome-headless-shell-$PLATFORM/locales/zh-CN.pak"
(cd pkg && zip -qr "../dist/aoyou-browser-$PLATFORM.zip" .)
(cd dist && sha256sum "aoyou-browser-$PLATFORM.zip" > "aoyou-browser-$PLATFORM.zip.sha256")
echo "VERSION=$VERSION" >> "${GITHUB_ENV:-/dev/null}"
ls -lh dist
