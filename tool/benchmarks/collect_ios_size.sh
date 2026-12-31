#!/usr/bin/env sh
set -eu

project_dir="${1:-.}"
output_dir="${2:-build/d_rocket_size_ios}"
archive_path="${3:-}"
target="${4:-lib/main.dart}"
app_thinning_report="${5:-}"
if [ ! -f "$project_dir/pubspec.yaml" ]; then
  printf '%s\n' "Missing Flutter project pubspec.yaml: $project_dir" >&2
  exit 64
fi
if [ ! -f "$project_dir/$target" ]; then
  printf '%s\n' "Missing Flutter target: $project_dir/$target" >&2
  exit 64
fi
project_dir="$(cd "$project_dir" && pwd)"
if [ "${target#/*}" = "$target" ]; then
  target="${target#./}"
fi
if [ -z "$archive_path" ]; then
  archive_path="$project_dir/build/ios/archive/Runner.xcarchive"
fi
if [ "${archive_path#/*}" = "$archive_path" ]; then
  archive_path="$project_dir/$archive_path"
fi
if [ -n "$app_thinning_report" ] &&
   [ "${app_thinning_report#/*}" = "$app_thinning_report" ]; then
  app_thinning_report="$project_dir/$app_thinning_report"
fi
mkdir -p "$output_dir"
output_dir="$(cd "$output_dir" && pwd)"

if [ ! -d "$archive_path" ]; then
  printf '%s\n' "Missing Xcode archive: $archive_path" >&2
  printf '%s\n' 'Create a release archive first and provide its path.' >&2
  exit 66
fi

if [ -z "$app_thinning_report" ] || [ ! -f "$app_thinning_report" ]; then
  printf '%s\n' 'Missing App Thinning report. Export it from Xcode Organizer and pass its path as the fifth argument.' >&2
  exit 66
fi
if [ ! -s "$app_thinning_report" ]; then
  printf '%s\n' 'The App Thinning report is empty.' >&2
  exit 65
fi

app_count="$(find "$archive_path/Products/Applications" -maxdepth 1 -type d -name '*.app' | wc -l | tr -d ' ')"
if [ "$app_count" -lt 1 ]; then
  printf '%s\n' 'The Xcode archive contains no application bundle.' >&2
  exit 65
fi
if [ ! -f "$archive_path/Info.plist" ]; then
  printf '%s\n' 'The Xcode archive is missing Info.plist.' >&2
  exit 65
fi

flutter --version > "$output_dir/flutter-version.txt"
cp "$app_thinning_report" "$output_dir/app-thinning-report"
printf '%s\n' "$app_thinning_report" > "$output_dir/attribution-report.txt"
printf '%s\n' 'source=App Thinning report exported from Xcode Organizer' \
  > "$output_dir/attribution-source.txt"
du -sk "$archive_path" > "$output_dir/archive-size-kilobytes.txt"
find "$archive_path" -type f -print | sort > "$output_dir/archive-files.txt"
: > "$output_dir/archive-file-metadata.tsv"
while IFS= read -r artifact; do
  size="$(wc -c < "$artifact" | tr -d ' ')"
  if command -v shasum >/dev/null 2>&1; then
    digest="$(shasum -a 256 "$artifact" | awk '{print $1}')"
  else
    digest="$(sha256sum "$artifact" | awk '{print $1}')"
  fi
  printf '%s\t%s\t%s\n' "$artifact" "$size" "$digest" \
    >> "$output_dir/archive-file-metadata.tsv"
done < "$output_dir/archive-files.txt"
if command -v xcrun >/dev/null 2>&1; then
  xcrun dwarfdump --uuid "$archive_path/Products/Applications" \
    > "$output_dir/dsym-uuids.txt" 2>/dev/null || true
fi
if [ ! -s "$output_dir/archive-file-metadata.tsv" ]; then
  printf '%s\n' 'The Xcode archive contains no files to attribute.' >&2
  exit 65
fi
if ! awk -F '\t' 'NF != 3 || $2 !~ /^[0-9]+$/ || $3 !~ /^[0-9a-fA-F]{64}$/ { exit 1 }' \
  "$output_dir/archive-file-metadata.tsv"; then
  printf '%s\n' 'Archive metadata is incomplete or contains an invalid SHA-256.' >&2
  exit 65
fi
printf '%s\n' \
  'iOS archive, deterministic hashes and toolchain metadata recorded.' \
  'App Thinning report copied from Xcode Organizer and recorded for attribution.'
