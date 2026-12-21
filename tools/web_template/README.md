# Game web template

The browser build uses its own Godot export template: the same engine version and
compiler settings as the official `web_release.zip` (threads, wasm32, size-optimized),
without the engine parts the game never uses (see `profile.py`). The download gets smaller;
the game behaves the same.

**CI** (`pages.yml`, `release.yml`) builds it through `.github/actions/web-template`.
The build takes about half an hour and is cached until the Godot version, the Emscripten
version or anything in this folder changes. If it fails, the export falls back to the official
template with a warning.

**Locally**, the editor and `godot --export-release "Web"` keep using the official template
(the committed `export_presets.cfg` names none). To try the game template:

```sh
git clone --depth 1 --branch 4.7.2-stable https://github.com/godotengine/godot.git ~/godot-src
source ~/emsdk/emsdk_env.sh   # emsdk with Emscripten 4.0.11 (EM_VERSION in Godot's web_builds.yml)
tools/web_template/build.sh ~/godot-src build/web_template/web_release.zip
```

Then set *Custom Template > Release* of the Web preset to that zip (do not commit it).

**When the game starts using something new** (navigation, 2D physics, XR, MP3, video,
CSG, GridMap, networking, glTF loading at runtime, RegEx at runtime...): turn it on in
`profile.py`. Missing classes show up in the browser console as
`Cannot get class` / parse errors in scripts that name them.

**New Godot version:** update the tag in the workflows as usual and `em-version` in
`.github/actions/web-template/action.yml` to the `EM_VERSION` of that tag's
`.github/workflows/web_builds.yml`.
