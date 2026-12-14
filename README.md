# iedere dag beter

Een persoonlijke app voor verantwoord afvallen en een gezondere leefstijl. Er zijn twee versies:

| | **Webapp** (map `web/`) – aanbevolen | iPhone-app (map `IedereDagBeter/`) |
|---|---|---|
| Nodig | Alleen een browser; werkt op Windows en iPhone | Een Mac met Xcode |
| Status | Getest: 21 logicatests + handmatig in de browser | Geschreven, **nooit gecompileerd** |
| Opslag | Alleen in Safari/de browser op je toestel | SwiftData op je iPhone |
| Meldingen | Via agenda-export (.ics) en zolang de app open is | Echte iOS-meldingen |

> *Je hoeft niet alles tegelijk te veranderen. Iedere dag een beetje beter.*

---

## 0. Webapp

Gewone HTML, CSS en JavaScript zonder bibliotheken, zonder server en zonder account. De webapp gebruikt
dezelfde 106 recepten, 103 ingrediënten en 38 weetjes als de iPhone-versie: `web/tools/convert-swift-data.mjs`
zet ze automatisch om naar `web/js/data.js`.

```
web/
├── index.html, css/app.css     Schil en stijl (licht/donker, telefoonformaat)
├── js/logic.js                 Alle rekenregels (energie, menu, boodschappen, dagplanning, voortgang)
├── js/store.js                 Opslag in localStorage + acties (afvinken, vervangen, uitstellen, back-up)
├── js/app.js                   Schermen: intake, Vandaag, Mijn menu, Voortgang, Gewoontes, Meer
├── sw.js, manifest.webmanifest Offline gebruik en "Zet op beginscherm"
├── tests/logic.test.mjs        node --test web/tests/logic.test.mjs
└── tools/                      Data-omzetting, iconen, lokale testserver
```

### Op je pc uitproberen
Installeer [Node.js](https://nodejs.org) (LTS) en voer in de projectmap uit:
```
node web/tools/serve.mjs
```
Open daarna http://localhost:8080. Tests: `node --test web/tests/logic.test.mjs`.

### Op je iPhone zetten (gratis, via GitHub Pages)
1. Maak een gratis account op github.com en een nieuwe repository, bijvoorbeeld `iedere-dag-beter`.
   Met een gratis account moet de repository **openbaar** zijn om Pages te gebruiken. Dat is veilig: de code
   bevat geen persoonlijke gegevens; jouw gegevens staan alleen op je telefoon.
2. Zet de projectmap erin (PowerShell, in de map `IedereDagBeter`):
   ```
   git init
   git add .
   git commit -m "Eerste versie"
   git branch -M main
   git remote add origin https://github.com/<jouw-gebruikersnaam>/iedere-dag-beter.git
   git push -u origin main
   ```
3. Op GitHub: **Settings › Pages › Build and deployment › Source: GitHub Actions**. De workflow
   `Webapp publiceren` draait de tests en zet de app online (tab **Actions**, ongeveer 1 minuut).
4. Je adres wordt `https://<jouw-gebruikersnaam>.github.io/iedere-dag-beter/`.
5. Open dat adres op je iPhone in **Safari** › deelknop › **Zet op beginscherm**. Open de app voortaan via
   het icoon: dan werkt hij offline en blijven je gegevens het best bewaard.

*Alternatief zonder Git:* sleep de map `web` naar [app.netlify.com/drop](https://app.netlify.com/drop)
(gratis account nodig om de site te bewaren).

### Belangrijk om te weten
- **Gegevens:** staan alleen in de browser van dat ene toestel. Telefoon en pc delen niets. iOS kan
  websitegegevens wissen als je ze handmatig wist of de app heel lang niet opent. Maak daarom af en toe een
  back-up (Meer › Back-up en privacy) en bewaar die in Bestanden.
- **Meldingen:** een webapp kan op de iPhone geen meldingen inplannen terwijl hij dicht is (daar is een server
  voor nodig, en die gebruiken we bewust niet). Oplossing: Meer › Herinneringen › **Agendabestand maken**
  zet je planning voor 7 dagen als afspraken met een melding in je iPhone-agenda. Staat de app open, dan krijg
  je ook een melding op het geplande moment.
- **Apple Gezondheid** (stappen) is vanuit een webapp niet bereikbaar; beweging vul je zelf in of vink je af.
- **Updates:** na een wijziging verhoog je `VERSION` in `web/sw.js`, zodat telefoons de nieuwe versie ophalen.

---

## 1. Architectuur (iPhone-app)

```
IedereDagBeter/
├── App/            App-entry, AppDelegate (meldingen), RootView, tabbalk, app-vergrendeling
├── Core/           Design system (kleuren, kaarten, voortgangsring, knoppen) en datum-/formathulpen
├── Models/         Domeintypes (enums) en SwiftData-modellen
├── Resources/      Lokale databases: ingrediënten (voedingswaarden), 106 recepten, weetjes
├── Services/       Pure, testbare logica (geen UI, geen opslag)
│   ├── EnergyService        Mifflin-St Jeor, energiebehoefte, veiligheidscontroles, drinkdoel
│   ├── MenuServices         Receptenselectie, allergenen-/dieetfilters, weekmenu-generator, boodschappenlijst
│   ├── PlanningServices     Dagplanning, beweegplanning, leefstijlfases
│   ├── ProgressServices     Gewoontes, motivatie, weetje van de dag, gewichtstrend, reflectie-inzichten, mijlpalen
│   ├── NotificationService  Rolling scheduling (pure planner) + UserNotifications-koppeling met acties
│   └── HealthService        Optionele HealthKit-koppeling
├── Repositories/   AppStore: verbindt SwiftData met de services (enige plek die data wijzigt)
├── Components/     Herbruikbare formulieren (intake én instellingen)
└── Features/       Onboarding, Vandaag, Menu, Voortgang, Gewoontes, Meer
IedereDagBeterTests/  Swift Testing-tests voor alle kernlogica en persistentie
```

**Principe:** alle beslissingen (wat eet je, wanneer drink je, wanneer beweeg je, welke melding komt wanneer)
zitten in pure functies in `Services/`. Die zijn los te testen. `AppStore` (`@MainActor @Observable`) is de
enige plek die SwiftData wijzigt en na elke wijziging de planning, boodschappenlijst en meldingen bijwerkt.
Afhankelijkheden (meldingen, klok) worden via de initializer geïnjecteerd, zodat tests deterministisch zijn.

### Belangrijkste datamodellen (SwiftData)
`UserProfile`, `WeekMenu`, `PlannedMeal`, `DayActivity`, `WaterEntry`, `MovementEntry`, `WeightEntry`,
`SleepEntry`, `Reflection`, `ShoppingItem`, `PantryItem`, `FactState`, `Milestone`, `RecipePreference`.
Dagen en weken worden gekoppeld via stabiele sleutels (`"2026-12-14"`), wat ook tijdzone-veilig is.

### Hoe de onderdelen samenwerken
1. **Intake** → `EnergyService.makePlan` maakt een voorstel (energie, eiwit, vezels, drinkdoel). Bij
   risicofactoren (zwangerschap, eetprobleem, relevante aandoening/medicatie, BMI < 18,5, < 18 jaar) wordt
   **geen** calorietekort voorgeschreven en verwijst de app naar huisarts/diëtist.
2. **Weekmenu** → `MenuGenerator` kiest deterministisch (seed) recepten die passen bij allergieën, dieet,
   "lust ik niet" en kooktijd, met variatie (niet binnen 3 dagen herhalen), 1× per week vis, beperkt rood
   vlees, hergebruik van ingrediënten en porties afgestemd op je energiebehoefte.
3. **Boodschappen** → ingrediënten worden opgeteld × porties × personen, voorraad wordt afgetrokken (alleen
   bij een bekende hoeveelheid), en per categorie getoond met praktische stuks/verpakkingen.
4. **Dagplanning** → `DayPlanner` maakt een chronologische dag op basis van je wek-/bedtijd, werktijden,
   lunchpauze, menu, drinkdoel en beweegdoel, zonder botsingen en zonder drinkmomenten vlak voor bedtijd.
5. **Meldingen** → `NotificationPlanner` plant de komende 3 dagen vooruit (max. 60 meldingen, iOS-limiet 64),
   met stabiele identifiers, stilteperiode en de acties *Afgerond* en *Herinner me over 15 min*. Bij elke
   wijziging en bij openen van de app wordt alles opnieuw ingepland (rolling scheduling).

### Wat is bewust eenvoudig gehouden
- **Weetjes:** 38 betrouwbare weetjes (geen 365). Liever minder en controleerbaar; uitbreiden kan in
  `Resources/FactDatabase.swift`. Bronnen zijn instanties (Voedingscentrum, Gezondheidsraad, Thuisarts, WHO);
  de bronpagina's zijn **nog niet handmatig online nagekeken** (`verifiedOn = nil`) en de app toont dat ook.
- **Voedingswaarden:** indicatieve gemiddelden per 100 g (NEVO-/etiketniveau, afgerond) in
  `Resources/IngredientDatabase.swift`. Receptwaarden worden daaruit **berekend** en als *schatting* getoond.
  Controleer of verfijn waarden via [NEVO-online](https://nevo-online.rivm.nl).
- **Achtergrond:** iOS garandeert geen onbeperkte achtergrondtaken. De app plant daarom steeds 3 dagen
  vooruit en stuurt een herinnering om de app te openen als die horizon bijna verstreken is.
- **Albert Heijn:** gangbare productnamen, geen koppeling, geen prijzen of productcodes.

---

## 2. Installeren op je eigen iPhone

### Wat heb je nodig
- Een **Mac** met **Xcode 16** of nieuwer (gratis in de Mac App Store). De app kan niet op Windows worden gebouwd.
- Een iPhone met **iOS 17** of nieuwer en een USB-kabel (of hetzelfde wifi-netwerk na de eerste keer).
- Een **Apple ID**. Een gratis account volstaat om te beginnen (zie beperkingen hieronder).

### Stap 1 – Project openen
1. Kopieer de map `IedereDagBeter` naar je Mac.
2. Dubbelklik op `IedereDagBeter.xcodeproj`.
   *Opent het project niet goed?* Installeer XcodeGen (`brew install xcodegen`), ga in Terminal naar de map
   en voer `xcodegen` uit; dat maakt het project opnieuw aan op basis van `project.yml`.

### Stap 2 – Apple-account koppelen
Xcode › **Settings…** › **Accounts** › **+** › *Apple ID* › log in.

### Stap 3 – Signing & Capabilities
1. Selecteer links het project **IedereDagBeter**, dan het target **IedereDagBeter**.
2. Tab **Signing & Capabilities**:
   - Vink **Automatically manage signing** aan.
   - Kies bij **Team** je eigen naam (*Personal Team*).
   - Wijzig de **Bundle Identifier** in iets unieks, bijvoorbeeld `nl.jouwnaam.iederedagbeter`
     (de standaard `nl.persoonlijk.iederedagbeter` kan al in gebruik zijn).
3. Doe hetzelfde (Team) voor het target **IedereDagBeterTests**.
4. *(Optioneel, voor Apple Gezondheid)* Klik **+ Capability** › **HealthKit**. Lukt dit niet met je account,
   sla het dan over: de app werkt volledig zonder HealthKit en toont een nette melding als je de koppeling probeert.

### Stap 4 – Developer Mode op de iPhone
1. Sluit je iPhone aan en kies **Vertrouw** op de iPhone.
2. iPhone: **Instellingen › Privacy en beveiliging › Ontwikkelaarsmodus** › aanzetten › herstarten › bevestigen.
   (De optie verschijnt pas nadat de iPhone één keer met Xcode verbonden is geweest.)

### Stap 5 – Bouwen en installeren
1. Kies bovenin Xcode je iPhone als doel (naast de knop ▶︎).
2. Druk op **▶︎ (Run)** of `⌘R`.
3. Eerste keer met een gratis account: op de iPhone **Instellingen › Algemeen › VPN en apparaatbeheer** ›
   je ontwikkelaarsprofiel › **Vertrouw**. Start de app daarna opnieuw.

### Stap 6 – Toestemmingen
- **Meldingen:** na de intake vraagt de app toestemming. Sta dit toe. Gemist? iPhone: **Instellingen ›
  Meldingen › iedere dag beter**. In de app: **Meer › Notificaties** laat de status zien.
- **Apple Gezondheid (optioneel):** **Meer › Apple Gezondheid** › aanzetten › kies welke gegevens je deelt.
  Later wijzigen: **Instellingen › Gezondheid › Gegevenstoegang en apparaten**.
- **Face ID-vergrendeling (optioneel):** **Meer › Privacy**.

### Tests draaien
Kies een iPhone-simulator als doel en druk `⌘U`, of via Terminal:
```
xcodebuild test -project IedereDagBeter.xcodeproj -scheme IedereDagBeter -destination 'platform=iOS Simulator,name=iPhone 16'
```

---

## 2b. Alleen Windows (geen Mac)

Een iPhone-app kan alleen op macOS gebouwd worden. Zonder eigen Mac gebruik je een Mac van GitHub in de cloud
en installeer je het resultaat vanaf Windows.

### Stap A – Bouwen op GitHub (gratis)
1. Maak een gratis account op github.com en een **privé**-repository, bijvoorbeeld `iedere-dag-beter`.
2. Zet de projectmap erin (in PowerShell, in de map `IedereDagBeter`):
   ```
   git init
   git add .
   git commit -m "Eerste versie"
   git branch -M main
   git remote add origin https://github.com/<jouw-gebruikersnaam>/iedere-dag-beter.git
   git push -u origin main
   ```
3. Elke push start automatisch de workflow `.github/workflows/ios.yml` (tab **Actions**). Die:
   - bouwt de app met Xcode 16 op macOS,
   - draait alle tests in een iPhone-simulator,
   - maakt een niet-ondertekend `IedereDagBeter.ipa`.
4. Open de run › onderaan **Artifacts** › download `IedereDagBeter` (zip met `.ipa`, logs en `fouten.txt`).
   Mislukt de build, plak dan de inhoud van `fouten.txt` in de chat om het te laten oplossen.

Kosten: privé-repositories krijgen 2.000 gratis minuten per maand; macOS-minuten tellen 10× (≈ 200 macOS-minuten,
genoeg voor zo'n 20–30 builds per maand).

### Stap B – Installeren vanaf Windows met je gratis Apple ID
Gebruik **Sideloadly** (sideloadly.io) of **AltStore** (altstore.io, met AltServer voor Windows). Beide
ondertekenen het `.ipa` met je eigen Apple ID en zetten het via de kabel op je iPhone.
1. Installeer **iTunes** en **iCloud** van de Apple-website (niet de Microsoft Store-versies; die tools vragen daarom).
2. Sluit je iPhone aan, kies **Vertrouw**.
3. Sleep `IedereDagBeter.ipa` in Sideloadly, vul je Apple ID in en klik **Start**.
   Tip: gebruik eventueel een apart Apple ID hiervoor, omdat je je gegevens in een programma van derden invult.
4. iPhone: **Instellingen › Algemeen › VPN en apparaatbeheer** › je Apple ID › **Vertrouw**.
5. iPhone: **Instellingen › Privacy en beveiliging › Ontwikkelaarsmodus** aan › herstarten.
6. Open de app en sta meldingen toe.

Met een gratis Apple ID verloopt de installatie na **7 dagen**: installeer dan opnieuw met hetzelfde `.ipa`
(je gegevens blijven bewaard; AltStore kan dit automatisch via wifi vernieuwen als AltServer op je pc draait).
Apple Gezondheid werkt in deze route niet (geen HealthKit-recht met gratis account); de rest van de app wel.

### Alternatief: betaald account + TestFlight
Met het Apple Developer Program (€ 99/jaar) kan de GitHub-workflow de app ondertekenen en naar TestFlight
sturen. Je installeert dan via de TestFlight-app op je iPhone, zonder pc, 90 dagen per build. Dit vraagt extra
instellingen (certificaat en App Store Connect API-sleutel als GitHub-secrets).

---

## 3. Langdurig gebruik: gratis of betaald account

| | Gratis Apple ID (Personal Team) | Apple Developer Program (€ 99/jaar) |
|---|---|---|
| Geldigheid installatie | **7 dagen**, daarna start de app niet meer | **1 jaar** |
| Verlengen | Opnieuw op ▶︎ drukken in Xcode (je gegevens blijven behouden) | Eens per jaar opnieuw installeren of via TestFlight |
| Max. apps tegelijk | 3 | onbeperkt |
| HealthKit / capabilities | beperkt | volledig |
| TestFlight | nee | ja (installeren zonder kabel, 90 dagen per build) |

**Tips voor een gratis account:** zet een wekelijkse herinnering om de iPhone aan te sluiten en op ▶︎ te
drukken. Je gegevens blijven bewaard zolang je de app niet verwijdert en dezelfde Bundle Identifier gebruikt.
Na **Window › Devices and Simulators › Connect via network** kan dit ook draadloos.

**Voor dagelijks gebruik zonder gedoe** is het betaalde Developer Program de praktische keuze: één keer per
jaar installeren, of via TestFlight. Publicatie in de App Store is niet nodig.

---

## 4. Privacy
Alle gegevens staan lokaal in SwiftData, beschermd met iOS-gegevensbescherming. Er zijn geen netwerkverbindingen,
analytics of accounts. Exporteren (JSON) en alles verwijderen kan via **Meer › Privacy, export en verwijderen**.

*Deze app geeft algemene leefstijlbegeleiding en vervangt geen advies van een arts of diëtist.*
