#!/usr/bin/env python3
"""Collect every player-facing English string (the msgids for localization).

Sources:
  * dialogue/*.json        speaker names, line text, choice labels; intro.json pages
                           (kicker, body)
  * scenes/**/*.tscn       `text = "..."` properties
  * scripts/**/*.gd        string literals that read like prose (contain a space and a
                           letter), plus single-word literals listed in EXTRA below

Usage:
  python3 tools/extract_strings.py            # print msgids missing from each locale
  python3 tools/extract_strings.py --all      # print every msgid as JSON
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
LOCALES = ["de", "ckb", "ku"]

# Single-word UI strings that the "has a space" heuristic misses.
EXTRA = [
    "Gentle", "Fast", "Normal", "Fullscreen", "Windowed", "Prologue", "Language",
    "Afterwards", "Keepsakes", "Carried", "Loading", "Smooth", "Auto", "Sharp",
]

# Scene placeholders that code always overwrites before they are shown.
IGNORE = {
    "I  Carried  0", "Visual Style:  Cozy Pixel", "Display:  Windowed",
    "Dialogue Speed:  Normal", "World:  Smooth", "E   Examine",
    "Language  ‹ English ›", "Kurdî (Kurmancî)", "Graphics:  Auto",
}

# Literal fragments that are code, not text.
CODE_HINTS = ("res://", "user://", "#", "%0", "::", "_zone", "Zone", "window.", "shader_type", "%.2f", "[F4]")
GD_STRING = re.compile(r'"((?:[^"\\]|\\.)*)"')


def _is_prose(s: str) -> bool:
    if " " not in s.strip() or not re.search(r"[A-Za-zÀ-ž]{3,}", s):
        return False
    if any(h in s for h in CODE_HINTS):
        return False
    return True


def from_dialogue(out: dict) -> None:
    for f in sorted((ROOT / "dialogue").glob("*.json")):
        data = json.loads(f.read_text(encoding="utf-8"))
        for node in data.values():
            if isinstance(node, list):  # intro.json: {"pages": [{"kicker", "body"}]}
                for page in node:
                    for field in ("kicker", "title", "body"):
                        out.setdefault(page.get(field, ""), f.name)
                continue
            for line in node.get("lines", []):
                out.setdefault(line.get("speaker", ""), f.name)
                out.setdefault(line.get("text", ""), f.name)
            for ch in node.get("choices", []):
                out.setdefault(ch.get("label", ""), f.name)


def from_scenes(out: dict) -> None:
    for f in sorted((ROOT / "scenes").rglob("*.tscn")):
        src = f.read_text(encoding="utf-8")
        for m in re.finditer(r'^text = "((?:[^"\\]|\\.)*)"', src, re.M | re.S):
            s = m.group(1).replace('\\"', '"')
            if re.search(r"[A-Za-z]{2,}", s):
                out.setdefault(s, f.name)


def from_scripts(out: dict) -> None:
    for f in sorted((ROOT / "scripts").rglob("*.gd")):
        if f.name in {"shadow_proxies.gd", "web_bench.gd", "PerfOverlay.gd"}:
            continue
        for raw in f.read_text(encoding="utf-8").splitlines():
            line = raw.split(" #", 1)[0] if not raw.lstrip().startswith("#") else ""
            if "push_" in line or "print(" in line:
                continue
            for m in GD_STRING.finditer(line):
                s = m.group(1).replace('\\"', '"').replace("\\n", "\n")
                if _is_prose(s) or s in EXTRA:
                    out.setdefault(s, f.name)


def from_items(out: dict) -> None:
    items_path = ROOT / "data" / "items.json"
    if not items_path.exists():
        return
    data = json.loads(items_path.read_text(encoding="utf-8"))
    for entry in data.values():
        for field in ("name", "kurdish", "description", "story_note"):
            s = entry.get(field, "")
            if s:
                out.setdefault(s, "items.json")


def collect() -> dict:
    out: dict = {}
    from_dialogue(out)
    from_items(out)
    from_scenes(out)
    from_scripts(out)
    for s in EXTRA:
        out.setdefault(s, "extra")
    out.pop("", None)
    for s in IGNORE:
        out.pop(s, None)
    return out


def main() -> None:
    # The Windows console is cp1252 by default; the msgids carry Kurdish letters.
    sys.stdout.reconfigure(encoding="utf-8")
    ids = collect()
    if "--all" in sys.argv:
        print(json.dumps(ids, ensure_ascii=False, indent=1))
        return
    for loc in LOCALES:
        have: dict = {}
        for f in (ROOT / "localization" / loc).glob("*.json"):
            have.update(json.loads(f.read_text(encoding="utf-8")))
        missing = [k for k in ids if k not in have]
        unused = [k for k in have if k not in ids]
        print(f"[{loc}] {len(ids) - len(missing)}/{len(ids)} translated, {len(unused)} unused")
        for k in missing:
            print(f"  missing ({ids[k]}): {k[:90]!r}")
        for k in unused:
            print(f"  unused: {k[:90]!r}")


if __name__ == "__main__":
    main()
