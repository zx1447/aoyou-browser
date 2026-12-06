#!/bin/sh
set -eu
PLATFORM="$1"   # linux64 | linux-arm64
JSON=$(curl -fsSL https://googlechromelabs.github.io/chrome-for-testing/last-known-good-versions-with-downloads.json)
VERSION=$(printf '%s' "$JSON" | python3 -c "import json,sys;print(json.load(sys.stdin)['channels']['Stable']['version'])")
URL="https://storage.googleapis.com/chrome-for-testing-public/$VERSION/$PLATFORM/chrome-headless-shell-$PLATFORM.zip"
FONT_URL="https://raw.githubusercontent.com/notofonts/noto-cjk/523d033d6cb47f4a80c58a35753646f5c3608a78/Sans/OTF/SimplifiedChinese/NotoSansCJKsc-Regular.otf"
FONT_SHA256="2c76254f6fc379fddfce0a7e84fb5385bb135d3e399294f6eeb6680d0365b74b"
rm -rf dist pkg && mkdir -p dist pkg/fonts
curl -fsSL "$URL" -o /tmp/shell.zip
unzip -q /tmp/shell.zip -d pkg
curl -fsSL "$FONT_URL" -o pkg/fonts/NotoSansCJKsc-Regular.otf
echo "$FONT_SHA256  pkg/fonts/NotoSansCJKsc-Regular.otf" | sha256sum -c -
cp shell-config.json start.sh pkg/
printf '{"version":"%s","platform":"%s","source":"chrome-for-testing","locale":"zh-CN"}\n' "$VERSION" "$PLATFORM" > pkg/VERSION.json
test -f "pkg/chrome-headless-shell-$PLATFORM/locales/zh-CN.pak"
(cd pkg && zip -qr "../dist/aoyou-browser-$PLATFORM.zip" .)
(cd dist && sha256sum "aoyou-browser-$PLATFORM.zip" > "aoyou-browser-$PLATFORM.zip.sha256")
echo "VERSION=$VERSION" >> "${GITHUB_ENV:-/dev/null}"
ls -lh dist
