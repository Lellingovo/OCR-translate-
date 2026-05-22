#!/usr/bin/env bash
# 将 swift build 的产物打包成 macOS 标准的 .app bundle
set -euo pipefail

APP_NAME="OCRTranslate"
DISPLAY_NAME="OCR 翻译"
BUNDLE_ID="com.ocrtranslate.app"
VERSION="1.0.0"
BUILD_NUM="1"
CONFIG="${1:-release}"   # 默认 release,可传 debug

SCRIPT_DIR="$( cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &> /dev/null && pwd )"
cd "$SCRIPT_DIR"

echo "==> swift build -c $CONFIG"
swift build -c "$CONFIG"

BIN_PATH="$(swift build -c "$CONFIG" --show-bin-path)"
APP_DIR="$BIN_PATH/${APP_NAME}.app"
CONTENTS="$APP_DIR/Contents"
MACOS="$CONTENTS/MacOS"
RES="$CONTENTS/Resources"

echo "==> 打包到 $APP_DIR"
rm -rf "$APP_DIR"
mkdir -p "$MACOS" "$RES"

cp "$BIN_PATH/$APP_NAME" "$MACOS/$APP_NAME"
chmod +x "$MACOS/$APP_NAME"

cat > "$CONTENTS/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>            <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>     <string>${DISPLAY_NAME}</string>
    <key>CFBundleIdentifier</key>      <string>${BUNDLE_ID}</string>
    <key>CFBundleExecutable</key>      <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>     <string>APPL</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>CFBundleShortVersionString</key><string>${VERSION}</string>
    <key>CFBundleVersion</key>         <string>${BUILD_NUM}</string>
    <key>LSMinimumSystemVersion</key>  <string>14.0</string>
    <key>NSHighResolutionCapable</key> <true/>
    <key>NSPrincipalClass</key>        <string>NSApplication</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
    <key>LSUIElement</key>               <true/>
    <key>NSAppleEventsUsageDescription</key>
        <string>用于调用系统截图工具。</string>
    <key>NSScreenCaptureUsageDescription</key>
        <string>用于截取屏幕区域并进行文字识别。</string>
</dict>
</plist>
EOF

# 应用本地的 ad-hoc 签名,方便首次本机运行
codesign --force --deep --sign - "$APP_DIR" >/dev/null 2>&1 || true

echo ""
echo "✅ 打包完成:"
echo "   $APP_DIR"
echo ""
echo "可直接运行:"
echo "   open \"$APP_DIR\""
echo ""
echo "可拖到「应用程序」中长期使用:"
echo "   cp -R \"$APP_DIR\" /Applications/"
