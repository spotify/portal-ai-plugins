#!/bin/bash
set -euo pipefail

git ls-files -z '*.json' | while IFS= read -r -d '' file; do
  if ! jq -es 'length == 1' "$file" >/dev/null; then
    echo "Expected one JSON document in $file" >&2
    exit 1
  fi
done

version=$(jq -er '.version | strings | select(length > 0)' package.json)
check() {
  if ! jq -e --arg version "$version" "$2" "$1" >/dev/null; then
    echo "$1 failed the check $2" >&2
    exit 1
  fi
}

check package.json '.name == "portal" and .private == true and .pi.skills == ["./skills"]'
for file in .claude-plugin/plugin.json .codex-plugin/plugin.json .cursor-plugin/plugin.json; do
  check "$file" '.name == "portal" and .version == $version'
  # Cursor discovers the standard skills directory without an override.
  if [ "$file" = .cursor-plugin/plugin.json ] && ! jq -e 'has("skills")' "$file" >/dev/null; then
    continue
  fi
  check "$file" '.skills | rtrimstr("/") == "./skills"'
done
for file in .claude-plugin/marketplace.json .cursor-plugin/marketplace.json; do
  check "$file" 'any(.plugins[]; .name == "portal" and .version == $version and .source.url == "https://github.com/spotify/portal-ai-plugins.git")'
done

for logo in "$(jq -er .logo .cursor-plugin/plugin.json)" \
            "$(jq -er .interface.logo .codex-plugin/plugin.json)" \
            "$(jq -er .interface.logoDark .codex-plugin/plugin.json)"; do
  if [[ ! -f "$logo" || "${logo#./}" != assets/* || "$logo" == */../* ]]; then
    echo "Missing plugin logo: $logo" >&2
    exit 1
  fi
done
