#!/usr/bin/env sh
set -eu

project_dir="${1:-.}"
output_root="${2:-build/d_rocket_ios_archives}"
if [ ! -f "$project_dir/pubspec.yaml" ]; then
  printf '%s\n' "Missing Flutter project pubspec.yaml: $project_dir" >&2
  exit 64
fi

project_dir="$(cd "$project_dir" && pwd)"
mkdir -p "$output_root"
output_root="$(cd "$output_root" && pwd)"

(
  cd "$project_dir"
  flutter pub get
)

profiles="minimal:lib/main_minimal.dart offline-first:lib/main_offline_first.dart full-stack:lib/main_full_stack.dart"
for profile in $profiles; do
  name="${profile%%:*}"
  target="${profile#*:}"
  profile_dir="$output_root/$name"
  mkdir -p "$profile_dir"
  printf '%s\n' "==> collecting iOS archive: $name"
  (
    cd "$project_dir"
    flutter build ipa --release --no-codesign --target "$target"
  )
  archive="$project_dir/build/ios/archive/Runner.xcarchive"
  if [ ! -d "$archive" ]; then
    printf '%s\n' "Missing archive after iOS build: $archive" >&2
    exit 65
  fi
  copied="$profile_dir/Runner.xcarchive"
  rm -rf "$copied"
  cp -R "$archive" "$copied"
  find "$copied" -type f -print | sort > "$profile_dir/archive-files.txt"
  : > "$profile_dir/archive-file-metadata.tsv"
  while IFS= read -r file; do
    size="$(wc -c < "$file" | tr -d ' ')"
    if command -v shasum >/dev/null 2>&1; then
      digest="$(shasum -a 256 "$file" | awk '{print $1}')"
    else
      digest="$(sha256sum "$file" | awk '{print $1}')"
    fi
    printf '%s\t%s\t%s\n' "$file" "$size" "$digest" \
      >> "$profile_dir/archive-file-metadata.tsv"
  done < "$profile_dir/archive-files.txt"
  du -sk "$copied" > "$profile_dir/archive-size-kilobytes.txt"
done

printf '%s\n' \
  'iOS release archives and deterministic file hashes recorded.' \
  'Run collect_ios_size.sh with an App Thinning report exported from Xcode Organizer before claiming store size.'
