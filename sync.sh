#!/bin/sh
# Pull every upstream from sources.txt into plugins/<name>/ and regenerate .claude-plugin/marketplace.json.
# Usage: ./sync.sh [--ipba] [name]    then: git diff, commit, push. claude.ai syncs the marketplace from the repo.
# --ipba (ignore present but abandoned): a plugin whose upstream is gone keeps the copy we already have.
set -eu
cd "$(dirname "$0")"
ipba=
[ "${1:-}" = --ipba ] && { ipba=1; shift; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
[ -z "${1:-}" ] || grep -q "^$1[[:space:]]" sources.txt || { echo "unknown plugin: $1" >&2; exit 1; }
names=$(grep -v '^\s*#' sources.txt | awk 'NF {print $1}')

grep -v '^\s*#' sources.txt | while read -r name repo path; do
  [ -z "$name" ] && continue
  [ -n "${1:-}" ] && [ "$1" != "$name" ] && continue
  if [ "$repo" != - ]; then
    [ -d "$tmp/$repo" ] || GIT_TERMINAL_PROMPT=0 git clone -q --depth 1 "https://github.com/$repo" "$tmp/$repo" || true
    src="$tmp/$repo/$path"
    if [ ! -d "$src" ]; then
      [ -n "$ipba" ] && [ -d "plugins/$name" ] || { echo "$name: $repo/$path not found upstream" >&2; exit 1; }
      echo "$name: $repo is gone upstream, kept as it is" >&2
      continue
    fi
    # A plugin is copied as is; a bare skill folder is wrapped as plugins/<name>/skills/<name>/.
    if [ -f "$src/.claude-plugin/plugin.json" ]; then dst="plugins/$name"; else dst="plugins/$name/skills/$name"; fi
    mkdir -p "$dst"
    rsync -a --delete --exclude .git "$src/" "$dst/"
  fi
  [ -d "plugins/$name" ] || { echo "$name: plugins/$name missing" >&2; exit 1; }
  # Wrapped skills get a generated plugin.json: claude.ai skips plugins without one.
  if [ -f "plugins/$name/skills/$name/SKILL.md" ] && [ "${dst:-}" != "plugins/$name" ]; then
    python3 -I - "plugins/$name" "$name" "$repo" <<'PY'
import json, pathlib, sys, yaml
root, name, repo = pathlib.Path(sys.argv[1]), sys.argv[2], sys.argv[3]
meta = yaml.safe_load((root / "skills" / name / "SKILL.md").read_text().split("---", 2)[1])
desc = " ".join(meta["description"].split())
if len(desc) > 500:  # claude.ai rejects longer plugin descriptions
    desc = desc[:499].rsplit(" ", 1)[0] + "…"
manifest = {
    "name": name,
    "description": desc,
    "author": {"name": repo.split("/")[0] if repo != "-" else "fureunoir"},
}
if repo != "-":
    manifest["homepage"] = f"https://github.com/{repo}"
(root / ".claude-plugin").mkdir(exist_ok=True)
(root / ".claude-plugin" / "plugin.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n")
PY
  fi
  dst=
  echo "$name ok"
done

mkdir -p .claude-plugin
for n in $names; do
  jq --arg n "$n" '{name: $n, source: ("./plugins/" + $n), description}' "plugins/$n/.claude-plugin/plugin.json"
done | jq -s '{name: "skills-collection", description: "Skills and plugins I use in Claude, synced from their upstream repos", owner: {name: "fureunoir"}, metadata: {version: "1.0.0"}, plugins: .}' > .claude-plugin/marketplace.json

# Antigravity loads skills from the paths in ~/.gemini/config/skills.json (each scanned one level deep):
# plugins/ catches a SKILL.md at a plugin root, plugins/*/skills the rest.
if [ -d ~/.gemini/config ]; then
  { echo "$PWD/plugins"; ls -d "$PWD"/plugins/*/skills; } | jq -R '{path: .}' | jq -s '{entries: .}' > ~/.gemini/config/skills.json
fi
