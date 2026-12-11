#!/usr/bin/env bash
# Az ORG_PLACEHOLDER jelölő cseréje a kísérleti GitHub-szervezet nevére, a repó összes szöveges fájljában.
# Használat: ./scripts/beallit-org.sh <szervezet>
set -euo pipefail
org="${1:?Add meg a GitHub-szervezet nevét}"
[[ "$org" =~ ^[A-Za-z0-9][A-Za-z0-9-]{0,38}$ ]] || { echo "Érvénytelen szervezetnév: $org" >&2; exit 2; }
cd "$(dirname "$0")/.."
fajlok=$(grep -rlI --exclude-dir=.git --exclude=beallit-org.sh 'ORG_PLACEHOLDER' . || true)
[ -n "$fajlok" ] || { echo "Nincs ORG_PLACEHOLDER (már be van állítva?)"; exit 0; }
while IFS= read -r f; do sed -i.bak "s/ORG_PLACEHOLDER/${org}/g" "$f" && rm -f "$f.bak"; echo "átírva: $f"; done <<< "$fajlok"
