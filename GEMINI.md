# GEMINI.md — Project Context: *no friends but the mountains*

This file defines the narrative, visual, cultural, and technical rules for **no friends but the mountains**. Always read and respect these guidelines before creating scenes, scripts, assets, or dialogue.

---

## 1. Project Overview

* **Title:** `no friends but the mountains`
* **Genre:** Story-driven, atmospheric 3D narrative adventure
* **Engine:** Godot 4 (Forward+ / Vulkan renderer, GDScript)
* **Language:** All in-game text, UI, dialogue, and code identifiers/comments must be in **English**. The dialogue is a translation (the characters speak Kurdish), so keep Kurdish words for forms of address (Dayê, Xaltîk, Mam, Dapîr, Bapîr, keça min) and for things without a plain English word (kelîm, êlek, çaydan, tanûr, tizbî, lawik, tembûr); translate everyday things like the rest of the line (oak, thyme, cave, lamp, bread, tea). Leaving those in Kurdish marks the people as foreign in their own language. Item cards carry the Kurdish name in their `kurdish` line.
* **Localization:** English is the source text and the message id. Translations live in `localization/<code>/strings.json` (`de` German, `ku` Kurmanji, `ckb` Sorani in Arabic script) and are loaded by the `Localization` autoload; players switch language in the main menu or in Settings. Labels/Buttons/RichTextLabels translate English text automatically, so only `%s` templates and joined fragments need `tr()`. After adding or changing any player-facing English string, run `python3 tools/extract_strings.py` and add the missing entries for every language.
* **Setting:** Mountain villages and high limestone ridges in the north of Iraqi Kurdistan during the **1988 Anfal campaign**. The story draws on the book *The Girl Who Couldn't Escape* (Arafat Artisy); region, season and village details are still being researched against it (see `PLAN.md`, 5.0).
* **The place is never named in-game:** player-facing text stays general ("Kurdistan, 1988"). Do not write "Zagros" or a specific region/town into dialogue, items, objectives or cards; internal asset and node names (`zagros_*`) may stay.
* **Core Design Pillar:** Atmosphere and human storytelling take precedence over complex mechanics. Keep interactions simple, grounded, and emotionally resonant.

---

## 2. Narrative Tone & Cultural Authenticity

* **Grounded & Dignified:** Avoid melodrama, sensationalism, or voyeuristic violence. Convey tragedy through absence, smoke, cold, exhaustion, and quiet human resilience.
* **No Generic "Middle East / Desert" Clichés:** Kurdistan's mountains are rugged, rocky, wooded with oak, and alpine—NOT a yellow-filtered sand desert.
* **Not cozy:** The mood serves the subject. The world is cold, sparse and overcast by default; warmth exists only where characters make it (a rekindled fire, tea, the cave hearth, the lamp in Avîn's hand) and should read as something they achieved, not as decoration. No fireflies, flower carpets or lamps burning in daylight at a hiding place.
* **Poison gas is never shown:** no images of attacks or victims and no playable gas scene. It may be named indirectly, in words: the intro's history, a rumour, a story about another village, something seen from far away.
* **Absence, not spectacle:** Grief lives in what is missing and in what people do with their hands (counting bread, glasses, beads). Allow a single crack per character, then let them change the subject; never explain a loss in full.
* **Characters speak to each other, not to the player:** No tourist-guide exposition ("Kurdish shepherds have done X for generations"). A custom is shown through a personal memory instead ("Father tied one like this when I was small"). Go easy on landscape words (limestone, Zagros, mist) inside dialogue; the set already shows them.
* **No controls in dialogue:** Key hints belong in the HUD objective or the interaction prompt, never in a character's line and never in a whisper: a whisper is a character speaking. Directions ("under the oaks to the north", "across the stepping stones") belong in the objective too, not in a character's mouth.
* **No praise for the player:** Nobody thanks Avîn for what the player did or calls her brave, kind or clever. People react to what she does with their own needs and moods.
* **Friction is allowed:** The ensemble is not a choir of the wise. Rostem can be harsh, Gulê can lose her temper, the council can quarrel. At most one aphorism per character per chapter; Bapîr Hesen speaks in concrete memories (names, his wife Zekiye), not in proverbs about mountains.
* **Choices keep their weight:** Neither answer is rewarded. A comforting lie to Hêvî gets silence from Gulê, not approval.
* **Punctuation:** Few em dashes and ellipses; full stops carry the pauses.
* **Meaningful Tasks, Not Fetch Quests:** Simple survival tasks (asking for flatbread, gathering firewood, fetching water) are vehicles for quiet conversations, grief, and solidarity—never gamified checklists.
* **Authentic Kurdish Glossary (use consistently):**
  * `Dayê` — Mother
  * `Xaltîk` / `Xaltîka Şîrîn` — Auntie (respectful address for an older woman)
  * `Mam` / `Mam Rostem` — Uncle (respectful address for an older man)
  * `kiras û fîstan` — Traditional long Kurdish women's dress
  * `êlek` — Embroidered vest worn over the dress
  * `serpoş` — Draped headscarf
  * `şal û şapik` — Traditional Kurdish men's baggy trousers and jacket
  * `piştên` — Wide woven waist sash
  * `cemedanî` — Checkered traditional turban/headwrap
  * `kelîm` — Hand-woven geometric wool rug
  * `nanê tîrî` — Thin traditional Kurdish flatbread
  * `çaydan` — Stacked metal teapot
  * `tanûr` — Clay bread oven
  * `dar` — Protruding dark timber roof beams
  * `berû` — Zagros dwarf oak tree

---

## 3. Story Structure (Vertical Slice)

Chapters are numbered I to IV without acts (Prologue, Chapter I *The Ridge*, Chapter II *The Trail to the Cave*, Chapter III *The Derbend Pass*, Chapter IV *The Border Valley*); the historical afterword follows the last end card.

### Prologue: *The Village (1988)*
* **Format:** Short, linear, tightly directed 3–5 minute escape corridor leading uphill from the family courtyard to a rocky mountain pass.
* **Atmosphere:** Dusk/night, burning flat earthen roofs, rising smoke and glowing embers, distant rumble/helicopter pulse, sweeping searchlight in the haze, fleeing villagers.
* **Dapîr Gulê (mid-alley):** Halfway up the burning alley an old woman, Dapîr Gulê, sits against a terrace wall with her grandchildren Azad and Hêvî; her knees gave out. Avîn must stop: she helps her up and walks her to the pass arm in arm (slow, no running) while the children follow. Below the crest the three go on alone. Stored as `GameState.prologue_escort` ("", "escorting", "done").
* **Key Choice:** At the family doorstep, Avîn can choose to grab the heavy rolled **`kelîm`** (briefly slows movement), take her father's **`family photograph`**, or **leave everything and run**. This choice is stored in `GameState` and alters Dayê's dialogue and visuals in Chapter I.

### Chapter I: *The Ridge*
* **Format:** Small, explorable mountain ledge hub the next morning.
* **Atmosphere:** Stark contrast to the Prologue—cold alpine dawn/overcast sky, pale mist drifting across limestone cliffs, silence broken only by wind, a mountain stream, and a dying campfire.
* **Core Narrative Loop:**
  1. Speak with **Dayê** under the makeshift shelter (she reacts to Avîn's Prologue choice).
  2. Speak with **Xaltîka Şîrîn** by the nearly dead campfire; she has dough for `nanê tîrî` and her `çaydan`, but needs dry firewood.
  3. Gather dry oak firewood beneath the `berû` trees to the north.
  4. Optional moments: kneel by the cold **mountain stream** (cold water), gather `cehter` across the footbridge (mountain tea), find the shepherd's `tizbî` in the old wall, speak with **Mam Rostem** overlooking the valley road (his own roof burned last night), **Bapîr Hesen** under the northern tarp, and **Dapîr Gulê** with Azad and Hêvî by the stone ruin (their mother Nesrîn was not at the shepherds' huts; Hêvî watches for her red scarf).
  5. Return firewood to Xaltîka Şîrîn to revive the fire and receive warm `nanê tîrî` ("I made one sheet too many. My hands still count for Berzan."), then bring it back to Dayê.
  6. The bread scene runs on (`"next"`) into the talk about **Father**: he said two days and it is three (Dayê says no more than that; Avîn looks at her hands), Berzan was with him; none came back. Avîn answers with hope or silence. Only then does the dusk fall: a fade, the light is gone, Dayê says "You slept. I let you.", and Mam Rostem warns of trucks on the road.
* **The ridge is emptier than it was at night:** two cold fire pits lie where other families sat (`OrganicFX.cold_fire_pit`); Şîrîn: "The ones with strong legs left before light."
* **Dapîr Gulê remembers the alley:** her greeting depends on `prologue_waited_for_dapir_gule` (walked with them, or got them on their feet and went on).

### Chapter II: *The Trail to the Cave*
* **Format:** Dusk climb up a goat trail, Dayê on Avîn's arm the whole way (`TrailCompanion`), the brass `çira` in the other hand (F covers it under the shawl). Mam Rostem speaks with them at the start, then goes ahead to watch the bend. A rock step where Dayê must rest and Avîn helps her up. A helicopter searchlight sweeps the bend: if it catches the open flame it stops on them, Dayê pulls Avîn down against the rock, and they wait until it moves on (no game over). A cairn with red wool (Father tied one like it): after a hopeful answer on the ridge, "if he is in these mountains, he knows to follow them"; after silence, one more stone and neither says his name. Then the hidden cave (`şikeft`), where Dayê lets go and sits down on her bedding.
* **In the şikeft:** after lighting the hearth, optional moments with Xaltîka Şîrîn (she counts six glasses; if Avîn carries the `tizbî`, it goes to her: "one for every step he still has to climb"; if she carries Father's photograph, she shows it: "hold it up to the fire") and with Dapîr Gulê (Mam Rostem carried her up; Azad asleep, Hêvî watching the cave mouth).
* **Echo of the doorstep choice, at Azad:** with the kelîm, Avîn lays Dayê's kelîm over the shivering boy (`gave_kelim`); with empty hands, she carries him to the warm stones (`carried_azad`): "I brought nothing from home, Dapîr. Only people."
* **If the searchlight catches the open flame** (`GameState.trail_spotted`): Avîn's hands shake and Dayê holds her up; Şîrîn saw the beam stop, and in the council Rostem counts it as a reason to leave ("if they come looking, they'll start here").
* **Council (end of Chapter II):** a real dilemma, both sides with a cost, and a quarrel: Şîrîn reports the family from the next valley (white smoke that smelled of apples, the one hint of gas every player hears), Rostem says Nesrîn chose the long path herself, Gulê snaps back at him, and Rostem grudgingly lets Avîn decide. *Leave at first light* while the cloud hides the Derbend pass (Dayê's strength, the bread) but anyone still coming finds an empty cave: they leave a cairn with red wool and Şîrîn's full `çaydan`. *Wait one morning* for Nesrîn and anyone else on the road, knowing that if the cloud lifts they cross the pass in the open. Stored as `GameState.chapter2_choice`.
* **The morning of waiting** (only after *wait one morning*, `GameState.cave_morning`): played, not told. The light outside turns from night to grey while Avîn covers the embers with Şîrîn and sits with Hêvî at the cave mouth, watching the path. The one who comes up out of the fog is a shepherd's boy. He tells the men something with his face to the rock; the player hears one word of it.

### Chapter III: *The Derbend Pass*
* **Format:** A crouched crossing from stone to stone. Avîn goes ahead, stands up and waves; the others follow while she stays free to move, and they talk once everyone is there. She is never frozen to watch people walk.
* **The council decides the weather:** *left at first light* = inside the cloud, dense grey depth fog, rain and rain sound (keep volumetric fog low: without a light near it, it turns the void beside the ridge black instead of grey). *Waited* = open sky, puddles but no rain, a long view.
* **The helicopter:** under the open sky Avîn has a few seconds to get behind a stone by herself (`COVER_STONES`); if she stays in the open, Mam Rostem runs out and pulls her down (no game over). In the cloud the rotors pass above the grey, and only if the searchlight had found her lamp (`trail_spotted`) do they turn and fly the same line again, lower. After waiting, Rostem instead tells her that soldiers were at the cave mouth an hour after them, because of that light.
* **Bapîr Hesen prays** on his spread coat behind the second stones while Rostem watches the sky. Nobody comments on it.
* **The scarf:** it has been wet for longer than one night (Gulê says so when she takes the end of it). Hêvî wears it; a strand of the red wool goes round Azad's wrist.

### Chapter IV: *The Border Valley*
* **Format:** Dry, dusty late-summer valley floor descending from the Derbend pass to a barbed-wire border checkpoint and penned temporary tent yard (`z = 12` to `-40`). No music loop; only wind, footsteps, and the single blackened stove drum fire.
* **Tone at the border:** No caricatured racist soldiers. Clipped, bureaucratic border control (**Border Guard**, **Young Sentry**): the guard speaks only scraps of a language that isn't his ("Rope. Bundles. One."), and the young sentry says it again under his breath in theirs, looking at the rope or at his boots. Avîn says seven, the guard counts eight: she had not counted herself. They call the arrivals *"guests"* (no papers, no missing names written down) and lift the drop-bar barrier into the yard. Across the eastern wire, **Nazdar** (a local Kurdish woman) quietly pushes cloth-wrapped flatbread beneath the bottom wire while the sentry stares down at his boots. That the sentry speaks Kurdish is our invention, not a documented case; keep it quiet and never make him a helper.
* **Echoes & Absence:** Pinned name-list sheets with blank bottom lines (no Father, no Berzan, no Nesrîn; echoes `father_answer` and `has:photograph`); Xaltîka Şîrîn counting bowls ("Seven bowls. No, eight, with you.") and sharing Nazdar's bread (`border_bread`); Dapîr Gulê with Azad and Hêvî (`gave_kelim`/`carried_azad` and `hevi_scarf_answer`); Bapîr Hesen humming two low notes of his `lawik` and stopping ("This isn't the other side. It's just another yard with a fence.").
* **At the name lists** Hêvî comes over and asks whether her mother is on them ("You said she went on ahead. This is ahead."; wording follows `hevi_scarf_answer`).
* **Evening:** after the lists the light goes. Families sit by a ground fire, two people tie bundles at the far fence, once an infant cries between the tents. The amnesty news waits until Avîn has sat with at least two of her own people or Nazdar (`_amnesty_news_ready`).
* **Dilemma (end of Chapter IV):** Radio word of the September "general amnesty". Neither answer is rewarded: *stay behind the wire as guests* (`stay_camp`) or *follow the families back towards the amnesty road* (`cross_back`). Stored as `GameState.chapter4_choice`; the end card cross-fades into the historical afterword, whose first paragraph says what the amnesty was worth (Human Rights Watch, *Genocide in Iraq*, 1993).

### Story threads (keep consistent)
* **Father** (unnamed in dialogue): went down to the valley road with the men of the lower houses three days before the Prologue; not seen since. He said two days. Never confirmed dead. Avîn hopes; Dayê cannot yet.
* **Berzan**, Xaltîka Şîrîn's son, went with them. She counts things.
* **The cousin's rifle:** Mam Rostem's cousin joined the government militia in the spring so that his village would be left standing. It isn't standing (Rostem, on the amnesty).
* **Eight people:** Avîn, Dayê, Şîrîn, Rostem, Hesen, Gulê, Hêvî, Azad.
* **Nesrîn**, mother of Azad and Hêvî, went ahead with the baby and never arrived; red scarf.
* **Hêvî's promise:** on the ridge Avîn promised to tell her the moment she sees a red scarf; Hêvî holds her to it at the council, and on the Derbend pass the scarf hangs in the thorns (hope or truth).
* **Gas, in words only:** the family from the next valley at the council (all players); after waiting, the shepherd's boy's report that the orchards by the river went silent (Bapîr Hesen on the pass). The boy is the only one who came up from the road; he is seen in the morning of waiting at the cave.
* **The look back from the crest:** after waiting, the sky is open and Dayê sees smoke where the roofs were; after leaving in the cloud she sees nothing but grey.
* **Red wool** on cairns: the shepherds' way-marking, Father's memory, and the sign left for whoever comes after.

---

## 4. Cast of Characters

Characters must be clearly recognizable as Kurdish through silhouettes, garments, and dialogue portraits:

* **Avîn (Protagonist):** Young Kurdish woman. Deep teal-blue `kiras û fîstan`, burgundy embroidered `êlek` with gold trim, pale `serpoş`. Quiet, observant, protective of her mother.
* **Dayê (Mother):** Older woman seated at the shelter. Muted plum/maroon `kiras û fîstan`, dark vest, warm cream `serpoş`. Exhausted, steady, deeply loving.
* **Xaltîka Şîrîn (Neighbor):** Practical, resilient village woman tending the fire. Moss-green dress, ochre/saffron `êlek`, light headscarf.
* **Mam Rostem (Elder):** Standing watch at the cliff edge. Earthy olive/grey `şal û şapik`, patterned `piştên`, black-and-white checkered `cemedanî` turban, grey mustache. Counts people, not houses; carries Dapîr Gulê up to the cave on his back. His father hid on the same ledge in '63; Şîrîn's fire worries him more than the trucks. Practical to the point of harshness.
* **Silêman:** the villager who shouts at Avîn in the Prologue alley (every speaker has a name).
* **Bapîr Hesen (Dengbêj):** Old singer under the northern tarp; his tembûr stayed behind, so he hums the `lawik` alone. Carries the village "inside his chest".
* **Dapîr Gulê, Azad and Hêvî:** The grandmother Avîn walks out of the burning alley in the Prologue, and her grandchildren (a boy and a girl). Built by `GuleFamily` from the same `VillagerLook` seeds as in the Prologue (`GrandmotherEscort`), so they are recognisable on the ridge, in the cave, on the pass and in the camp (walking figures: `GuleFamily.setup_walker`).
* **Border Guard & Young Sentry (Chapter IV):** Olive-drab border personnel at the checkpoint barrier. Procedural, tired, quiet bureaucracy—no caricatured hostility.
* **Nazdar (Chapter IV):** Local Kurdish woman from the village beyond the eastern wire who passes warm flatbread under the fence before the guard turns back.

---

## 5. Visual Direction & Color Palettes (Godot 4 Forward+)

* **Rendering Style:** Atmospheric stylized 3D (clean sculpted low-to-mid-poly geometry, tactile PBR textures for limestone/mudbrick/woven wool, ACES Filmic tonemapping, `PCFSoft` shadows, volumetric fog/mist).
* **Camera:** Elevated 3/4 cinematic perspective camera (`FOV ~36–40°`) with smooth damping following Avîn. **Conversation shots** (`CameraRig.frame_conversation`, called at every dialogue node): the camera orbits down and in, over Avîn's shoulder onto the people near her and whoever speaks in the node (found by node name: "Daye", "XaltikaSirin", "MamRostem", ...; name new character nodes after the speaker). It avoids rocks and walls by raycast and keeps Avîn from covering her partner. A custom cinematic pan overrides it, and a node with `"camera": "wide"` keeps the follow view (each chapter's opening lines, so the place is seen first). The pixel grid follows the camera distance (`CozyStyleOverlay.view_zoom`, set by CameraRig): closer views get a coarser art grid in a few steps, so close shots stay as pixelated as the follow view.
* **Sound cues in dialogue:** a line may carry `"cue": "hum"` / `"hum_short"` (Bapîr Hesen's hummed lawik, `assets/audio/amb_hum.ogg`, a synthesised stand-in for a recorded dengbêj).
* **Visual Hierarchy:** Keep environments desaturated so that human clothing and firelight naturally draw the player's eye.
* **Pixel-art surfaces (`WorldStyle`):** Every chapter calls `WorldStyle.stylize(self)` after building its set. It restyles flat Blender materials by name (foliage / stone / wood / earth / cloth) with near-white pixel detail textures and three-step lighting (`stylized_foliage`, `stylized_surface` shaders). Name new materials with those words (e.g. `Mat_FoliageX`, `Mat_LimestoneX`) so they pick up the look; characters get a rim light via `HumanoidAnimator.bind_to_model`.
* **Ground (`GroundKit`):** Terrain uses `GroundKit.terrain_material` (dithered macro patches + grass on flat wild ground). Vertex colour alpha = wildness (0 trodden path, 1 open ground). Grass/flower/thorn tufts and pebbles are scattered with `GroundKit.scatter_tufts` / `scatter_pebbles` on a `GroundKit.Grid`. Detail textures are generated by `tools/gen_style_textures.py`.

### Color Palette Contrast
| Layer | Prologue: The Village (Fire & Panic) | Chapter I: The Ridge (Cold & Clarity) |
| :--- | :--- | :--- |
| **Base Environment** | Deep Night Blue `#161B26`, Soot Grey `#2A2B2E`, Dark Clay `#4A3B32` | Limestone Grey `#7B7F82`, Cool Ochre `#A89578`, Dry Moss `#4D5945` |
| **Accents** | Fire Orange `#E85D22`, Ember Gold `#F2A93B`, Dark Crimson `#7A1F1F` | Faded Indigo `#354C6B`, Muted Wine `#7D3338`, Cloud White `#D6DCE0` |
| **Lighting & Fog** | Flickering point lights, hard shadows, dense warm-grey smoke | Cool diffuse overcast sky light, soft shadows, pale blue-grey fog `#9EAAB5` |

### Key Environmental Motifs
* **Village & Architecture (Prologue — Iraqi Kurdistan, Zagros Mountains, 1988):**
  * **Macro Layout & Terracing:** Organic, stepped cluster of flat-roofed homes built into gentle terraced hillside slopes and elevated valley benches (never a tight vertical river canyon), where the flat roof of a lower house sits level with the courtyard or alley of the house above; connected by narrow winding unpaved dirt alleys, rough limestone steps, and low dry-stone retaining walls.
  * **Stone-and-Mud Hybrid Construction:** Foundations, lower plinths, steps, and retaining walls of dry-stacked or mud-mortared pale Zagros limestone rubble; main walls of rough stone coated in thick hand-applied earthen mud-straw plaster (`kahgel`) with natural weathered patches and corner quoins where pale limestone peeks through.
  * **Flat Roofs, Openings & Details:** Compacted flat earthen roofs with uneven hand-packed edges, stone/mud drainage spouts (`mizrab`), cylindrical limestone roof rollers (`banger`), and protruding round dark oak/poplar `dar` roof beams; rustic wooden roof ladders and simple timber-post verandas (`eywan`); small deeply recessed rectangular windows with weathered timber frames/shutters and low sturdy plank doors on rough stone thresholds; enclosed courtyards with outdoor clay `tanûr` ovens, stacked firewood, clay `kûze` water jugs, wooden benches, and sparse 1980s grounding (occasional weathered corrugated-iron awning or rough cement plinth repair).
  * **Color Palette & Exclusions:** Muted matte sun-baked earthy tones (warm sand-tan, dusty ochre, pale buff clay, weathered off-white limestone, dark sun-aged wood). NO pitched/gabled/red-tiled roofs, NO medieval half-timbered or cozy fantasy cottages, NO smooth featureless desert adobe cubes lacking stone foundations, NO modern multi-story concrete apartment blocks or paved asphalt, NO hanging fantasy street lanterns on wooden posts.
  * **Generator:** `tools/gen_kurdish_village.py` (run with Blender) rebuilds `kurdish_house.glb`, `kurdish_house_low_hut.glb`, `kurdish_house_stone_tower.glb`, `kurdish_house_terrace.glb`, `tanur_oven.glb`, `kurdish_wooden_ladder.glb`, and `assets/models/blend_src/kurdish_village_houses_1988.blend`.
* **Mountains & Geology (Late Summer / Early Autumn — Iraqi Kurdistan Zagros fold-and-thrust belt: Amedi, Duhok, Barzan, Rawanduz, Safeen):**
  * **Macro Topography:** Long, continuous, parallel folded anticlinal mountain ridges and broad, flat-topped or gently sloping limestone plateaus; prominent stepped limestone escarpments and tiered rock benches running horizontally or at a gentle dip angle; open, wide mountain valleys with terraced slopes (avoid narrow sheer vertical slot canyons unless specifically requested).
  * **Meso Forms:** Clearly layered sedimentary rock strata (horizontal and tilted bedding planes) fractured into blocky, angular ledges and stepped overhangs; loose talus/scree slopes, fractured limestone slabs, and weathered boulders at cliff bases and along paths; natural shallow limestone caves (`şikeft`) eroded into cliff strata; unpaved rocky goat trails with dry-stone shepherd's cairns.
  * **Micro Surface & Color Palette:** Sun-baked, dry, matte, chalky sedimentary limestone and dolomite interspersed with softer marl/clay bands — pale warm light grey (`#C9C0B0`), chalky off-white (`#DED5C4`), buff/sand-tan (`#C5B193`), dusty cream (`#D6C9B2`), muted pale ochre-brown (`#A89275`). Even in cool twilight or overcast dawn lighting, rock retains a dry, pale, chalky-warm undertone rather than turning into wet, dark blue-black slate.
  * **Strict Exclusions:** NO sharp jagged triangular alpine peaks or Matterhorn spires; NO dark, wet, shiny granite or black volcanic basalt; NO heavy lush green moss covering rock faces (keep rock dry and arid; at most very sparse muted dry crevice lichen); NO snow-capped peaks or glaciers.
  * **Generator:** `tools/gen_zagros_geology.py` (run with Blender) rebuilds the mountain, cliff, boulder, and stone-prop assets (`zagros_mountain_peak.glb`, `zagros_cliff_wall.glb`, `limestone_rock.glb`, `zagros_sikeft_cave.glb`, cairns, walls).
* **Vegetation & Flora (Late Summer / Early Autumn 1988 — Zagros Forest-Steppe):**
  * **Macro Distribution:** Open, semi-arid mountain forest-steppe rather than closed canopy — widely spaced, low, gnarled trees and scrub bushes speckled over pale limestone slopes and dry grassy benches. Vegetation becomes noticeably greener and denser only in narrow riparian bands along snowmelt streams, springs, and irrigated valley floors.
  * **Trees & Shrubs (Slopes & Ridges):** Dominant stunted, wind-shaped Zagros dwarf oaks (`berû` / *Quercus brantii*, *Quercus infectoria*) with dark twisted trunks, gnarled limbs, and sparse irregular canopies; secondary scattered wild pistachio, hawthorn, and hardy prostrate juniper clinging to rocky ledges; dry fallen oak deadwood collecting naturally beneath rock overhangs and tree bases.
  * **Ground Cover & Herbs:** Parched late-August/September straw-tan, tawny, and bleached-gold grass tufts interspersed with bare dusty soil and limestone scree; wild mountain thyme (`cehter`) growing in low woody cushions between shaded limestone rocks near water (silvery-green leaves, muted dusty-lavender blossoms); low thorny scrub, dry thistles, and sparse dry crevice lichen.
  * **Village & Valley Floor Flora:** Terraced family orchards (`baxçe`) with walnut, pomegranate, fig, almond, and olive trees bordered by dry-stone walls; tall slender poplar trees (`spîndar`) and willow scrub marking village springs, irrigation channels, and valley rivers.
  * **Color Palette & Exclusions:** Matte, dry, sun-baked late-summer/early-autumn tones (dusty olive green, muted sage, weathered grey-green, dry straw-tan, warm ochre, subtle russet/amber on oak leaves). NO alpine pine, fir, or spruce silhouettes; NO lush wet emerald meadows or manicured grass; NO bright colorful fairy-tale wildflowers; NO dense closed forest canopies.
  * **Generator:** `tools/gen_zagros_vegetation.py` (run with Blender) rebuilds `beru_oak.glb`, `zagros_oak_gnarled.glb`, `zagros_pistachio_scrub.glb`, `zagros_juniper_ledge.glb`, `zagros_deadwood_branches.glb`, `zagros_shrub_thyme.glb`, `cozy_foliage_tuft.glb`, `mountain_flowers.glb`, `cehter_thyme_bundle.glb`, `firewood_bundle.glb`, `zagros_pomegranate_tree.glb`, `zagros_poplar_spindar.glb`, `zagros_orchard_walnut.glb`, and `assets/models/blend_src/zagros_vegetation_1988.blend`.

---

## 6. Technical & Godot 4 Architecture Rules

### Folder Structure
```text
res://
├── GEMINI.md
├── scenes/
│   ├── prologue/        # Village escape scene & props
│   ├── chapter1/        # Mountain ridge camp scene & props
│   ├── characters/      # Player (Avin) & NPC scenes
│   └── ui/              # DialogueBox, HUD, ChapterTransition
├── scripts/
│   ├── autoload/        # GameState.gd, AudioManager.gd
│   ├── player/          # Movement, click-to-move, interaction ray/area
│   └── dialogue/        # Dialogue controller
├── assets/
│   ├── models/          # .blend / .glb files
│   ├── textures/        # PBR maps (limestone, mudbrick, kelim, fabric)
│   └── audio/           # Wind, fire crackle, gravel footsteps, stream, duduk drone
└── dialogue/            # Data-driven JSON or Dialogue Manager files
```

### Coding & Scene Standards
1. **Typed GDScript:** Always use static typing (`var move_speed: float = 4.0`, `func interact() -> void:`) for clarity and fewer runtime bugs.
2. **State Management:** Store all narrative flags (`prologue_choice`, `talked_to_daye`, `has_wood`, `has_water`, `has_bread`, `fire_restored`) in a single Autoload singleton (`GameState.gd`).
3. **Data-Driven Dialogue:** Keep dialogue text and branching conditions in `res://dialogue/` rather than hardcoding long strings inside character scripts. A line's `"if"` takes `flag`, `!flag`, `flag=value`, `flag!=value` or `has:item`, joined with `" & "` when several must hold.
4. **Controls:** Support both **WASD / Arrow keys** and **Click-to-Move** (`NavigationRegion3D` or ground raycast), plus **`E` / `Space`** for contextual interaction and **`1–3`** for dialogue choices.
5. **Modular Scenes:** Build reusable sub-scenes for props (terraced house modules, fire emitters, dwarf oaks, interactable markers) so scenes stay clean and easy to iterate via Godot MCP.
6. **MCP & Git Discipline:** Before making large structural changes, keep edits focused and verifiable by running the scene and checking Godot debug output via the Godot MCP server.
7. **Versioning (`project.godot`):** `config/version` in `project.godot` (`MAJOR.MINOR.PATCH`, e.g. `"0.4.0"`) is the single source of truth for the game version and is read dynamically by `MainMenu`. Whenever gameplay, visual, audio, or bugfix changes are made before a commit, automatically bump `config/version` in `project.godot` (`PATCH` for fixes/polish, `MINOR` for new chapters or major features).
