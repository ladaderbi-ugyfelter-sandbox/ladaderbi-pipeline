# ladaderbi-pipeline

A **Ládaderbi – Ügyféltér projekt** saját fejlesztésű AI-ügynök pipeline-jának verziózott motorja (kísérleti változat, `v0.5`: a webes pult és a Claude-csatlakozó mint natív bemeneti forrás, csak Bot szerzőjű jelölők; `v0.4` „Kiadási lánc”: előnézet + smoke teszt, átvétel (visszateszt), napi 07:30-as és azonnali éles kiadás, visszaállítás; a `v0.3` „Kapuk és belépés” elemei: felderítés és spec-jóváhagyás; fejlesztő ügynök, CI-kapu, független átnéző (`atnezo`), védett területek gépi kapuja, automatikus beolvasztás (`AUTOMERGE_ATNEZO`); kétutas belépés `tipus:uj-funkcio` / `tipus:hiba` gyorsítósávval és prompt-injekciós kapuval; strukturált visszakérdezés; átadó jegyzet; Slack DM-kártyák több jóváhagyónak és élő csatorna-kártya).

A projekt-repók vékony hívó workflow-kkal, verzióhoz (taghez) kötve használják:
`uses: ladaderbi-ugyfelter-sandbox/ladaderbi-pipeline/.github/workflows/<név>.yml@v0.5.3`.

## Tartalom

| Fájl | Feladat |
|---|---|
| `.github/workflows/igeny-beerkezett.yml` | Igény → bemenet, vészfék, STOP → gépi spec-kapu → felderítő ügynök → jóváhagyáskérés Slacken → vége |
| `.github/workflows/jovahagyas-megerkezett.yml` | Slack-válasz. **spec** → elfogad: `allapot:fejlesztes` → fejlesztő ügynök → `npm test` (kemény kapu) → PR → `atnezes`-kártya → `allapot:jovahagyasra-var` · visszadob: `allapot:visszadobva` · megjegyzés: felderítő újra + új jóváhagyáskérés. **atnezes** → elfogad: squash-merge a fő ágra → `allapot:kesz` → Slack-értesítés · visszadob: `allapot:emberhez` · megjegyzés: fejlesztő újra + teszt + PR-frissítés + új `atnezes`-kártya |
| `.github/workflows/iranyito.yml` | Ütemezett, AI nélküli Irányító: emlékeztető, határidő (soha nem fogad el) |
| `.github/workflows/agent-run.yml` | Egy ügynök futtatása **Cursor CLI** headless módban (a láda-ág előtte a fő ágról frissül; több, szóközzel elválasztott engedélyezett útvonal; `Shell(<parancs>)` eszköz, pl. `npm test`): modell és korlátok a projekt `.pipeline/model-routing.yml`-jéből, szabályfájlok a prompt elé fűzve, időkorlát, futás utáni gépi útvonal- és kimenet-ellenőrzés, mentés a `lada/i<szám>` ágra |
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
git tag -a v0.5.3 -m "v0.5.3" && git push origin main v0.5.3
```

Egy kiadott tag nem mozdítható: nem szabad törölni, újrarakni vagy kényszerített pusht használni. Hiba esetén új verziót kell kiadni (például `v0.5.4`, a belső hivatkozásokat is erre átírva), majd a projekt-repó hívóit erre a tagre kell átállítani.

## Projekt-repó beállítások a 2. fázishoz

- Settings → Actions → General → Workflow permissions: **Allow GitHub Actions to create and approve pull requests** bekapcsolva (a PR-t a pipeline `GITHUB_TOKEN`-nel nyitja).
- A vékony hívó (`pipeline-jovahagyas.yml`) jogai: `contents: write`, `issues: write`, `pull-requests: write`.
- Változók: `SLACK_CSATORNA` (C…/U…), `JOVAHAGYO_ALAP`, opcionálisan `JOVAHAGYO_SPEC`, `JOVAHAGYO_ATNEZES`, `DEMO_URL` (az élő demó címe a beolvasztási értesítésben).
- `.pipeline/agents/fejleszto.md` és a `fejleszto` szerep a `.pipeline/model-routing.yml`-ben.
- A `GITHUB_TOKEN`-nel nyitott PR nem indítja a `ci.yml`-t, ezért a pipeline a PR előtt maga futtatja a `npm ci && npm test` kaput.

## v0.3 elemei

| Fájl | Szerep |
|---|---|
| `workflows/spec-utan.yml` | a felderítő utáni determinisztikus döntés: kérdés · gyorsítósáv · `emberhez` · spec-kártya |
| `workflows/fejlesztes-kor.yml` | egy fejlesztési kör: `fejleszto` → `npm test` → védett-kapu → független `atnezo` → zárt irányú kiértékelés |
| `actions/vedett-kapu` | védett területek gépi kapuja (`.pipeline/vedett-teruletek.yml`, AI nélkül, zárt irányú hiba) |
| `actions/injekcio-kapu` | prompt-injekciós kapu 1. lépése (`.pipeline/injekcio-mintak.yml`, AI nélkül) |
| `actions/atado-jegyzet` | `lada/i<N>/atado-jegyzet.md` hibánál / eszkalációnál |
| `actions/kerj-jovahagyast` | DM-kártya minden `U…` jóváhagyónak (vagy `C…` csatornába), kérdés-kártya (`kerdes:valasz`), `uzenetek` a jelölőben |
| `actions/allapot` | `allapot:*` címke + élő Slack-állapotkártya (`chat.update`) és mérföldkövek a szálban |

Új repó-változók: `AUTOMERGE_ATNEZO` (`igen`/`nem`), `JOVAHAGYO_VEDETT` (opcionális); minden `JOVAHAGYO_*` vesszős `U…` listát is fogad.
A beágyazási mélység: projekt-hívó → `igeny-beerkezett` / `jovahagyas-megerkezett` → `spec-utan` / `fejlesztes-kor` → `agent-run` (a GitHub legfeljebb 4 szintet enged).

## v0.4 elemei („Kiadási lánc”)

Két külön felület: az **előnézet** (`ladaderbi-ugyfelter-elonezet` Worker) mindig a `main` legfrissebb commitját mutatja „ELŐNÉZET (tesztkörnyezet)” sávval; az **éles** (`ladaderbi-ugyfelter-demo` Worker) kizárólag az utolsó átvett és kiadott változatot. Az éles hivatkozás egyetlen forrása a projekt-repó `eles` git címkéje (előző: `eles-elozo`), amelyet a pipeline a `GITHUB_TOKEN`-nel mozgat – **új titok nem kell**. Az éles Worker az utolsó ismert állapotot a Cloudflare KV-ban (`LADADERBI_KIADAS`, kötés: `KIADAS_KV`) tartja, így GitHub-kiesésnél sem esik vissza a `main`-re.

| Fájl | Szerep |
|---|---|
| `workflows/elonezet.yml` | beolvasztás után: az előnézet a vizsgált SHA-t szolgálja → smoke (`.pipeline/smoke.yml`) → `ladaderbi/elonezet-smoke` státusz → átvétel-kártya DM-ben (`JOVAHAGYO_ATVETEL` \|\| `JOVAHAGYO_ALAP`), `allapot:atvetelre-var`; piros: `allapot:emberhez` + `kiadas:blokkolt` |
| `workflows/kiadas.yml` | napi (07:30 Budapest) / azonnali / kézi kiadás: blokkolók (zárt irány) → a legmagasabb átvett commit a lineáris `main`-en → `eles` címke + `release-ÉÉÉÉ-HH-NN` → éles smoke (piros: automatikus visszaállítás) → `allapot:eles`, lezárás, Slack-összefoglaló |
| `workflows/visszaallitas.yml` | az `eles` címke visszaállítása (`eles-elozo` vagy megadott SHA), éles smoke, Slack-megerősítés |
| `workflows/jovahagyas-megerkezett.yml` | a beolvasztás már nem zárja le a jegyet (`allapot:elonezeten` + `elonezet_inditas` jel); `atvetel` → `elfogad` / `elfogad-azonnal` / `visszadob` |
| `actions/smoke` | determinisztikus smoke teszt egy ügyféltér Workeren (`/health` SHA-várakozás + `smoke.yml`) |
| `actions/kerj-jovahagyast` | `atvetel` kártya: Elfogad (napi kiadásba) · Elfogad + azonnali élesítés · Visszadob (blokkolja az élesítést) |
| `actions/allapot` | több jegy egyszerre (kiadás), új állapotok ikonjai, `kiadas:blokkolt` jelzés a kártyán |

Állapotgép: `elonezeten` → (smoke zöld) `atvetelre-var` → (elfogad) `kiadasra-var` → (kiadas.yml) `eles` + lezárva; (visszadob) `atvetel-visszadobva` + `kiadas:blokkolt`.

Repó-változók (mind opcionális): `ELONEZET_URL`, `ELES_URL` (a projekt-hívók alapértéket adnak), `JOVAHAGYO_ATVETEL`, `JOVAHAGYO_KIADAS`, `KIADAS_NAPI_IDO` (alap `07:30`), `KIADAS_NAPOK` (alap `1-7`; pl. `1-5` = hétköznap). Opcionális KV-írás a pipeline-ból: titok `CLOUDFLARE_API_TOKEN` + változók `CLOUDFLARE_ACCOUNT_ID`, `CF_KV_NAMESPACE_ID` (nélkülük is működik: a Worker a címkét olvassa).
A `GITHUB_TOKEN`-nel végzett merge nem indít push-workflow-t, ezért a pipeline `repository_dispatch` (`elonezet_inditas`, `kiadas_inditas`) jellel indítja a következő lépést.

## v0.5 elemei („Pult és Claude-csatlakozó, hitelesített jelölők”)

- **Új bemeneti források:** a `forras` fehérlistája `slack|pult|claude|tesztnaplo|jira|github` lett (`igeny-beerkezett.yml` metaadat-blokk és bemenet, `actions/injekcio-kapu` metaadat-fehérlista). A webes pult (`forras: pult`) és a Claude-csatlakozó (`forras: claude`) igénye így nem akad fenn az injekció-kapun, és a saját `forras:pult` / `forras:claude` címkéjét kapja (a projekt-repóban a `scripts/create-labels.sh` hozza létre).
- **Beküldő sor:** az issue-törzsben a `Beadta (Slack): `, `Beadta (pult): ` és `Beadta (Claude): ` + `U…` azonosító sor egyaránt engedélyezett (nem számít injekció-találatnak).
- **Csak Bot szerzőjű jelölő számít:** a `<!-- feloldva … -->`, `<!-- kiadas … -->`, `<!-- atvetel … -->`, `<!-- beolvasztva … -->`, `<!-- elonezet … -->`, `<!-- jovahagyas … -->`, `<!-- slack-kartya … -->` jelölőket és a `**Jóváhagyás:** …` audit-kommentet a pipeline kizárólag `user.type == "Bot"` szerzőtől fogadja el (REST `issues/<N>/comments`). Ez egyszerre engedi a workflow-k által írt (`github-actions[bot]`) és a telepített GitHub App által írt (pl. `ladaderbi-sandbox-bot[bot]`: Slack-bot, pult, Claude-csatlakozó) jelölőket, de publikus repón egy emberi (`User`) komment nem tud hamis jelölőt (pl. `feloldva` SHA-t vagy jóváhagyót) becsempészni. Érintett: `kiadas.yml`, `jovahagyas-megerkezett.yml`, `iranyito.yml`, `spec-utan.yml`, `actions/allapot/kartya.sh`.
- **Következmény a felületekre:** a pult és a Claude-csatlakozó a bot GitHub App tokenjével (nem személyes tokennel) írjon kommentet és küldjön `repository_dispatch`-et, különben a jelölői és audit-kommentjei nem számítanak.

## v0.5.1 elemei („Belső hivatkozások javítása”)

- **Egységes belső verzió:** a pipeline saját workflow-iban maradt 36 belső `@v0.4` hivatkozás (`actions/allapot`, `actions/kerj-jovahagyast`, `actions/atado-jegyzet`, `actions/vedett-kapu`, `actions/injekcio-kapu`, `actions/smoke`, valamint `agent-run.yml`, `spec-utan.yml`, `fejlesztes-kor.yml`) `@v0.5.1`-re mutat. Korábban a `v0.5` workflow-k belül a `v0.4`-es actionöket és workflow-kat futtatták, így például az `injekcio-kapu` régi forrás-fehérlistája elutasíthatta a `forras: pult` / `forras: claude` igényeket.
- **Projekt-repó hívók:** a vékony hívók `@v0.5.1`-re állnak át.

## v0.5.2 elemei („AI-költség és -minőség mérése”)

- **Mérési sor az igényen:** minden ügynökfutás, kapu, átnéző verdikt és emberi döntés után egy Bot-komment kerül az igény issue-jára `<!-- meres {…} -->` jelölővel (`actions/meres`). Az ügynökfutás sorát az `agent-run.yml` külön `meres` jobja írja, nem az ügynököt futtató job, így az ügynök a saját mérését nem írhatja. A mérés soha nem állítja meg a pipeline-t.
- **Rekordtípusok:** `ugynok` (szerep, kör, modell, szint, felminősítés, eszkaláció, kör-korlát, kilépési kód, `ido_ms`, kezdés/vége, `session_id`, verdikt, SHA, költség), `kapu` (`spec-kapu`, `ci-kapu`, `vedett-kapu`, `injekcio-kapu`, `elonezet-smoke`: `atment` | `bukott`), `atnezes` (nyers és hatásos verdikt, kör, védett, javítható), `dontes` (lépés, eredmény, döntő Slack-azonosítója, automatikus-e, érvényes-e, várakozás ms-ban). Minden sorban: `v`, `igeny`, `ido`, `futas`.
- **Költség:** BECSLÉS a futásidő és a modellszint percdíja alapján, a projekt `.pipeline/meres.yml` fájljából (`koltseg.forras: "becsles"`). Ha a projektben megjelenik a `CURSOR_ADMIN_API_KEY` titok, az Irányító óránként a Cursor admin API-ból (`filtered-usage-events`) kitölti a mért értéket (`koltseg.forras: "mert"`), de csak ha az esemény `conversationId`-ja megegyezik a futás `session_id`-jával (`actions/meres-koltseg`). Kulcs nélkül ez a lépés nem csinál semmit.
- **Jogok:** az `agent-run.yml` hívóinak plafonjában `issues: write` is van (a `meres` job kéri; az ügynök jobja továbbra is csak `contents: write`).
- **Lekérdezés és jogosultság:** a mérést a pult (igény részletei, havi összesítő), a Slack `/meres #123` és `/meres honap` parancs, valamint a Claude `igeny_merese` eszköze összesíti – mindhárom csak a projekt repó `MERES_OLVASOK` változójában felsoroltaknak (U… vagy C…); hiányzó vagy üres változónál senkinek. Az issue-kon lévő mérési kommenteket a repó olvasói látják.
- **Belső hivatkozások:** minden belső action- és workflow-hivatkozás `@v0.5.2` volt ebben a kiadásban.

## v0.5.3 elemei („Tisztítás és pontosítás”)

- **Fordítási melléklet kikerült:** a `.github/actions/meres-koltseg/__pycache__/koltseg.cpython-313.pyc` fájl véletlenül bekerült a v0.5.2 tagbe; a v0.5.3-ban nincs benne. A `.gitignore` kiegészült a `__pycache__/` és a `*.pyc` mintával. A v0.5.2 tag változatlan.
- **Szövegek a tényleges védelemhez:** a projekt-repó `.pipeline/meres.yml` és `.pipeline/model-routing.yml` fejlécében nem szerepel többé a CODEOWNERS-jóváhagyás (CODEOWNERS fájl nincs). A védelem: az ügynök nem írhatja a `.pipeline/` mappát (az `agent-run.yml` futás utáni útvonal-ellenőrzése és `Write(.pipeline/**)` tiltása), a módosításhoz emberi PR-átnézés kell.
- **Belső hivatkozások:** minden belső action- és workflow-hivatkozás `@v0.5.3`.
