#!/usr/bin/env sh
set -eu

project_dir="${1:-.}"
output_root="${2:-build/d_rocket_size_profiles}"
if [ ! -f "$project_dir/pubspec.yaml" ]; then
  printf '%s\n' "Missing Flutter project pubspec.yaml: $project_dir" >&2
  exit 64
fi

mkdir -p "$output_root"
profiles="minimal:lib/main_minimal.dart offline-first:lib/main_offline_first.dart full-stack:lib/main_full_stack.dart"
for profile in $profiles; do
  name="${profile%%:*}"
  target="${profile#*:}"
  printf '%s\n' "==> collecting Android release profile: $name"
  sh "$(dirname "$0")/collect_flutter_size.sh" \
    "$project_dir" "$output_root/$name" "$target"
done

printf '%s\n' 'All Flutter Android release profiles were collected.'
