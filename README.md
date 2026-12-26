# no friends but the mountains

![Key Art](assets/textures/main_menu_bg.jpg)

A story-driven, atmospheric 3D narrative adventure set in the mountains of Kurdistan in 1988, built with **Godot 4 (Forward+ / GDScript)**.

Atmosphere and human storytelling take precedence over complex mechanics. The game follows **Avîn**, her mother **Dayê**, and their neighbors as they flee their burning village into the limestone ridges, carrying only what they could grab at the doorstep and each other.

*Inspired by "The Girl Who Couldn't Escape" by Arafat Artisy.*

---

## Chapters

- **Prologue — The Village (1988):** A short escape uphill through a burning mountain village. Choose what to carry from the family doorstep and help Dapîr Gulê and her grandchildren out of the alley.
- **Chapter I — The Ridge:** Cold overcast morning on a mountain ledge. Gather dry oak firewood for Xaltîka Şîrîn's dying fire, listen to neighbors, and speak with Dayê about those who did not return from the valley road.
- **Chapter II — The Trail to the Cave:** A dusk climb up a goat trail with Dayê on Avîn's arm and a brass oil lamp (`çira`) in the other hand, hiding from a sweeping searchlight on the way to a limestone cave, where the neighbors argue over whether to wait for those still on the road.
- **Chapter III — The Derbend Pass:** A crouched crossing over the exposed Derbend saddle, inside a rain cloud or under an open sky, depending on the council decision made in the cave.
- **Chapter IV — The Border Valley:** A barrier, a count, and a yard of tents behind wire. Name lists with nobody's name on them, bread under the fence, and news of an amnesty on a battery radio.

## Languages

Switchable in the main menu or settings:

- English (`en`)
- Deutsch (`de`)
- Kurdî — Kurmancî (`ku`)
- کوردی — Soranî (`ckb`)

## Controls

| Action | Input |
| :--- | :--- |
| Move | `WASD` / Arrow keys / Left-click on ground |
| Run | `Shift` / Double-click |
| Interact / Advance dialogue | `E` / `Space` / Click on person or object |
| Dialogue choices | `1` – `3` / Click |
| Cover or uncover the lamp | `F` |
| Carried items & keepsakes | `I` / `Tab` |
| Cycle visual style shader | `P` |
| Pause / Settings | `Esc` |

## Downloads

Pre-built releases for **Windows (x64)**, **macOS (Universal)**, **iOS (`.ipa`)**, and **Android (`arm64` `.apk`)** are published automatically via GitHub Actions under [Releases](https://github.com/mfindeisen/no-friends-but-the-mountains/releases).

## Running from Source

Requires **Godot 4.7+** (Forward+ / Vulkan).

```bash
git clone https://github.com/mfindeisen/no-friends-but-the-mountains.git
cd no-friends-but-the-mountains
godot --path .
```

To jump straight into a specific chapter without overwriting local save files:

```bash
godot --path . res://scenes/chapter3/Chapter3.tscn -- --no-save
```

## Performance & Benchmarks (Web)

Append query parameters to the web build URL to inspect frame times or run the built-in benchmark (results print to the browser console):

| Parameter | Effect |
| :--- | :--- |
| `?perf` | Show the live performance overlay from startup (FPS, avg/worst ms, draw calls, primitives, 3D render size). Toggle anytime with `F3`; while visible, `F4` toggles batching and `F5` cycles render scale (`auto` / `2x` / `1x`). |
| `?bench=<chapter>` | Skip menu/intro and benchmark `prologue`, `chapter1`, `chapter2`, or `chapter3` (`saving` disabled). |
| `&scale=1\|2` | Fix world render scale (instead of `auto`). |
| `&nobatch` | Disable `SurfaceMerger`, `StaticBatcher`, `CharacterBatcher`, and `ShadowProxies`. |
| `&noart` | Shade the style shader per window pixel instead of once per art pixel. |
| `&event=flare\|idle` | With `?bench=`, trigger illumination flares (Prologue) or stay idle and log hitches over 40 ms. |
| `&off=a,b` / `&ablate=a,b` | Switch cost factors off (`sunshadow`, `lights`, `particles`, `glow`, `outline`, `characters`, `smallshadows`, `fog`, `overlay`, `batching`, `proxies`, `charlod`, `batchlod`, `twins`, `rest`, …) or toggle them in-run to measure their cost. |
| `&proxycell=<N>` | Merge `ShadowProxies` in `N` m cells (default `0`: one per piece). |

Example:

```text
https://<host>/?bench=chapter1&scale=2
```

## Automated Tests & Localization

Run the headless end-to-end narrative, dialogue, localization, audio, and save/load test suite:

```bash
godot --headless --path . --import
godot --headless --path . res://tools/run_tests.tscn -- --no-save
```

Extract and verify localization coverage across all languages:

```bash
python3 tools/extract_strings.py
```

## Project Structure

```text
├── assets/          # 3D models (.glb), shaders, textures, audio, pixel UI
├── dialogue/        # Data-driven chapter dialogue JSON files
├── localization/    # Translations (de, ku, ckb)
├── scenes/          # Prologue, Chapter I-IV, characters, UI scenes
├── scripts/         # Autoloads, chapter controllers, set builders, animators
└── tools/           # Headless test suite, string extractor, asset generators
```

## Credits

Created by **Matthias Findeisen**.
