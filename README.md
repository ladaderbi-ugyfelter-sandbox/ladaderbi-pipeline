# ladaderbi-pipeline

A **Ládaderbi – Ügyféltér projekt** saját fejlesztésű AI-ügynök pipeline-jának verziózott motorja (kísérleti MVP, `v0.1`).

A projekt-repók vékony hívó workflow-kkal, verzióhoz (taghez) kötve használják:
`uses: ladaderbi-ugyfelter-sandbox/ladaderbi-pipeline/.github/workflows/<név>.yml@v0.1`.

## Tartalom

| Fájl | Feladat |
|---|---|
| `.github/workflows/igeny-beerkezett.yml` | Igény → bemenet, vészfék, STOP → gépi spec-kapu → felderítő ügynök → jóváhagyáskérés Slacken → vége |
| `.github/workflows/jovahagyas-megerkezett.yml` | Slack-válasz → elfogad: `allapot:spec-elfogadva` · visszadob: `allapot:visszadobva` · megjegyzés: felderítő újra + új jóváhagyáskérés |
| `.github/workflows/iranyito.yml` | Ütemezett, AI nélküli Irányító: emlékeztető, határidő (soha nem fogad el) |
| `.github/workflows/agent-run.yml` | Egy ügynök futtatása **Cursor CLI** headless módban: modell és korlátok a projekt `.pipeline/model-routing.yml`-jéből, szabályfájlok a prompt elé fűzve, időkorlát, futás utáni gépi útvonal- és kimenet-ellenőrzés, mentés a `lada/i<szám>` ágra |
| `.github/actions/allapot/` | Pontosan egy `allapot:*` label az issue-n (+ audit-komment) |
| `.github/actions/kerj-jovahagyast/` | Gombos jóváhagyáskérő Slack-üzenet, `var:<lépés>` label, géppel olvasható audit-komment |
| `scripts/beallit-org.sh` | Az `ladaderbi-ugyfelter-sandbox` cseréje a kísérleti GitHub-szervezet nevére |

## Elvek

- Az állapot egyetlen forrása a GitHub issue `allapot:*` labelje; a workflow-k rövidek és állapotmentesek, jóváhagyásra nem várnak.
- Hallgatás, időtúllépés vagy hiba soha nem elfogadás: ilyenkor a láda `allapot:emberhez` állapotba kerül és áll.
- Az ügynök csak a `lada/i<szám>` ágra és a megadott útvonalra írhat; ezt futás után gép ellenőrzi.
- Modellválasztás és költségkorlát determinisztikusan, AI nélkül (`model-routing.yml`).

## Futtató (provider)

Alapértelmezés: Cursor CLI, a `CURSOR_API_KEY` secrettel. A kísérlet egy saját fiók kulcsával fut; céges fiókra váltáshoz elég a `CURSOR_API_KEY` secret értékét lecserélni. A Claude Code Action-re visszaállítás leírása az `agent-run.yml` fejlécében van.

## Kiadás

```bash
./scripts/beallit-org.sh <kiserleti-szervezet>
git add -A && git commit -m "ORG beállítása"
git tag v0.1 && git push origin main --tags
```

A tag módosítása után (pl. javítás) a taget újra kell rakni (`git tag -f v0.1 && git push -f origin v0.1`), vagy új verziót kell kiadni (`v0.2`), és a projekt-repó hívóiban átírni.
