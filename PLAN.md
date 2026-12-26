# Verbesserungsplan: no friends but the mountains

Stand: 2026-12-14. Grundlage ist eine kritische Durchsicht von Prolog, Kapitel I und Kapitel II (Code, Dialoge, Screenshot-Lauf).

**Kernbefund:** Die Texte und die Zurückhaltung tragen. Bild und Mechanik widersprechen aber oft dem Text: Kapitel I sieht sonnig und gemütlich aus, obwohl Avîn „Morning, and no sun“ sagt. In Kapitel II geht Dayê nicht mit. Der Suchscheinwerfer hat keine Folgen, und Entscheidungen wirken später kaum nach.

**So arbeiten wir ihn ab**

- Die Grundsatzentscheidungen stehen unten. Wir gehen Phase für Phase vor, innerhalb einer Phase in der Reihenfolge der IDs.
- Nach jeder Aufgabe das Häkchen setzen.
- Bei geänderten Texten `python tools/extract_strings.py` ausführen und alle Sprachen ergänzen.
- Test-Läufe immer mit `-- --no-save`.
- Geänderte Dateien auf LF prüfen.

---

## Grundsatzentscheidungen (2026-12-14)

- [x] **E1 Ort und Zeit: Der Ort wird im Spiel nicht ausdrücklich genannt.**
  - Grundlage der Geschichte ist das Buch „The Girl Who Couldn't Escape“ von Arafat Artisy. Titel und Schreibweise beim erneuten Lesen bestätigen.
  - Der jetzige Stand ist ein erster Entwurf. Die Bauweise der Häuser ist im Code als Hawraman-Stufenhäuser angelegt; das passt nicht zum Norden.
  - **Häuser:** Richtung Dörfer im Norden: Bruchsteinhäuser mit flachen Erddächern auf Holzbalken, Eichenwald am Hang, keine dicht gestaffelten Stufenhäuser. Details nach der Recherche (5.0, 5.1).
  - Region, Jahreszeit und Sprache werden nach erneutem Lesen und weiterer Recherche angeglichen (5.0 bis 5.2).
  - **„Zagros“** ist geografisch nicht falsch, das Gebirge reicht bis in den Nordirak. Es macht den Ort aber konkreter als gewollt und steht oft in Dialogen. Deshalb kommt es aus den Spielertexten heraus (5.3). Interne Namen wie `zagros_*.glb` bleiben.
  - Intern soll trotzdem alles zu *einer* Gegend und *einer* Jahreszeit passen.
- [x] **E2 Nicht zu cozy, die Stimmung folgt dem Thema.**
  - Wärme gibt es nur dort, wo Figuren sie schaffen: Feuer, Tee, Höhle, die Lampe in Avîns Hand.
  - Sonst ist die Welt kühl, leer und bedeckt.
  - Betrifft 1.0 bis 1.2.
- [x] **E3 Giftgas nicht zeigen, aber indirekt nennen.**
  - Keine Bilder von Angriffen oder Opfern, keine spielbare Szene dazu. Das Thema ist zu heikel für eine Darstellung.
  - Indirekt nennen ist erwünscht: im Intro (wie jetzt mit Halabja) und im Spiel in Worten, etwa als Gerücht, als Erzählung über ein anderes Dorf oder als etwas, das jemand von weitem gesehen hat (5.4).

---

## Phase 1: Ton und Stimmigkeit

Ziel: Bild, Klang und Oberfläche sagen dasselbe wie der Text. Die Aufgaben sind meist klein.

- [x] **1.0 Entscheidungen E1 bis E3 in GEMINI.md festhalten**, damit jede künftige Sitzung sie kennt.
  - Ort wird nicht genannt, kein „Zagros“ in Spielertexten, Buch als Grundlage, Häuser in Richtung Dörfer im Norden.
  - Wärme nur, wo Figuren sie schaffen; „Zerbrechliche Wärme“ ist die Ausnahme, nicht der Grundzustand.
  - Giftgas nicht zeigen, nur indirekt in Worten nennen.
- [x] **1.1 Kapitel I: bedeckter Morgen statt Sonnenwiese.**
  - Weiche Schatten, kühles Umgebungslicht, blaugrauer Nebel `#9EAAB5` laut GEMINI.md §5. Das steckt in `OvercastSun` und `WorldEnvironment` in [Chapter1.tscn](scenes/chapter1/Chapter1.tscn).
  - Blumen stark reduzieren (`GroundKit.Tuft.FLOWERS`, `FLOWER_SCENE`), Gras trockener und grauer.
  - Bach weniger türkis machen ([alpine_river.gdshader](assets/shaders/alpine_river.gdshader)).
  - *Fertig, wenn* der Screenshot des Lagers zu „Morning, and no sun“ passt und es keine harten Sonnenschatten mehr gibt.
- [x] **1.2 Kapitel I: warmes Licht erst mit dem Feuer.**
  - Die Glühwürmchen `CozyFireflies` entfernen ([chapter1_controller.gd:687](scripts/chapter1/chapter1_controller.gd#L687)).
  - Fackeln ([:566](scripts/chapter1/chapter1_controller.gd#L566)) und Çira-Lampen bei Dayê, am Feuer und bei Rostem ([:528](scripts/chapter1/chapter1_controller.gd#L528), [:546](scripts/chapter1/chapter1_controller.gd#L546), [:592](scripts/chapter1/chapter1_controller.gd#L592)) bleiben bei Tag aus. Sie gehen erst in der Dämmerung an (`_shift_to_dusk_atmosphere`).
  - Grund: Şîrîn sagt „no smoke gives us away“, und das wiederentfachte Feuer soll das einzige warme Licht sein.
  - *Fertig, wenn* vor `fire_restored` im Lager nur die Glut warm leuchtet.
- [x] **1.3 Glockenton raus.**
  - `AudioManager.play_choice_chime()` beim Aufheben und beim Abdecken der Çira ([avin_controller.gd:268](scripts/player/avin_controller.gd#L268)) durch passende Geräusche (Holz, Stoff, Wasser, Glas) oder Stille ersetzen.
  - Den Ton höchstens bei Dialogentscheidungen behalten. Alle Stellen findet `grep play_choice_chime`.
- [x] **1.4 „Andenken“ und Mitgetragenes trennen.**
  - Andenken sind kelim, photograph und tizbi. Mitgetragen werden firewood, cold_water, nane_tiri, cehter_thyme, mountain_tea und cira_lamp.
  - `ITEM_CATALOG` in [GameState.gd](scripts/autoload/GameState.gd) bekommt dafür ein Feld `"kind"`.
  - Anpassen: den Hinweis „%s added to keepsakes“ ([hud.gd:108](scripts/ui/hud.gd#L108)), den HUD-Button und [inventory_overlay.gd](scripts/ui/inventory_overlay.gd).
- [x] **1.5 Abschlusskarte von Kapitel I als Bild statt Inventarliste** ([chapter_transition.gd:95](scripts/ui/chapter_transition.gd#L95)).
  - Ein Satz, höchstens eine Variante je nach Prolog-Wahl, keine Aufzählung.
- [x] **1.6 Gegenstandsbeschreibungen straffen** (`ITEM_CATALOG`).
  - Ein konkretes Detail statt Adjektivketten.
  - Ortsangaben vereinheitlichen. Beim Tizbî heißt es im Dialog „shepherds' wall by the river“, im Katalog „western terrace“.
- [x] **1.7 Überlappung in der Oberfläche beheben.**
  - Der Interaktionshinweis (`BottomCenter`) überlappt die Steuerungsleiste (`BottomRight`) in [HUD.tscn](scenes/ui/HUD.tscn).
  - *Fertig, wenn* sich bei 1280×720 mit dem längsten deutschen Hinweis nichts überlappt.
- [x] **1.8 Porträts für Dapîr Gulê und Hêvî** im Stil von [portrait_daye.png](assets/textures/portraits/portrait_daye.png) und Eintrag in `PORTRAIT_MAP` ([dialogue_controller.gd:12](scripts/dialogue/dialogue_controller.gd#L12)).
- [x] **1.9 Avîns Porträt angleichen.** Heller Serpoş wie beim Modell und auf dem Titelbild, nicht rot ([portrait_avin.png](assets/textures/portraits/portrait_avin.png)).
- [x] **1.10 Flüsterhinweise nicht verwerfen.**
  - `show_whisper` in [hud.gd](scripts/ui/hud.gd) bricht ab, wenn ein Dialog oder das Inventar offen ist. Dann geht zum Beispiel „Rotors over the gorge…“ verloren.
  - Lösung: eine Warteschlange, die nach dem Schließen abspielt.

---

## Phase 2: Der Aufstieg mit Dayê (Kapitel II)

Ziel: Das Kapitel spielt, was es behauptet, also die Mutter im Dunkeln den Pfad hinaufzuführen. Das ist der größte Einzelgewinn, und das passende System gibt es schon.

- [x] **2.1 Dayê geht mit.**
  - *Umgesetzt* als neue Klasse `TrailCompanion` ([trail_companion.gd](scripts/characters/trail_companion.gd)) auf dem Lauf-Rig in Dayês Farben, weil `daye.glb` nur sitzt. In der Höhle geht sie zu ihrem Lager und setzt sich; erst dann wird das Sitzmodell gezeigt. Flag `daye_in_cave`.
  - `GrandmotherEscort` verallgemeinern oder eine `CompanionEscort` ableiten, die statt `VillagerLook` ein festes Modell (`daye.glb`) annimmt.
  - Dayê geht vom Start an Arm in Arm neben Avîn, Rennen ist dabei nicht möglich. Avîn hält die Çira in der anderen Hand; das Zusammenspiel von `supporting_left` und `holding_cira_lamp` im Animator prüfen.
  - Das ersetzt die statische `_daye_trail_node` ([chapter2_controller.gd:587](scripts/chapter2/chapter2_controller.gd#L587)) und das Aufpoppen in der Höhle ([:807](scripts/chapter2/chapter2_controller.gd#L807)). Stattdessen setzt sich Dayê in der Höhle sichtbar hin.
  - *Fertig, wenn* Dayê auf dem ganzen Pfad neben Avîn zu sehen ist und Speichern/Laden mitten auf dem Pfad das wiederherstellt.
- [x] **2.2 Felsstufe als echter Moment.**
  - *Umgesetzt:* Sichtbare Steinplatten bei z −13,2. Dayê sinkt in die Hocke (`rest_low`), Avîn geht neben ihr runter (`help_up`, gehalten), nach dem Dialog stehen beide zusammen auf.
  - Statt einer optionalen Zone blockiert die Stufe den Weg. Avîn hilft Dayê hinauf, als kurze geführte Animation wie `help_up` im Prolog.
  - Die Dialoge `help_daye_step` und `help_daye_step_tea` bleiben.
- [x] **2.3 Eröffnung am Startpunkt.**
  - *Umgesetzt:* Rostem steht vor den beiden und geht nach dem Gespräch zu seinem Posten. Die Gulê-Zeile ist umgestellt: „… and Mam Rostem has already carried Dapîr Gulê up once tonight.“
  - Rostem und Dayê stehen beim Start (`trail_opening`) neben Avîn. Heute sprechen sie aus 22–32 m Entfernung und sind nicht im Bild.
  - Danach geht Rostem voraus zu seinem Posten bei z −24,5.
  - Prüfen, ob die Zeile „Mam Rostem already carried Dapîr Gulê up“ dazu passt.
- [x] **2.4 Suchscheinwerfer mit sanfter Konsequenz, ohne Game Over.**
  - *Umgesetzt:* Signale `target_spotted`/`target_lost`, mindestens 3,2 s Halten, danach 7 s Ruhe. Kapitel II: Dayê zieht Avîn an den Fels, beide ducken sich (`duck_low`/`rest_low`). Prolog: Rostem ruft, Avîn duckt sich.
  - In [searchlight_sweep.gd](scripts/prologue/searchlight_sweep.gd) prüfen, ob Avîn mit offener Çira im Kegel steht.
  - Wenn ja: Der Strahl stoppt und kreist über ihr, die Rotoren werden lauter. Rostem oder Dayê ziehen sie in den Felsschatten, Avîn duckt sich, die Çira wird abgedeckt, dann einige Sekunden Stille.
  - Bleibt sie abgedeckt im Schatten, zieht der Strahl weiter.
  - Im Prolog dieselbe Logik ohne Çira: Wer im Licht steht, hält kurz inne, und jemand ruft sie in den Schatten.
- [x] **2.5 Weicherer Lichtkegel.**
  - *Umgesetzt* mit [searchlight_beam.gdshader](assets/shaders/searchlight_beam.gdshader) (Fresnel-Rand, Depth-Fade, Abfall entlang des Kegels).
  - Der `HazeCone` ([searchlight_sweep.gd:29](scripts/prologue/searchlight_sweep.gd#L29)) bekommt einen weichen Rand (Shader mit Fresnel- und Depth-Fade), oder er entfällt und der volumetrische Nebel übernimmt.
  - *Fertig, wenn* der Screenshot keine harte Polygonkante mehr zeigt.
- [x] **2.6 Höhle optisch fertig machen.**
  - *Umgesetzt:* Der Cutaway-Shader hat jetzt Detailtextur und Stufenlicht wie `stylized_surface` und schneidet keine Böden mehr (das war der Streifen). Şîrîn und Rostem sitzen im Schneidersitz (`Pose.SIT_CROSS`), Hesen saß schon.
  - Den Boden texturieren; heute ist er eine flache Farbe (`cave_dark`).
  - Der Cutaway-Shader ([occlusion_cutaway.gdshader](assets/shaders/occlusion_cutaway.gdshader)) übernimmt nur Farbe und Rauheit, deshalb fehlt den Wänden der Pixel-Stil. Den Stil aus `stylized_surface` übernehmen.
  - Das Dither-Artefakt am Höhlenrand prüfen.
  - Hesen, Şîrîn und Rostem sitzen ums Feuer statt zu stehen.

---

## Phase 3: Entscheidungen mit Echo

Ziel: Was Avîn tut und trägt, kommt wieder vor, ohne erklärt zu werden.

- [x] **3.1 Antwort über den Vater speichern.**
  - *Umgesetzt:* `father_answer` in Kapitel I gesetzt. Am Steinmann nach Schweigen: „I set one more stone on top … Neither of us says his name.“ Dafür können Dialogzeilen jetzt eine Bedingung tragen (`"if": "flag"`, `"!flag"`, `"flag=wert"`, `"has:item"`), siehe [dialogue_controller.gd](scripts/dialogue/dialogue_controller.gd).
  - Neues Feld `GameState.father_answer` (`"hope"` oder `"silence"`), gesetzt über `choice_selected` in Kapitel I und mitgespeichert.
  - Echo: zwei Varianten von `cairn_memory`, eventuell eine Zeile von Dayê im Rat.
- [x] **3.2 Kelîm in der Höhle.** Wenn Avîn es trägt, kann sie es über den schlafenden Azad legen, nach dem Muster Tizbî an Şîrîn. Dazu ein Flag `gave_kelim` und eine Zeile von Gulê.
- [x] **3.3 Foto in der Höhle oder am Steinmann.** Wenn Avîn es trägt, zeigt sie es Şîrîn oder im Rat. Eine Zeile, keine Erklärung.
- [x] **3.4 Ein Moment für leere Hände.** Wer nichts mitgenommen hat, trägt Azad oder hat beide Hände für Dayê frei. So ist die Wahl nicht nur ein Verlust.
  - *Umgesetzt (3.2–3.4):* Jede Wahl an der Schwelle hat ihr Echo in der Höhle. Mit dem Kelîm legt Avîn ihn über den frierenden Azad (`gave_kelim`; Dayês Lager wird zur einfachen Decke). Mit dem Foto zeigt sie es Şîrîn. Mit leeren Händen trägt sie Azad ans Feuer (`carried_azad`): „I brought nothing from home, Dapîr. Only people.“
- [x] **3.5 Hêvîs Versprechen nicht verlieren.**
  - *Umgesetzt:* Hat Avîn auf dem Grat mit Gulê gesprochen, sagt Hêvî im Rat: „You promised to tell me the moment you see it, Avîn.“ Offener Faden in GEMINI.md.
  - Im Rat erinnert Hêvî Avîn daran.
  - Den roten Schal als offene Frage für Akt II in die Story-Threads von GEMINI.md aufnehmen.
- [x] **3.6 Die Türschwelle schließt sich.**
  - *Umgesetzt:* Am Gassenfeuer (z −11,5) stürzt Mam Rostems Dach bei z −7,4 hinter ihr in die Gasse (Balken, Schutt, Feuer, Sperre). Ohne Wahl gilt ab da „nothing“. Wer noch unterhalb ist, biegt seitlich ab.
  - Sobald Avîn den Hof verlässt, spätestens bei Dapîr Gulê, stürzt hinter ihr ein brennender Balken in die Gasse. Dann ist die Schwelle nicht mehr erreichbar.
  - Logik anpassen in [prologue_controller.gd:364](scripts/prologue/prologue_controller.gd#L364) und [:1065](scripts/prologue/prologue_controller.gd#L1065).
  - Das passt zu „I have seconds … before the alley closes behind us“.

---

## Phase 4: Klang

Ziel: Klang trägt die Atmosphäre. Heute ist er der größte ungenutzte Hebel.

- [ ] **4.1 Aufnahmen statt erzeugtem Rauschen.**
  - *Zwischenstand:* `_fill_ambient_buffer` ist ersetzt. Wind, Feuer, Fluss und Rotor sind jetzt vorab berechnete, nahtlose Schleifen (`tools/gen_audio.py ambience`, `assets/audio/amb_*.ogg`), die als Beds laufen. [LICENSES.md](assets/audio/LICENSES.md) ist angelegt. Offen: echte Aufnahmen. Sie ersetzen die Dateien unter demselben Namen; die Herkunft der zwei .wav-Themen fehlt noch.
  - CC0-Aufnahmen suchen für Wind, Feuer, Fluss, ferne Rotoren und vielleicht entfernte Herdenglocken.
  - Lizenzen in `assets/audio/LICENSES.md` festhalten.
  - `_fill_ambient_buffer` ([AudioManager.gd:325](scripts/autoload/AudioManager.gd#L325)) ablösen. Es erzeugt den Klang Sample für Sample in GDScript und kostet Rechenzeit.
- [x] **4.2 Räumlicher Klang.**
  - *Umgesetzt:* `AudioManager.make_spatial_loop` und `FireEmitter.add_sound`. Prolog: die drei großen Hausfeuer und der Hubschrauber am Suchscheinwerfer, der jetzt mit seinem Strahl driftet. Kapitel I: der Fluss an drei Stellen und das Lagerfeuer, sobald es brennt. Kapitel II: Hubschrauber und Höhlenfeuer. Die Beds behalten davon nur einen Anteil als Hintergrund. Die Pegel sind gerechnet, nicht gehört, und müssen einmal mit Ohr nachgestellt werden (`BED_DB` und die `unit_db`-Werte).
  - Feuer, Fluss und Fackeln als `AudioStreamPlayer3D` an ihren Quellen.
  - Der Hubschrauber als Quelle, die sich mit dem Suchscheinwerfer bewegt.
- [ ] **4.3 Hesens Lawik hörbar machen.**
  - *Zwischenstand (2026-12-23):* Synthetisches, gesummtes Lawik im Maqam Kurd als Platzhalter (`tools/gen_audio.py hum`, `assets/audio/amb_hum.ogg`). Leise Schleife unter Hesens Plane in Kapitel I; im Rat (Weiterziehen) setzt es mit seiner Zeile ein, auf dem Kamm bricht es nach zwei Zeilen ab (`"cue"` in den Dialogzeilen). Offen: eine echte Stimme, gleicher Dateiname.
  - Eine echte gesummte Stimme, idealerweise eines kurdischen Sängers, mit Erlaubnis oder passender Lizenz.
  - Leise und räumlich unter der Plane in Kapitel I und am Ende des Rats.
- [ ] **4.4 Musik (später, blockiert nichts).** Die synthetischen Themen langfristig durch eingespielte Instrumente ersetzen: Blûr, Tembûr, Duduk oder Mey.

---

## Phase 5: Authentizität (nach Lektüre und Recherche)

- [ ] **5.0 Buch erneut lesen und recherchieren.**
  - Notizen in `docs/research.md` sammeln: Gegend und Bauweise der Dörfer, Jahreszeit und Wetter, Kleidung, Sprache und Dialekt, Fluchtweg, Alltagsdinge (Essen, Werkzeuge, Lampen).
  - Pro Punkt festhalten, was aus dem Buch stammt und was aus anderen Quellen.
  - Abgleichen, was davon im Spiel schon stimmt und was nicht.
- [ ] **5.1 Kulisse an die Recherche anpassen.**
  - Häuser in die Richtung aus E1 umbauen: Bruchstein, flache Erddächer auf Holzbalken, lockerer am Hang statt dicht gestaffelt. Betroffen sind die vier Hausmodelle (`kurdish_house*.glb`, Quellen in `assets/models/blend_src/`) und ihre Anordnung in [prologue_controller.gd](scripts/prologue/prologue_controller.gd).
  - Bäume und Jahreszeit angleichen.
  - Die Code-Kommentare zu „Hawraman“ korrigieren.
- [ ] **5.2 Texte an die Recherche anpassen.**
  - Alles, was an der Jahreszeit hängt: Schneeschmelze, Schnee auf dem Pass, „winter rain“.
  - Die Intro-Seiten ([intro.json](dialogue/intro.json)) prüfen. Sie bleiben allgemein, ohne den Ort ausdrücklich zu nennen.
- [x] **5.3 „Zagros“ aus den Spielertexten nehmen** (heute gut ein Dutzend Stellen).
  - *Erledigt:* Kein Spielertext nennt Zagros mehr, die Karten sagen „Kurdistan, 1988“. Übrig sind Knotennamen, Modelldateien und Code-Kommentare.
  - Titel und Kapitelkarten: „Zagros, 1988“ im Hauptmenü ([MainMenu.tscn](scenes/ui/MainMenu.tscn)) und auf der Prolog-Karte ([chapter_transition.gd:38](scripts/ui/chapter_transition.gd#L38)), „Zagros Mountains, Iraqi Kurdistan — 1988“ in [ChapterTransition.tscn](scenes/ui/ChapterTransition.tscn). Ersatz zum Beispiel „Kurdistan, 1988“ oder nur „1988“.
  - Dialoge: drei Zeilen in [chapter1.json](dialogue/chapter1.json) und [prologue.json](dialogue/prologue.json).
  - Gegenstände und Ziele in [GameState.gd](scripts/autoload/GameState.gd), dazu das Kapitelziel in [chapter2_controller.gd](scripts/chapter2/chapter2_controller.gd) und die Abschlusskarte in [chapter_transition.gd](scripts/ui/chapter_transition.gd).
  - Finden mit `grep -rn Zagros dialogue scenes/ui scripts`; interne Namen bleiben.
- [x] **5.4 Giftgas indirekt einbinden** (siehe E3).
  - *Umgesetzt:* Im Rat (Kapitel II) berichtet Şîrîn von der Familie aus dem Nachbartal (weißer Rauch mit Apfelgeruch); nach dem Warten berichtet Bapîr Hesen auf dem Pass vom Hirtenjungen und den verstummten Obstgärten. Keine Bilder, nur Worte.
  - Ein bis zwei Stellen, an denen es in Worten vorkommt: ein Gerücht, eine Erzählung über ein anderes Dorf, etwas von weitem Gesehenes. Kandidaten sind Mam Rostem am Abgrund und der Rat in der Höhle.
  - Möglichst mit einem Anker aus dem Buch oder der Recherche (5.0). Keine Bilder, keine Erklärung, eine Andeutung reicht.
- [x] **5.5 Dialoge gegen GEMINI.md §2 prüfen.**
  - *Umgesetzt:* `limestone`, `mist` und `gorge` aus allen Dialogen in [prologue.json](dialogue/prologue.json), [chapter1.json](dialogue/chapter1.json) und [chapter2.json](dialogue/chapter2.json) gestrichen und auftrags-wiederholende Antwort bei Şîrîn umgeschrieben; `de`, `ku` und `ckb` nachgezogen.
  - Landschaftswörter in Dialogen streichen (limestone, mist, gorge).
  - Zeilen umschreiben, die nur einen Auftrag wiederholen, etwa „Dry wood from the oaks, cehter from across the river. I will go, Xaltîk.“
- [x] **5.6 Deutsche Übersetzung glätten**, zum Beispiel „Halte an der Türschwelle der Familie inne“ und „Lass das Hoftor offen“ (das verschiebt den Sinn).
  - *Umgesetzt:* 18 Stellen in [localization/de/strings.json](localization/de/strings.json) geglättet (u. a. Hoftor, Türschwelle, Unterstand, deutsche Anführungszeichen im Intro, Inventar-Meldungen und Wortstellung bei Hinweisen).
- [ ] **5.7 Prüfung durch Muttersprachler organisieren.**
  - Kurmancî-Begriffe und Gegenstandsnamen (etwa „Wêneyê bavê“, „çayê çiyayê“), die ku- und ckb-Übersetzungen und kulturelle Details.
  - Dazu ein Sensitivity-Read durch kurdische Leser. Fragenkatalog vorbereiten.
- [x] **5.8 Titelbild anpassen.** Avîn als junge Frau statt als Kind, Kleidung wie beim Modell ([main_menu_bg.jpg](assets/textures/main_menu_bg.jpg)).

---

## Phase 6: Fundament und Testspieler

- [x] **6.1 Story-Flags als Dictionary.**
  - *Umgesetzt mit einer Abweichung:* Die Flags bleiben normale Variablen, damit `GameState.flag` überall weiter funktioniert. Neu ist die Tabelle `STORY_FLAGS` (Name → Standardwert, Kapitel), über die Speichern, Laden und Zurücksetzen laufen. Spielstand `version` 2 mit `flags`; Version 1 wird weiter gelesen. Ein neues Flag braucht jetzt zwei Zeilen statt vier.
  - Heute steht jedes Flag viermal in [GameState.gd](scripts/autoload/GameState.gd): Deklaration, Speichern, Laden, Zurücksetzen.
  - Künftig ein Dictionary mit Standardwerten, Reset-Listen pro Kapitel und `version` im Spielstand.
  - Bestehende Spielstände der Version 1 weiter lesen können.
- [x] **6.2 Gemeinsame Basisklasse `ChapterBase`.**
  - *Umgesetzt:* [scripts/chapter_base.gd](scripts/chapter_base.gd) mit gemeinsamen Node-Referenzen, `_connect_common_signals`, `_place_prop`, `_add_interact_zone`, `_attach_npc_animator`, `_on_nearest_interactable_changed`, `_on_save_requested`, `_restore_player_transform`, `_restore_objective`, `_update_npc_idles` und `_update_foliage_sway`. Alle drei Controller erben davon.
  - Darin: `_place_prop`, `_add_interact_zone`, `_attach_npc_animator`, `_on_nearest_interactable_changed`, das Grundgerüst zum Wiederherstellen und das Wiegen der Pflanzen.
  - Die drei Controller (900 bis 1300 Zeilen) erben davon.
- [x] **6.3 Automatische Tests.**
  - *Umgesetzt:* [tools/run_tests.tscn](tools/run_tests.tscn) / [tools/run_tests.gd](tools/run_tests.gd) (Headless-Lauf mit `-- --no-save`, 128 Assertions über alle Dialog-IDs/Bedingungen, Prolog, Kapitel I, Kapitel II bis zur Abschlusskarte sowie v2- und v1-Speichern/Laden-Rundreise) und [tools/capture_screenshots.gd](tools/capture_screenshots.gd) (ohne Projektklassen beim Namen).
  - Ein Durchlauf ohne Fenster mit `-- --no-save`: Pro Kapitel werden Interaktionen per Skript ausgelöst bis zur Abschlusskarte. Geprüft werden Dialog-IDs, Flags und eine Rundreise Speichern/Laden.
  - Dazu das Screenshot-Skript als `tools/capture_screenshots.gd` ins Repo übernehmen. Wichtig: darin keine Projektklassen beim Namen nennen, sonst bleiben die Szenen schwarz.
- [x] **6.4 Werkzeuge.**
  - [extract_strings.py:112](tools/extract_strings.py#L112) stürzt in der Windows-Konsole ab. Lösung: `sys.stdout.reconfigure(encoding="utf-8")`.
  - Die fehlenden ku- und ckb-Texte nachtragen (Stand heute je 12).
- [ ] **6.5 Windows-Build.** Export-Vorlagen im portablen Godot installieren, `export_presets.cfg` anlegen und den Build-Befehl dokumentieren.
- [ ] **6.6 Playtest.**
  - 3 bis 5 Personen, die das Spiel nicht kennen. Beobachten, nicht erklären.
  - Fragen vorher festlegen: Wo bist du hängengeblieben? Welche Figur ist dir im Kopf geblieben? Was hat die Wahl an der Schwelle für dich bedeutet?

---

## Nebenbei behoben

- **Schwarzer Bildschirm nach „Fortsetzen“.** Ein geladener Spielstand zeigt keine Kapitelkarte, und nur die Karte hob den Schleier. Jetzt blendet [chapter_transition.gd](scripts/ui/chapter_transition.gd) ihn beim Laden aus, in allen Kapiteln.
- **Alte Spielstände in Kapitel II** (Version 1) setzen Dayê nach der Position: hinter der Felsstufe gilt sie als hinaufgeholfen, in der Höhle sitzt sie.

---

## Später (nicht eingeplant)

- Nähere Gesprächskamera für Schlüsselszenen, denn die Figuren sind im Bild sehr klein.
- Dächer in der Prolog-Gasse ausblenden, wenn sie Avîn verdecken (Cutaway wie in der Höhle).
- Gamepad-Steuerung, freie Tastenbelegung, Textgröße, eine Option für weniger Flackern.
- Ein kurzer Moment bei den Verletzten in der Gasse: Avîn hält inne, ohne Interaktion.

## Prüfroutine nach jeder Phase

- [ ] Screenshot-Lauf über alle Kapitel und Vergleich mit dem Stand vom 2026-12-14.
- [ ] Einmal komplett durchspielen; über die Zeit alle drei Entscheidungen an der Türschwelle und beide Entscheidungen im Rat.
- [x] `python tools/extract_strings.py` meldet keine fehlenden Texte.
- [x] Keine CRLF-Zeilenenden in geänderten Dateien.

---

## Zweite kritische Durchsicht (2026-12-23)

Grundlage: Gesamtbewertung von Story, Atmosphäre, Look und Umsetzung. Umgesetzt:

- [x] **Gesprächskamera** (`CameraRig.frame_conversation`): Bei jedem Dialogknoten fährt die Kamera im Bogen nah und flach heran, über Avîns Schulter auf die Leute in ihrer Nähe und die Sprecher des Knotens. Ausweichen per Raycast, Avîn darf ihr Gegenüber nicht verdecken. Prüfwerkzeug: `tools/capture_dialogues.gd`.
- [x] **Logikfehler:** Nur der Hirtenjunge kam von der Straße (nicht zusätzlich „ein Mann aus den unteren Häusern“); „Ich habe versprochen, es dir zu sagen“ statt „nicht zu lügen“; Dayê geht im Prolog mit Şîrîn voraus; der Dorfbewohner in der Gasse heißt Silêman; der Schal hat ein eigenes Modell (`assets/models/red_scarf.tscn`).
- [x] **Ensemble:** Kein Lob mehr an Avîn; Hesen spricht in konkreten Erinnerungen (Zekiye, die Namen in den Liedern) statt in Sprüchen; der Titel fällt nicht mehr im Dialog; im Rat gibt es Streit (Rostem gegen Nesrîns Entscheidung, Gulê fährt ihn an); die Lüge an Hêvî wird mit Gulês Schweigen beantwortet. Avîn zögert in der Gasse und zittert nach dem Suchscheinwerfer.
- [x] **Wegbeschreibungen** aus den Dialogen in die Ziele verschoben; Gedankenstriche in den Dialogen von 70 auf 0 Zeilen, Auslassungspunkte von 31 auf 20.
- [x] **Kurdische Wörter dosiert:** Anreden und Kulturgegenstände bleiben, Alltägliches ist übersetzt (Eiche, Thymian, Höhle, Lampe, Brot, Tee). Kapitel II heißt „The Trail to the Cave“. Glossar entsprechend gekürzt.
- [x] **Gas für alle Spieler** angedeutet: Im Rat berichtet Şîrîn von der Familie aus dem Nachbartal (weißer Rauch, der nach Äpfeln roch).
- [x] **Suchscheinwerfer mit Folgen in der Geschichte** (`GameState.trail_spotted`): Şîrîn hat den Strahl stehen sehen, Rostem nennt es im Rat als Grund zum Aufbruch.
- [x] **Blick zurück vom Kamm** hängt von der Entscheidung ab: nach dem Warten Rauch über dem Dorf, nach dem Aufbruch in der Wolke nur Grau (der Nebel reißt dann nicht mehr auf).
- [x] **Intro/Nachwort:** Die Seite über die deutschen Lieferanten steht jetzt im Nachwort, nur mit belegbaren Aussagen (Urteil LG Darmstadt 1996: Bewährungsstrafen wegen Außenwirtschaftsgesetz; „Der Bundestag hat Anfal nicht anerkannt“ statt „mehrfach abgelehnt“).
- [x] **Kapitelzählung** ohne Akte: Prolog, Kapitel I bis III, „Ende von Kapitel III“, dann das Nachwort.
- [x] **Kapitel I:** Boden staubig-ocker statt fast weiß (las sich wie Schnee), Umgebungslicht weniger blau; Staub der Lastwagen im Tal ab der Dämmerung.
- [x] **Dachfeuer:** dichte, überlappende Flammen statt einzelner „Kerzen“.
- [x] **Oberfläche:** Ziel-Zeile tritt im Dialog zurück, Tastenhinweise verschwinden nach dem ersten Gespräch, Aufheben-Meldungen in gedämpfter Farbe.

Offen:

- [ ] **Neue Kurmancî- und Soranî-Texte prüfen lassen** (72 neu übersetzte Zeilen, siehe `docs/review_questions.md`), zusammen mit 5.7.
- [ ] **Echte Aufnahmen** für Wind, Feuer, Fluss, Regen, Hubschrauber und Hesens Stimme (4.1, 4.3); Herkunft von `theme_maqam_kurd.ogg` und `theme_prologue_village.ogg` klären.

---

## Stimmungs- & Setting-Überarbeitung (`v0.7.0`, 2026-12-23)

Grundlage: [evaluation_stimmung_setting.md](docs/evaluation_stimmung_setting.md). Umgesetzt:

- [x] **Default-Bildlook:** Modus `2` auf `Muted Pixel (360p)` ohne Tilt-Shift umgestellt; `load_settings()` speichert und respektiert die gewählte Stil-Einstellung.
- [x] **Klang:** Nahtloser Regen-Loop `assets/audio/amb_rain.ogg` für Kapitel III (ohne unpassenden Fluss auf dem Sattel); Höhle in Kapitel II ohne Hauptmenü-Musik; Kapitel III ohne recycelte `ridge_dawn`-Schleife; Kapitel-II-Pfad stark zurückgenommen.
- [x] **Dorf in Kapitel III:** Ohne grelle `SphereMesh`-Feuerkugeln, weiter entfernt, träger Rauch und zwei schwache Glutpunkte.
- [x] **Texte, Intro & UI:** Türschwellen-Tooltip entfernt, `gorge` im Prolog ersetzt, Kupferkrug verortet, Familie-am-Biegungs-Brücke zwischen Kap. I und II geschlossen, `azad_carried` verschlankt, `Keepsakes` → `Kept` / „Behalten“, Intro auf 4 Seiten gestrafft, optionale „History“-Seite im Hauptmenü ergänzt, Kapitel-I-Hinweis vor `daye_father`, weitere 8 Auslassungspunkte durch Punkte/ruhige Anfänge ersetzt.

---

## Kapitel IV: *The Border Valley* (2026-12-24)

- [x] **Szene, Weltbau & Ablauf** ([Chapter4.tscn](scenes/chapter4/Chapter4.tscn), [chapter4_set_builder.gd](scripts/chapter4/chapter4_set_builder.gd), [chapter4_controller.gd](scripts/chapter4/chapter4_controller.gd)): Spätsommerliches, trockenes Grenztal hinter dem Derbend-Pass mit Stacheldraht-Kontrollpunkt, Schranke, Wellblech-Posten, Namenslisten-Brett, Zeltlager, einem rußgeschwärzten Ofenfass (einzige Wärme) und kurdischem Nachbardorf hinter dem Ostzaun.
- [x] **Tonfall an der Grenze** ([chapter4.json](dialogue/chapter4.json)): Keine karikiert rassistischen Soldaten; kühle Bürokratie („Gäste“, Zählen ohne Namen der Vermissten), leise Solidarität über den Zaun (**Nazdar**, `border_bread`), Bapîr Hesens abgebrochener Lawik, Echos auf Prolog/Kap. I–III und ein echtes Schlussdilemma zur September-„Generalamnestie“ (`stay_camp` vs. `cross_back`). Historisches Nachwort läuft jetzt nach Kapitel IV.
- [x] **Übersetzungen (`de`, `ku`, `ckb`):** Alle 77 neuen Strings ergänzt (`extract_strings.py`: 542/542 in allen drei Sprachen).
- [ ] **Muttersprachler-Prüfung (offen):** Die 77 neuen Kurmancî- und Soranî-Zeilen aus Kapitel IV zusammen mit 5.7 prüfen lassen.

---

## Erzählung & Atmosphäre nach der Durchsicht (`v0.7.2`, 2026-12-24)

- [x] **Ende:** Die Karte zu `cross_back` erzählt jetzt vom eigenen Weg der Familie; das Nachwort beginnt mit einem Absatz zur Amnestie vom 6. September 1988 (geprüft an Human Rights Watch, *Genocide in Iraq*, Kap. 11 und 12). Nach den Namenslisten wird es im Lager Abend, die Amnestie kommt erst nach zwei Gesprächen. Der Posten spricht nur Brocken, der junge Soldat übersetzt leise.
- [x] **Gedächtnis:** Gulê, Hêvî und Azad sehen in Kapitel III und IV aus wie im Prolog; Gulê erinnert sich an die Gasse; „Acht.“ / „Mich selbst hatte ich nicht mitgezählt.“; Hêvî fragt an den Namenslisten nach ihrer Mutter.
- [x] **Pass:** Regen nur im Wolkenzweig, dichter Tiefennebel, viele kleine Schwaden; der Morgen des Wartens in der Höhle ist spielbar (`cave_morning`, Hirtenjunge); Avîn darf sich bewegen, während die Gruppe nachkommt.
- [x] **Bedrohung:** `trail_spotted` wirkt in Kapitel III nach; beim Überflug muss Avîn selbst in Deckung, sonst zieht Rostem sie herunter; Tastenhinweise nur noch in der Ziel-Zeile.
- [x] **Kapitel I:** „Zwei Tage, hat er gesagt. Jetzt sind es drei.“; Zeitsprung mit Blende in die Dämmerung; zwei kalte Feuerstellen.
- [x] **Leise Momente:** Hesens Gebet auf dem Pass, Rostems Cousin mit dem Gewehr der Regierung, ein weinender Säugling im Lager, Dayês Atem am Hang.
- [x] **Behoben:** Mam Rostem und Xaltîka Şîrîn saßen in der Höhle ohne Kleiderfarben (Figuren-Material fehlte an Sitzfiguren mit eigenem Modell); alte Figuren lehnten in Kapitel III und IV nach hinten statt nach vorn; das Nachwort passt auch auf Soranî auf den Bildschirm.
- [x] **Übersetzungen (`de`, `ku`, `ckb`):** 82 neue Strings, `extract_strings.py`: 595/595 in allen drei Sprachen.
- [ ] **Muttersprachler-Prüfung (offen):** Die 82 neuen Zeilen stehen in [review_questions.md](docs/review_questions.md), dazu drei neue inhaltliche Fragen (kurdischsprachiger Soldat, Gebet, Säugling).
- [ ] **Säugling und Atem anhören:** Beide sind synthetisch erzeugt (`tools/gen_audio.py voices`) und durch Aufnahmen ersetzbar.
