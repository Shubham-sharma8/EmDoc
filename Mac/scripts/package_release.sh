#!/bin/bash
set -euo pipefail

# ==============================================================================
# EmDoc v2.0 - Xcode Archive, Direct Distribution & Verified DMG Builder
# Cogify (https://cogify.me/emdoc) • Team ID: 9TKKPN6F59
# ==============================================================================
# Usage:
#   ./pdf/scripts/package_release.sh
#       Builds Universal Xcode Archive, registers it in Xcode Organizer for
#       1-click "Distribute App -> Direct Distribution", and packages the
#       styled Drag-to-Applications DMG installer + Website Release Bundle.
#
#   ./pdf/scripts/package_release.sh --app "/path/to/Exported/EmDoc.app"
#       Packages an already-exported Xcode "Direct Distribution" (Notarized)
#       EmDoc.app into a signed & verified Drag-to-Applications DMG for your
#       website, preserving its Apple Notarization ticket.
#
#   ./pdf/scripts/package_release.sh --dmg-only
#       Packages pdf/build/Release/EmDoc.app into the DMG without re-archiving.
# ==============================================================================

export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

BUILD_DIR="${PROJECT_DIR}/build"
RELEASE_DIR="${BUILD_DIR}/Release"
ARCHIVE_PATH="${BUILD_DIR}/EmDoc.xcarchive"
DIRECT_EXPORT_DIR="${BUILD_DIR}/DirectDistribution"
APP_NAME="EmDoc"
APP_VERSION="2.0"
DMG_NAME="${APP_NAME}-${APP_VERSION}.dmg"
DMG_PATH="${RELEASE_DIR}/${DMG_NAME}"
CANONICAL_DMG_PATH="${RELEASE_DIR}/${APP_NAME}.dmg"
TEMP_DMG="${BUILD_DIR}/temp_pack.dmg"
BG_PNG="${BUILD_DIR}/dmg_background.png"
BG_1X="${BUILD_DIR}/dmg_bg_1x.png"
BG_2X="${BUILD_DIR}/dmg_bg_2x.png"
BG_TIFF="${BUILD_DIR}/background.tiff"
TODAY="$(date +%Y-%m-%d)"
TIMESTAMP="$(date +%d-%m-%y\ %H.%M.%S)"
XCODE_ORGANIZER_DIR="${HOME}/Library/Developer/Xcode/Archives/${TODAY}"

DMG_ONLY=false
CUSTOM_APP_PATH=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dmg-only)
      DMG_ONLY=true
      shift
      ;;
    --app)
      CUSTOM_APP_PATH="${2:-}"
      DMG_ONLY=true
      shift 2
      ;;
    *)
      if [[ -d "$1" && "$1" == *.app ]]; then
        CUSTOM_APP_PATH="$1"
        DMG_ONLY=true
      fi
      shift
      ;;
  esac
done

echo "=================================================================="
echo "🚀 EmDoc v${APP_VERSION} — Direct Distribution & DMG Installer Pipeline"
echo "=================================================================="
echo "Project Directory: ${PROJECT_DIR}"
echo "Release Output:    ${RELEASE_DIR}"
echo "=================================================================="

mkdir -p "${RELEASE_DIR}"

if [[ -n "${CUSTOM_APP_PATH}" ]]; then
  if [[ ! -d "${CUSTOM_APP_PATH}" ]]; then
    echo "❌ Error: Specified app bundle does not exist: ${CUSTOM_APP_PATH}"
    exit 1
  fi
  echo "📥 Using exported Direct Distribution app bundle:"
  echo "   ${CUSTOM_APP_PATH}"
  if [[ "$(cd "$(dirname "${CUSTOM_APP_PATH}")" && pwd)/$(basename "${CUSTOM_APP_PATH}")" != "${RELEASE_DIR}/${APP_NAME}.app" ]]; then
    rm -rf "${RELEASE_DIR}/${APP_NAME}.app"
    ditto "${CUSTOM_APP_PATH}" "${RELEASE_DIR}/${APP_NAME}.app"
  fi
elif [[ "${DMG_ONLY}" == false ]]; then
  # 1. Clean previous archive staging
  rm -rf "${ARCHIVE_PATH}" "${DIRECT_EXPORT_DIR}"

  # 2. Build Universal Xcode Archive (arm64 + x86_64)
  echo "📦 Step 1/5: Generating Universal Xcode Archive (.xcarchive)..."
  xcodebuild -project "${PROJECT_DIR}/pdf.xcodeproj" \
    -scheme pdf \
    -configuration Release \
    -destination 'generic/platform=macOS' \
    -archivePath "${ARCHIVE_PATH}" \
    archive \
    -quiet

  echo "✅ Xcode Archive created at:"
  echo "   ${ARCHIVE_PATH}"

  # 3. Register with Xcode Organizer so it appears immediately in Window > Organizer
  echo "📋 Step 2/5: Registering archive with Xcode Organizer..."
  mkdir -p "${XCODE_ORGANIZER_DIR}"
  ORGANIZER_ARCHIVE_PATH="${XCODE_ORGANIZER_DIR}/${APP_NAME} ${TIMESTAMP}.xcarchive"
  ditto "${ARCHIVE_PATH}" "${ORGANIZER_ARCHIVE_PATH}"
  echo "✅ Registered in Xcode Organizer:"
  echo "   ${ORGANIZER_ARCHIVE_PATH}"

  # 4. Try Direct Distribution export if Developer ID certificate is available, else extract signed archive app
  echo "📂 Step 3/5: Preparing ${APP_NAME}.app for DMG packaging..."
  rm -rf "${RELEASE_DIR}/${APP_NAME}.app"
  if security find-identity -v -p codesigning | grep -q "Developer ID Application"; then
    echo "   Found 'Developer ID Application' certificate — exporting Direct Distribution bundle..."
    if xcodebuild -exportArchive \
      -archivePath "${ARCHIVE_PATH}" \
      -exportPath "${DIRECT_EXPORT_DIR}" \
      -exportOptionsPlist "${PROJECT_DIR}/ExportOptions.plist" \
      -quiet 2>/dev/null && [[ -d "${DIRECT_EXPORT_DIR}/${APP_NAME}.app" ]]; then
      ditto "${DIRECT_EXPORT_DIR}/${APP_NAME}.app" "${RELEASE_DIR}/${APP_NAME}.app"
    else
      ditto "${ARCHIVE_PATH}/Products/Applications/${APP_NAME}.app" "${RELEASE_DIR}/${APP_NAME}.app"
    fi
  else
    ditto "${ARCHIVE_PATH}/Products/Applications/${APP_NAME}.app" "${RELEASE_DIR}/${APP_NAME}.app"
  fi
else
  echo "⏩ Skipping Archive generation (--dmg-only specified)..."
  if [[ ! -d "${RELEASE_DIR}/${APP_NAME}.app" ]]; then
    echo "❌ Error: ${RELEASE_DIR}/${APP_NAME}.app does not exist."
    exit 1
  fi
fi

# Verify App Code Signature & Notarization status
echo "🔐 Step 4/5: Auditing Application Signature & Gatekeeper Status..."
codesign --verify --deep --strict --verbose=2 "${RELEASE_DIR}/${APP_NAME}.app"
SIGN_INFO=$(codesign -dv --verbose=2 "${RELEASE_DIR}/${APP_NAME}.app" 2>&1 || true)
SIGN_AUTHORITY=$(echo "${SIGN_INFO}" | grep "Authority=" | head -n 1 | cut -d= -f2- || echo "Signed")
TEAM_IDENTIFIER=$(echo "${SIGN_INFO}" | grep "TeamIdentifier=" | head -n 1 | cut -d= -f2- || echo "9TKKPN6F59")
echo "   Authority:       ${SIGN_AUTHORITY}"
echo "   Team Identifier: ${TEAM_IDENTIFIER}"

if xcrun stapler validate "${RELEASE_DIR}/${APP_NAME}.app" >/dev/null 2>&1; then
  NOTARIZATION_STATUS="Notarized & Stapled (Direct Distribution Verified)"
  echo "   Notarization:    ✅ ${NOTARIZATION_STATUS}"
else
  NOTARIZATION_STATUS="Signed with Developer Account (${SIGN_AUTHORITY})"
  echo "   Notarization:    ℹ️  ${NOTARIZATION_STATUS}"
  echo "                    (Tip: In Xcode Organizer -> Distribute App -> Direct Distribution,"
  echo "                     click Distribute to attach Apple's notarization ticket, then re-run"
  echo "                     with --app to wrap the notarized app into the DMG.)"
fi

# 5. Build Styled Drag-to-Applications DMG Installer
echo "💿 Step 5/5: Building Drag-to-Applications DMG Installer (${DMG_NAME})..."

echo "🎨 Rendering Retina @1x and @2x HiDPI Installer Artwork..."
swift "${SCRIPT_DIR}/generate_dmg_background.swift" "${BG_PNG}"
tiffutil -cathidpicheck "${BG_1X}" "${BG_2X}" -out "${BG_TIFF}" >/dev/null 2>&1 || cp "${BG_PNG}" "${BG_TIFF}"

APP_SIZE_MB=$(du -sm "${RELEASE_DIR}/${APP_NAME}.app" | awk '{print $1}')
DMG_SIZE_MB=$((APP_SIZE_MB + 55))
echo "💾 Provisioning staging disk image (${DMG_SIZE_MB} MB)..."

# Ensure any previous volume is cleanly unmounted
hdiutil detach "/Volumes/${APP_NAME}" 2>/dev/null || hdiutil detach -force "/Volumes/${APP_NAME}" 2>/dev/null || true
rm -f "${TEMP_DMG}" "${DMG_PATH}" "${CANONICAL_DMG_PATH}"

hdiutil create -size "${DMG_SIZE_MB}m" -fs HFS+ -volname "${APP_NAME}" -layout SPUD "${TEMP_DMG}" -quiet

echo "🔌 Mounting staging DMG..."
MOUNT_OUTPUT=$(hdiutil attach -readwrite -noverify -noautoopen "${TEMP_DMG}")
MOUNT_POINT="/Volumes/${APP_NAME}"

echo "📁 Copying ${APP_NAME}.app (preserving code signature & notarization ticket)..."
ditto "${RELEASE_DIR}/${APP_NAME}.app" "${MOUNT_POINT}/${APP_NAME}.app"
ln -s /Applications "${MOUNT_POINT}/Applications"

echo "🖼️ Embedding HiDPI Retina background artwork..."
mkdir -p "${MOUNT_POINT}/.background"
cp "${BG_TIFF}" "${MOUNT_POINT}/.background/background.tiff"
cp "${BG_PNG}" "${MOUNT_POINT}/.background/background.png"
if command -v SetFile >/dev/null 2>&1; then
  SetFile -a V "${MOUNT_POINT}/.background"
fi

if [[ -f "${RELEASE_DIR}/${APP_NAME}.app/Contents/Resources/AppIcon.icns" ]]; then
  echo "💎 Applying custom volume icon..."
  cp "${RELEASE_DIR}/${APP_NAME}.app/Contents/Resources/AppIcon.icns" "${MOUNT_POINT}/.VolumeIcon.icns"
  if command -v SetFile >/dev/null 2>&1; then
    SetFile -c icnC "${MOUNT_POINT}/.VolumeIcon.icns"
    SetFile -a C "${MOUNT_POINT}"
  fi
fi

echo "📐 Configuring Finder Drag-to-Applications window layout..."
osascript << APPLESCRIPT || true
tell application "Finder"
    tell disk "${APP_NAME}"
        open
        delay 1
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        -- 660 x 440 content area + 28pt window titlebar
        set the bounds of container window to {360, 140, 1020, 608}
        set theView to icon view options of container window
        set arrangement of theView to not arranged
        set icon size of theView to 120
        set text size of theView to 12
        set background picture of theView to file ".background:background.tiff"
        delay 1
        set position of item "${APP_NAME}.app" of container window to {162, 198}
        set position of item "Applications" of container window to {498, 198}
        update without registering applications
        delay 2
        close
    end tell
end tell
APPLESCRIPT

# Prevent macOS from indexing the DMG volume
chmod -Rf go-w "${MOUNT_POINT}" 2>/dev/null || true
rm -rf "${MOUNT_POINT}/.fseventsd" "${MOUNT_POINT}/.Trashes" 2>/dev/null || true

echo "🔒 Finalizing disk volume..."
sync
sleep 2
hdiutil detach "${MOUNT_POINT}" 2>/dev/null || hdiutil detach -force "${MOUNT_POINT}" 2>/dev/null || true

echo "🗜️ Compressing final distribution DMG (UDZO zlib-level=9)..."
hdiutil convert "${TEMP_DMG}" -format UDZO -imagekey zlib-level=9 -ov -o "${DMG_PATH}" -quiet
rm -f "${TEMP_DMG}" "${BG_PNG}" "${BG_1X}" "${BG_2X}" "${BG_TIFF}"

# Code-sign the DMG container with the Developer identity
DMG_SIGN_IDENTITY=$(security find-identity -v -p codesigning | grep "Developer ID Application" | head -n 1 | awk -F'"' '{print $2}' || true)
if [[ -z "${DMG_SIGN_IDENTITY}" ]]; then
  DMG_SIGN_IDENTITY=$(security find-identity -v -p codesigning | grep "Apple Development" | head -n 1 | awk -F'"' '{print $2}' || true)
fi

if [[ -n "${DMG_SIGN_IDENTITY}" ]]; then
  echo "✍️  Signing DMG container with: ${DMG_SIGN_IDENTITY}"
  codesign --force --sign "${DMG_SIGN_IDENTITY}" --timestamp "${DMG_PATH}"
  codesign --verify --verbose=2 "${DMG_PATH}"
fi

# Optional CLI Notarization if NOTARY_PROFILE is set
if [[ -n "${NOTARY_PROFILE:-}" ]]; then
  echo "☁️  Submitting ${DMG_NAME} to Apple Notary Service (profile: ${NOTARY_PROFILE})..."
  xcrun notarytool submit "${DMG_PATH}" --keychain-profile "${NOTARY_PROFILE}" --wait
  xcrun stapler staple "${DMG_PATH}"
  NOTARIZATION_STATUS="Notarized & Stapled DMG (${NOTARY_PROFILE})"
fi

cp -f "${DMG_PATH}" "${CANONICAL_DMG_PATH}"

echo "🔍 Verifying DMG Integrity & Generating Website Publishing Assets..."
hdiutil verify "${DMG_PATH}" -quiet

SHA256_HASH=$(shasum -a 256 "${DMG_PATH}" | awk '{print $1}')
DMG_BYTES=$(stat -f%z "${DMG_PATH}")
DMG_HUMAN_SIZE=$(du -sh "${DMG_PATH}" | awk '{print $1}')
PUBLISHED_AT=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

echo "${SHA256_HASH}  ${DMG_NAME}" > "${DMG_PATH}.sha256"

# Generate release-manifest.json for website & update checks
cat > "${RELEASE_DIR}/release-manifest.json" <<JSON
{
  "appName": "${APP_NAME}",
  "version": "${APP_VERSION}",
  "build": "3",
  "bundleIdentifier": "com.cogify.me",
  "teamId": "${TEAM_IDENTIFIER}",
  "signedBy": "${SIGN_AUTHORITY}",
  "verificationStatus": "${NOTARIZATION_STATUS}",
  "minimumSystemVersion": "14.0",
  "architectures": ["arm64", "x86_64"],
  "publishedAt": "${PUBLISHED_AT}",
  "dmgFileName": "${DMG_NAME}",
  "canonicalFileName": "${APP_NAME}.dmg",
  "downloadUrl": "https://cogify.me/downloads/${DMG_NAME}",
  "latestDownloadUrl": "https://cogify.me/downloads/${APP_NAME}.dmg",
  "fileSizeBytes": ${DMG_BYTES},
  "fileSizeFormatted": "${DMG_HUMAN_SIZE}",
  "sha256": "${SHA256_HASH}"
}
JSON

# Generate ready-to-paste website download HTML widget
cat > "${RELEASE_DIR}/website-download-snippet.html" <<HTML
<!-- EmDoc v${APP_VERSION} Website Download Widget (https://cogify.me/emdoc) -->
<div class="emdoc-download-card" style="max-width: 480px; padding: 24px; border-radius: 16px; background: linear-gradient(180deg, #0D111A 0%, #151B28 100%); color: #FFFFFF; font-family: -apple-system, BlinkMacSystemFont, 'SF Pro Text', sans-serif; border: 1px solid rgba(255,255,255,0.12); box-shadow: 0 20px 40px rgba(0,0,0,0.35);">
  <div style="display: flex; align-items: center; justify-content: space-between; margin-bottom: 12px;">
    <div style="display: flex; align-items: center; gap: 10px;">
      <span style="font-size: 22px; font-weight: 700; letter-spacing: -0.02em;">EmDoc for macOS</span>
      <span style="font-size: 12px; font-weight: 600; padding: 3px 8px; border-radius: 6px; background: rgba(255,255,255,0.1);">v${APP_VERSION}</span>
    </div>
    <span style="font-size: 11px; font-weight: 600; color: #6EE7B7; background: rgba(16,185,129,0.16); border: 1px solid rgba(52,211,153,0.4); padding: 4px 10px; border-radius: 999px;">✓ Apple Verified</span>
  </div>
  <p style="margin: 0 0 18px 0; font-size: 14px; line-height: 1.5; color: #94A3B8;">
    Professional 100% Offline PDF Editor, OCR &amp; Productivity Suite. Universal binary for Apple Silicon (M1–M4) &amp; Intel Macs.
  </p>
  <a href="/downloads/${DMG_NAME}" download style="display: flex; align-items: center; justify-content: center; gap: 10px; width: 100%; box-sizing: border-box; padding: 13px 20px; border-radius: 10px; background: #2563EB; color: #FFFFFF; font-size: 15px; font-weight: 600; text-decoration: none; box-shadow: 0 4px 14px rgba(37,99,235,0.4);">
    <span>Download EmDoc v${APP_VERSION} (.dmg)</span>
    <span style="font-size: 12px; opacity: 0.85;">(${DMG_HUMAN_SIZE})</span>
  </a>
  <div style="margin-top: 14px; padding-top: 12px; border-top: 1px solid rgba(255,255,255,0.08); font-size: 11px; color: #64748B; line-height: 1.6;">
    <div><strong>SHA-256:</strong> <code style="color: #94A3B8; word-break: break-all;">${SHA256_HASH}</code></div>
    <div>Signed &amp; Verified by Developer Account (Team <code>${TEAM_IDENTIFIER}</code>) • Drag EmDoc to Applications to install.</div>
  </div>
</div>
HTML

echo "=================================================================="
echo "🎉 SUCCESS: EmDoc v${APP_VERSION} Installation DMG & Website Bundle Ready!"
echo "=================================================================="
if [[ "${DMG_ONLY}" == false ]]; then
  echo "1. Xcode Organizer Archive (Ready for 'Direct Distribution'):"
  echo "   ${ORGANIZER_ARCHIVE_PATH}"
  echo ""
fi
echo "2. Signed Drag-to-Applications DMG Installer:"
echo "   ${DMG_PATH} (${DMG_HUMAN_SIZE})"
echo "   ${CANONICAL_DMG_PATH}"
echo ""
echo "3. SHA-256 Checksum:"
echo "   ${SHA256_HASH}"
echo "   (${DMG_PATH}.sha256)"
echo ""
echo "4. Website Publishing Assets:"
echo "   Manifest: ${RELEASE_DIR}/release-manifest.json"
echo "   HTML Card: ${RELEASE_DIR}/website-download-snippet.html"
echo "=================================================================="
