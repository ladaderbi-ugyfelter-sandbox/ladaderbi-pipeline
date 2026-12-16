#!/usr/bin/env bash
# Mérési sor írása az igény issue-jára (v0.5.2). Lásd: action.yml. Hiba esetén csak figyelmeztet (exit 0).
set -uo pipefail
figy() { echo "::warning::Mérés: $1"; exit 0; }
[[ "$ISSUE" =~ ^[0-9]+$ ]] || figy "érvénytelen issue"
# shellcheck disable=SC2153  # a REKORD az action.yml env-jéből jön
jq -e 'type == "object" and (.tipus | IN("ugynok", "kapu", "atnezes", "dontes"))' <<< "$REKORD" >/dev/null 2>&1 || figy "érvénytelen rekord"

# Költség ügynökfutásnál: BECSLÉS = futásidő (perc) × a modellszint percdíja a projekt .pipeline/meres.yml-jéből.
koltseg=null
if jq -e '.tipus == "ugynok"' <<< "$REKORD" >/dev/null; then
  ido=$(jq -r '.ido_ms // 0' <<< "$REKORD"); szint=$(jq -r '.szint // ""' <<< "$REKORD")
  [[ "$ido" =~ ^[0-9]+$ ]] || ido=0
  beall=$(gh api -H "Accept: application/vnd.github.raw" "repos/$GITHUB_REPOSITORY/contents/.pipeline/meres.yml" 2>/dev/null || true)
  dij=""
  if [ -n "$beall" ] && [[ "$szint" =~ ^[a-z0-9_-]+$ ]]; then
    dij=$(yq -r ".koltseg_becsles.usd_percenkent.\"$szint\" // \"\"" <<< "$beall" 2>/dev/null || true)
  fi
  if [[ "$dij" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
    koltseg=$(jq -cn --argjson ido "$ido" --argjson dij "$dij" \
      '{forras: "becsles", usd: ((($ido / 60000) * $dij * 10000 | round) / 10000), alap: "futásidő × szint percdíja (.pipeline/meres.yml)"}')
  else
    koltseg='{"forras":"nincs","alap":"nincs becslési díj ehhez a szinthez (.pipeline/meres.yml)"}'
  fi
fi

rekord=$(jq -c --arg i "$ISSUE" --arg t "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --arg f "$GITHUB_RUN_ID" --arg a "$GITHUB_RUN_ATTEMPT" \
  --arg w "$GITHUB_WORKFLOW" --argjson k "$koltseg" '
  . + {v: 1, igeny: ($i | tonumber), ido: $t, futas: {id: $f, probalkozas: $a, workflow: $w}}
    + (if $k == null then {} else {koltseg: $k} end)
  | walk(if type == "string" then gsub("<!--|-->"; "") else . end)' <<< "$REKORD") || figy "a rekord nem állítható össze"

sor="${SZOVEG:-$(jq -r .tipus <<< "$rekord")}"
if jq -e '.koltseg.forras == "becsles"' <<< "$rekord" >/dev/null; then
  sor="$sor · becsült költség: $(jq -r '.koltseg.usd' <<< "$rekord") USD"
fi
body=$(printf '_Mérés_ · %s\n<!-- meres %s -->' "$(tr -d '\r\n' <<< "$sor" | sed 's/<!--//g; s/-->//g' | head -c 300)" "$rekord")
gh api "repos/$GITHUB_REPOSITORY/issues/$ISSUE/comments" -f body="$body" >/dev/null || figy "a komment nem írható"
echo "Mérés rögzítve (#$ISSUE): $rekord"
