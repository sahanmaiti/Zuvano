#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
output="/tmp/zuvano-native-eventkit.xcresult"
if (( $# > 0 )); then output="$1"; fi
if [[ -e "$output" ]]; then
  printf 'Choose a fresh result bundle path: %s\n' "$output" >&2
  exit 64
fi
type="com.apple.CoreSimulator.SimDeviceType.iPhone-17e"
runtime="com.apple.CoreSimulator.SimRuntime.iOS-27-2"
if printenv ZUVANO_SIM_TYPE > /dev/null; then type="$ZUVANO_SIM_TYPE"; fi
if printenv ZUVANO_SIM_RUNTIME > /dev/null; then runtime="$ZUVANO_SIM_RUNTIME"; fi
temporary="$(mktemp -d)"
device=""
cleanup() {
  if [[ -n "$device" ]]; then
    /usr/bin/xcrun simctl shutdown "$device" || true
    /usr/bin/xcrun simctl delete "$device" || true
  fi
  rm -rf "$temporary"
}
trap cleanup EXIT

device="$(/usr/bin/xcrun simctl create 'Zuvano Native EventKit Test' "$type" "$runtime")"
/usr/bin/xcrun simctl boot "$device"
/usr/bin/xcrun simctl bootstatus "$device" -b
/usr/bin/xcodebuild -project "$root/Zuvano/Zuvano.xcodeproj" -scheme Zuvano \
  -destination "platform=iOS Simulator,id=$device" -derivedDataPath "$temporary" \
  CODE_SIGNING_ALLOWED=NO build-for-testing
products="$temporary/Build/Products"
/usr/bin/xcrun simctl install "$device" "$products/Debug-iphonesimulator/Zuvano.app"
for permission in calendar reminders; do
  /usr/bin/xcrun simctl privacy "$device" grant "$permission" com.zuvano.app
done
python3 - "$products" <<'PY'
import plistlib
import sys
from pathlib import Path

products = Path(sys.argv[1])
run = next(products.glob("Zuvano_Zuvano_*.xctestrun"))
configuration = plistlib.loads(run.read_bytes())
for plan in configuration["TestConfigurations"]:
    for target in plan["TestTargets"]:
        if target["BlueprintName"] == "ZuvanoTests":
            target["EnvironmentVariables"]["ZUVANO_NATIVE_SIM_TEST"] = "1"
(products / "NativeEventKit.xctestrun").write_bytes(plistlib.dumps(configuration))
PY
/usr/bin/xcodebuild test-without-building -xctestrun "$products/NativeEventKit.xctestrun" \
  -destination "platform=iOS Simulator,id=$device" -parallel-testing-enabled NO \
  -only-testing:ZuvanoTests/NativeEventKitReliabilityTests -resultBundlePath "$output"
