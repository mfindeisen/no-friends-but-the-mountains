# Glossar & Lektoratsleitfaden (Deutsch)

Dieses Dokument legt verbindliche Begriffe, Tonfall, Rechtschreibung, Typografie und Qualitätsregeln für die deutsche Übersetzung in [de/strings.json](de/strings.json) fest. Es ergänzt die allgemeinen Projekt- und Erzählregeln in [../GEMINI.md](../GEMINI.md) und gilt für alle künftigen Texte, Kapitel und UI-Änderungen.

---

## 1. Grundsätze & Workflow

* **Quellsprache:** Britisches Englisch (`dialogue/*.json`, `data/items.json`, `scenes/**/*.tscn`, `scripts/**/*.gd`: *towards*, *grey*, *draught*, *smelt*, *burnt*, *recognised*, *round*, *16 March 1988*). Englische Strings sind gleichzeitig die Message-IDs für `de`, `ku` und `ckb`.
* **Nie isoliert einen englischen Key ändern:** Jede Änderung am englischen Original bricht die Zuordnung in `localization/de/`, `localization/ku/` und `localization/ckb/`. Änderungen an englischen Texten deshalb immer gemeinsam mit allen drei Übersetzungsdateien abgleichen.
* **Abdeckung prüfen:** Nach jeder Textänderung ausführen:
  ```bash
  python3 tools/extract_strings.py
  ```
* **Pflicht-Gegenlese:** Neue deutsche Strings immer einmal **isoliert auf Deutsch** (ohne den englischen Ausgangstext daneben) laut oder aufmerksam lesen. Nur so fallen versteckte Anglizismen, Bezugsfehler und sperrige Satzbauten auf.
* **Keine Ortsnamen erfinden:** Im Spieltext bleibt der Ort allgemein (*„Kurdistan, 1988“*). Begriffe wie *Zagros*, *Duhok*, *Amedi*, *Barzan*, *Rawanduz* o. Ä. gehören nicht in Dialoge, Items, Aufgaben oder Karten (Ausnahme: historische Einordnungen in Intro/Hintergrund/Nachwort wie *Irak*, *Iran*, *Türkei*, *Halabdscha*, *Samarra*).
* **Sprachliches Leitbild:** Ruhiges, geerdetes, würdevolles Deutsch. Keine Behördensprache, keine künstlich-altertümliche Sprache, kein modernes Jugendslang-Register, kein Übersetzungsdeutsch.

---

## 2. Tonfall, Anrede & Figurenstimmen

* **Du-Form:** In der Dorfgemeinschaft und in der Familie duzen sich alle durchgehend. Auch UI-Hinweise und Aufgaben nutzen **du** (ohne *-e* beim Imperativ: *Geh*, *Steig*, *Sprich*, *Bring*, *Flieh*, *Drück*, *Bleib*, *Schirm ab*, *Schau*).
* **Keine Steuerungshinweise im Dialog:** Tastenhinweise wie `(F)` gehören ausschließlich in HUD/Aufgaben/Flüsterhinweise, nie in Figurenrede.
* **Kein Lob für den Spieler:** Figuren loben Avîn nicht als mutig, klug oder gütig. Reaktionen bleiben menschlich und alltagsbezogen.
* **Leichte gesprochene Elisionen:** In Dialogen sparsam und stimmig (*ich hab*, *hol*, *lass ich*), in Intro, Hintergrund, Nachwort, Kapitelkarten und Item-Beschreibungen hingegen unverkürzt (*ich habe*, *lassen*).
* **Genitiv von Namen ohne Apostroph:** `Dayês`, `Şîrîns`, `Mam Rostems`, `Bapîr Hesens`, `Azads`, `Nesrîns`, `Avîns` (Duden).

| Figur | Stimme im Deutschen |
| :--- | :--- |
| **Avîn** | Jung, ruhig, aufmerksam, beschützend. Klare, knappe Sätze ohne Pathos. |
| **Dayê** | Erschöpft, gefasst, warm, schlicht. Kurze Sätze; spricht Avîn als *„mein Mädchen“* an. |
| **Xaltîka Şîrîn** | Praktisch, zupackend, zählt mit den Händen. Spricht Avîn als *„Mädchen“* an (nicht wörtlich *„Tochter“*). |
| **Mam Rostem** | Knapp, rau, pragmatisch, zuweilen hart. Kurze Hauptsätze, keine Ausschmückungen. |
| **Bapîr Hesen** | Alt, ruhig, konkret in Erinnerungen (Namen, Zekiye, Quelle, Mühle), keine hohlen Sprichwörter. |
| **Dapîr Gulê** | Zäh, eigensinnig, trockener Humor, zärtlich zu den Enkeln, kann scharf kontern. |
| **Hêvî** | Kindlich, direkt, stur, hoffend (*„er soll den Mund halten“*, nicht erwachsen geglättet). |
| **Silêman** | Gehetzt, dringlich, rufend in der brennenden Gasse. |

---

## 3. Kurdische Begriffe & Anreden

Im **Fließtext** werden übernommene kurdische Substantive nach deutschen Regeln **großgeschrieben**. In **Glossar- und Item-Untertiteln** stehen sie **kleingeschrieben** mit Halbgeviertstrich (`–`), z. B. `kelîm – gewebter Wollteppich` (Ausnahme: Anreden/Eigennamen wie `Dayê`, `Xaltîk`, `Mam`, `Dapîr`, `Bapîr` sowie feste Wendungen wie `Xwedê te biparêze`).

Alltagswörter (*Eiche*, *Thymian*, *Höhle*, *Lampe*, *Brot*, *Tee*) werden ins Deutsche übersetzt und **nicht** auf Kurdisch belassen.

| Begriff | Genus (DE) | Verwendung / Glossar-Form |
| :--- | :--- | :--- |
| `Dayê` | – | Anrede Mutter (`Dayê – Mutter`) |
| `Xaltîk` / `Xaltîka Şîrîn` | – | Respektvolle Anrede für ältere Frau (`Xaltîk – Tante (respektvolle Anrede)`) |
| `Mam` / `Mam Rostem` | – | Respektvolle Anrede für älteren Mann (`Mam – Onkel (respektvolle Anrede)`) |
| `Dapîr` / `Dapîr Gulê` | – | Großmutter (`Dapîr – Großmutter`) |
| `Bapîr` / `Bapîr Hesen` | – | Großvater / Ältester (`Bapîr – Großvater / Ältester`) |
| `keça min` | – | Anrede im Dialog: *keça min* (`keça min – meine Tochter`) |
| `Xwedê te biparêze` | – | Abschiedswunsch (`Xwedê te biparêze – Gott behüte dich`) |
| `Kelîm` (`kelîm`) | **der** Kelîm | *den Kelîm, unter dem Kelîm, er riecht…* (`kelîm – handgewebter Wollteppich`) |
| `Êlek` (`êlek`) | **der** Êlek | *unter den Êlek, unter dem Êlek* (`êlek – bestickte Weste`) |
| `Çaydan` (`çaydan`) | **der** Çaydan | *den Çaydan, mein Çaydan* (`çaydan – doppelstöckige Teekanne`) |
| `Tanûr` (`tanûr`) | **der** Tanûr | *am Tanûr* (`tanûr – Lehmbackofen`, nicht *Lehmbrotbackofen*) |
| `Tizbî` (`tizbî`) | **die** Tizbî | *eine Tizbî, meine Tizbî* (`tizbî – Gebetskette`) |
| `Tembûr` (`tembûr`) | **die** Tembûr | *meine Tembûr* (`tembûr – Langhalslaute`) |
| `Lawik` (`lawik`) | **der** Lawik | *den Lawik, einen Lawik* (`lawik – traditionelles Erzähllied`) |
| `nanê tîrî` | (das Fladenbrot) | Item-Untertitel: `nanê tîrî – dünnes Fladenbrot` |
| `êzing` | (das Brennholz) | Item-Untertitel: `êzing – Eichenbrennholz` |
| `ava çiyayê` | (das Bergwasser) | Item-Untertitel: `ava çiyayê – Bergwasser` |
| `cehter` | (der Thymian) | Item-Untertitel: `cehter – wilder Thymian` |
| `çayê çiyayê` | (der Bergtee) | Item-Untertitel: `çayê çiyayê – Bergtee` |
| `çira` | (die Öllampe) | Item-Untertitel: `çira – Öllampe` |
| `şalê sor` | (das Kopftuch) | Item-Untertitel: `şalê sor – Kopftuch aus Wolle` |
| `wêneyê bavê` | (das Foto) | Item-Untertitel: `wêneyê bavê – Foto auf Papier` |
| `serpoş` | **der**/**das** | In `GEMINI.md` für das drapierte Kopftuch; im Spieltext einfach *Tuch* |
| `şikeft` | **die** | Im Spieltext *Höhle* |
| `berû`, `dar`, `piştên`, `cemedanî`, `kiras û fîstan` | – | Hintergrundglossar in `GEMINI.md`; im Spieltext nur bei Bedarf |

---

## 4. Verbindliche Terminologie (EN → DE)

Diese Zuordnungen verhindern Mischbegriffe zwischen Dialogen, Items, Aufgaben und Endkarten:

| Englisch | Verbindlich (DE) | Nicht verwenden |
| :--- | :--- | :--- |
| `red scarf` (Nesrîn) | **rotes Kopftuch** (Einführung) / **rotes Tuch** (Verweise, Item: *Nesrîns rotes Tuch*) | *roter Schal*, *Wollschal* |
| `shawl` (Avîn / Dayê) | **Tuch** | *Schal* |
| `hearth` | **Feuerstelle** (Höhle & Haus) | *Herd* (in der Höhle) |
| `campfire` | **Lagerfeuer** / **Feuerstelle** | *Feuerring* |
| `firewood` | **Brennholz** | *Feuerholz* |
| `sheet` (of `nanê tîrî`) | **Fladen** (im Dialog), *Warmes Fladenbrot* (Item-Name) | *ein Fladenbrot zu viel* |
| `cairn` | **Steinmann** / **Steinmänner** | *Steinmännchen* (zu niedlich) |
| `ridge` | **Kamm** | – |
| `ledge` | **Felsvorsprung** | – |
| `cave mouth` | **Höhleneingang** (oder *Eingang*, wenn eindeutig) | – |
| `tarp` | **Plane** | – |
| `orchards` | **Obstgärten** | nur *Gärten* (wenn `orchards` gemeint ist) |
| `flares` | **Leuchtkugeln** / **Leuchtkugel** | *Leuchtmunition* |
| `cover rock(s)` / `shelter rock` | **Felsen** / **Deckung hinter den Felsen** | *Deckungssteine*, *Deckungsfelsen*, *Schutzfelsen* |
| `rotors` | **Rotoren** (wenn es ums Geräusch geht), **Hubschrauber** (in Beschreibungen / wenn das Fluggerät gemeint ist) | unnatürliches *„wenn die Rotoren kommen“* in Fließtext |
| `cloud` (auf dem Pass) | **Wolken** / **Wolkendecke** / **Deckung** / **aufklaren** | steifes Singular *„die Wolke“* |
| `first light` | **Morgengrauen** | wiederholtes *„im ersten Licht“* |
| `shepherds' huts` / `wall` | **Hirtenhütten** / **alte Hirtenmauer** | – |
| `baby` (Nesrîns Kind) | **Baby** (geschlechtsneutral) | *der Kleine*, *Kleinkind* |
| `daughter` (von Şîrîn an Avîn) | **Mädchen** | *Tochter* (nur bei leiblicher Tochter) |
| `throat` (Dayê) | **Hals** (z. B. *rauer Hals*) | *Kehle* |
| `in '63` | **1963** | nacktes *63* |
| `paper photograph` | **Foto auf Papier** | *Papierfoto* |
| `clay bread oven` | **Lehmbackofen** | *Lehmbrotbackofen* |
| `Paused` (UI) | **Pause** | *Pausiert* |
| `Quit to Desktop` (UI) | **Spiel beenden** | *Zum Desktop beenden* |
| `Text Speed` (UI) | **Texttempo** | *Textgeschwindigkeit* (zu lang im UI) |
| `Carried` (Überschrift / HUD) | **Mitgenommen** (Überschrift) / **Dabei** (HUD-Zähler & Präfix) | *Getragen* |
| `History` (Menü) | **Hintergrund** | *Geschichte* (verwechselbar mit *Story*) |
| `Credits` (Menü) | **Mitwirkende** | *Credits* |
| `Begin` (Menü) | **Beginnen** | *Starten* |
| `Crisp / Muted Pixel` | **Klare / Gedämpfte Pixel** | *Klares / Gedämpftes Pixel* (Singular) |
| `1988 Archival Film` | **Archivfilm (1988)** | *1988 Archivfilm* |

---

## 5. Typografie & Zeichensetzung

Alle verwendeten Sonderzeichen (`…`, `–`, `„`, `“`, `’`, `‹`, `›`, `·`, Umlaute, `ß` sowie `î`, `ê`, `û`, `ç`, `ş`, `Ş`, `Ç`, `Î`, `Ê`, `Û`) sind in `assets/fonts/Jersey10.ttf` enthalten.

* **Anführungszeichen:** Durchgehend deutsche typografische Anführungszeichen `„…“` (z. B. `„Sperrgebieten“`, `„The Girl Who Couldn’t Escape“`).
* **Gedanken- und Trennstriche:** Halbgeviertstrich **`–`**, niemals Geviertstrich `—`. In Glossar- und Item-Untertiteln `begriff – Erklärung`.
* **Auslassungspunkte:** Echtes Zeichen **`…`** (nicht drei Punkte `...`). Bei Auslassung ganzer Wörter mit Leerzeichen davor (`Warte … lass`), am Wortabbruch ohne Leerzeichen. Sparsam einsetzen – Punkte tragen die Pausen.
* **Keine Leerzeichen vor Satzzeichen**, keine führenden oder abschließenden Leerzeichen in JSON-Werten.
* **Kommasetzung:** Keine Kommas vor `wegen`, `und` oder `oder` nach englischem Vorbild (*„wegen Verstößen … zu Bewährungsstrafen“*, *„Erkunde den Kamm oder drück I“*).
* **Platzhalter:** `%s` und `%d` in exakt derselben Anzahl und Reihenfolge wie im englischen Key behalten.

---

## 6. Typische Fallen (Blacklist aus dem Lektorat)

Diese Muster schleichen sich bei wörtlicher Übersetzung besonders leicht ein:

| Vermeiden (Übersetzungsdeutsch / Fehler) | Besser (natürliches Deutsch) |
| :--- | :--- |
| *während der Anfal-Kampagne von 1988, des Völkermords…* | *1988, mitten in der Anfal-Kampagne, dem Völkermord…* (Apposition im gleichen Kasus und ohne störenden Einschub) |
| *nach Süden zu den Massengräbern verschleppt* | *nach Süden verschleppt und in Massengräbern verscharrt* |
| *Westliche Unternehmen lieferten …, viele davon aus Deutschland* | *Westliche Unternehmen, viele davon aus Deutschland, lieferten …* (Bezug eindeutig!) |
| *Chemiewaffen ermordeten 5.000 Menschen* | *wurde mit Chemiewaffen angegriffen; … starben rund 5.000 Menschen* |
| *die Zahl der während Anfal Ermordeten* | *dass während Anfal … Menschen ermordet wurden* |
| *Vaters Foto mit dem Gesicht nach oben* | *Vaters Foto liegt mit dem Bild nach oben* |
| *Nicht einmal aufwachen tut er.* | *Er wacht nicht einmal auf.* (keine *tun*-Umschreibung) |
| *Wenig ist nicht keiner.* | *Aber kaum ist nicht gar nicht.* |
| *Wir haben unseren Morgen gewartet.* | *Wir haben den Morgen abgewartet.* |
| *Gib mir einen Atemzug. / Zwei Atemzüge am Felsen.* | *Lass mich kurz Luft holen. / Lass mich kurz verschnaufen.* |
| *Şîrîn hat meinen Arm.* | *Şîrîn stützt mich.* |
| *die Glut wecken / hören, wie es anspringt* | *die Glut anfachen / hören, wie es knistert* |
| *Bleib dunkel. / Bleib hier unten.* (`stay low`) | *Bleib im Dunkeln. / Duck dich hier.* |
| *Alle vom Kamm sind jetzt unter Fels.* | *Alle vom Kamm sind jetzt im Schutz der Höhle.* |
| *Jetzt ist es Dayê, die mich hält.* | *Jetzt stützt Dayê mich.* |
| *schauen nach einem roten Tuch aus* | *halten Ausschau nach einem roten Tuch* |
| *stieg über den brennenden Dächern in die Dunkelheit* | *stieg oberhalb der brennenden Dächer in die Dunkelheit* |
| *trocken genug zum Brechen* | *dürre, brüchige Äste* |
| *die Augen in der Sonne zusammengekniffen* | *er kneift die Augen gegen die Sonne zusammen* |
| *in Steinwurfweite / meinen Rücken im Grau verliert* | *in Griffweite / mich im Grau verliert* |
| *Einen Morgen warten, das Feuer klein* | *Einen Morgen abwarten, das Feuer klein halten* |
| *Mehr habe ich nicht erbetet.* | *Um mehr habe ich nicht gebetet.* |
| *an der östlichen Felskante* (bei *geh*) | *an **die** östliche Felskante* (Akkusativ bei Bewegung) |
| *In Deckung an die Felsen* | *In Deckung, dicht an die Felsen* |
| *Perlen abzählen* (bei Gebetskette) | *Perlen zählen* / *herunterzählen* |
| *An der Türschwelle anhalten* | *An der Türschwelle innehalten* |
| *vorbeigehuscht* (für fliehende Familie) | *vorbeigezogen* |

---

## 7. Checkliste vor dem Commit

1. `python3 tools/extract_strings.py` liefert `0` fehlende und `0` unbenutzte Keys für `de`.
2. JSON ist gültig, Tab-Einrückung und Zeilenumbruch am Dateiende bleiben erhalten.
3. Kurzer automatisierter Formalcheck meldet `0` Treffer:
   * keine führenden/abschließenden Leerzeichen
   * keine Leerzeichen vor `.,!?:;`
   * keine ASCII-Auslassungspunkte (`...`) oder Geviertstriche (`—`)
   * paarige `„`/`“`
   * identische `%s`/`%d`-Platzhalter
   * keine Begriffe aus der „Nicht verwenden“-Spalte in Abschnitt 4
4. Alle neuen oder geänderten Zeilen einmal **ohne englischen Ausgangstext** auf natürliches Deutsch, Kasus, Genus und Bezug geprüft.
5. `de/strings.json` im laufenden Spiel stichprobenartig auf Textlänge in HUD-Buttons, Inventar und Dialogbox kontrollieren.
