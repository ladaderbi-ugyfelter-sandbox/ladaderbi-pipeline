#!/usr/bin/env bash
# Az igény állapotának átírása a GitHub issue "allapot:*" labelein.
# Használat: GH_TOKEN=... ./allapot.sh <issue-szám> <új-állapot> ["megjegyzés"]
# Az igény állapotának egyetlen forrása az issue allapot: labelje; mindig pontosan egy lehet rajta.
# A hívó workflow `concurrency: igeny-<szám>` csoportban fut, így nincs versengő írás.
set -euo pipefail
issue="${1:?issue szám kell}"; uj="${2:?új állapot kell}"; megj="${3:-}"
[[ "$issue" =~ ^[0-9]+$ ]] || { echo "érvénytelen issue szám" >&2; exit 2; }
[[ "$uj" =~ ^[a-z0-9-]+$ ]] || { echo "érvénytelen állapotnév" >&2; exit 2; }
regi=$(gh issue view "$issue" --json labels --jq '.labels[].name | select(startswith("allapot:"))')
args=(--add-label "allapot:${uj}")
while IFS= read -r l; do
  [ -n "$l" ] && [ "$l" != "allapot:${uj}" ] && args+=(--remove-label "$l")
done <<< "$regi"
gh issue edit "$issue" "${args[@]}"
[ -n "$megj" ] && gh issue comment "$issue" --body "**Állapot: ${uj}.** ${megj}"
echo "#${issue} -> ${uj}"
