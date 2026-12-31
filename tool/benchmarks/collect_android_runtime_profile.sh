#!/usr/bin/env sh
set -eu

# Collect raw runtime evidence for an installed release APK. This script does
# not calculate an efficiency claim; candidate and baseline output must be
# reviewed together before creating a validated efficiency report.
package_name="${1:-}"
output_dir="${2:-}"
runs="${3:-3}"
duration_seconds="${4:-30}"
activity_name="${5:-.MainActivity}"

if [ -z "$package_name" ] || [ -z "$output_dir" ]; then
  printf '%s\n' 'Usage: $0 <package-name> <output-dir> [runs>=3] [duration-seconds>0] [activity]' >&2
  exit 64
fi
case "$runs" in ''|*[!0-9]*) printf '%s\n' 'runs must be an integer.' >&2; exit 64;; esac
case "$duration_seconds" in ''|*[!0-9]*) printf '%s\n' 'duration-seconds must be an integer.' >&2; exit 64;; esac
if [ "$runs" -lt 3 ] || [ "$duration_seconds" -lt 1 ]; then
  printf '%s\n' 'runs must be at least 3 and duration-seconds must be positive.' >&2
  exit 64
fi
command -v adb >/dev/null 2>&1 || { printf '%s\n' 'adb is required.' >&2; exit 69; }
device_count="$(adb devices | awk 'NR > 1 && $2 == "device" { count++ } END { print count + 0 }')"
if [ "$device_count" -ne 1 ]; then
  printf '%s\n' "Exactly one online Android device is required; found $device_count." >&2
  exit 69
fi
if [ "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" = "1" ]; then
  printf '%s\n' 'An Android emulator is not accepted for physical runtime evidence.' >&2
  exit 69
fi
adb shell pm path "$package_name" >/dev/null 2>&1 || {
  printf '%s\n' "Package is not installed: $package_name" >&2
  exit 66
}

mkdir -p "$output_dir"
adb shell getprop > "$output_dir/device-properties.txt"
adb shell dumpsys battery > "$output_dir/battery-before.txt"
adb shell dumpsys batterystats --reset >/dev/null 2>&1 || true
printf '%s\n' "package=$package_name" "activity=$activity_name" "runs=$runs" \
  "durationSeconds=$duration_seconds" "capturedAt=$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  > "$output_dir/collection-metadata.txt"
printf '%s\n' 'run\tstatus\ttotalTimeMs\twaitTimeMs' > "$output_dir/startup-summary.tsv"

run=1
while [ "$run" -le "$runs" ]; do
  run_dir="$output_dir/run-$run"
  mkdir -p "$run_dir"
  adb shell am force-stop "$package_name"
  start_output="$(adb shell am start -W -n "$package_name/$activity_name" 2>&1 | tr -d '\r')"
  printf '%s\n' "$start_output" > "$run_dir/start-w.txt"
  status="$(printf '%s\n' "$start_output" | awk -F: '/^Status:/ { sub(/^ +/, "", $2); print $2; exit }')"
  total_time="$(printf '%s\n' "$start_output" | awk -F: '/^TotalTime:/ { sub(/^ +/, "", $2); print $2; exit }')"
  wait_time="$(printf '%s\n' "$start_output" | awk -F: '/^WaitTime:/ { sub(/^ +/, "", $2); print $2; exit }')"
  printf '%s\t%s\t%s\t%s\n' "$run" "${status:-unknown}" "${total_time:-unknown}" "${wait_time:-unknown}" \
    >> "$output_dir/startup-summary.tsv"
  pid="$(adb shell pidof "$package_name" | tr -d '\r' | awk '{print $1}')"
  printf '%s\n' "${pid:-unknown}" > "$run_dir/pid.txt"
  adb shell dumpsys meminfo "$package_name" > "$run_dir/meminfo-start.txt"
  if [ -n "$pid" ]; then adb shell top -b -n 1 -p "$pid" > "$run_dir/cpu-start.txt" 2>&1 || true; else : > "$run_dir/cpu-start.txt"; fi
  adb shell dumpsys netstats detail > "$run_dir/netstats-start.txt"
  adb shell dumpsys batterystats "$package_name" > "$run_dir/batterystats-start.txt" 2>&1 || true
  sleep "$duration_seconds"
  adb shell dumpsys meminfo "$package_name" > "$run_dir/meminfo-end.txt"
  if [ -n "$pid" ]; then adb shell top -b -n 1 -p "$pid" > "$run_dir/cpu-end.txt" 2>&1 || true; else : > "$run_dir/cpu-end.txt"; fi
  adb shell dumpsys netstats detail > "$run_dir/netstats-end.txt"
  adb shell dumpsys batterystats "$package_name" > "$run_dir/batterystats-end.txt" 2>&1 || true
  adb shell dumpsys battery > "$run_dir/battery-end.txt"
  adb shell dumpsys alarm > "$run_dir/alarms-end.txt"
  adb shell dumpsys jobscheduler > "$run_dir/jobscheduler-end.txt"
  adb shell am force-stop "$package_name"
  run=$((run + 1))
done

adb shell dumpsys battery > "$output_dir/battery-after.txt"
adb shell dumpsys batterystats > "$output_dir/batterystats-device.txt" 2>&1 || true
adb shell dumpsys netstats detail > "$output_dir/netstats-device.txt"
printf '%s\n' 'Raw Android runtime evidence collected; review candidate and baseline together.'
