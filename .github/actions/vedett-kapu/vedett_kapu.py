#!/usr/bin/env python3
# Ládaderbi – Ügyféltér projekt: védett területek gépi kapuja (AI nélkül, determinisztikus).
# Használat: vedett_kapu.py <konfig.json> <fajllista.txt> [<src-diff.patch>]
# Kimenet (stdout, JSON): {"vedett": bool, "kategoriak": [...], "fajlok": [...], "hiba": "..."}
# Zárt irányba hibázik: hibás konfiguráció vagy bemenet esetén vedett=true.
import json, re, sys

def glob_re(minta):
    # ** = bármi (perjelet is), * = bármi perjel nélkül, ? = egy karakter; a "**/" előtag a gyökérre is illeszkedik
    i, ki = 0, ''
    while i < len(minta):
        if minta.startswith('**/', i): ki += '(?:.*/)?'; i += 3
        elif minta.startswith('**', i): ki += '.*'; i += 2
        elif minta[i] == '*': ki += '[^/]*'; i += 1
        elif minta[i] == '?': ki += '[^/]'; i += 1
        else: ki += re.escape(minta[i]); i += 1
    return re.compile('^' + ki + '$')

def main():
    eredmeny = {"vedett": False, "kategoriak": [], "fajlok": [], "hiba": ""}
    try:
        konfig = json.load(open(sys.argv[1], encoding='utf-8'))
        kat = konfig.get('kategoriak')
        if not isinstance(kat, dict) or not kat: raise ValueError('nincs kategória')
        fajlok = [s.strip() for s in open(sys.argv[2], encoding='utf-8') if s.strip()]
        diff = open(sys.argv[3], encoding='utf-8', errors='replace').read() if len(sys.argv) > 3 else ''
        sorok = [s[1:] for s in diff.splitlines() if (s.startswith('+') or s.startswith('-')) and not s.startswith(('+++', '---'))]
        talalt = {}
        for nev, k in kat.items():
            for m in (k or {}).get('utvonalak', []) or []:
                r = glob_re(str(m))
                for f in fajlok:
                    if r.match(f): talalt.setdefault(nev, set()).add(f)
            for m in (k or {}).get('tartalom', []) or []:
                r = re.compile(str(m))
                if any(r.search(s) for s in sorok): talalt.setdefault(nev, set()).add('src/ (tartalom: %s)' % m)
        if talalt:
            eredmeny.update(vedett=True, kategoriak=sorted(talalt), fajlok=sorted({f for v in talalt.values() for f in v}))
    except Exception as e:  # zárt irányba hibázik
        eredmeny.update(vedett=True, kategoriak=['konfig-hiba'], hiba=str(e)[:300])
    print(json.dumps(eredmeny, ensure_ascii=False))

if __name__ == '__main__':
    main()
