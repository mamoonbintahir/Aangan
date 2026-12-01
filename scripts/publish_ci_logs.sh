#!/usr/bin/env bash
# Pushes CI logs to the branch ci-logs/<job> so results can be read without
# access to the Actions UI. That branch holds only logs; it is overwritten
# on every run and never merged.
set -u
JOB="$1"
TOKEN="$2"
OUT=$(mktemp -d)
cp ci-*.log "$OUT/" 2>/dev/null || true
cd "$OUT" || exit 0
{
  echo "sha=${GITHUB_SHA:-}"
  echo "ref=${GITHUB_REF:-}"
  echo "run=${GITHUB_RUN_ID:-}"
  echo "date=$(date -u +%FT%TZ)"
} > meta.txt
git init -q
git checkout -q -b "ci-logs/$JOB"
git add .
git -c user.name="aangan-ci" -c user.email="ci@aangan.invalid" commit -q -m "CI logs for ${GITHUB_SHA:-unknown}"
git push -q -f "https://x-access-token:${TOKEN}@github.com/${GITHUB_REPOSITORY}.git" "ci-logs/$JOB" || echo "log publish failed"
