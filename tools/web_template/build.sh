#!/usr/bin/env bash
# Builds this game's web export template (web_release.zip) from Godot's source.
#   tools/web_template/build.sh <godot-source-dir> <output-zip>
# Needs Emscripten (the version Godot's own CI uses, see EM_VERSION in
# .github/workflows/web_builds.yml of the Godot tag) and SCons on PATH.
set -euo pipefail
src="$(cd "$1" && pwd)"
out="$(realpath -m "$2")"
here="$(cd "$(dirname "$0")" && pwd)"
jobs="${JOBS:-$(nproc)}"
cd "$src"
scons -j"$jobs" platform=web target=template_release arch=wasm32 profile="$here/profile.py" verbose=no warnings=no
zip_path="$src/bin/godot.web.template_release.wasm32.zip"
mkdir -p "$(dirname "$out")"
cp "$zip_path" "$out"
ls -l "$out"
