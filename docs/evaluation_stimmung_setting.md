# Kritische Bewertung: Inhalt, Stimmung und Setting

**Projekt:** *no friends but the mountains* (`v0.6.0`, Commit `7c1cdff`)
**Stand:** 23.12.2026
**Fokus:** Stimmung, Atmosphäre, Setting, Inhalt und kulturelle Stimmigkeit
**Grundlage:** Vollständige Lektüre von `dialogue/*.json`, `data/items.json`, `GEMINI.md`, `PLAN.md`, `docs/review_questions.md`, `assets/audio/LICENSES.md`, den Kapitel-Szenen (`.tscn`), den Controllern/Set-Buildern, `AudioManager.gd`, `GameState.gd`, `ChapterTransition`, `CozyStyleOverlay`, `cozy_pixel_diorama.gdshaderinc`, `HUD` und `MainMenu` sowie ein Check der Lokalisierungen (`de`, `ku`, `ckb`).

> **Hinweis zur Prüfmethode:** Diese Bewertung stützt sich bewusst auf Texte, Szenenparameter, Beleuchtungs-, Nebel-, Shader-, Audio- und Weltbau-Code — nicht auf gerenderte Screenshots oder angehörte Audiodateien (im Rahmen dieses Laufs wurden keine Bild- oder Tondateien geladen). Bewertet werden die **reale Implementierung im aktuellen Stand** und die Wirkung, die sie nachweislich erzeugt.

---

## Kurzfazit

Das Spiel hat **eine außergewöhnlich ernste, respektvolle und oft sehr starke literarische Stimme**. Im Vergleich zu vielen narrativen Indie-Spielen macht es genau die richtigen Grundentscheidungen: keine Spektakel-Gewalt, kein Giftgas im Bild, kein „Wüsten-/Nahost-Klischee“, keine billige Heldenverehrung, dafür kleine Handgriffe (Brote zählen, Gläser zählen, Zekiyes Thymian, der Steinmann).

**Die größte Schwäche liegt nicht mehr im Text, sondern in dem, was Bildstil, Klang, Kulisse und kleine Strukturreste dagegen setzen.** Das Projekt selbst fordert in `GEMINI.md` *„Not cozy“* — im Kern laufen aber weiterhin drei starke „Cozy-Diorama“- bzw. Platzhalter-Mechanismen gegen das Thema an:

1. **Der aktive Standard-Bildshader ist literal `Cozy Pixel (360p)`** mit Tilt-Shift-Miniaturunschärfe, warmer Tönung und leicht erhöhter Sättigung (`1.04`) — und er überschreibt sogar die deutlich härtere Einstellung im Hauptmenü.
2. **Die Klanglandschaft trägt die Stimmung noch nicht:** Kapitel III hat sichtbaren Bergregen *ohne jedes Regengeräusch* (dafür läuft ein leiser Fluss auf einem Bergsattel), Kapitel I–III teilen sich dieselbe „Morgendämmerungs“-Musik, und die Höhle spielt die Hauptmenü-Musik.
3. **Einzelne Setting- und Logiknähte** (das noch glühend brennende Miniatur-Dorf in Kapitel III, „die Familie von mittags“ im Rat ohne Entsprechung in Kapitel I, „Keepsakes/Andenken“, `gorge` im Prolog-Dialog, Schneeschmelz-Terminologie im Spätsommer) ziehen den Spieler genau in den stillsten Momenten kurz aus der Welt.

---

## 1. Gesamtbild nach Bereich

| Bereich | Urteil | Kernpunkt |
| :--- | :--- | :--- |
| **Dialog & Ton** | Stark | Zurückhaltend, konkret, körperlich; wenig Kitsch, gute Reibung im Ensemble. Einzelne „geschriebene“ Sätze und eine Logiklücke im Rat. |
| **Umgang mit dem Thema (Anfal / Gas)** | Sehr stark | Würdevoll, konsequent indirekt; das verschobene Nachwort über westdeutsche Lieferanten wirkt hart und klug platziert. |
| **Setting & Umwelt-Erzählung** | Gut mit Brüchen | Beeindruckende Details im Dorf (Friedhof, Moschee, Brunnen, Tembûr). Aber Stil-, Maßstabs- und Kontinuitätsbrüche in Kapitel III. |
| **Visuelle Stimmung (technisch/Shader)** | Größter Widerspruch | `Cozy Pixel (360p)` als harter Default konterkariert das eigene *„Not cozy“*-Prinzip massiv. |
| **Klang & Musik** | Größte Lücke | Synthetische Platzhalter, fehlender Regen in Kapitel III, unglückliches Musik-Recycling, ungeklärte Lizenzen bei zwei Stücken. |
| **Pacing & Spielstruktur** | Solide, leicht formelhaft | Kapitel II ist der emotionale Höhepunkt. Kapitel I trägt noch spürbare Züge einer gemütlichen Fetch-Quest-Schleife. |
| **Kulturelle & sprachliche Basis** | Durchdacht, aber unbestätigt | Gute Wortgrenze (Anreden/Kulturdinge kurdisch, Alltag übersetzt). 72 Zeilen in `ku`/`ckb` warten noch auf Muttersprachler. |

---

## 2. Stimmung & Bildsprache: Der „Cozy“-Widerspruch

Der mit Abstand kritischste Befund steckt in `scripts/autoload/GameState.gd` und `scripts/ui/cozy_style_overlay.gd`:

- `GameState.DEFAULT_PIXEL_STYLE = 2` (`Cozy Pixel (360p)`).
- `GameState.load_settings()` setzt `pixel_style_mode` **bei jedem Start hart auf `DEFAULT_PIXEL_STYLE` zurück** — selbst wenn ein Spieler bewusst auf einen kargeren Look umgestellt hat.
- In `assets/shaders/cozy_pixel_diorama.gdshaderinc` lautet der Kommentar wortwörtlich:
  > *`Cozy Pixel-Miniatur post-process shader (A Short Hike x Tunic/Ghibli diorama) ... gentle miniature tilt-shift edge softness, and warm cozy color grading.`*
- Konkret setzt Modus `2` im Spiel:
  - `tilt_shift_strength = 0.42` (Miniatur-/Spielzeug-Effekt oben und unten im Bild),
  - `saturation = 1.04` (Sättigung wird sogar *angehoben*),
  - `warm_tint = 0.06`, `shadow_cool = 1.0`, `grain_strength = 0.0`.
- **Besonders paradox:** `scenes/ui/MainMenu.tscn` definiert im Shader-Material eigentlich genau den richtigen 1988-Ton (`480×270`, `saturation = 0.86`, `contrast = 1.08`, `shadow_cool = 1.55`, `tilt_shift_strength = 0.0`, `grain_strength = 0.035`). Doch `scripts/ui/main_menu.gd` ruft in `_ready()` sofort `_on_pixel_style_changed(GameState.pixel_style_mode)` auf und **überschreibt diesen starken Menü-Look mit dem warmen Diorama-Filter**.

**Warum das der Stimmung schadet:** Tilt-Shift verkleinert eine Welt psychologisch — sie wirkt niedlich, distanziert, wie ein liebevoll gebasteltes Modell. Das passt zu *A Short Hike*, aber nicht zu einer nächtlichen Flucht vor Hubschraubern, Fackeln und brennenden Dächern im Nordirak 1988. Gerade weil das Spiel mit `PS1 Calm (1988)` (Modus `0`), `PS1 / 1988 Dusk` (Modus `1`), `Ink & Woodcut` (Modus `5`) und `1988 Archival Film` (Modus `6`) **bereits** deutlich treffendere Looks im Projekt hat, verschenkt der Default enorm viel Wirkung.

**Empfehlung:** Einen kühlen, unscharf-freien, leicht entsättigten Look (z. B. `PS1 Calm` oder eine 360p-Fassung von `1988 Dusk` *ohne* Tilt-Shift, mit `saturation` ~`0.82–0.88` und `shadow_cool` ~`1.3–1.5`) zum Standard machen — und `load_settings()` die Entscheidung der Spielenden speichern lassen. Der Name `CozyStyleOverlay` ist zwar nur intern, prägt aber spürbar das Denken um den Look.

---

## 3. Klanglandschaft: Größte ungenutzte Atmosphäre-Reserve

Gerade bei einem stillen, reduzierten Spiel ist der Klang mindestens die Hälfte der Stimmung. Hier klaffen im Code aktuell die größten Lücken zwischen Text/Bild und Audio:

1. **Regen ohne Regengeräusch in Kapitel III.**
   In `chapter3_set_builder.gd` fallen 420 Regenstreifen (`PassMountainRain`), 90 Pfützenspritzer (`PassRainSplashes`) und es liegen animierte Regenpfützen (`RainPuddles`) auf dem Stein. Dayê sagt *„My lungs burn in this rain, Avîn“*, der Schal ist *„soaked with rain“*.
   In `AudioManager.gd` gibt es aber **kein Regen-Loop**. Stattdessen liefert `_bed_gains()` für `"chapter3"`:
   `{"wind": 1.0, "river": 0.24, "rotor": _helicopter_intensity * 0.7}`.
   Auf einem kahlen Bergsattel im Regen läuft also ein leises *Flussbett*, aber kein Regen. Das ist ein harter Stimmungsbruch.

2. **Musik-Recycling verwischt die Kapitel-Bögen.**
   Das Spiel hat nur drei Musikstücke (`theme_maqam_kurd.ogg`, `theme_prologue_village.ogg`, `theme_ridge_dawn.ogg`):
   - `theme_ridge_dawn.ogg` läuft in **Kapitel I (Morgen)**, in **Kapitel II (nächtlicher Aufstieg im Suchscheinwerfer)** *und* in **Kapitel III (Regen-Überquerung unter Zeitdruck)**. Eine einzige „Morgendämmerungs“-Stimmung trägt weder die Beklemmung des Pfades noch die Kälte des Passes.
   - Beim Betreten der Höhle in Kapitel II (`set_chapter2_mix`) wechselt der Track auf `"menu"` (`theme_maqam_kurd.ogg`). Die Hauptmenü-Musik als Höhlenschutz-Stück erzeugt ein starkes Déjà-vu und nimmt der Höhle ihre eigene, intime Stille. Stille plus knisterndes Feuer, gedämpfter Wind von draußen und gelegentliches Atem-/Husten-/Summ-Geräusch wäre hier atmosphärisch weit stärker als ein Menü-Loop.

3. **Synthetische Platzhalter & Lizenzen.**
   Alle Ambience-Schleifen (`wind`, `wind_soft`, `fire`, `river`, `rotor`) und Bapîr Hesens gesummter `lawik` sind synthetisch erzeugt (`tools/gen_audio.py`). `AudioManager.gd` setzt deshalb einen 5,5-kHz-Tiefpassfilter auf den gesamten `Ambience`-Bus (*„Takes the last hiss off the synthesised loops“*). Für ein Spiel, das über Kälte, Rauch, Stein und menschliche Nähe wirkt, ist echter, ungeschönter Klang (knackendes Eichenholz, echter Wind auf Fels, ferner Hubschrauberhall, echte menschliche Stimme für Hesen) ein riesiger Qualitätssprung. Zudem sind `theme_maqam_kurd.ogg` und `theme_prologue_village.ogg` laut `assets/audio/LICENSES.md` weiterhin **ohne Herkunft und Lizenz** — vor jeder öffentlichen Verbreitung muss das geklärt sein.

---

## 4. Setting, Geografie & Umwelt-Erzählung

### Was hervorragend funktioniert
- **Kein Nahost-/Wüstenklischee:** Die Entscheidung für trockenen Kalkstein, Zwerg-Eichen (`berû`), karges Spätsommergras, grauen Himmel und nur *erarbeitete* Wärme (Feuer, Tee, Höhle, Lampe) ist glaubwürdig und stilprägend.
- **Dorf-Details im Prolog:** `PrologueSetBuilder` setzt nicht nur brennende Kulissenhäuser an einen Schlauch, sondern ein richtiges Dorfleben in Trümmern — Friedhof (`goristan`) mit frischem Grab, Moschee (`mizgeft`), Brunnen (`kani`), `tanûr`-Ofen, getrocknete Granatäpfel/Paprika, Leitern und ein zurückgelassener `tembûr`, der Bapîr Hesens Satz (*„My tembûr stayed behind by the hearth“*) still verankert.
- **Starke Bild-Echos:** Der Steinmann mit roter Wolle; das Kelîm, das aus Dayês Lager auf den schlafenden Azad wandert (und Dayês Bett dadurch auf eine schlichte Decke reduziert!); die Wolke auf dem Pass, die das Zurückblicken entweder in Rauch oder in pures Grau taucht.
- **Saubere Umsetzung von „Ort wird nicht genannt“:** In allen geprüften Dialog- und Lokalisierungsdateien (`de`, `ku`, `ckb`, je 469 Keys, 0 leer) ist **kein einziges `Zagros` und kein `Act I`** mehr enthalten.

### Wo das Setting noch bricht oder sich widerspricht

1. **Das brennende Dorf in Kapitel III wirkt wie eine Modellbahn-Kulisse.**
   In `chapter3_set_builder.gd::_build_distant_burning_village()` steht das Dorf auf `z = 42..53` (der Kamm ist bei `z = -56`, also nur rund **100 m** Luftlinie entfernt!) mit auf `0.66–0.76` skalierten Häusern. Auf vier Dächern brennen unshaded orange **Kugeln** (`SphereMesh`) mit `OmniLight3D` (`light_energy = 7.5`) — **Tage nach dem Überfall im Prolog**.
   Das widerspricht gleich zweimal dem eigenen Text:
   - In Kapitel I (am Morgen nach dem Prolog) sagt Mam Rostem bereits: *„Only smoke over the orchards.“*
   - In Kapitel III sagt Dayê selbst: *„Smoke. Still smoke, where our roofs were.“*
   Die grellen orangen Feuerbälle reißen die Illusion sowohl in der Maßstäblichkeit als auch zeitlich auseinander. Richtig für die Stimmung wären **keine sichtbaren Flammenkugeln mehr**, sondern nur dunkle, geschwärzte Dachsilhouette in größerer Distanz, träge aufsteigende Rauchsäulen und allenfalls ein kaum wahrnehmbarer Glimmschein.

2. **Architektur- & Landschaftsrest im Prolog (`Hawraman` / `gorge`).**
   - `GEMINI.md` und `PLAN.md` (E1) halten fest, dass Dörfer im Norden lockerer am Hang liegen (keine dicht gestaffelten Stufenhäuser wie in Hawraman, keine engen Schluchten). Im Code beschreiben die Kommentare und die Geometrie von Prolog und Kapitel III aber weiter *„stepped Hawraman village“*, *„steep amphitheater hillside“* und *„gorge“*.
   - **Konkreter Textfund:** Obwohl `PLAN.md` 5.5 angibt, `gorge` sei aus allen Dialogen gestrichen, steht es in `dialogue/prologue.json` noch einmal: Silêman ruft *„When the flares come, the whole gorge goes white!“*.

3. **Leichter Jahreszeiten-Widerspruch.**
   Das Setting zielt laut `GEMINI.md` §5 auf **Spätsommer / Frühherbst (August/September 1988)** — trocken, strohgelb, warm-staubiger Kalkstein. Im Code von Kapitel I heißt der Bach jedoch weiterhin *„wide rushing snowmelt mountain river“* (Schneeschmelze gehört ins Frühjahr), Thymian ist *„still wet with dew“*, und in Kapitel III regnet es kalt über einem hohen Pass. Ein früher, kalter Herbst-Wettersturz in den Bergen ist grundsätzlich sehr stimmig — das würde die Stimmung sogar tragen (Rauch → klamm-grauer Morgen → Regen/Wolke auf dem Pass) —, aber dann sollte intern und visuell nicht mehr von Schneeschmelze ausgegangen werden.

4. **Kleines Requisiten-Loch am Bach.**
   In `chapter1.json` (`stream_kneel`) heißt es: *„I fill the small copper jug. Dayê's throat is raw from the smoke.“* — selbst dann, wenn Avîn an der Türschwelle *nichts* mitgenommen hat. Es ist nicht klar, woher der Kupferkrug auf dem Grat plötzlich kommt (im Text oder im Inventar wird nicht erklärt, dass er aus dem Lager/von Şîrîn stammt). Ein einziges Wort (*„Şîrîn's small copper jug“*) schließt das sofort.

---

## 5. Inhalt, Dramaturgie, Dialoge & Pacing

### Stärken, die man nicht verlieren darf
- **Spürbare Zurückhaltung:** Dass niemand Avîn lobt, dass Gewalt und Giftgas nur mittelbar in Worten auftreten (weißer Rauch mit Apfelgeruch; die verstummten Obstgärten ohne Vögel), und dass die Geschichte **nicht** nach jeder Entscheidung „richtig/falsch“ belohnt, hebt das Projekt deutlich über den Genre-Durchschnitt.
- **Konkrete Trauer statt Pathos:** Xaltîka Şîrîn zählt Brote für Berzan und sechs Gläser; Bapîr Hesen redet nicht in Berg-Sprichwörtern, sondern über seine Frau Zekiye (*„burned the first sheet, every single time“*, *„put it in everything, even where it didn't belong“*). Das trifft.
- **Kapitel II als emotionales Zentrum:** Der langsame Aufstieg Arm in Arm mit Dayê, die Felsstufe, der Suchscheinwerfer **ohne Game Over** und der Rollenwechsel danach (*„My hands won't stop shaking. Dayê is the one holding me now.“*) sind erzählerisch und spielerisch vorbildlich verzahnt.
- **Schmerzhafte Ehrlichkeit in Kapitel III:** Wenn Avîn Hêvî Hoffnung gibt (*„She came this way“*), folgt kein Trostpreis, sondern Dapîr Gulês Schweigen: *„She doesn't look at me, either.“*
- **Platzierung des Nachworts:** Dass die Verantwortung westlicher/westdeutscher Lieferanten erst nach Kapitel III kommt (`AFTERWORD_BODY`), nachdem der Spieler Zeit mit den Figuren verbracht hat, wirkt ungleich stärker als eine belehrende Einleitungstafel.

### Echte Schwachstellen im Inhalt und Aufbau

1. **Logiklücke im Rat (Kapitel II, `sikeft_council`).**
   Xaltîka Şîrîn sagt:
   > *„You heard the family that passed us at noon, from the valley behind ours. The smoke over their village was white, they said, and smelled of apples. Then they stopped talking.“*
   **Problem:** In Kapitel I (das ja diesen Tag auf dem Grat spielt) taucht **keine** andere Familie auf und niemand erwähnt sie. Im Gegenteil, Mam Rostem sagt dort: *„And nobody walking up it, either.“* Man merkt der Zeile an, dass sie nachträglich als Gas-Hinweis eingesetzt wurde. Wenn man das glätten will, reicht eine kurze Begegnung/Spur oder eine sauberere Verortung (z. B. ein geflohener Nachbar am Rand des Lagers oder Şîrîn sagt, sie habe es *vor dem Aufstieg / am Morgen im Tal unten* von jemandem gehört, der weitergezogen ist).

2. **Die Türschwellen-Wahl bricht die Fiktion mit einem Tooltip.**
   In `dialogue/prologue.json` lautet die Option:
   `Hoist the rolled kelîm onto your shoulder (heavy, slows your step)`.
   Ausgerechnet im dringlichsten, intimsten Moment des Prologs steht eine Spielmechanik-Klammer direkt in der Erzählung. Gerade ein atmosphärisches Spiel sollte das Gewicht **körperlich** (in der langsameren Laufanimation und im Satz *„Heavy wool...“*) spüren lassen, statt es im Auswahlknopf zu warnen — oder es wenigstens knapp als Text ohne Gameplay-Belehrung formulieren.

3. **Kapitel I fühlt sich spielerisch noch leicht nach „Cozy Fetch Loop“ an.**
   Obwohl die Texte konsequent dagegen anarbeiten (*„Little is not none“*, Berzan, Zekiye, der Vater), bleibt die Schleife vertraut: *Dayê → Şîrîn → Holz holen (optional Thymian/Wasser/Tizbî) → Feuer an → Brot/Tee zurück*.
   Verstärkt wird das durch die Inventar-Sprache in UI und Code:
   - **`Keepsakes` / `added to keepsakes`** (dt. *„zu den Andenken gelegt“*, `hud.gd`, `inventory_overlay.gd`, `de/strings.json`). Für Fliehende in einer Genozid-Nacht klingt „Andenken“ weich und museal — eher wie ein liebevolles Reise-/Erinnerungsspiel. Schlichter und härter wäre z. B. **„Carried“ / „Kept“** oder im Deutschen **„Bei dir“ / „Mitgenommen“** bzw. **„Aus dem Haus“**.
   - Auch der sichtbare Zähler (`I  Carried  3`) betont das Sammeln etwas mehr als die Last des Tragens.

4. **Einzelne zu „geschriebene“ Sätze & Zwangsmomente.**
   - In `azad_carried` (Kapitel II) sagt Avîn: *„I brought nothing from home, Dapîr. Only people.“* Das klingt wie ein starkes Zitat für einen Klappentext, aber im Vergleich zum spröderen, berührenderen `azad_kelim` (*„It smells like your house.“* / *„Let it keep him warm. It kept you warm once.“*) wirkt es etwas zu fertig formuliert.
   - Im Prolog suggeriert Avîns Zögern bei Dapîr Gulê einen inneren Konflikt (*„Dayê is waiting past the oaks...“*), aber der Spieler muss zwingend helfen. Thematisch ist das vollkommen vertretbar — es könnte jedoch noch eindringlicher sein, wenn das *Geräusch der Fackeln/Rotoren* die Pause füllt, statt dass Avîn ihren eigenen Konflikt ausspricht.
   - Im Rat gibt Mam Rostem (der als schroff, praktisch und autoritär angelegt ist) erstaunlich schnell die Verantwortung an die junge Avîn ab (*„Fine. Let the girl say it.“*). Es ist interaktiv verständlich, bleibt aber ein leicht spürbarer „Videospiel-Scharnier“-Moment.

5. **Lange Intro-Mauer vor der ersten Spielminute.**
   `dialogue/intro.json` besteht aus **6 dichten Textseiten** über Iran-Iraq-Krieg, al-Majid, Halabja, Massengräber, August 1988 und die Opferzahlen. Das ist historisch sauber und respektvoll, aber als Auftakt für Spieler ohne Vorwissen eine hohe Lese-Wand, bevor überhaupt eine Figur, ein Geräusch oder ein Bild im Gedächtnis ist. Zwei bis drei straffe Seiten (Inhaltswarnung + 1988 + Fiktionshinweis) mit dem Rest im Nachwort oder in einem optionalen Menüpunkt „Hintergrund“ würden den Einstieg sofort lebendiger und emotionaler machen.

6. **Akt-Gefühl vs. fertiges Spiel.**
   Das Spiel endet auf dem Derbend-Kamm (und nennt das Nachwort intern noch `act1_afterword`). Als Abschluss eines ersten Aktes ist das poetisch und stark — **als eigenständiges Ganzes** bricht die Geschichte aber genau vor der Frage ab, was „auf der anderen Seite“ überhaupt wartet (Lager, Grenze, Weiterleben). Falls ein Akt II nicht kommt, sollte das Ende bewusster als offener Schluss gerahmt werden (und die letzte Textkarte evtl. stärker von der Wahl auf dem Kamm nachklingen lassen).

7. **Kleinere Stil-Reste.**
   - `dialogue/chapter1.json`..`chapter3.json` haben erfreulicherweise **0 Gedankenstriche** (`—`) — `intro.json` noch 2 (für Sachtext in Ordnung).
   - Auslassungspunkte (`...`) kommen in den Dialogen noch **20-mal** vor (Prolog: 6, Kap. I: 6, Kap. II: 5, Kap. III: 3). Viele davon ließen sich nach dem eigenen Stilgesetz noch durch ruhige Punkte ersetzen.
   - **Optionalität in Kapitel I:** Weil die Brot-Szene bei Dayê automatisch über `"next": "daye_father"` in die Abenddämmerung kippt, können Spielende leicht an Mam Rostem, Bapîr Hesen oder Dapîr Gulê vorbeilaufen, bevor sie sie gehört haben. Das Spiel fängt `!talked_to_gule` gut auf — trotzdem wäre es für die Stimmung schade, wenn jemand die besten Szenen (Zekiye, ’63) verpasst, nur weil er pflichtbewusst das Brot abliefert.

---

## 6. Kulturelle & sprachliche Einschätzung

- **Sehr vernünftige Sprachgrenze:** Anreden (`Dayê`, `Xaltîk`, `Mam`, `Dapîr`, `Bapîr`, `keça min`) und spezifische Dinge ohne glattes englisches/deutsches Wort (`kelîm`, `êlek`, `çaydan`, `tanûr`, `tizbî`, `lawik`, `tembûr`) bleiben kurdisch; Alltagswörter sind übersetzt. Das vermeidet Exotisierung und erhält zugleich Wärme und Identität.
- **Großes offenes Qualitätsrisiko:** Laut `docs/review_questions.md` sind **72 neu übersetzte Zeilen** in Kurmancî (`ku`) und Soranî (`ckb`) nicht von Muttersprachlern gegengelesen. Dass die Geschichte im kurdischen Norden (Badînî/Kurmancî) spielt, wirft zudem die wichtige Registerfrage für Soranî auf (Anreden beibehalten oder angleichen?). Ein echter Sensitivity- und Sprach-Read sollte höchste Priorität vor einem breiten Release haben.
- **Historische Buch-Grundlage (`PLAN.md` 5.0):** Solange die Detailrecherche zu *The Girl Who Couldn't Escape* (Arafat Artisy) — Region, Jahreszeit, Dorfbauweise, Kleidung — noch offen ist, schwebt das Setting zwischen historischer Konkretheit und verallgemeinertem „Bergdorf in Kurdistan“. Diese Entscheidung ist ehrlich und respektvoll, aber die verbliebenen Mischsignale (Hawraman-Staffelung, „snowmelt“, „gorge“) sollten noch auf *eine* innere Stimmigkeit gebracht werden.

---

## 7. Priorisierte Empfehlungen

### Sofort (kleiner Aufwand, größte Wirkung auf Stimmung)
1. **Default-Bildlook ändern:** `DEFAULT_PIXEL_STYLE` weg von `Cozy Pixel (360p)` hin zu einem kühlen, tilt-shift-freien 1988-Look umstellen (`PS1 Calm`, `1988 Dusk` oder eine 360p-Variante ohne Tilt-Shift und mit reduzierter Sättigung); Nutzerwahl in `load_settings()` nicht mehr überschreiben.
2. **Regen-Sound in Kapitel III einbauen** und das sinnfreie `"river": 0.24` auf dem trockenen Bergsattel entfernen.
3. **Höhlen-Musik in Kapitel II ersetzen:** Statt `"menu"` (`theme_maqam_kurd.ogg`) lieber gedämpfte Stille (Feuer + entfernter Wind + ggf. Hesens leises Summen).
4. **Dorf in Kapitel III entschärfen:** Die glühenden `SphereMesh`-Feuerbälle und starken `OmniLight3D`s entfernen; stattdessen nur entfernte Rauchsäulen und dunkle Dachsilhouetten zeigen, passend zu Dayês eigenem Satz.
5. **Text-Kleinigkeiten glätten:**
   - `(heavy, slows your step)` aus dem Prolog-Choice-Label nehmen.
   - `"gorge"` aus Silêmans Zeile in `dialogue/prologue.json` streichen.
   - Die „Familie von mittags“ im Rat (`sikeft_council`) mit Kapitel I in Einklang bringen.
   - `"the small copper jug"` am Bach verorten (oder neutral formulieren).
   - `"Keepsakes"` / „Andenken“ in UI und Übersetzungen nüchterner benennen.
   - `azad_carried` minimal entschlacken (den Satz *„Only people.“* streichen oder durch eine reine Geste ersetzen).

### Mittelfristig
6. **Intro straffen:** Von 6 Seiten auf 2–3 dichte Seiten kürzen; historische Tiefendaten in ein optionales Hintergrund-Menü oder ins Nachwort verlagern.
7. **Musik differenzieren & Lizenzen klären:** Eigene (oder bewusst eingesetzte stille) Klangräume für Kapitel II (Pfad) und Kapitel III (Pass) statt dreimal `theme_ridge_dawn.ogg`. Herkunft/Lizenz von `theme_maqam_kurd.ogg` und `theme_prologue_village.ogg` in `assets/audio/LICENSES.md` nachtragen.
8. **Kapitel-I-Übergang schützen:** Optional eine spürbarere Einladung zu Rostem, Hesen und Gulê setzen, bevor `daye_father` automatisch den Abend auslöst.

### Langfristig (vor breiter Veröffentlichung)
9. **Echte Aufnahmen** für Wind, Feuer, Fluss, Regen, Hubschrauber und vor allem Bapîr Hesens gesummten `lawik` einholen (`PLAN.md` 4.1 / 4.3).
10. **Kurdisches Lektorat & Sensitivity-Read** (`docs/review_questions.md`, `PLAN.md` 5.7) inklusive der 72 + 18 neuen `ku`/`ckb`-Zeilen.
11. **Architektur- & Jahreszeiten-Abgleich** nach `PLAN.md` 5.0–5.2 abschließen, sodass Dörfer im Norden, Vegetation, Bach und Wetter restlos einer einzigen Welt folgen.

---

## Umgesetzt in `v0.7.0` (23.12.2026)

- [x] **1. Default-Bildlook:** Modus `2` auf **`Muted Pixel (360p)`** umgestellt (`tilt_shift_strength = 0.0`, `saturation = 0.84`, `contrast = 1.06`, `shadow_cool = 1.38`, `warm_tint = 0.04`, `vignette_strength = 0.30`, `grain_strength = 0.010`); `GameState.load_settings()` respektiert die gewählte Einstellung ab sofort dauerhaft.
- [x] **2. Regen-Sound in Kapitel III:** Nahtlose 36-s-Stereo-Schleife `assets/audio/amb_rain.ogg` erzeugt (`tools/gen_audio.py`), in `AudioManager.BED_DB` eingetragen und in `chapter3` aktiviert; der unpassende `river`-Loop auf dem Pass wurde entfernt.
- [x] **3. Höhlen- & Kapitel-Klangräume:** In der Höhle (Kapitel II) fadet die Musik jetzt aus (`_fade_out_music()`), statt `theme_maqam_kurd.ogg` aus dem Hauptmenü zu loopen. Kapitel III läuft pur über Wind, Regen und ferne Rotoren (Stille bis zu Hesens Summen am Kamm); auf dem Pfad (Kapitel II) liegt `theme_ridge_dawn.ogg` deutlich zurückgenommen (`-19 dB`).
- [x] **4. Dorf in Kapitel III entschärft:** Die grellen `SphereMesh`-Feuerkugeln, Funken-Emitter und starken `OmniLight3D`s entfernt; das Dorf liegt weiter entfernt und zeigt nur noch träge dunkle Rauchsäulen und zwei sehr schwache Glutpunkte (`light_energy = 1.15`).
- [x] **5. Text- & UI-Feinschliff:**
  - `(heavy, slows your step)` aus der Türschwellen-Wahl im Prolog entfernt.
  - `gorge` in Silêmans Zeile (`cart_bottleneck`) durch `lane` ersetzt; `grandmother_plea` gestrafft.
  - Kupferkrug-Kontinuität in `chapter1.json` (`stream_kneel`) und `data/items.json` (`cold_water`) auf Şîrîns Krug verankert.
  - Logikbrücke für die „Familie aus dem Nachbartal“ in `chapter1.json` (`mam_rostem_dusk_warning`) und `chapter2.json` (`sikeft_council`) geschlossen.
  - `azad_carried` verschlankt (*„My hands were empty on the doorstep, Dapîr. They aren't empty now.“*); Rostems Übergabe im Rat rauer gefasst.
  - `Keepsakes` / „Andenken“ in UI (`hud.gd`, `inventory_overlay.gd`, `extract_strings.py`) zu **`Kept` / „Behalten“** (`%s  kept`) umbenannt.
  - Veraltete Kommentare (`Hawraman`, `snowmelt`, `gorge`) in den Kapitel-Controllern/Set-Buildern bereinigt.
- [x] **6. Intro gestrafft:** `dialogue/intro.json` von 6 auf 4 verdichtete Seiten gekürzt; Test-Schwelle in `tools/run_tests.gd` angepasst.
- [x] **Lokalisierung:** `de`, `ku` und `ckb` vollständig synchronisiert (`466/466` Keys, `0` ungenutzt).

**Bewusst noch offen (erfordert Menschen / externe Quellen):**
- Herkunft & Lizenz von `theme_maqam_kurd.ogg` und `theme_prologue_village.ogg` in `assets/audio/LICENSES.md`.
- Echte Feldaufnahmen & echte Stimme für Bapîr Hesens `lawik`.
- Muttersprachliches Lektorat / Sensitivity-Read (`docs/review_questions.md`).
- Buch-Recherche zu *The Girl Who Couldn't Escape* (`PLAN.md` 5.0–5.2).
