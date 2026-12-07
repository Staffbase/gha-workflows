#!/bin/bash
# Checks whether prod still runs on the current base image and names the next rebuild tag.
# Rebuilds of release vX are plain git tags vX-r1, vX-r2, ... like Chainguard's epochs.
# Usage: security-rebuild-check.sh <image> [dockerfile], e.g. europe-docker.pkg.dev/staffbase-artifacts/images/sb-images/<repository_name>
set -euo pipefail

image="$1"
dockerfile="${2:-Dockerfile}"
repo="$GITHUB_REPOSITORY"
output="${GITHUB_OUTPUT:-/dev/stdout}"
summary="${GITHUB_STEP_SUMMARY:-/dev/stdout}"

release=$(gh release list --repo "$repo" --limit 100 --exclude-drafts --exclude-pre-releases \
  --json tagName --jq '[.[] | select(.tagName | startswith("v"))][0].tagName // empty')
[[ -n "$release" ]] || { echo "::error::No published v* release in $repo."; exit 1; }
sha=$(gh api "repos/$repo/commits/$release" --jq .sha)
epoch=$(gh api "repos/$repo/git/matching-refs/tags/$release-r" \
  --jq '[.[].ref | capture("-r(?<n>[0-9]+)$").n | tonumber] | max // 0')
current="$release"
[[ "$epoch" -gt 0 ]] && current="$release-r$epoch"
# Tagging again over a failed or running build would add a new tag every day.
prod=$(docker buildx imagetools inspect "$image:${current#v}" --format '{{json .Image}}') \
  || { echo "::error::$image:${current#v} is not published. Fix its build or delete tag $current."; exit 1; }

base=$(gh api "repos/$repo/contents/$dockerfile?ref=$sha" -H "Accept: application/vnd.github.raw" \
  | awk 'toupper($1) == "FROM" {i = 2; while ($i ~ /^--/) i++; ref = $i} END{print ref}')

# The OCI base.digest label is inherited from Chainguard, so compare the base layers instead.
# .Image is one config for a single-platform image and a map keyed by platform for a multi-arch one.
changed=$(docker buildx imagetools inspect "$base" --format '{{json .Image}}' | jq --argjson prod "$prod" '
  def configs: if has("rootfs") then {([.os, .architecture, .variant // empty] | join("/")): .} else . end;
  configs as $base
  | [$prod | configs | to_entries[]
      | (($base[.key] // $base[.key | split("/")[:2] | join("/")]).rootfs.diff_ids
          // error("no base layers for \(.key)")) as $b
      | .value.rootfs.diff_ids[:($b | length)] != $b]
  | any')

next="$release-r$((epoch + 1))"
printf 'tag=%s\nsha=%s\nchanged=%s\n' "$next" "$sha" "$changed" >> "$output"
if [[ "$changed" = true ]]; then
  echo "Base \`$base\` changed since $current, tagging $next on \`$sha\`." >> "$summary"
else
  echo "Skipped: base \`$base\` of $current is unchanged." >> "$summary"
fi
