#!/bin/bash
set -euo pipefail

# ==============================================================================
# EmDoc v2.0 — Cross-Platform Windows .exe & Multi-Step Setup Wizard Pipeline
# ==============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${SCRIPT_DIR}"

DIST_DIR="${SCRIPT_DIR}/dist"
PAYLOAD_DIR="${SCRIPT_DIR}/cmd/installer/payload"
mkdir -p "${DIST_DIR}" "${PAYLOAD_DIR}"

echo "=================================================================="
echo "🪟 Building EmDoc v2.0 for Windows 10 & Windows 11 (x64 + ARM64)"
echo "=================================================================="

echo "🎨 Step 1/4: Generating Windows multi-res .ico, PE .syso & Chrome/Edge Extension ZIP..."
go run ./tools/genwinres
rm -f "${DIST_DIR}/EmDoc-Chrome-Edge-Extension-2.0.zip"
(cd browser-extension && zip -qr "${DIST_DIR}/EmDoc-Chrome-Edge-Extension-2.0.zip" .)
cp -f "${DIST_DIR}/EmDoc-Chrome-Edge-Extension-2.0.zip" "${PAYLOAD_DIR}/browser-extension.zip"

build_arch() {
  local GOARCH_TARGET="$1"
  local LABEL="$2"

  echo ""
  echo "⚙️  Building Windows ${LABEL} (GOARCH=${GOARCH_TARGET})..."

  GOOS=windows GOARCH="${GOARCH_TARGET}" CGO_ENABLED=0 \
    go build -trimpath -ldflags="-s -w -H windowsgui" \
    -o "${DIST_DIR}/EmDoc-Portable-2.0-${LABEL}.exe" \
    ./cmd/emdoc

  GOOS=windows GOARCH="${GOARCH_TARGET}" CGO_ENABLED=0 \
    go build -trimpath -ldflags="-s -w -H windowsgui" \
    -o "${DIST_DIR}/Uninstall-EmDoc-${LABEL}.exe" \
    ./cmd/uninstaller

  gzip -9 -n -c "${DIST_DIR}/EmDoc-Portable-2.0-${LABEL}.exe" > "${PAYLOAD_DIR}/EmDoc.exe.gz"
  gzip -9 -n -c "${DIST_DIR}/Uninstall-EmDoc-${LABEL}.exe" > "${PAYLOAD_DIR}/Uninstall-EmDoc.exe.gz"
  cp -f "internal/ui/assets/emdoc.ico" "${PAYLOAD_DIR}/EmDoc.ico"
  cp -f "internal/ui/assets/app-icon.png" "${PAYLOAD_DIR}/app-icon.png"
  cp -f "docs/images/step4-windows11-default-pdf.png" "${PAYLOAD_DIR}/guide-default-pdf.png"

  GOOS=windows GOARCH="${GOARCH_TARGET}" CGO_ENABLED=0 \
    go build -trimpath -ldflags="-s -w -H windowsgui" \
    -o "${DIST_DIR}/EmDoc-Setup-2.0-${LABEL}.exe" \
    ./cmd/installer

  rm -f "${DIST_DIR}/Uninstall-EmDoc-${LABEL}.exe"
}

rm -f "${DIST_DIR}"/EmDoc-*.exe
echo "🔨 Step 2/4: Compiling x64 (Intel / AMD) Multi-Step Setup Wizard & Portable .exe..."
build_arch "amd64" "x64"

echo "🔨 Step 3/4: Compiling ARM64 (Snapdragon / Apple VM) Multi-Step Setup Wizard & Portable .exe..."
build_arch "arm64" "arm64"

cp -f "${DIST_DIR}/EmDoc-Setup-2.0-x64.exe" "${DIST_DIR}/EmDoc-Setup-2.0.exe"
cp -f "internal/ui/assets/emdoc.ico" "${DIST_DIR}/EmDoc.ico"
mkdir -p "${DIST_DIR}/images"
cp -f docs/images/*.png "${DIST_DIR}/images/"

echo ""
echo "🔐 Step 4/4: Generating SHA-256 Checksums & Verifying PE Headers..."
(
  cd "${DIST_DIR}"
  shasum -a 256 EmDoc-Setup-2.0.exe EmDoc-Setup-2.0-x64.exe EmDoc-Setup-2.0-arm64.exe EmDoc-Portable-2.0-x64.exe EmDoc-Portable-2.0-arm64.exe EmDoc-Chrome-Edge-Extension-2.0.zip > SHA256SUMS.txt
)

echo "=================================================================="
echo "✅ SUCCESS: EmDoc 2.0 Windows Setup Wizard & Portable .exe Ready!"
echo "=================================================================="
ls -lh "${DIST_DIR}"
file "${DIST_DIR}/EmDoc-Setup-2.0.exe" "${DIST_DIR}/EmDoc-Setup-2.0-arm64.exe" "${DIST_DIR}/EmDoc-Portable-2.0-x64.exe"
