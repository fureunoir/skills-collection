#!/bin/sh
# Pull every upstream skill from sources.txt into skills/<name>/ and zip each into dist/<name>.zip.
# Usage: ./sync.sh [name]    then: git diff, commit, upload changed zips to claude.ai.
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p dist skills
[ -z "${1:-}" ] || grep -q "^$1[[:space:]]" sources.txt || { echo "unknown skill: $1" >&2; exit 1; }

grep -v '^\s*#' sources.txt | while read -r name repo path; do
  [ -z "$name" ] && continue
  [ -n "${1:-}" ] && [ "$1" != "$name" ] && continue
  if [ "$repo" != - ]; then
    [ -d "$tmp/$repo" ] || git clone -q --depth 1 "https://github.com/$repo" "$tmp/$repo"
    [ -d "$tmp/$repo/$path" ] || { echo "$name: $repo/$path not found upstream" >&2; exit 1; }
    rsync -a --delete --exclude .git "$tmp/$repo/$path/" "skills/$name/"
  fi
  [ -d "skills/$name" ] || { echo "$name: skills/$name missing" >&2; exit 1; }
  rm -f "dist/$name.zip"
  (cd skills && zip -qr "../dist/$name.zip" "$name" -x '*/.git/*')
  echo "$name ok"
done
