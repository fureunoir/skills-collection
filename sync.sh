#!/bin/sh
# Pull every upstream from sources.txt into plugins/<name>/ and regenerate .claude-plugin/marketplace.json.
# Usage: ./sync.sh [name]    then: git diff, commit, push. claude.ai syncs the marketplace from the repo.
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
[ -z "${1:-}" ] || grep -q "^$1[[:space:]]" sources.txt || { echo "unknown plugin: $1" >&2; exit 1; }
names=$(grep -v '^\s*#' sources.txt | awk 'NF {print $1}')

grep -v '^\s*#' sources.txt | while read -r name repo path; do
  [ -z "$name" ] && continue
  [ -n "${1:-}" ] && [ "$1" != "$name" ] && continue
  if [ "$repo" != - ]; then
    [ -d "$tmp/$repo" ] || git clone -q --depth 1 "https://github.com/$repo" "$tmp/$repo"
    src="$tmp/$repo/$path"
    [ -d "$src" ] || { echo "$name: $repo/$path not found upstream" >&2; exit 1; }
    # A plugin is copied as is; a bare skill folder is wrapped as plugins/<name>/skills/<name>/.
    if [ -f "$src/.claude-plugin/plugin.json" ]; then dst="plugins/$name"; else dst="plugins/$name/skills/$name"; fi
    mkdir -p "$dst"
    rsync -a --delete --exclude .git "$src/" "$dst/"
  fi
  [ -d "plugins/$name" ] || { echo "$name: plugins/$name missing" >&2; exit 1; }
  echo "$name ok"
done

mkdir -p .claude-plugin
printf '%s\n' $names | jq -R '{name: ., source: ("./plugins/" + .)}' |
  jq -s '{name: "claude-skills-collection", description: "Skills and plugins I use in Claude, synced from their upstream repos", owner: {name: "fureunoir"}, plugins: .}' > .claude-plugin/marketplace.json
