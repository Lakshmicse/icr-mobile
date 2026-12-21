#!/usr/bin/env bash
# Opens the app in an iPhone simulator, on a Mac. The GitHub Actions workflow
# (.github/workflows/ios-simulator.yml) and codemagic.yaml both use it; on your own
# Mac it works the same after `flutter build ios --simulator`.
#
#   bash tool/ios_simulator/open.sh [path/to/Runner.app]
#
# It picks an iPhone on the newest iOS the Mac has (a plain "iPhone NN" first), boots
# it, installs the app and launches it, and prints UDID=<simulator id> last.
#   LAUNCH=0                 install only: the caller launches the app itself
#   OPEN_SIMULATOR_WINDOW=1  show the Simulator window too (for a VNC session)
set -euo pipefail

APP="${1:-build/ios/iphonesimulator/Runner.app}"
BUNDLE_ID="org.icr.icrMobile"

if [ ! -d "$APP" ]; then
  echo "No app at $APP. Build it first: flutter build ios --simulator" >&2
  exit 1
fi

PICK="$(xcrun simctl list devices available -j | python3 -c '
import json, re, sys
devices = json.load(sys.stdin)["devices"]
def version(runtime):
    m = re.search(r"iOS-(\d+)-(\d+)", runtime)
    return (int(m.group(1)), int(m.group(2))) if m else (0, 0)
def rank(device):
    name = device["name"]
    return 0 if re.fullmatch(r"iPhone \d+", name) else 1 if re.match(r"iPhone \d", name) else 2
for runtime in sorted((r for r in devices if ".iOS-" in r), key=version, reverse=True):
    phones = sorted((d for d in devices[runtime] if d["name"].startswith("iPhone")), key=rank)
    if phones:
        print(phones[0]["udid"], phones[0]["name"], runtime.rsplit(".", 1)[-1], sep="\t")
        sys.exit(0)
sys.exit("No iPhone simulator on this Mac.")
')"
IFS=$'\t' read -r UDID NAME RUNTIME <<<"$PICK"
echo "Simulator: $NAME, $RUNTIME ($UDID)"

xcrun simctl bootstatus "$UDID" -b
if [ "${OPEN_SIMULATOR_WINDOW:-0}" = 1 ]; then
  open -a Simulator --args -CurrentDeviceUDID "$UDID"
fi
xcrun simctl install "$UDID" "$APP"
if [ "${LAUNCH:-1}" = 1 ]; then
  xcrun simctl launch "$UDID" "$BUNDLE_ID"
fi
echo "UDID=$UDID"
