#!/usr/bin/env bash
set -euo pipefail

# One reviewed default for local builds, PRs, pushes and blank dispatches.
ref=${1:-$(awk -F= '/^ARG UPSTREAM_REF=/{print $2}' Dockerfile)}
case "$ref" in
  refs/tags/*) ref=${ref#refs/tags/}; source=refs/tags/$ref ;;
  refs/heads/*) source=$ref ;;
  refs/*) echo 'Expected an upstream tag or branch' >&2; exit 1 ;;
  */*) ref=refs/heads/$ref; source=$ref ;;
  *) source=refs/tags/$ref ;;
esac
if ! [[ $ref =~ ^[a-zA-Z0-9_][a-zA-Z0-9_./-]*$ ]] || ! git check-ref-format "$source"; then
  echo 'Invalid upstream ref' >&2
  exit 1
fi
commit=$(gh api "repos/treyturner/plexamp-tui/commits/$source" --jq .sha)
[[ $commit =~ ^[a-f0-9]{40}$ ]] || { echo 'Expected an upstream commit' >&2; exit 1; }
printf 'ref=%s\ncommit=%s\nattempt=%s\n' "$ref" "$commit" "$GITHUB_RUN_ATTEMPT" >> "$GITHUB_OUTPUT"
