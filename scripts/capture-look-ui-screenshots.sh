#!/usr/bin/env bash
# Capture Zeroa 1.1.2 Look UI screenshots on iPhone 6.9" and 6.3" simulators.
# Writes under app-store-screenshots/ and copies to /opt/cursor/artifacts/.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORKSPACE="${ROOT}/Zeroa.xcworkspace"
SCHEME="Zeroa"
DERIVED="${ROOT}/build/look-screenshot-derived"
OUT="${ROOT}/app-store-screenshots"
ARTIFACTS="/opt/cursor/artifacts"

mkdir -p "$OUT" "$DERIVED" "$ARTIFACTS"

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
  mkdir -p "$OUT/$folder"
  find "$OUT/$folder" -name '*.png' -delete 2>/dev/null || true

  echo "==> Look UI screenshots on $label → $OUT/$folder"
  set +e
  xcodebuild test \
    -workspace "$WORKSPACE" \
    -scheme "$SCHEME" \
    -destination "platform=iOS Simulator,id=$udid" \
    -derivedDataPath "$DERIVED" \
    -only-testing:ZeroaUITests/LookUIScreenshotTests/testCaptureLookUIScreenshots \
    CODE_SIGNING_ALLOWED=NO \
    2>&1 | tee "$OUT/$folder/xcodebuild.log"
  local status=${PIPESTATUS[0]}
  set -e

  # Copy into artifacts
  for f in "$OUT/$folder"/*.png; do
    [[ -f "$f" ]] || continue
    cp "$f" "$ARTIFACTS/${folder}-$(basename "$f")"
    echo "Artifact: $ARTIFACTS/${folder}-$(basename "$f")"
  done

  echo "==> Finished $label (xcodebuild exit $status)"
  return 0
}

# Prefer dedicated Zeroa Look sims, then Pro Max (6.9") / Pro (6.3").
UDID_69=$(udid_for 'Zeroa Look 6\.9' || true)
[[ -z "${UDID_69:-}" ]] && UDID_69=$(udid_for 'iPhone 16 Pro Max' || true)
[[ -z "${UDID_69:-}" ]] && UDID_69=$(udid_for 'iPhone 17 Pro Max' || true)
[[ -z "${UDID_69:-}" ]] && UDID_69=$(udid_for 'iPhone.*Pro Max' || true)
[[ -z "${UDID_69:-}" ]] && UDID_69=$(ensure_device "Zeroa Look 6.9" "com.apple.CoreSimulator.SimDeviceType.iPhone-16-Pro-Max")

UDID_63=$(udid_for 'Zeroa Look 6\.3' || true)
[[ -z "${UDID_63:-}" ]] && UDID_63=$(udid_for 'iPhone 16 Pro \(' || true)
[[ -z "${UDID_63:-}" ]] && UDID_63=$(udid_for 'iPhone 17 Pro \(' || true)
[[ -z "${UDID_63:-}" ]] && UDID_63=$(udid_for 'Zeroa iPhone' || true)
[[ -z "${UDID_63:-}" ]] && UDID_63=$(udid_for 'iPhone' || true)

run_on "iPhone 6.9" "$UDID_69" "iphone-6.9"
run_on "iPhone 6.3" "$UDID_63" "iphone-6.3"

echo "Done. Screenshots under $OUT/{iphone-6.9,iphone-6.3} and $ARTIFACTS"
