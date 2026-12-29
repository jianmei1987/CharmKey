#!/bin/bash
set -euo pipefail

# 在已安装完整版 Xcode 的 Mac 上一键打包 CharmKey-unsigned.ipa
# 并自动上传至云端下载页 http://118.25.44.163/charmkey/download

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
IOS_DIR="$ROOT_DIR/CharmKeyIOS"
BUILD_DIR="$ROOT_DIR/build"
OUT_IPA="$BUILD_DIR/CharmKey-unsigned.ipa"
CLOUD_BASE="${CLOUD_BASE:-http://118.25.44.163/charmkey}"
AUTH_TOKEN="${AUTH_TOKEN:-charmkey-dev-token}"

if ! xcodebuild -version >/dev/null 2>&1; then
  echo "❌ 未检测到完整版 Xcode。请先从 Mac App Store 安装 Xcode，再运行："
  echo "   sudo xcode-select -s /Applications/Xcode.app/Contents/Developer"
  exit 1
fi

rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR/Payload"

echo "🔨 正在编译 CharmKeyApp + CharmKeyKeyboard（免 App Group 免费 Apple ID 兼容版）..."
xcodebuild \
  -project "$IOS_DIR/CharmKey.xcodeproj" \
  -scheme CharmKeyApp \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath "$BUILD_DIR/DerivedData" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

APP_PATH="$(find "$BUILD_DIR/DerivedData/Build/Products/Release-iphoneos" -maxdepth 2 -name "CharmKeyApp.app" | head -n 1)"
if [[ -z "$APP_PATH" || ! -d "$APP_PATH" ]]; then
  echo "❌ 未找到编译产物 CharmKeyApp.app"
  exit 1
fi

cp -R "$APP_PATH" "$BUILD_DIR/Payload/"
(cd "$BUILD_DIR" && zip -qry "$OUT_IPA" Payload)

echo "✅ IPA 打包完成：$OUT_IPA"

if [[ "${UPLOAD_TO_CLOUD:-1}" == "1" ]]; then
  echo "☁️  正在上传 IPA 至云端下载中心：${CLOUD_BASE}/download ..."
  curl --noproxy '*' -fsS -X POST "${CLOUD_BASE}/api/v1/releases/upload" \
    -H "Authorization: Bearer ${AUTH_TOKEN}" \
    -H "X-Release-Filename: CharmKey-unsigned.ipa" \
    -H "Content-Type: application/octet-stream" \
    --data-binary "@${OUT_IPA}"
  echo ""
  echo "🎉 已发布到网页下载中心：${CLOUD_BASE}/download"
fi
