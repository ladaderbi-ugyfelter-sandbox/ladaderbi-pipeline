#!/usr/bin/env bash
# Élő Slack-állapotkártya (v0.3; v0.4: előnézet / átvétel / kiadás állapotai): igényenként egy fő üzenet a közös csatornában + mérföldkövek a szálában.
# Jelölő az issue-n: <!-- slack-kartya {"channel":"C…","ts":"…"} -->. Fail-soft: minden hiba csak figyelmeztetés.
# Env: GH_TOKEN, GH_REPO, SLACK_TOKEN, CSATORNA, MEGJ, MERFOLDKO, PR_URL, ELONEZET_URL; VESZFEK a hívó job env-jéből (composite actionben nincs vars)
set -uo pipefail
issue="$1"; uj="$2"
[ -n "${SLACK_TOKEN:-}" ] && [[ "${CSATORNA:-}" =~ ^[CDGU][A-Z0-9]+$ ]] || exit 0
[ "${VESZFEK:-}" != "true" ] || exit 0
slack() { curl -sS --max-time 20 "https://slack.com/api/$1" -H "Authorization: Bearer $SLACK_TOKEN" -H "Content-Type: application/json; charset=utf-8" --data @-; }
# v0.5: jelölőt (slack-kartya, jovahagyas) csak Bot szerzőjű kommentből olvasunk
alap=$(gh issue view "$issue" --json title,labels,url) || exit 1
komm=$(gh api "repos/$GH_REPO/issues/$issue/comments?per_page=100" --paginate --jq '.[] | select(.user.type == "Bot") | {body}') || exit 1
adat=$(printf '%s\n%s\n' "$alap" "$komm" | jq -s '.[0] + {comments: .[1:]}') || exit 1
cim=$(jq -r '.title' <<< "$adat" | tr -d '\r\n' | head -c 120)
url=$(jq -r '.url' <<< "$adat")
cimkek=$(jq -r '[.labels[].name] | join(" ")' <<< "$adat")
tipus=$(jq -r '[.labels[].name | select(startswith("tipus:")) | sub("tipus:";"")] | first // "uj-funkcio"' <<< "$adat")
kiadas=$(jq -r 'if ([.labels[].name] | index("kiadas:azonnali")) then "azonnali" else "napi" end' <<< "$adat")
var=$(jq -r '[.labels[].name | select(startswith("var:")) | sub("var:";"")] | first // ""' <<< "$adat")
vedett=$(jq -r 'if ([.labels[].name] | index("kockazat:vedett")) then " · :warning: védett terület" else "" end' <<< "$adat")
blokk=$(jq -r 'if ([.labels[].name] | index("kiadas:blokkolt")) then " · :no_entry: kiadás blokkolva" else "" end' <<< "$adat")
jelolo=$(jq -r '[.comments[].body | capture("<!-- slack-kartya (?<j>\\{[^}]*\\}) -->").j] | last // ""' <<< "$adat")
kire="–"
if [ -n "$var" ]; then
  jo=$(jq -r --arg l "$var" '[.comments[].body | capture("<!-- jovahagyas (?<j>\\{.*\\}) -->").j | fromjson? | select(.lepes == $l) | .jovahagyo] | last // ""' <<< "$adat")
  if [[ "$jo" == C* ]]; then kire="<#$jo> (\`$var\`)"; elif [ -n "$jo" ]; then kire="$(tr ',' '\n' <<< "$jo" | sed 's/.*/<@&>/' | paste -sd, - | sed 's/,/, /g') (\`$var\`)"; else kire="\`$var\`"; fi
fi
[ -n "$PR_URL" ] || PR_URL=$(gh pr list --head "lada/i$issue" --state all --json url --jq '.[0].url // ""' 2>/dev/null || true)
linkek="<$url|Issue>"; [ -n "$PR_URL" ] && linkek+=" · <$PR_URL|PR>"; [ -n "$ELONEZET_URL" ] && linkek+=" · <$ELONEZET_URL|Előnézet>"
ido=$(TZ=Europe/Budapest date '+%Y-%m-%d %H:%M')
case "$uj" in kesz|eles) ikon=":white_check_mark:";; emberhez|visszadobva|stop|atvetel-visszadobva) ikon=":red_circle:";; jovahagyasra-var|kerdesre-var|atvetelre-var|kiadasra-var) ikon=":hourglass_flowing_sand:";; elonezeten) ikon=":eyes:";; *) ikon=":large_blue_circle:";; esac
szoveg="$ikon *<$url|#$issue · $cim>*
*Állapot:* \`allapot:$uj\` · *Típus:* $tipus · *Kiadás:* $kiadas$vedett$blokk
*Kire vár:* $kire
$linkek
_Frissítve: $ido (Budapest)_"
torzs() { jq -n --arg t "$szoveg" --arg n "#$issue · $uj" '{text:$n, blocks:[{type:"section", text:{type:"mrkdwn", text:$t}}]}'; }
ch=""; ts=""
if [ -n "$jelolo" ]; then
  ch=$(jq -r .channel <<< "$jelolo"); ts=$(jq -r .ts <<< "$jelolo")
  v=$(torzs | jq --arg c "$ch" --arg t "$ts" '. + {channel:$c, ts:$t}' | slack chat.update)
  [ "$(jq -r .ok <<< "$v")" = "true" ] || { echo "::warning::chat.update: $(jq -r .error <<< "$v")"; ch=""; ts=""; }
fi
if [ -z "$ts" ]; then
  v=$(torzs | jq --arg c "$CSATORNA" '. + {channel:$c}' | slack chat.postMessage)
  [ "$(jq -r .ok <<< "$v")" = "true" ] || { echo "::warning::chat.postMessage: $(jq -r .error <<< "$v")"; exit 1; }
  ch=$(jq -r .channel <<< "$v"); ts=$(jq -r .ts <<< "$v")
  gh issue comment "$issue" --body "Élő Slack-állapotkártya létrehozva.
<!-- slack-kartya $(jq -cn --arg c "$ch" --arg t "$ts" '{channel:$c, ts:$t}') -->" >/dev/null || true
fi
m="${MERFOLDKO:-$MEGJ}"
if [ -n "$m" ]; then
  jq -n --arg c "$ch" --arg t "$ts" --arg x "\`allapot:$uj\` – ${m:0:2500}" '{channel:$c, thread_ts:$t, text:$x}' | slack chat.postMessage > /dev/null || true
fi
exit 0
