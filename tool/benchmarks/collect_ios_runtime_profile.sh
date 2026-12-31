#!/usr/bin/env sh
set -eu

# Collect raw iOS runtime evidence. It deliberately does not calculate an
# efficiency claim; candidate and baseline traces must be paired afterwards.
bundle_id="${1:-}"
output_dir="${2:-}"
runs="${3:-3}"
duration_seconds="${4:-30}"
device_id="${5:-}"

if [ -z "$bundle_id" ] || [ -z "$output_dir" ]; then
  printf '%s\n' 'Usage: $0 <bundle-id> <output-dir> [runs>=3] [duration-seconds>0] [device-id]' >&2
  exit 64
fi
case "$runs" in ''|*[!0-9]*) printf '%s\n' 'runs must be an integer.' >&2; exit 64;; esac
case "$duration_seconds" in ''|*[!0-9]*) printf '%s\n' 'duration-seconds must be an integer.' >&2; exit 64;; esac
if [ "$runs" -lt 3 ] || [ "$duration_seconds" -lt 1 ]; then
  printf '%s\n' 'runs must be at least 3 and duration-seconds must be positive.' >&2
  exit 64
fi
command -v xcrun >/dev/null 2>&1 || { printf '%s\n' 'xcrun is required.' >&2; exit 69; }

if [ -z "$device_id" ]; then
  device_id="$(xcrun devicectl list devices --json-output - 2>/dev/null \
    | python3 -c 'import json, sys
data = json.load(sys.stdin)
devices = data.get("result", {}).get("devices", [])
physical = [device for device in devices
            if device.get("properties", {}).get("hardware", {}).get("reality") == "physical"
            and device.get("properties", {}).get("state", {}).get("bootState") == "booted"]
if len(physical) == 1:
    print(physical[0]["identifier"])' \
    || true)"
fi
if [ -z "$device_id" ]; then
  printf '%s\n' 'Exactly one available physical iOS device is required.' >&2
  exit 69
fi

mkdir -p "$output_dir"
output_dir="$(cd "$output_dir" && pwd)"
xcrun devicectl list devices --json-output "$output_dir/device-list.json" \
  > "$output_dir/device-list.txt"
if ! python3 - "$output_dir/device-list.json" "$device_id" <<'PY'
import json
import sys

with open(sys.argv[1]) as stream:
    devices = json.load(stream).get("result", {}).get("devices", [])
device = next((item for item in devices if item.get("identifier") == sys.argv[2]), None)
physical = device is not None and device.get("properties", {}).get("hardware", {}).get("reality") == "physical"
booted = device is not None and device.get("properties", {}).get("state", {}).get("bootState") == "booted"
raise SystemExit(0 if physical and booted else 1)
PY
then
  printf '%s\n' "The selected device is not an available physical device: $device_id" >&2
  exit 69
fi

app_json="$output_dir/installed-app.json"
xcrun devicectl device info apps --device "$device_id" \
  --bundle-id "$bundle_id" --json-output "$app_json" \
  > "$output_dir/installed-app.txt" 2>&1 || {
    printf '%s\n' "Bundle is not installed on device: $bundle_id" >&2
    exit 66
  }
if ! python3 - "$app_json" <<'PY'
import json
import sys

with open(sys.argv[1]) as stream:
    apps = json.load(stream).get("result", {}).get("apps", [])
raise SystemExit(0 if apps else 1)
PY
then
  printf '%s\n' "Bundle is not installed on device: $bundle_id" >&2
  exit 66
fi

flutter --version > "$output_dir/flutter-version.txt"
printf '%s\n' "bundleId=$bundle_id" "deviceId=$device_id" "runs=$runs" \
  "durationSeconds=$duration_seconds" "capturedAt=$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  'buildMode=release (caller-installed app)' \
  'provenance=physical iOS device; raw xctrace traces' \
  > "$output_dir/collection-metadata.txt"
printf '%s\n' 'run\tactivityTrace\tpowerTrace\tnetworkTrace' \
  > "$output_dir/trace-summary.tsv"

run=1
while [ "$run" -le "$runs" ]; do
  run_dir="$output_dir/run-$run"
  mkdir -p "$run_dir"
  xcrun devicectl device process launch --device "$device_id" \
    --terminate-existing --no-activate "$bundle_id" \
    --json-output "$run_dir/launch.json" > "$run_dir/launch.txt" 2>&1 || {
      printf '%s\n' "Unable to launch $bundle_id on $device_id." >&2
      exit 65
    }
  for template in 'Activity Monitor' 'Power Profiler' 'Network'; do
    name="$(printf '%s' "$template" | tr '[:upper:] ' '[:lower:]-')"
    xcrun xctrace record --template "$template" --device "$device_id" \
      --attach "$bundle_id" --time-limit "${duration_seconds}s" --no-prompt \
      --output "$run_dir/$name.trace" > "$run_dir/$name.log" 2>&1
    if [ ! -d "$run_dir/$name.trace" ]; then
      printf '%s\n' "xctrace did not produce $name.trace for run $run." >&2
      exit 65
    fi
  done
  printf '%s\t%s\t%s\t%s\n' "$run" "$run_dir/activity-monitor.trace" \
    "$run_dir/power-profiler.trace" "$run_dir/network.trace" \
    >> "$output_dir/trace-summary.tsv"
  run=$((run + 1))
done

printf '%s\n' 'Raw iOS runtime traces collected; review candidate and baseline together.'
