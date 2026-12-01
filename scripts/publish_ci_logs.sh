#!/usr/bin/env bash
# Makes CI results readable without the Actions UI:
#  1) pushes all ci-*.log files to a new branch ci-logs-<job>-<sha7>
#  2) emits the tail of each log as a check-run annotation
# Log branches hold only logs and are never merged; delete them any time.
set -u
JOB="$1"
TOKEN="$2"
SHA="${GITHUB_SHA:-unknown}"
BRANCH="ci-logs-${JOB}-${SHA:0:7}"

for f in ci-*.log; do
  [ -f "$f" ] || continue
  # %, CR and LF must be escaped in workflow commands.
  tail -c 3500 "$f" | sed -e 's/%/%25/g' -e 's/\r/%0D/g' | awk 'BEGIN{ORS="%0A"} {print}' > /tmp/annot.txt
  echo "::notice title=${JOB}:${f}::$(cat /tmp/annot.txt)"
done

OUT=$(mktemp -d)
cp ci-*.log "$OUT/" 2>/dev/null || true
cd "$OUT" || exit 0
printf 'sha=%s\nref=%s\nrun=%s\ndate=%s\n' "$SHA" "${GITHUB_REF:-}" "${GITHUB_RUN_ID:-}" "$(date -u +%FT%TZ)" > meta.txt
git init -q
git checkout -q -b "$BRANCH"
git add .
git -c user.name="aangan-ci" -c user.email="ci@aangan.invalid" commit -q -m "CI logs for ${SHA}"
git push -q "https://x-access-token:${TOKEN}@github.com/${GITHUB_REPOSITORY}.git" "$BRANCH" 2>&1 | tail -2 || true
