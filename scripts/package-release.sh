#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
VERSION="${1:-0.1.0}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"
APP_NAME="DayHelm"

RELEASE_DIR="${ROOT_DIR}/build/release"
APP_BUNDLE="${RELEASE_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"
DMG_STAGING="${RELEASE_DIR}/dmg-staging"

DMG_NAME="${APP_NAME}-v${VERSION}-macOS-Universal.dmg"
ZIP_NAME="${APP_NAME}-v${VERSION}-macOS-Universal.zip"
DMG_PATH="${RELEASE_DIR}/${DMG_NAME}"
ZIP_PATH="${RELEASE_DIR}/${ZIP_NAME}"
CHECKSUMS_PATH="${RELEASE_DIR}/SHA256SUMS.txt"

cd "${ROOT_DIR}"

echo "[DayHelm] Building Universal Release (${VERSION})..."
swift build -c release --triple arm64-apple-macosx14.0 --product DayHelmApp
swift build -c release --triple x86_64-apple-macosx14.0 --product DayHelmApp

ARM64_BIN="$(swift build -c release --triple arm64-apple-macosx14.0 --show-bin-path)/DayHelmApp"
X86_BIN="$(swift build -c release --triple x86_64-apple-macosx14.0 --show-bin-path)/DayHelmApp"

if [[ ! -x "${ARM64_BIN}" || ! -x "${X86_BIN}" ]]; then
  echo "Error: Expected release binaries not found." >&2
  exit 1
fi

ICON_SCRIPT="${ROOT_DIR}/scripts/generate-icon.swift"
BRANDING_DIR="${ROOT_DIR}/branding"
ICON_ICNS="${BRANDING_DIR}/AppIcon.icns"
ICON_PNG="${BRANDING_DIR}/dayhelm-icon-1024.png"

if [[ ! -f "${ICON_ICNS}" || ! -f "${ICON_PNG}" || "${ICON_SCRIPT}" -nt "${ICON_ICNS}" ]]; then
  echo "[DayHelm] Generating app icon assets..."
  swift "${ICON_SCRIPT}"
fi

rm -rf "${RELEASE_DIR}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}" "${DMG_STAGING}"

echo "[DayHelm] Creating Universal Mach-O binary (arm64 + x86_64)..."
lipo -create "${ARM64_BIN}" "${X86_BIN}" -output "${MACOS_DIR}/${APP_NAME}"
chmod +x "${MACOS_DIR}/${APP_NAME}"
lipo -info "${MACOS_DIR}/${APP_NAME}"

cp "${ICON_ICNS}" "${RESOURCES_DIR}/AppIcon.icns"
cp "${ICON_PNG}" "${RESOURCES_DIR}/dayhelm-icon-1024.png"

cat > "${CONTENTS_DIR}/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleDisplayName</key>
    <string>DayHelm</string>
    <key>CFBundleExecutable</key>
    <string>DayHelm</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.dayhelm.app</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>DayHelm</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSAppTransportSecurity</key>
    <dict>
        <key>NSAllowsLocalNetworking</key>
        <true/>
    </dict>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSScreenCaptureUsageDescription</key>
    <string>DayHelm 使用本地屏幕快照与 Apple Vision OCR 自动提取工作上下文（所有数据仅保留在本地，隐私应用/窗口自动跳过）。</string>
</dict>
</plist>
PLIST

# Public release uses ad-hoc signature so macOS users do not depend on a local developer certificate.
echo "[DayHelm] Ad-hoc signing ${APP_BUNDLE}..."
codesign --force --deep --sign - "${APP_BUNDLE}"
codesign -v "${APP_BUNDLE}"

echo "[DayHelm] Packaging ${ZIP_NAME}..."
ditto -c -k --sequesterRsrc --keepParent "${APP_BUNDLE}" "${ZIP_PATH}"

echo "[DayHelm] Packaging ${DMG_NAME}..."
cp -R "${APP_BUNDLE}" "${DMG_STAGING}/${APP_NAME}.app"
ln -s /Applications "${DMG_STAGING}/Applications"
hdiutil create \
  -volname "DayHelm v${VERSION}" \
  -srcfolder "${DMG_STAGING}" \
  -ov \
  -format UDZO \
  -imagekey zlib-level=9 \
  "${DMG_PATH}"

hdiutil verify "${DMG_PATH}"
rm -rf "${DMG_STAGING}"

(
  cd "${RELEASE_DIR}"
  shasum -a 256 "${DMG_NAME}" "${ZIP_NAME}" > "${CHECKSUMS_PATH}"
)

echo ""
echo "[DayHelm] Release artifacts ready in ${RELEASE_DIR}:"
ls -lh "${DMG_PATH}" "${ZIP_PATH}" "${CHECKSUMS_PATH}"
cat "${CHECKSUMS_PATH}"
