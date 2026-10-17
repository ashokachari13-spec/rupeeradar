#!/usr/bin/env bash
# Runs real ML Kit OCR on the receipt screenshots in test/fixtures/receipts/
# against a connected Android device (USB debugging on) and checks the parser.
#
# Usage:  bash tool/check_receipts_on_device.sh [device-id]
#
# The screenshots are personal financial data: they are git-ignored, pushed
# only to the app's private external dir on your own device, and are never
# bundled into the APK.
set -euo pipefail

cd "$(dirname "$0")/.."
PKG=com.example.expense_intelligence
DEST=/sdcard/Android/data/$PKG/files/receipts

ADB=${ADB:-adb}
if ! command -v "$ADB" >/dev/null 2>&1; then
  for candidate in "${LOCALAPPDATA:-}/Android/Sdk/platform-tools/adb.exe" \
                   "${ANDROID_HOME:-}/platform-tools/adb"; do
    [ -x "$candidate" ] && ADB=$candidate && break
  done
fi

DEVICE=${1:-}
ADB_ARGS=()
[ -n "$DEVICE" ] && ADB_ARGS=(-s "$DEVICE")

shopt -s nullglob
images=(test/fixtures/receipts/*.png test/fixtures/receipts/*.jpg)
if [ ${#images[@]} -eq 0 ]; then
  echo "No screenshots in test/fixtures/receipts/" >&2
  exit 1
fi

"$ADB" "${ADB_ARGS[@]}" shell mkdir -p "$DEST"
for img in "${images[@]}"; do
  "$ADB" "${ADB_ARGS[@]}" push "$img" "$DEST/" >/dev/null
  echo "pushed $(basename "$img")"
done

FLUTTER_ARGS=()
[ -n "$DEVICE" ] && FLUTTER_ARGS=(-d "$DEVICE")
flutter test integration_test/receipt_ocr_fixtures_test.dart "${FLUTTER_ARGS[@]}"
