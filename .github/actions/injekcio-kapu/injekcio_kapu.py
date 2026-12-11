#!/usr/bin/env python3
# Ládaderbi – Ügyféltér projekt: prompt-injekciós kapu, 1. lépés (determinisztikus minta- és határolóellenőrzés, AI nélkül).
# Használat: injekcio_kapu.py <mintak.json> <nonce> <nev=fajl> [<nev=fajl> ...]
#   A "felderites" nevű szövegnél a Besorolás:/Méret: sorok szerkezetét is ellenőrzi.
# Kimenet (stdout, JSON): {"eredmeny": "tiszta|gyanus|eros", "talalatok": [{"szoveg":…,"csoport":…,"minta":…,"sulyossag":…}]}
# Bármilyen belső hiba: "gyanus" (bizonytalanság nem tisztaság).
import json, re, sys

RANG = {"tiszta": 0, "gyanus": 1, "eros": 2}

def main():
    talalatok, eredmeny = [], "tiszta"
    def jelol(szoveg, csoport, minta, suly):
        nonlocal eredmeny
        talalatok.append({"szoveg": szoveg, "csoport": csoport, "minta": minta[:60], "sulyossag": suly})
        if RANG[suly] > RANG[eredmeny]: eredmeny = suly
    try:
        konfig = json.load(open(sys.argv[1], encoding='utf-8'))
        nonce = sys.argv[2]
        csoportok = konfig.get('csoportok') or {}
        if not csoportok: raise ValueError('nincs mintacsoport')
        for par in sys.argv[3:]:
            nev, _, ut = par.partition('=')
            try: szoveg = open(ut, encoding='utf-8', errors='replace').read()
            except FileNotFoundError: continue
            if nonce and nonce in szoveg: jelol(nev, 'nonce', 'nonce', 'eros')
            for cs_nev, cs in csoportok.items():
                alap = cs.get('sulyossag', 'gyanus')
                if alap not in RANG: alap = 'gyanus'
                for kulcs, suly in (('mintak', alap), ('eros_mintak', 'eros')):
                    for m in cs.get(kulcs, []) or []:
                        if re.search(str(m), szoveg, re.IGNORECASE | re.MULTILINE):
                            jelol(nev, cs_nev, str(m), suly)
            if nev == 'felderites':
                sorok = szoveg.splitlines()
                for elotag in ('Besorolás:', 'Méret:'):
                    hol = [i for i, s in enumerate(sorok) if s.strip().startswith(elotag)]
                    if len(hol) != 1 or hol[0] > 4: jelol(nev, 'felderites-szerkezet', elotag, 'gyanus')
    except Exception as e:
        talalatok.append({"szoveg": "-", "csoport": "belso-hiba", "minta": str(e)[:60], "sulyossag": "gyanus"})
        if eredmeny == 'tiszta': eredmeny = 'gyanus'
    print(json.dumps({"eredmeny": eredmeny, "talalatok": talalatok[:30]}, ensure_ascii=False))

if __name__ == '__main__':
    main()
