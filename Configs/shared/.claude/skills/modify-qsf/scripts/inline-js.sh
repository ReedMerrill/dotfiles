#!/usr/bin/env bash
# Inline custom JS files into a QSF's questions, following a manifest.
#   inline-js.sh <manifest.json> <js-root> <in.qsf> <out.qsf>
# Manifest paths are relative to <js-root>. <in> and <out> may be the same
# file. See references/programming.md for the manifest format.
set -euo pipefail

[[ $# -eq 4 ]] || { echo "usage: $0 <manifest.json> <js-root> <in.qsf> <out.qsf>" >&2; exit 2; }
here="$(cd "$(dirname "$0")" && pwd)"
manifest="$1" root="$2"
files="$(mktemp)"
tmp="$(mktemp)"
trap 'rm -f "$files" "$tmp"' EXIT

# {path: file contents} for every file the manifest names
jq -r '.[].file' "$manifest" | sort -u | while read -r f; do
  jq -Rs --arg f "$f" '{($f): .}' "$root/$f"
done | jq -s add >"$files"

jq --slurpfile manifest "$manifest" --slurpfile files "$files" \
  -f "$here/inline-js.jq" "$3" >"$tmp"
chmod 644 "$tmp" # mktemp makes files 600
mv "$tmp" "$4"
