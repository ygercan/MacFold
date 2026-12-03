#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

APP_NAME="MacFold"
BUNDLE_DIR="${ROOT_DIR}/build/${APP_NAME}.app"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"

rm -rf "${ROOT_DIR}/build"
mkdir -p "${BUNDLE_DIR}/Contents/MacOS" "${BUNDLE_DIR}/Contents/Resources"

cp "${ROOT_DIR}/Info.plist" "${BUNDLE_DIR}/Contents/Info.plist"
printf 'APPL????' > "${BUNDLE_DIR}/Contents/PkgInfo"

swiftc -O "${ROOT_DIR}/main.swift" \
    -framework Cocoa \
    -framework SwiftUI \
    -framework IOKit \
    -o "${BUNDLE_DIR}/Contents/MacOS/${APP_NAME}"

if [[ "$SIGN_IDENTITY" == "-" ]]; then
    codesign --force --deep --sign - "${BUNDLE_DIR}"
else
    codesign --force --deep --options runtime --timestamp --sign "$SIGN_IDENTITY" "${BUNDLE_DIR}"
fi

codesign --verify --verbose "${BUNDLE_DIR}"

if [[ "${CREATE_ZIP:-0}" == "1" ]]; then
    VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "${ROOT_DIR}/Info.plist")
    ZIP_PATH="${ROOT_DIR}/build/${APP_NAME}-v${VERSION}.zip"
    ditto -c -k --keepParent "${BUNDLE_DIR}" "${ZIP_PATH}"
    shasum -a 256 "${ZIP_PATH}" > "${ZIP_PATH}.sha256"
    echo "Created archive: ${ZIP_PATH}"
fi

echo "Built: ${BUNDLE_DIR}"
