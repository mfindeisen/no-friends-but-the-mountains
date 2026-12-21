# SCons profile for this game's own web export template (Godot 4.7.2, threads, wasm32 like the official one).
# Same compiler settings as the official template; only engine parts the game never uses
# are left out, so the download gets smaller. Pass with: scons profile=.../profile.py
#
# If the game starts using something listed as off here (navigation, 2D physics, XR, MP3,
# video, glTF loading at runtime, CSG, GridMap, networking, ...), turn it back on and
# rebuild: the official template stays the reference (tools/web_template/README.md).

# platform, target and arch are passed on the command line by build.sh: the web
# platform's own defaults (target=template_debug) override them in a profile.
threads = "yes"
production = "yes"
debug_symbols = "no"
use_closure_compiler = "yes"

# Build options (engine features)
disable_navigation_2d = "yes"
disable_navigation_3d = "yes"
disable_physics_2d = "yes"
disable_xr = "yes"
minizip = "no"  # no ZIP packs or ZIPReader
brotli = "no"  # only WOFF2 fonts need it; the game ships TTF
graphite = "no"  # SIL Graphite fonts

# Modules: only those the game uses at runtime
modules_enabled_by_default = "no"
module_gdscript_enabled = "yes"
module_freetype_enabled = "yes"
module_text_server_adv_enabled = "yes"  # HarfBuzz + ICU: Sorani (Arabic script) shaping
module_svg_enabled = "yes"  # default theme icons are drawn from SVG at startup
module_godot_physics_3d_enabled = "yes"
module_meshoptimizer_enabled = "yes"  # LOD generation at load (StaticBatcher, CharacterBatcher)
module_noise_enabled = "yes"  # FastNoiseLite (fire, ground, mountains)
module_ogg_enabled = "yes"
module_vorbis_enabled = "yes"
module_webp_enabled = "yes"  # lossy/lossless textures
