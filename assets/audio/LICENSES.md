# Audio: origin and licences

Every file here should have a line in this table. When a recording replaces a
synthesised loop, add its source, author and licence (CC0 preferred) and keep the
link to the original page.

| File | Origin | Licence |
| --- | --- | --- |
| `amb_wind.ogg`, `amb_wind_soft.ogg` | Synthesised, `tools/gen_audio.py ambience` | Own work |
| `amb_rain.ogg` | Synthesised, `tools/gen_audio.py rain` | Own work |
| `amb_fire.ogg` | Synthesised, `tools/gen_audio.py ambience` | Own work |
| `amb_river.ogg` | Synthesised, `tools/gen_audio.py ambience` | Own work |
| `amb_rotor.ogg` | Synthesised, `tools/gen_audio.py ambience` | Own work |
| `amb_hum.ogg` | Synthesised, `tools/gen_audio.py hum` (Bapîr Hesen's hummed lawik, stand-in for a recorded dengbêj voice) | Own work |
| `theme_ridge_dawn.ogg` | Synthesised, `tools/gen_audio.py music` | Own work |
| `sfx/step_*.wav` | Synthesised, `tools/gen_audio.py steps` | Own work |
| `sfx/foley_*.wav` | Synthesised, `tools/gen_audio.py foley` | Own work |
| `sfx/voice_infant.wav`, `sfx/voice_breath_*.wav` | Synthesised, `tools/gen_audio.py voices` (stand-ins for recordings) | Own work |
| `theme_maqam_kurd.ogg` | Not documented (added with the main menu, Dec 2026) | **To fill in** |
| `theme_prologue_village.ogg` | Not documented | **To fill in** |

## Still wanted (PLAN.md 4.1)

The synthesised ambience loops are stand-ins. Recordings to look for, ideally CC0:
wind on a bare ridge, an open wood fire, a mountain river, a distant helicopter, and
perhaps far-off flock bells. Keep the file names, so the game picks them up without
code changes (`AudioManager.BED_PATH`, mono for fire/river/rotor because they are
also used as positioned sources).
