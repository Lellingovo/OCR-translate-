#!/usr/bin/env bash
# 打包 OCRTranslate 为 macOS .pkg 安装包
set -euo pipefail

APP_NAME="OCRTranslate"
BUNDLE_ID="com.ocrtranslate.app"
VERSION="1.0.0"
DISPLAY_NAME="OCR 翻译"

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

DESKTOP="${HOME}/Desktop"
PKG_PATH="${DESKTOP}/${DISPLAY_NAME}-${VERSION}.pkg"

echo "==> 编译 release"
./build-app.sh release

BIN_PATH="$(swift build -c release --show-bin-path)"
APP_SRC="${BIN_PATH}/${APP_NAME}.app"
if [[ ! -d "$APP_SRC" ]]; then
  echo "错误: 找不到 ${APP_SRC}" >&2
  exit 1
fi

WORK_DIR="$(mktemp -d)"
ROOT="${WORK_DIR}/root"
mkdir -p "${ROOT}/Applications"
ditto "${APP_SRC}" "${ROOT}/Applications/${APP_NAME}.app"

echo "==> 生成安装包 → ${PKG_PATH}"
pkgbuild \
  --root "${ROOT}" \
  --identifier "${BUNDLE_ID}" \
  --version "${VERSION}" \
  --install-location "/" \
  "${PKG_PATH}"

rm -rf "${WORK_DIR}"

SIZE="$(du -h "${PKG_PATH}" | awk '{print $1}')"
echo ""
echo "✅ 安装包已生成 (${SIZE}):"
echo "   ${PKG_PATH}"
echo ""
echo "双击安装后,应用位于 /Applications/${APP_NAME}.app"
