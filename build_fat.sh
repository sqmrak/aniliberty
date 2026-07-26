#!/usr/bin/env bash
# build both slices and keep sdk paths overrideable
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
THEOS="${THEOS:?set THEOS to theos root}"
TC="${ANILIBRIA_TC:-${THEOS}/toolchain/linux/iphone/bin}"
LIPO="${ANILIBRIA_LIPO:-${TC}/lipo}"
LDID="${ANILIBRIA_LDID:-${TC}/ldid}"
SDK_V7="${ANILIBRIA_SDK_V7:?set ANILIBRIA_SDK_V7 to the armv7 sdk}"
SDK_V64="${ANILIBRIA_SDK_V64:?set ANILIBRIA_SDK_V64 to the arm64 sdk}"
SLICES="${ROOT}/.build-slices"

rm -rf "${SLICES}"
mkdir -p "${SLICES}/armv7" "${SLICES}/arm64"

make -C "${ROOT}" clean all THEOS="${THEOS}" TC="${TC}" LDID="${LDID}" \
    TRIPLE=arm-apple-darwin11 SDK="${SDK_V7}" \
    ARCH="-arch armv7 -miphoneos-version-min=5.0" \
    BIN="${SLICES}/armv7/Aniliberty"

make -C "${ROOT}" clean all THEOS="${THEOS}" TC="${TC}" LDID="${LDID}" \
    TRIPLE=arm64-apple-darwin SDK="${SDK_V64}" \
    ARCH="-arch arm64 -miphoneos-version-min=7.0" \
    BIN="${SLICES}/arm64/Aniliberty"

rm -rf "${ROOT}/build"
mkdir -p "${ROOT}/build/Aniliberty.app"
"${LIPO}" -create "${SLICES}/armv7/Aniliberty" "${SLICES}/arm64/Aniliberty" \
    -output "${ROOT}/build/Aniliberty.app/Aniliberty"
cp "${ROOT}/Info.plist" "${ROOT}/build/Aniliberty.app/"
cp "${ROOT}/app/icons/"Icon.png "${ROOT}/app/icons/"Icon@2x.png \
   "${ROOT}/app/icons/"Icon-60*.png "${ROOT}/app/icons/"Icon-72*.png \
   "${ROOT}/app/icons/"Icon-76*.png "${ROOT}/app/icons/"Default*.png \
   "${ROOT}/app/icons/"player-previous*.png "${ROOT}/app/icons/"player-next*.png \
   "${ROOT}/app/icons/"player-play*.png "${ROOT}/app/icons/"player-pause*.png \
   "${ROOT}/app/icons/"*.jpg \
   "${ROOT}/build/Aniliberty.app/"
"${LDID}" -S "${ROOT}/build/Aniliberty.app/Aniliberty"

file "${ROOT}/build/Aniliberty.app/Aniliberty"
"${LIPO}" -info "${ROOT}/build/Aniliberty.app/Aniliberty"
echo "built fat app ${ROOT}/build/Aniliberty.app"
