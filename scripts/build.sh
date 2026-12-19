#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

APP_NAME="MacFold"
BUILD_DIR="${ROOT_DIR}/build"
BUNDLE_DIR="${BUILD_DIR}/${APP_NAME}.app"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "${ROOT_DIR}/Info.plist")"

rm -rf "${BUILD_DIR}"
mkdir -p "${BUNDLE_DIR}/Contents/MacOS" "${BUNDLE_DIR}/Contents/Resources"

echo "Building arm64 release binary (Apple Silicon)..."
swift build -c release --arch arm64
BIN_PATH="$(swift build -c release --arch arm64 --show-bin-path)/${APP_NAME}"

cp "${BIN_PATH}" "${BUNDLE_DIR}/Contents/MacOS/${APP_NAME}"
chmod +x "${BUNDLE_DIR}/Contents/MacOS/${APP_NAME}"

echo "Generating app icon..."
swift "${ROOT_DIR}/scripts/generate-icon.swift" "${BUNDLE_DIR}/Contents/Resources/AppIcon.icns"

cp "${ROOT_DIR}/Info.plist" "${BUNDLE_DIR}/Contents/Info.plist"
printf 'APPL????' > "${BUNDLE_DIR}/Contents/PkgInfo"

if [[ "$SIGN_IDENTITY" == "-" ]]; then
    codesign --force --deep --sign - "${BUNDLE_DIR}"
else
    codesign --force --deep --options runtime --timestamp --sign "$SIGN_IDENTITY" "${BUNDLE_DIR}"
fi

codesign --verify --verbose "${BUNDLE_DIR}"
echo "Built: ${BUNDLE_DIR}"

if [[ "${CREATE_ZIP:-0}" == "1" ]]; then
    ZIP_NAME="${APP_NAME}-v${VERSION}.zip"
    ZIP_PATH="${BUILD_DIR}/${ZIP_NAME}"
    ditto -c -k --keepParent "${BUNDLE_DIR}" "${ZIP_PATH}"
    (cd "${BUILD_DIR}" && shasum -a 256 "${ZIP_NAME}" > "${ZIP_NAME}.sha256")
    echo "Created ZIP: ${ZIP_PATH}"
fi

if [[ "${CREATE_DMG:-0}" == "1" ]]; then
    DMG_NAME="${APP_NAME}-v${VERSION}.dmg"
    DMG_PATH="${BUILD_DIR}/${DMG_NAME}"
    DMG_STAGE="$(mktemp -d)"
    trap 'rm -rf "${DMG_STAGE}"' EXIT

    cp -R "${BUNDLE_DIR}" "${DMG_STAGE}/${APP_NAME}.app"
    ln -s /Applications "${DMG_STAGE}/Applications"

    hdiutil create \
        -volname "${APP_NAME}" \
        -srcfolder "${DMG_STAGE}" \
        -ov \
        -format UDZO \
        "${DMG_PATH}"

    (cd "${BUILD_DIR}" && shasum -a 256 "${DMG_NAME}" > "${DMG_NAME}.sha256")
    echo "Created DMG: ${DMG_PATH}"
fi
