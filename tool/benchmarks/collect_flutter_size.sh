#!/usr/bin/env sh
set -eu

project_dir="${1:-.}"
output_dir="${2:-build/d_rocket_size}"
target="${3:-lib/main.dart}"
if [ ! -f "$project_dir/pubspec.yaml" ]; then
  printf '%s\n' "Missing Flutter project pubspec.yaml: $project_dir" >&2
  exit 64
fi
if [ ! -f "$project_dir/$target" ]; then
  printf '%s\n' "Missing Flutter target: $project_dir/$target" >&2
  exit 64
fi
# Resolve both paths before entering the Flutter project. Otherwise a relative
# output directory would be interpreted relative to the project after `cd`.
project_dir="$(cd "$project_dir" && pwd)"
mkdir -p "$output_dir"
output_dir="$(cd "$output_dir" && pwd)"
if [ "${target#/*}" = "$target" ]; then
  target="${target#./}"
fi
flutter --version > "$output_dir/flutter-version.txt"
appbundle_log="$output_dir/appbundle-build.log"
(
  cd "$project_dir"
  flutter pub get
  flutter build appbundle --release --analyze-size \
    --target-platform android-arm64 --target "$target" \
    > "$appbundle_log" 2>&1
  cat "$appbundle_log"
  flutter build apk --release --target-platform android-arm64 \
    --split-per-abi --target "$target"
)
artifact_sources="$output_dir/artifact-sources.txt"
find "$project_dir/build/app/outputs" -type f \( -name '*.apk' -o -name '*.aab' \) \
  -print | sort > "$artifact_sources"
if [ ! -s "$artifact_sources" ]; then
  printf '%s\n' 'No Android release artifacts were produced.' >&2
  exit 65
fi
: > "$output_dir/artifacts.txt"
while IFS= read -r artifact; do
  name="$(basename "$artifact")"
  if grep -q "${name}$" "$output_dir/artifacts.txt" 2>/dev/null; then
    continue
  fi
  copied="$output_dir/$name"
  cp "$artifact" "$copied"
  printf '%s\n' "$copied" >> "$output_dir/artifacts.txt"
done < "$artifact_sources"
grep -E 'A summary of your AAB analysis can be found at:' "$appbundle_log" \
  | sed -E 's/^.*found at: //' > "$output_dir/attribution-candidates.txt"
if ! grep -q '\.aab$' "$output_dir/artifacts.txt"; then
  printf '%s\n' 'No release AAB was produced.' >&2
  exit 65
fi
if ! grep -q '\.apk$' "$output_dir/artifacts.txt"; then
  printf '%s\n' 'No split release APK was produced.' >&2
  exit 65
fi
attribution_report=""
while IFS= read -r candidate; do
  if [ -n "$candidate" ] && [ -s "$candidate" ] &&
     grep -q '"n"' "$candidate" &&
     grep -q '"value"' "$candidate" &&
     grep -q '"children"' "$candidate"; then
    attribution_report="$candidate"
    break
  fi
done < "$output_dir/attribution-candidates.txt"
if [ -z "$attribution_report" ]; then
  printf '%s\n' 'No Flutter --analyze-size App Size attribution JSON was produced.' >&2
  exit 65
fi
cp "$attribution_report" "$output_dir/android-size-attribution.json"
printf '%s\n' "$attribution_report" > "$output_dir/attribution-report.txt"
: > "$output_dir/artifact-metadata.tsv"
while IFS= read -r artifact; do
  size="$(wc -c < "$artifact" | tr -d ' ')"
  if command -v sha256sum >/dev/null 2>&1; then
    digest="$(sha256sum "$artifact" | awk '{print $1}')"
  else
    digest="$(shasum -a 256 "$artifact" | awk '{print $1}')"
  fi
  printf '%s\t%s\t%s\n' "$artifact" "$size" "$digest" \
    >> "$output_dir/artifact-metadata.tsv"
done < "$output_dir/artifacts.txt"
if [ ! -s "$output_dir/android-size-attribution.json" ]; then
  printf '%s\n' 'The Flutter App Size attribution report has no content.' >&2
  exit 65
fi
if ! awk -F '\t' 'NF != 3 || $2 !~ /^[0-9]+$/ || $3 !~ /^[0-9a-fA-F]{64}$/ { exit 1 }' \
  "$output_dir/artifact-metadata.tsv"; then
  printf '%s\n' 'Artifact metadata is incomplete or contains an invalid SHA-256.' >&2
  exit 65
fi
printf '%s\n' \
  'Android release artifacts and deterministic hashes recorded.' \
  'Flutter --analyze-size App Size attribution JSON recorded in android-size-attribution.json.'
