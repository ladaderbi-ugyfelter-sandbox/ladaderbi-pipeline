#!/usr/bin/env python3
"""Mért AI-költség kitöltése a mérési sorokba (v0.5.2). Lásd: action.yml. Hiba esetén csak figyelmeztet (exit 0)."""
import base64
import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request

API = "https://api.cursor.com/teams/filtered-usage-events"
JEL = re.compile(r"<!-- meres (\{.*?\}) -->", re.S)
KESLELTETES_MS = 2 * 3600 * 1000  # az admin API adatai óránként összesítve érkeznek: csak a 2 óránál régebbi futásokat töltjük


def figy(uzenet):
    print("::warning::Mért költség: " + uzenet)
    sys.exit(0)


def gh(*args):
    return subprocess.run(["gh", "api", *args], capture_output=True, text=True, check=True).stdout


def main():
    kulcs = os.environ.get("ADMIN_KULCS", "")
    if not kulcs:
        print("Nincs CURSOR_ADMIN_API_KEY: a költség becsült marad (no-op).")
        return
    if time.gmtime().tm_min >= 15:
        print("Óránként egyszer kérdezünk le (az óra első negyedében).")
        return
    repo = os.environ["GITHUB_REPOSITORY"]
    most = int(time.time() * 1000)
    tol = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(time.time() - 7 * 86400))
    try:
        sorok = gh(f"repos/{repo}/issues/comments?since={tol}&per_page=100", "--paginate", "--jq",
                   '.[] | select(.user.type == "Bot") | select(.body | contains("<!-- meres ")) | {id, body}')
    except subprocess.CalledProcessError:
        figy("a kommentek nem olvashatók")
    jeloltek = []
    for sor in sorok.splitlines():
        k = json.loads(sor)
        m = JEL.search(k["body"])
        if not m:
            continue
        try:
            r = json.loads(m.group(1))
        except ValueError:
            continue
        if r.get("tipus") != "ugynok" or (r.get("koltseg") or {}).get("forras") == "mert":
            continue
        if not r.get("session_id") or not isinstance(r.get("kezdes_ms"), int) or not isinstance(r.get("vege_ms"), int):
            continue
        if most - r["vege_ms"] < KESLELTETES_MS:
            continue
        jeloltek.append((k, m, r))
    if not jeloltek:
        print("Nincs kitöltendő mérési sor.")
        return

    kezd = min(r["kezdes_ms"] for _, _, r in jeloltek) - 5 * 60 * 1000
    vege = max(r["vege_ms"] for _, _, r in jeloltek) + 5 * 60 * 1000
    auth = "Basic " + base64.b64encode((kulcs + ":").encode()).decode()
    esemenyek = {}
    for oldal in range(1, 51):
        torzs = json.dumps({"startDate": kezd, "endDate": vege, "page": oldal, "pageSize": 1000}).encode()
        req = urllib.request.Request(API, data=torzs, method="POST",
                                     headers={"Authorization": auth, "Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=60) as v:
                adat = json.load(v)
        except (urllib.error.URLError, ValueError) as e:
            figy(f"a Cursor admin API nem válaszolt használhatóan ({getattr(e, 'code', type(e).__name__)})")
        for e in adat.get("usageEvents") or []:
            if e.get("conversationId"):
                esemenyek.setdefault(e["conversationId"], []).append(e)
        if not (adat.get("pagination") or {}).get("hasNextPage"):
            break
        time.sleep(1.1)  # 60 kérés/perc csapatonként

    kitoltve = 0
    for k, m, r in jeloltek:
        lista = esemenyek.get(r["session_id"])
        if not lista:
            continue
        cent = round(sum(float(e.get("chargedCents") or 0) for e in lista), 4)
        token = int(sum(sum(float((e.get("tokenUsage") or {}).get(t) or 0)
                            for t in ("inputTokens", "outputTokens", "cacheWriteTokens", "cacheReadTokens")) for e in lista))
        becsult = (r.get("koltseg") or {}).get("usd")
        r["koltseg"] = {"forras": "mert", "cent": cent, "usd": round(cent / 100, 4), "token": token, "esemeny": len(lista),
                        "becsult_usd": becsult, "alap": "Cursor admin API, filtered-usage-events (conversationId = session_id)"}
        uj = json.dumps(r, ensure_ascii=False, separators=(",", ":")).replace("<!--", "").replace("-->", "")
        eleje = re.sub(r"becsült költség: [0-9.]+ USD", f"mért költség: {r['koltseg']['usd']} USD", k["body"][:m.start()])
        body = eleje + "<!-- meres " + uj + " -->" + k["body"][m.end():]
        try:
            gh("-X", "PATCH", f"repos/{repo}/issues/comments/{k['id']}", "-f", "body=" + body)
            kitoltve += 1
        except subprocess.CalledProcessError:
            print(f"::warning::Mért költség: a(z) {k['id']} komment nem frissíthető")
    print(f"Mért költség kitöltve: {kitoltve} / {len(jeloltek)} sor.")


main()
