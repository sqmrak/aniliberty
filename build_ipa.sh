#!/usr/bin/env bash
# pack the app for sideloading
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
STAGE="${ROOT}/.ipa-stage"
OUT="${ROOT}/AniLiberty-v1.0.2-stable.ipa"

bash "${ROOT}/build_fat.sh"
rm -rf "${STAGE}"
mkdir -p "${STAGE}/Payload/Aniliberty.app"
cp "${ROOT}/build/Aniliberty.app/"* "${STAGE}/Payload/Aniliberty.app/"
chmod 755 "${STAGE}/Payload/Aniliberty.app/Aniliberty"
chmod 644 "${STAGE}/Payload/Aniliberty.app/"*.png \
          "${STAGE}/Payload/Aniliberty.app/Info.plist"
rm -f "${OUT}"
(cd "${STAGE}" && zip -qry "${OUT}" Payload)
rm -rf "${STAGE}"
unzip -tq "${OUT}"
echo "built ${OUT}"
