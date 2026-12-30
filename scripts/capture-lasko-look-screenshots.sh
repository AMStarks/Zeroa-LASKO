#!/usr/bin/env bash
# Capture LASKO 1.0.1 Look UI screenshots on iPhone 6.9" and 6.3" simulators.
# Writes under app-store-screenshots/ and LASKO/AppStore/screenshots/, copies to /opt/cursor/artifacts/.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT="${ROOT}/LASKO/LASKO.xcodeproj"
SCHEME="LASKO"
DERIVED="${ROOT}/build/lasko-look-screenshot-derived"
OUT="${ROOT}/app-store-screenshots"
LASKO_OUT="${ROOT}/LASKO/AppStore/screenshots"
ARTIFACTS="/opt/cursor/artifacts"

mkdir -p "$OUT" "$LASKO_OUT" "$DERIVED" "$ARTIFACTS"

udid_for() {
  local pattern="$1"
  xcrun simctl list devices available | grep -E "$pattern" | head -1 \
    | grep -oE '[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}' \
    | head -1
}

ensure_device() {
  local name="$1"
  local type="$2"
  local udid
  udid=$(udid_for "$name")
  if [[ -n "${udid:-}" ]]; then
    echo "$udid"
    return 0
  fi
  local runtime
  runtime=$(xcrun simctl list runtimes | grep -E 'iOS' | tail -1 | grep -oE 'com\.apple\.CoreSimulator\.SimRuntime\.[^ ]+' | head -1 || true)
  if [[ -z "${runtime:-}" ]]; then
    echo ""
    return 0
  fi
  xcrun simctl create "$name" "$type" "$runtime" 2>/dev/null || true
  udid_for "$name"
}

run_on() {
  local label="$1"
  local udid="$2"
  local folder="$3"

  if [[ -z "$udid" ]]; then
    echo "Skipping $label — no simulator"
    return 0
  fi

  echo "==> Booting $label ($udid)"
  xcrun simctl boot "$udid" 2>/dev/null || true
  xcrun simctl bootstatus "$udid" -b || true

  printf '%s\n' "$folder" > "$OUT/.target-folder"
  printf '%s\n' "$folder" > "$LASKO_OUT/.target-folder"
  mkdir -p "$OUT/$folder" "$LASKO_OUT/$folder"
  find "$OUT/$folder" -name '*.png' -delete 2>/dev/null || true
  find "$LASKO_OUT/$folder" -name '*.png' -delete 2>/dev/null || true

  echo "==> Look UI screenshots on $label → $OUT/$folder"
  set +e
  xcodebuild test \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -destination "platform=iOS Simulator,id=$udid" \
    -derivedDataPath "$DERIVED" \
    -only-testing:LASKOUITests/LookUIScreenshotTests/testCaptureLookUIScreenshots \
    CODE_SIGNING_ALLOWED=NO \
    2>&1 | tee "$OUT/$folder/xcodebuild.log"
  local status=${PIPESTATUS[0]}
  set -e

  for f in "$OUT/$folder"/*.png "$LASKO_OUT/$folder"/*.png; do
    [[ -f "$f" ]] || continue
    cp "$f" "$ARTIFACTS/${folder}-$(basename "$f")"
    echo "Artifact: $ARTIFACTS/${folder}-$(basename "$f")"
  done

  echo "==> Finished $label (xcodebuild exit $status)"
  return 0
}

UDID_69=$(udid_for 'LASKO Look 6\.9' || true)
[[ -z "${UDID_69:-}" ]] && UDID_69=$(udid_for 'iPhone 16 Pro Max' || true)
[[ -z "${UDID_69:-}" ]] && UDID_69=$(udid_for 'iPhone 17 Pro Max' || true)
[[ -z "${UDID_69:-}" ]] && UDID_69=$(udid_for 'iPhone.*Pro Max' || true)
[[ -z "${UDID_69:-}" ]] && UDID_69=$(ensure_device "LASKO Look 6.9" "com.apple.CoreSimulator.SimDeviceType.iPhone-16-Pro-Max")
[[ -z "${UDID_69:-}" ]] && UDID_69=$(udid_for 'iPhone 27' || true)

UDID_63=$(udid_for 'LASKO Look 6\.3' || true)
[[ -z "${UDID_63:-}" ]] && UDID_63=$(udid_for 'iPhone 16 Pro \(' || true)
[[ -z "${UDID_63:-}" ]] && UDID_63=$(udid_for 'iPhone 17 Pro \(' || true)
[[ -z "${UDID_63:-}" ]] && UDID_63=$(ensure_device "LASKO Look 6.3" "com.apple.CoreSimulator.SimDeviceType.iPhone-16-Pro")
[[ -z "${UDID_63:-}" ]] && UDID_63=$(udid_for 'iPhone' || true)

run_on "iPhone 6.9" "$UDID_69" "iphone-6.9"
run_on "iPhone 6.3" "$UDID_63" "iphone-6.3"

echo "Done. Screenshots under $OUT/{iphone-6.9,iphone-6.3} and $ARTIFACTS"
