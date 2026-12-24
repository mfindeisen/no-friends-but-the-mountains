#!/usr/bin/env python3
"""Procedural glTF 2.0 character generator (pure Python, no Blender required).

Generates grounded, stylized-realist, smoothly vertex-skinned Kurdish character
models with real Skeleton3D hierarchies and embedded procedural weave, embroidery,
cemedanî, and kelîm textures tailored to the 1988 setting of
*no friends but the mountains*.

Models generated in assets/models/:
  - avin.glb          (Avîn, 1.67 m, 25 bones)
  - daye.glb          (Dayê, 1.62 m, 25 bones — full legs + shawl)
  - xaltika_sirin.glb (Xaltîka Şîrîn, 1.64 m, 25 bones — full legs + apron)
  - mam_rostem.glb    (Mam Rostem, 1.78 m, 25 bones — full legs + cemedanî)
  - bapir_hesen.glb   (Bapîr Hesen, 1.68 m, 25 bones — full legs + beard + shawl)
  - villager.glb      (Man in şal û şapik, 1.74 m, 25 bones — satchel)
  - child_boy.glb     (Azad / boy, 1.22 m, 25 bones — bareheaded child)
  - child_girl.glb    (Hêvî / girl, 1.20 m, 25 bones — swinging braids)

Usage:
  python3 tools/gen_characters.py            # generates all 8 models
  python3 tools/gen_characters.py avin daye  # generates selected models
"""

from __future__ import annotations

import json
import math
import os
import struct
import sys
import zlib
from dataclasses import dataclass, field
from typing import Callable, Dict, List, Optional, Sequence, Tuple

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
MODELS_DIR = os.path.join(ROOT, "assets", "models")
ATLAS_DIR = os.path.join(ROOT, "assets", "textures", "characters")
ATLAS_PATH = os.path.join(ATLAS_DIR, "cast_detail_atlas.png")
ATLAS_REL_URI = "../textures/characters/cast_detail_atlas.png"

# Shared 32-slot palette index table (must match VillagerLook.SLOT_NAMES!).
SLOT_NAMES: List[str] = [
    "Mat_TealKiras", "Mat_TealDeep", "Mat_BurgundyElek", "Mat_CreamSerpos",
    "Mat_CreamShade", "Mat_CrimsonRib", "Mat_HairDark", "Mat_Skin_Avin",
    "Mat_OliveSapik", "Mat_OliveDark", "Mat_OliveLapel", "Mat_ShirtCream",
    "Mat_Cemedani", "Mat_Skin_Villager", "Mat_PlumKiras", "Mat_PlumVest",
    "Mat_PlumHevri", "Mat_Skin_Daye", "Mat_MossKiras", "Mat_SaffronElek",
    "Mat_ApronLinen", "Mat_GreenHevri", "Mat_Skin_Sirin", "Mat_GoldTrim",
    "Mat_GoldCoin", "Mat_KelimSash", "Mat_HairSaltPep", "Mat_HairSilver",
    "Mat_HairChestnut", "Mat_Skin_Rostem", "Mat_HesenBeard", "default",
]
SLOT_INDEX: Dict[str, int] = {name: i for i, name in enumerate(SLOT_NAMES)}
PALETTE_SIZE: int = 32

# 4x4 atlas grid (512x512, 128x128 cell, 8px wrapped/clamped padding -> 112x112 inner).
ATLAS_SIZE: int = 512
CELL_SIZE: int = 128
CELL_PAD: int = 8
CELL_INNER: int = CELL_SIZE - CELL_PAD * 2
ATLAS_TILES: Dict[str, Tuple[int, int]] = {
    "white": (0, 0),
    "kiras": (1, 0),
    "elek": (2, 0),
    "serpos": (3, 0),
    "wool": (0, 1),
    "cemedani": (1, 1),
    "hair": (2, 1),
    "skin": (3, 1),
    "kelas": (0, 2),
    "apron": (1, 2),
    "satchel": (2, 2),
    "sash": (3, 2),
    "sash_hesen": (0, 3),
    "cemedani_red": (1, 3),
}

Vec3 = Tuple[float, float, float]
Vec2 = Tuple[float, float]
RGBA = Tuple[float, float, float, float]


# ---------------------------------------------------------------------------
# Color & PNG texture utilities
# ---------------------------------------------------------------------------

def srgb_to_linear(c: float) -> float:
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def hex_to_linear(h: str, alpha: float = 1.0) -> RGBA:
    h = h.lstrip("#")
    return (
        srgb_to_linear(int(h[0:2], 16) / 255.0),
        srgb_to_linear(int(h[2:4], 16) / 255.0),
        srgb_to_linear(int(h[4:6], 16) / 255.0),
        alpha,
    )


def clamp(x: float, lo: float = 0.0, hi: float = 1.0) -> float:
    return lo if x < lo else (hi if x > hi else x)


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def smoothstep(edge0: float, edge1: float, x: float) -> float:
    if abs(edge1 - edge0) < 1e-8:
        return 0.0 if x < edge0 else 1.0
    t = clamp((x - edge0) / (edge1 - edge0))
    return t * t * (3.0 - 2.0 * t)


def hash2(x: int, y: int, seed: int = 0) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    n = n ^ (n >> 16)
    return (n & 0xFFFFFF) / float(0xFFFFFF)


def write_png_bytes(w: int, h: int, pixels: bytearray) -> bytes:
    raw = bytearray()
    stride = w * 4
    for y in range(h):
        raw.append(0)
        raw.extend(pixels[y * stride : (y + 1) * stride])

    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(bytes(raw), 6))
        + chunk(b"IEND", b"")
    )


def make_tex_rgba(w: int, h: int, fn: Callable[[int, int, float, float], Tuple[int, int, int, int]]) -> bytes:
    buf = bytearray(w * h * 4)
    idx = 0
    for y in range(h):
        v = y / float(max(h - 1, 1))
        for x in range(w):
            u = x / float(max(w - 1, 1))
            r, g, b, a = fn(x, y, u, v)
            buf[idx] = max(0, min(255, int(r)))
            buf[idx + 1] = max(0, min(255, int(g)))
            buf[idx + 2] = max(0, min(255, int(b)))
            buf[idx + 3] = max(0, min(255, int(a)))
            idx += 4
    return write_png_bytes(w, h, buf)


# Near-white grayscale weave/detail textures preserve VillagerLook recoloring!
def gen_kiras_weave_tex() -> bytes:
    def px(x: int, y: int, u: float, v: float):
        warp = 0.032 if (x + (y % 2)) % 2 == 0 else -0.025
        weft = 0.018 * math.sin(y * 1.57)
        grain = (hash2(x, y, 11) - 0.5) * 0.055
        fold = 0.045 * math.sin(u * math.tau * 8.0) + 0.022 * math.sin(u * math.tau * 16.0 + 0.9)
        hem_band = 1.0
        if 0.06 < v < 0.09:
            hem_band = 0.88
        elif 0.09 <= v < 0.115:
            hem_band = 1.05
        if 0.02 < v < 0.055:
            d = abs(((x % 8) - 4) / 4.0) + abs(((y % 8) - 4) / 4.0)
            hem_band = 1.08 if (0.65 < d < 0.95) else (0.86 if d <= 0.65 else 1.0)
        c = int(clamp((0.91 + warp + weft + grain + fold) * hem_band, 0.55, 1.0) * 255)
        return (c, c, c, 255)

    return make_tex_rgba(128, 128, px)


def gen_elek_brocade_tex() -> bytes:
    def px(x: int, y: int, u: float, v: float):
        twill = 0.025 if ((x + y) % 3 == 0) else -0.015
        grain = (hash2(x, y, 27) - 0.5) * 0.06
        gx = (x % 16) - 8
        gy = (y % 16) - 8
        diamond = abs(gx) + abs(gy)
        motif = 0.085 if diamond == 5 else (0.06 if diamond == 2 else (-0.06 if diamond == 0 else 0.0))
        edge = min(u, 1.0 - u)
        if edge < 0.07:
            motif += 0.10 if (y % 4 < 2) else -0.04
        elif edge < 0.10:
            motif -= 0.07
        c = int(clamp(0.89 + twill + grain + motif, 0.50, 1.0) * 255)
        return (c, c, c, 255)

    return make_tex_rgba(128, 128, px)


def gen_serpos_linen_tex() -> bytes:
    def px(x: int, y: int, u: float, v: float):
        weave = 0.022 if (x % 2 == 0) ^ (y % 2 == 0) else -0.016
        grain = (hash2(x, y, 43) - 0.5) * 0.035
        crease = 0.04 * math.sin(u * math.tau * 5.0 + math.sin(v * math.tau * 2.0) * 0.8)
        stripe = 0.88 if (v < 0.07 and (y % 4 == 0)) else (0.84 if (0.07 <= v < 0.095) else 1.0)
        c = int(clamp((0.93 + weave + grain + crease) * stripe, 0.65, 1.0) * 255)
        return (c, c, c, 255)

    return make_tex_rgba(128, 128, px)


def gen_wool_sapik_tex() -> bytes:
    def px(x: int, y: int, u: float, v: float):
        # Rugged matte homespun wool twill for şal û şapik & mountain shawls
        diag = ((x + y * 2) % 4)
        twill = 0.045 if diag == 0 else (-0.032 if diag == 2 else 0.0)
        grain = (hash2(x, y, 71) - 0.5) * 0.085
        fold = 0.045 * math.sin(u * math.tau * 6.0) + 0.020 * math.sin(v * math.tau * 4.0)
        c = int(clamp(0.89 + twill + grain + fold, 0.54, 1.0) * 255)
        return (c, c, c, 255)

    return make_tex_rgba(128, 128, px)


def gen_cemedani_tex() -> bytes:
    def px(x: int, y: int, u: float, v: float):
        # Authentic Kurdish checkered cemedanî (grayscale so VillagerLook tints cleanly!)
        gx = x % 12
        gy = y % 12
        grain = (hash2(x, y, 97) - 0.5) * 0.06
        cx = (x // 12) % 2
        cy = (y // 12) % 2
        if cx == cy:
            val = 0.94 + (0.03 if (gx + gy) % 2 == 0 else -0.03)
        else:
            # Dark woven plaid check with subtle crosshatch threads
            if (gx % 3 == 0) or (gy % 3 == 0):
                val = 0.42
            else:
                val = 0.24
        # Thin border stripe along top/bottom edges
        if v < 0.08 or v > 0.92:
            val = 0.30 if (x % 4 < 2) else 0.86
        c = int(clamp(val + grain, 0.14, 1.0) * 255)
        return (c, c, c, 255)

    return make_tex_rgba(128, 128, px)


def gen_cemedani_red_tex() -> bytes:
    def px(x: int, y: int, u: float, v: float):
        # Authentic muted Kurdish red-and-black checkered cemedanî (sor û reş).
        gx = x % 12
        gy = y % 12
        grain = (hash2(x, y, 103) - 0.5) * 12.0
        cx = (x // 12) % 2
        cy = (y // 12) % 2
        if cx == cy:
            # Muted weathered madder-crimson woven square (fits overcast palette)
            shift = 7.0 if (gx + gy) % 2 == 0 else -6.0
            r, g, b = 136.0 + shift, 44.0 + shift * 0.4, 46.0 + shift * 0.4
        else:
            # True charcoal-black plaid check with subtle woven crosshatch threads
            if (gx % 3 == 0) or (gy % 3 == 0):
                r, g, b = 52.0, 34.0, 36.0
            else:
                r, g, b = 26.0, 22.0, 24.0
        # Thin border stripe along top/bottom edges
        if v < 0.08 or v > 0.92:
            if x % 4 < 2:
                r, g, b = 28.0, 24.0, 26.0
            else:
                r, g, b = 124.0, 40.0, 42.0
        return (
            int(clamp(r + grain, 16, 255)),
            int(clamp(g + grain * 0.5, 14, 255)),
            int(clamp(b + grain * 0.5, 16, 255)),
            255,
        )

    return make_tex_rgba(128, 128, px)


def gen_hair_strand_tex() -> bytes:
    def px(x: int, y: int, u: float, v: float):
        s1 = math.sin(u * math.tau * 26.0 + math.sin(v * math.tau * 3.0) * 0.5) * 0.09
        s2 = math.sin(u * math.tau * 54.0 + 1.3) * 0.05
        grain = (hash2(x, y // 4, 61) - 0.5) * 0.07
        c = int(clamp(0.86 + s1 + s2 + grain, 0.55, 1.0) * 255)
        return (c, c, c, 255)

    return make_tex_rgba(128, 128, px)


def gen_skin_tex() -> bytes:
    def px(x: int, y: int, u: float, v: float):
        grain = (hash2(x, y, 89) - 0.5) * 0.035
        macro = (
            math.sin(u * math.tau * 2.0) * math.cos(v * math.tau * 2.0) * 0.02
            + math.sin(u * math.tau * 5.0 + v * math.tau * 3.0) * 0.012
        )
        r = int(clamp(0.97 + grain + macro, 0.84, 1.0) * 255)
        g = int(clamp(0.95 + grain + macro * 0.9, 0.80, 1.0) * 255)
        b = int(clamp(0.93 + grain + macro * 0.8, 0.76, 1.0) * 255)
        return (r, g, b, 255)

    return make_tex_rgba(64, 64, px)


def gen_kelas_braid_tex() -> bytes:
    def px(x: int, y: int, u: float, v: float):
        braid = 0.08 * math.sin((x + (y % 4) * 2) * 1.1)
        row = -0.06 if (y % 4 == 0) else 0.02
        dust = clamp(0.88 + 0.12 * v, 0.82, 1.0)
        grain = (hash2(x, y, 103) - 0.5) * 0.05
        c = int(clamp((0.91 + braid + row + grain) * dust, 0.58, 1.0) * 255)
        return (c, c, c, 255)

    return make_tex_rgba(64, 64, px)


def gen_apron_tex() -> bytes:
    def px(x: int, y: int, u: float, v: float):
        weave = 0.028 if (x % 2 == 0) else -0.018
        grain = (hash2(x, y, 151) - 0.5) * 0.06
        hem = 0.82 if (0.05 < v < 0.09) else 1.0
        wear = 0.92 + 0.08 * clamp(abs(u - 0.5) * 2.0, 0.0, 1.0)
        c = int(clamp((0.92 + weave + grain) * hem * wear, 0.62, 1.0) * 255)
        return (c, c, c, 255)

    return make_tex_rgba(96, 96, px)


def gen_kelim_sash_tex(tint_mode: str = "classic") -> bytes:
    if tint_mode == "hesen":
        palette = {
            "wine": (132, 68, 56),
            "cream": (214, 200, 178),
            "indigo": (58, 66, 78),
            "ochre": (166, 128, 72),
            "char": (42, 38, 36),
            "sage": (90, 96, 86),
        }
    else:
        palette = {
            "wine": (118, 42, 48),
            "cream": (222, 210, 188),
            "indigo": (46, 62, 86),
            "ochre": (176, 134, 68),
            "char": (42, 37, 36),
            "sage": (84, 98, 76),
        }

    def px(x: int, y: int, u: float, v: float):
        weave = (hash2(x, y, 131) - 0.5) * 14.0 + (7.0 if (x + y) % 2 == 0 else -7.0)
        if v < 0.10 or v > 0.90:
            col = palette["char"]
        elif v < 0.18 or v > 0.82:
            col = palette["ochre"] if ((x // 3) % 2 == 0) else palette["cream"]
        elif v < 0.24 or v > 0.76:
            col = palette["indigo"]
        else:
            cx = (x % 24) - 12
            cy = int((v - 0.5) * 44)
            d = abs(cx) + abs(cy)
            if d <= 2:
                col = palette["ochre"]
            elif d <= 5:
                col = palette["cream"]
            elif d <= 7:
                col = palette["indigo"]
            elif d <= 10:
                col = palette["wine"]
            else:
                col = palette["sage"] if (abs(cx) > 9 and abs(cy) < 4) else palette["wine"]
        return (
            int(clamp(col[0] + weave, 0, 255)),
            int(clamp(col[1] + weave, 0, 255)),
            int(clamp(col[2] + weave, 0, 255)),
            255,
        )

    return make_tex_rgba(128, 64, px)


def gen_satchel_tex() -> bytes:
    def px(x: int, y: int, u: float, v: float):
        weave = 0.04 if ((x // 2 + y // 2) % 2 == 0) else -0.04
        stripe = 0.76 if (0.28 < v < 0.36 or 0.64 < v < 0.72) else 1.0
        grain = (hash2(x, y, 193) - 0.5) * 0.08
        c = int(clamp((0.88 + weave + grain) * stripe, 0.45, 1.0) * 255)
        return (c, c, c, 255)

    return make_tex_rgba(64, 64, px)


# Pre-generate shared textures & 512x512 detail atlas once per run
_TEX_CACHE: Dict[str, bytes] = {}
_RGBA_CACHE: Dict[str, Tuple[int, int, bytearray]] = {}


def _decode_raw_rgba(png_bytes: bytes) -> Tuple[int, int, bytearray]:
    pos = 8
    idat = bytearray()
    w = h = 0
    while pos < len(png_bytes):
        ln, tag = struct.unpack_from(">I4s", png_bytes, pos)
        pos += 8
        chunk = png_bytes[pos : pos + ln]
        pos += ln + 4
        if tag == b"IHDR":
            w, h, _bd, _ct = struct.unpack_from(">IIBB", chunk, 0)
        elif tag == b"IDAT":
            idat.extend(chunk)
        elif tag == b"IEND":
            break
    raw = zlib.decompress(bytes(idat))
    out = bytearray(w * h * 4)
    stride = w * 4
    p = 0
    for y in range(h):
        p += 1
        out[y * stride : (y + 1) * stride] = raw[p : p + stride]
        p += stride
    return w, h, out


def get_tex(key: str) -> bytes:
    if key not in _TEX_CACHE:
        fns = {
            "white": lambda: make_tex_rgba(16, 16, lambda _x, _y, _u, _v: (242, 242, 242, 255)),
            "kiras": gen_kiras_weave_tex,
            "elek": gen_elek_brocade_tex,
            "serpos": gen_serpos_linen_tex,
            "wool": gen_wool_sapik_tex,
            "cemedani": gen_cemedani_tex,
            "cemedani_red": gen_cemedani_red_tex,
            "hair": gen_hair_strand_tex,
            "skin": gen_skin_tex,
            "kelas": gen_kelas_braid_tex,
            "apron": gen_apron_tex,
            "sash": lambda: gen_kelim_sash_tex("classic"),
            "sash_hesen": lambda: gen_kelim_sash_tex("hesen"),
            "satchel": gen_satchel_tex,
        }
        _TEX_CACHE[key] = fns[key]()
    return _TEX_CACHE[key]


def write_shared_atlas() -> int:
    atlas = bytearray(ATLAS_SIZE * ATLAS_SIZE * 4)
    for key, (col, row) in ATLAS_TILES.items():
        if key not in _RGBA_CACHE:
            _RGBA_CACHE[key] = _decode_raw_rgba(get_tex(key))
        tw, th, tbuf = _RGBA_CACHE[key]
        x0 = col * CELL_SIZE
        y0 = row * CELL_SIZE
        for dy in range(CELL_SIZE):
            # Map inner [CELL_PAD, CELL_SIZE-CELL_PAD) to [0, th); wrap borders cleanly
            v = ((dy - CELL_PAD) / float(CELL_INNER)) % 1.0
            sy = min(th - 1, max(0, int(v * (th - 1))))
            for dx in range(CELL_SIZE):
                u = ((dx - CELL_PAD) / float(CELL_INNER)) % 1.0
                sx = min(tw - 1, max(0, int(u * (tw - 1))))
                so = (sy * tw + sx) * 4
                ao = ((y0 + dy) * ATLAS_SIZE + (x0 + dx)) * 4
                atlas[ao : ao + 4] = tbuf[so : so + 4]
    os.makedirs(ATLAS_DIR, exist_ok=True)
    data = write_png_bytes(ATLAS_SIZE, ATLAS_SIZE, atlas)
    with open(ATLAS_PATH, "wb") as f:
        f.write(data)
    return len(data)


def map_uv_to_atlas(tex_key: str, u: float, v: float) -> Vec2:
    col, row = ATLAS_TILES.get(tex_key, (0, 0))
    # Keep slightly inside inner cell (0.5px margin) to avoid any neighbor mip bleed
    uu = 0.005 + (u % 1.0) * 0.990
    vv = 0.005 + (v % 1.0) * 0.990
    ax = (col * CELL_SIZE + CELL_PAD + uu * CELL_INNER) / float(ATLAS_SIZE)
    ay = (row * CELL_SIZE + CELL_PAD + vv * CELL_INNER) / float(ATLAS_SIZE)
    return (ax, ay)


# ---------------------------------------------------------------------------
# Vector math & mesh builder
# ---------------------------------------------------------------------------

def v_add(a: Vec3, b: Vec3) -> Vec3:
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def v_sub(a: Vec3, b: Vec3) -> Vec3:
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def v_scale(a: Vec3, s: float) -> Vec3:
    return (a[0] * s, a[1] * s, a[2] * s)


def v_cross(a: Vec3, b: Vec3) -> Vec3:
    return (
        a[1] * b[2] - a[2] * b[1],
        a[2] * b[0] - a[0] * b[2],
        a[0] * b[1] - a[1] * b[0],
    )


def v_dot(a: Vec3, b: Vec3) -> float:
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def v_len(a: Vec3) -> float:
    return math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2])


def v_norm(a: Vec3) -> Vec3:
    l = v_len(a)
    if l < 1e-8:
        return (0.0, 1.0, 0.0)
    return (a[0] / l, a[1] / l, a[2] / l)


def normalize_weights(pairs: Sequence[Tuple[int, float]]) -> Tuple[Tuple[int, int, int, int], Tuple[float, float, float, float]]:
    merged: Dict[int, float] = {}
    for b, w in pairs:
        if w > 1e-5:
            merged[b] = merged.get(b, 0.0) + w
    top = sorted(merged.items(), key=lambda kv: kv[1], reverse=True)[:4]
    if not top:
        return (0, 0, 0, 0), (1.0, 0.0, 0.0, 0.0)
    s = sum(w for _, w in top)
    if s <= 1e-6:
        return (0, 0, 0, 0), (1.0, 0.0, 0.0, 0.0)
    j = [0, 0, 0, 0]
    w = [0.0, 0.0, 0.0, 0.0]
    for i, (bi, wi) in enumerate(top):
        j[i] = int(bi)
        w[i] = wi / s
    return (j[0], j[1], j[2], j[3]), (w[0], w[1], w[2], w[3])


@dataclass
class MaterialDef:
    name: str
    color: RGBA
    roughness: float = 0.88
    metallic: float = 0.0
    tex_name: Optional[str] = None
    double_sided: bool = False


@dataclass
class BoneDef:
    name: str
    parent: Optional[int]
    local_pos: Vec3
    world_pos: Vec3 = (0.0, 0.0, 0.0)


@dataclass
class PrimBuilder:
    material_name: str
    positions: List[Vec3] = field(default_factory=list)
    normals: List[Vec3] = field(default_factory=list)
    uvs: List[Vec2] = field(default_factory=list)
    joints: List[Tuple[int, int, int, int]] = field(default_factory=list)
    weights: List[Tuple[float, float, float, float]] = field(default_factory=list)
    indices: List[int] = field(default_factory=list)

    def add_vert(self, pos: Vec3, uv: Vec2, bone_weights: Sequence[Tuple[int, float]], normal: Vec3 = (0.0, 1.0, 0.0)) -> int:
        idx = len(self.positions)
        self.positions.append(pos)
        self.normals.append(normal)
        self.uvs.append(uv)
        j, w = normalize_weights(bone_weights)
        self.joints.append(j)
        self.weights.append(w)
        return idx

    def add_tri(self, a: int, b: int, c: int) -> None:
        self.indices.extend((a, b, c))

    def add_quad(self, a: int, b: int, c: int, d: int) -> None:
        self.indices.extend((a, b, c, a, c, d))

    def compute_smooth_normals(self, start_vert: int = 0, start_idx: int = 0) -> None:
        acc = [(0.0, 0.0, 0.0)] * (len(self.positions) - start_vert)
        for t in range(start_idx, len(self.indices), 3):
            i0, i1, i2 = self.indices[t], self.indices[t + 1], self.indices[t + 2]
            p0, p1, p2 = self.positions[i0], self.positions[i1], self.positions[i2]
            n = v_cross(v_sub(p1, p0), v_sub(p2, p0))
            if i0 >= start_vert:
                k = i0 - start_vert
                acc[k] = v_add(acc[k], n)
            if i1 >= start_vert:
                k = i1 - start_vert
                acc[k] = v_add(acc[k], n)
            if i2 >= start_vert:
                k = i2 - start_vert
                acc[k] = v_add(acc[k], n)
        for k, n in enumerate(acc):
            self.normals[start_vert + k] = v_norm(n)


class CharacterBuilder:
    def __init__(self, name: str):
        self.name = name
        self.bones: List[BoneDef] = []
        self.bone_map: Dict[str, int] = {}
        self.materials: List[MaterialDef] = []
        self.mat_map: Dict[str, int] = {}
        self.prims: Dict[str, PrimBuilder] = {}
        self.textures: Dict[str, bytes] = {}
        self.tex_keys: Dict[str, str] = {}

    def add_bone(self, name: str, parent_name: Optional[str], local_pos: Vec3) -> int:
        parent_idx = self.bone_map[parent_name] if parent_name is not None else None
        wp = v_add(self.bones[parent_idx].world_pos, local_pos) if parent_idx is not None else local_pos
        idx = len(self.bones)
        self.bones.append(BoneDef(name=name, parent=parent_idx, local_pos=local_pos, world_pos=wp))
        self.bone_map[name] = idx
        return idx

    def b(self, name: str) -> int:
        return self.bone_map[name]

    def bp(self, name: str) -> Vec3:
        return self.bones[self.bone_map[name]].world_pos

    def add_texture(self, name: str, key: str) -> None:
        self.tex_keys[name] = key
        self.textures[name] = get_tex(key)

    def add_material(
        self,
        name: str,
        hex_color: str,
        roughness: float = 0.88,
        metallic: float = 0.0,
        tex_name: Optional[str] = None,
        double_sided: bool = False,
    ) -> None:
        if name in self.mat_map:
            return
        idx = len(self.materials)
        self.materials.append(MaterialDef(
            name=name,
            color=hex_to_linear(hex_color),
            roughness=roughness,
            metallic=metallic,
            tex_name=tex_name,
            double_sided=double_sided,
        ))
        self.mat_map[name] = idx
        self.prims[name] = PrimBuilder(material_name=name)

    def prim(self, mat_name: str) -> PrimBuilder:
        return self.prims[mat_name]

    def add_loft(
        self,
        mat_name: str,
        rings: List[List[Tuple[Vec3, Sequence[Tuple[int, float]]]]],
        u_vals: Optional[List[float]] = None,
        v_vals: Optional[List[float]] = None,
        closed_u: bool = True,
        cap_bottom: bool = False,
        cap_top: bool = False,
        invert_winding: bool = False,
    ) -> None:
        p = self.prim(mat_name)
        n_rings = len(rings)
        n_pts = len(rings[0])
        if u_vals is None:
            u_vals = [i / float(n_pts) for i in range(n_pts + 1)] if closed_u else [i / float(max(n_pts - 1, 1)) for i in range(n_pts)]
        if v_vals is None:
            v_vals = [r / float(max(n_rings - 1, 1)) for r in range(n_rings)]
        sv = len(p.positions)
        si = len(p.indices)
        cols = n_pts + (1 if closed_u else 0)
        grid: List[List[int]] = []
        for ri in range(n_rings):
            row: List[int] = []
            for ci in range(cols):
                pt, bw = rings[ri][ci % n_pts]
                row.append(p.add_vert(pt, (u_vals[ci], v_vals[ri]), bw))
            grid.append(row)
        for ri in range(n_rings - 1):
            for ci in range(cols - 1):
                a, b = grid[ri][ci], grid[ri][ci + 1]
                c, d = grid[ri + 1][ci + 1], grid[ri + 1][ci]
                if invert_winding:
                    p.add_quad(a, d, c, b)
                else:
                    p.add_quad(a, b, c, d)
        p.compute_smooth_normals(sv, si)

        if cap_bottom and closed_u:
            r0 = rings[0]
            cx = sum(pt[0] for pt, _ in r0) / n_pts
            cy = sum(pt[1] for pt, _ in r0) / n_pts
            cz = sum(pt[2] for pt, _ in r0) / n_pts
            nrm = (0.0, 1.0 if invert_winding else -1.0, 0.0)
            c_idx = p.add_vert((cx, cy, cz), (0.5, 0.5), r0[0][1], nrm)
            for ci in range(n_pts):
                a = p.add_vert(r0[ci][0], (u_vals[ci], 0.0), r0[ci][1], nrm)
                b = p.add_vert(r0[(ci + 1) % n_pts][0], (u_vals[ci + 1], 0.0), r0[(ci + 1) % n_pts][1], nrm)
                p.add_tri(c_idx, a, b) if invert_winding else p.add_tri(c_idx, b, a)

        if cap_top and closed_u:
            rt = rings[-1]
            cx = sum(pt[0] for pt, _ in rt) / n_pts
            cy = sum(pt[1] for pt, _ in rt) / n_pts
            cz = sum(pt[2] for pt, _ in rt) / n_pts
            nrm = (0.0, -1.0 if invert_winding else 1.0, 0.0)
            c_idx = p.add_vert((cx, cy, cz), (0.5, 0.5), rt[0][1], nrm)
            for ci in range(n_pts):
                a = p.add_vert(rt[ci][0], (u_vals[ci], 1.0), rt[ci][1], nrm)
                b = p.add_vert(rt[(ci + 1) % n_pts][0], (u_vals[ci + 1], 1.0), rt[(ci + 1) % n_pts][1], nrm)
                p.add_tri(c_idx, b, a) if invert_winding else p.add_tri(c_idx, a, b)

    def add_ellipsoid(
        self,
        mat_name: str,
        center: Vec3,
        radii: Vec3,
        bw_fn: Callable[[Vec3], Sequence[Tuple[int, float]]],
        segs: int = 12,
        rings: int = 8,
        deform: Optional[Callable[[float, float, Vec3], Vec3]] = None,
    ) -> None:
        p = self.prim(mat_name)
        sv = len(p.positions)
        si = len(p.indices)
        grid: List[List[int]] = []
        for ri in range(rings + 1):
            v = ri / float(rings)
            phi = -math.pi * 0.5 + v * math.pi
            cp, sp = math.cos(phi), math.sin(phi)
            row: List[int] = []
            for ci in range(segs + 1):
                u = ci / float(segs)
                theta = u * math.tau
                pos = (
                    center[0] + cp * math.cos(theta) * radii[0],
                    center[1] + sp * radii[1],
                    center[2] - cp * math.sin(theta) * radii[2],
                )
                if deform is not None:
                    pos = deform(theta, phi, pos)
                row.append(p.add_vert(pos, (u, v), bw_fn(pos)))
            grid.append(row)
        for ri in range(rings):
            for ci in range(segs):
                p.add_quad(grid[ri][ci], grid[ri][ci + 1], grid[ri + 1][ci + 1], grid[ri + 1][ci])
        p.compute_smooth_normals(sv, si)

    def add_tube_along_path(
        self,
        mat_name: str,
        points: List[Tuple[Vec3, float, float, Sequence[Tuple[int, float]]]],
        segs: int = 10,
        cap_start: bool = True,
        cap_end: bool = True,
        round_start_cap: bool = False,
    ) -> None:
        p = self.prim(mat_name)
        sv = len(p.positions)
        si = len(p.indices)
        n = len(points)
        grid: List[List[int]] = []
        prev_right: Optional[Vec3] = None

        for i, (pt, rx, ry, bw) in enumerate(points):
            if i == 0:
                tan = v_norm(v_sub(points[1][0], pt))
            elif i == n - 1:
                tan = v_norm(v_sub(pt, points[i - 1][0]))
            else:
                tan = v_norm(v_sub(points[i + 1][0], points[i - 1][0]))

            if prev_right is None:
                ref = (0.0, 0.0, 1.0) if abs(tan[2]) < 0.85 else (1.0, 0.0, 0.0)
                right = v_norm(v_cross(ref, tan))
            else:
                proj = v_sub(prev_right, v_scale(tan, v_dot(prev_right, tan)))
                right = v_norm(proj) if v_len(proj) > 1e-5 else prev_right
            prev_right = right
            fwd = v_norm(v_cross(tan, right))

            v_uv = i / float(max(n - 1, 1))
            row: List[int] = []
            for ci in range(segs + 1):
                u_uv = ci / float(segs)
                ang = u_uv * math.tau
                off = v_add(v_scale(right, math.cos(ang) * rx), v_scale(fwd, math.sin(ang) * ry))
                row.append(p.add_vert(v_add(pt, off), (u_uv, v_uv), bw))
            grid.append(row)

        for i in range(n - 1):
            for ci in range(segs):
                p.add_quad(grid[i][ci], grid[i + 1][ci], grid[i + 1][ci + 1], grid[i][ci + 1])

        p.compute_smooth_normals(sv, si)

        if cap_start:
            pt, rx, ry, bw = points[0]
            tan = v_norm(v_sub(points[1][0], pt))
            nrm = v_scale(tan, -1.0)
            tip = v_add(pt, v_scale(nrm, max(rx, ry) * 0.45)) if round_start_cap else pt
            c_idx = p.add_vert(tip, (0.5, 0.0), bw, nrm)
            for ci in range(segs):
                a = p.add_vert(p.positions[grid[0][ci]], (ci / float(segs), 0.0), bw, nrm if not round_start_cap else p.normals[grid[0][ci]])
                b = p.add_vert(p.positions[grid[0][ci + 1]], ((ci + 1) / float(segs), 0.0), bw, nrm if not round_start_cap else p.normals[grid[0][ci + 1]])
                p.add_tri(c_idx, a, b)

        if cap_end:
            pt, _, _, bw = points[-1]
            tan = v_norm(v_sub(pt, points[-2][0]))
            c_idx = p.add_vert(pt, (0.5, 1.0), bw, tan)
            for ci in range(segs):
                a = p.add_vert(p.positions[grid[-1][ci]], (ci / float(segs), 1.0), bw, tan)
                b = p.add_vert(p.positions[grid[-1][ci + 1]], ((ci + 1) / float(segs), 1.0), bw, tan)
                p.add_tri(c_idx, b, a)

    def export_glb(self, out_path: str) -> Tuple[int, int]:
        blob = bytearray()
        buffer_views: List[dict] = []
        accessors: List[dict] = []

        def align4() -> None:
            pad = (4 - (len(blob) % 4)) % 4
            if pad:
                blob.extend(b"\x00" * pad)

        def add_bv(data: bytes, target: Optional[int] = None) -> int:
            align4()
            offset = len(blob)
            blob.extend(data)
            bv: dict = {"buffer": 0, "byteOffset": offset, "byteLength": len(data)}
            if target is not None:
                bv["target"] = target
            idx = len(buffer_views)
            buffer_views.append(bv)
            return idx

        def add_acc(bv_idx: int, comp_type: int, count: int, acc_type: str, mn=None, mx=None) -> int:
            acc: dict = {"bufferView": bv_idx, "componentType": comp_type, "count": count, "type": acc_type}
            if mn is not None:
                acc["min"] = mn
            if mx is not None:
                acc["max"] = mx
            idx = len(accessors)
            accessors.append(acc)
            return idx

        # Single shared detail atlas texture (external URI, zero duplicated PNGs in GLBs!)
        images_json: List[dict] = [{"uri": ATLAS_REL_URI, "mimeType": "image/png", "name": "cast_detail_atlas"}]
        textures_json: List[dict] = [{"source": 0, "sampler": 0, "name": "cast_detail_atlas"}]
        materials_json: List[dict] = [{
            "name": "Mat_CastAtlas",
            "pbrMetallicRoughness": {
                "baseColorFactor": [1.0, 1.0, 1.0, 1.0],
                "baseColorTexture": {"index": 0},
                "roughnessFactor": 0.88,
                "metallicFactor": 0.0,
            },
            "doubleSided": True,
        }]

        ibm_data = bytearray()
        for bone in self.bones:
            wx, wy, wz = bone.world_pos
            ibm_data.extend(struct.pack("<16f", 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -wx, -wy, -wz, 1))
        ibm_acc = add_acc(add_bv(bytes(ibm_data)), 5126, len(self.bones), "MAT4")

        # Merge ALL materials into ONE single skinned primitive (1 draw call per character!)
        all_pos: List[Vec3] = []
        all_nrm: List[Vec3] = []
        all_uv0: List[Vec2] = []
        all_uv1: List[Vec2] = []
        all_col: List[RGBA] = []
        all_j: List[Tuple[int, int, int, int]] = []
        all_w: List[Tuple[float, float, float, float]] = []
        all_idx: List[int] = []

        for mat in self.materials:
            pb = self.prims[mat.name]
            if not pb.indices:
                continue
            base = len(all_pos)
            tile_key = self.tex_keys.get(mat.tex_name, "white") if mat.tex_name else "white"
            slot = SLOT_INDEX.get(mat.name, SLOT_INDEX["default"])
            slot_u = (slot + 0.5) / float(PALETTE_SIZE)
            uv1 = (slot_u, float(mat.metallic))
            col = mat.color
            all_pos.extend(pb.positions)
            all_nrm.extend(pb.normals)
            all_uv0.extend(map_uv_to_atlas(tile_key, u, v) for (u, v) in pb.uvs)
            all_uv1.extend([uv1] * len(pb.positions))
            all_col.extend([col] * len(pb.positions))
            all_j.extend(pb.joints)
            all_w.extend(pb.weights)
            all_idx.extend(base + i for i in pb.indices)

        total_verts = len(all_pos)
        total_tris = len(all_idx) // 3

        pos_bytes = bytearray()
        minp, maxp = [1e9, 1e9, 1e9], [-1e9, -1e9, -1e9]
        for px, py, pz in all_pos:
            pos_bytes.extend(struct.pack("<3f", px, py, pz))
            minp[0] = min(minp[0], px); maxp[0] = max(maxp[0], px)
            minp[1] = min(minp[1], py); maxp[1] = max(maxp[1], py)
            minp[2] = min(minp[2], pz); maxp[2] = max(maxp[2], pz)
        pos_acc = add_acc(add_bv(bytes(pos_bytes), 34962), 5126, total_verts, "VEC3", minp, maxp)

        nrm_bytes = bytearray()
        for nx, ny, nz in all_nrm:
            nrm_bytes.extend(struct.pack("<3f", nx, ny, nz))
        nrm_acc = add_acc(add_bv(bytes(nrm_bytes), 34962), 5126, total_verts, "VEC3")

        uv0_bytes = bytearray()
        for u, v in all_uv0:
            uv0_bytes.extend(struct.pack("<2f", u, v))
        uv0_acc = add_acc(add_bv(bytes(uv0_bytes), 34962), 5126, total_verts, "VEC2")

        uv1_bytes = bytearray()
        for u, v in all_uv1:
            uv1_bytes.extend(struct.pack("<2f", u, v))
        uv1_acc = add_acc(add_bv(bytes(uv1_bytes), 34962), 5126, total_verts, "VEC2")

        col_bytes = bytearray()
        for r, g, b, a in all_col:
            col_bytes.extend(struct.pack("<4f", r, g, b, a))
        col_acc = add_acc(add_bv(bytes(col_bytes), 34962), 5126, total_verts, "VEC4")

        j_bytes = bytearray()
        for j in all_j:
            j_bytes.extend(struct.pack("<4B", *j))
        j_acc = add_acc(add_bv(bytes(j_bytes), 34962), 5121, total_verts, "VEC4")

        w_bytes = bytearray()
        for w in all_w:
            w_bytes.extend(struct.pack("<4f", *w))
        w_acc = add_acc(add_bv(bytes(w_bytes), 34962), 5126, total_verts, "VEC4")

        if total_verts < 65536:
            idx_bytes = struct.pack(f"<{len(all_idx)}H", *all_idx)
            idx_comp = 5123
        else:
            idx_bytes = struct.pack(f"<{len(all_idx)}I", *all_idx)
            idx_comp = 5125
        idx_acc = add_acc(add_bv(idx_bytes, 34963), idx_comp, len(all_idx), "SCALAR")

        primitives_json: List[dict] = [{
            "attributes": {
                "POSITION": pos_acc,
                "NORMAL": nrm_acc,
                "TEXCOORD_0": uv0_acc,
                "TEXCOORD_1": uv1_acc,
                "COLOR_0": col_acc,
                "JOINTS_0": j_acc,
                "WEIGHTS_0": w_acc,
            },
            "indices": idx_acc,
            "material": 0,
        }]

        bone_children: Dict[int, List[int]] = {i: [] for i in range(len(self.bones))}
        for i, bone in enumerate(self.bones):
            if bone.parent is not None:
                bone_children[bone.parent].append(i)
        nodes_json: List[dict] = []
        for i, bone in enumerate(self.bones):
            nd: dict = {"name": bone.name, "translation": list(bone.local_pos)}
            if bone_children[i]:
                nd["children"] = bone_children[i]
            nodes_json.append(nd)
        mesh_node_idx = len(nodes_json)
        nodes_json.append({"name": f"{self.name}Mesh", "mesh": 0, "skin": 0})
        rig_root_idx = len(nodes_json)
        nodes_json.append({"name": f"{self.name}Rig", "children": [0, mesh_node_idx]})

        gltf: dict = {
            "asset": {"version": "2.0", "generator": "gen_characters.py"},
            "scene": 0,
            "scenes": [{"name": "Scene", "nodes": [rig_root_idx]}],
            "nodes": nodes_json,
            "meshes": [{"name": f"{self.name}Mesh", "primitives": primitives_json}],
            "skins": [{"name": f"{self.name}Skin", "joints": list(range(len(self.bones))), "skeleton": 0, "inverseBindMatrices": ibm_acc}],
            "materials": materials_json,
            "accessors": accessors,
            "bufferViews": buffer_views,
            "buffers": [{"byteLength": len(blob)}],
        }
        if textures_json:
            gltf["images"] = images_json
            gltf["textures"] = textures_json
            gltf["samplers"] = [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}]

        json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
        json_pad = (4 - (len(json_bytes) % 4)) % 4
        if json_pad:
            json_bytes += b" " * json_pad
        align4()
        total_len = 12 + 8 + len(json_bytes) + 8 + len(blob)
        os.makedirs(os.path.dirname(out_path), exist_ok=True)
        with open(out_path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, total_len))
            f.write(struct.pack("<II", len(json_bytes), 0x4E4F534A))
            f.write(json_bytes)
            f.write(struct.pack("<II", len(blob), 0x004E4942))
            f.write(blob)
        return total_verts, total_tris


# ---------------------------------------------------------------------------
# Shared anatomy helpers (ellipse rings, hands, klaş shoes, faces)
# ---------------------------------------------------------------------------

def make_ring_fn(spine_w_fn):
    def ellipse_ring(
        y: float, rx: float, rz_front: float, rz_back: float,
        segs: int, z_shift: float = 0.0,
        deform: Optional[Callable[[float, float, float], Tuple[float, float, float]]] = None,
        bw_fn: Optional[Callable[[Vec3, float], Sequence[Tuple[int, float]]]] = None,
    ):
        pts = []
        for i in range(segs):
            ang = (i / float(segs)) * math.tau
            ca, sa = math.cos(ang), math.sin(ang)
            rz = rz_front if sa >= 0.0 else rz_back
            x, z, yy = ca * rx, -sa * rz + z_shift, y
            if deform is not None:
                x, yy, z = deform(ang, x, z)
            pos = (x, yy, z)
            pts.append((pos, bw_fn(pos, ang) if bw_fn is not None else spine_w_fn(yy)))
        return pts
    return ellipse_ring


def add_standard_skeleton(cb: CharacterBuilder, s: float, pelvis_h: float, shoulder_w: float, hip_w: float,
                          torso_len: float, chest_len: float, neck_base: float, neck_len: float,
                          upper_arm: float, forearm: float, thigh: float, shin: float,
                          veil_offset: Vec3 = (0.0, 0.03, 0.125)) -> None:
    cb.add_bone("Root", None, (0.0, 0.0, 0.0))
    cb.add_bone("Pelvis", "Root", (0.0, pelvis_h * s, 0.0))
    cb.add_bone("Torso", "Pelvis", (0.0, torso_len * 0.36 * s, 0.0))
    cb.add_bone("Chest", "Torso", (0.0, torso_len * 0.64 * s, 0.0))
    cb.add_bone("Neck", "Chest", (0.0, chest_len * s, -0.005 * s))
    cb.add_bone("HeadPivot", "Neck", (0.0, neck_len * s, -0.005 * s))
    cb.add_bone("VeilTail", "HeadPivot", (veil_offset[0] * s, veil_offset[1] * s, veil_offset[2] * s))

    clav_x = shoulder_w * 0.33 * s
    sh_dx = shoulder_w * 0.67 * s
    for side, sgn in [("L", -1.0), ("R", 1.0)]:
        cb.add_bone(f"Clavicle{side}", "Chest", (sgn * clav_x, neck_base * s, 0.0))
        cb.add_bone(f"Shoulder{side}", f"Clavicle{side}", (sgn * sh_dx, -0.020 * s, 0.0))
        cb.add_bone(f"Forearm{side}", f"Shoulder{side}", (sgn * 0.015 * s, -upper_arm * s, 0.0))
        cb.add_bone(f"Hand{side}", f"Forearm{side}", (sgn * 0.004 * s, -forearm * s, -0.005 * s))
        cb.add_bone(f"Feqiyane{side}", f"Forearm{side}", (sgn * 0.008 * s, -(forearm - 0.03) * s, 0.018 * s))

    cb.add_bone("SkirtFront", "Pelvis", (0.0, -0.01 * s, -0.085 * s))
    cb.add_bone("SkirtBack", "Pelvis", (0.0, -0.01 * s, 0.090 * s))
    for side, sgn in [("L", -1.0), ("R", 1.0)]:
        cb.add_bone(f"Hip{side}", "Pelvis", (sgn * hip_w * s, -0.03 * s, 0.0))
        cb.add_bone(f"Knee{side}", f"Hip{side}", (0.0, -thigh * s, 0.0))
        cb.add_bone(f"Foot{side}", f"Knee{side}", (0.0, -shin * s, 0.0))


def add_kelas_shoe(cb: CharacterBuilder, cx: float, bf: int, s: float,
                   mat_sole: str, mat_upper: str, mat_leather: str, wider: float = 1.0) -> None:
    sole_prof = [(0.000, 0.036 * wider * s, 0.098 * s, -0.042 * s), (0.017 * s, 0.038 * wider * s, 0.101 * s, -0.042 * s)]
    sole_rings = []
    for y, rx, rz, zoff in sole_prof:
        pts = []
        for i in range(12):
            ang = (i / 12.0) * math.tau
            ca, sa = math.cos(ang), math.sin(ang)
            w_mul = 1.0 + 0.16 * max(0.0, sa) - 0.14 * max(0.0, -sa)
            pts.append(((cx + ca * rx * w_mul, y, zoff - sa * rz), [(bf, 1.0)]))
        sole_rings.append(pts)
    cb.add_loft(mat_sole, sole_rings, closed_u=True, cap_bottom=True)

    up_rings = []
    for y, rx, rz, zoff in [
        (0.017 * s, 0.037 * wider * s, 0.098 * s, -0.042 * s),
        (0.045 * s, 0.036 * wider * s, 0.092 * s, -0.037 * s),
        (0.068 * s, 0.033 * wider * s, 0.060 * s, -0.008 * s),
    ]:
        pts = []
        for i in range(12):
            ang = (i / 12.0) * math.tau
            ca, sa = math.cos(ang), math.sin(ang)
            w_mul = 1.0 + 0.15 * max(0.0, sa) - 0.12 * max(0.0, -sa)
            yy = y - (0.012 * s if (y > 0.055 * s and sa > 0.2) else 0.0)
            pts.append(((cx + ca * rx * w_mul, yy, zoff - sa * rz), [(bf, 1.0)]))
        up_rings.append(pts)
    cb.add_loft(mat_upper, up_rings, closed_u=True, cap_top=True)

    hl_rings = []
    for y, rx, rz, zoff in [
        (0.017 * s, 0.039 * wider * s, 0.038 * s, 0.024 * s),
        (0.054 * s, 0.036 * wider * s, 0.035 * s, 0.025 * s),
    ]:
        pts = [((cx + math.cos(math.pi + (i / 6.0) * math.pi) * rx, y, zoff - math.sin(math.pi + (i / 6.0) * math.pi) * rz), [(bf, 1.0)]) for i in range(7)]
        hl_rings.append(pts)
    cb.add_loft(mat_leather, hl_rings, closed_u=False)


def add_sculpted_hand(cb: CharacterBuilder, ha_p: Vec3, sgn: float, b_fa: int, b_ha: int, s: float, mat_skin: str, stout: float = 1.0) -> None:
    wrist_pts = [
        ((ha_p[0], ha_p[1] + 0.025 * s, -0.004 * s), 0.023 * stout * s, 0.026 * stout * s, [(b_fa, 0.55), (b_ha, 0.45)]),
        ((ha_p[0], ha_p[1] - 0.004 * s, -0.005 * s), 0.021 * stout * s, 0.027 * stout * s, [(b_ha, 1.0)]),
        ((ha_p[0] - sgn * 0.003 * s, ha_p[1] - 0.056 * s, -0.010 * s), 0.017 * stout * s, 0.035 * stout * s, [(b_ha, 1.0)]),
        ((ha_p[0] - sgn * 0.007 * s, ha_p[1] - 0.104 * s, -0.014 * s), 0.012 * stout * s, 0.027 * stout * s, [(b_ha, 1.0)]),
        ((ha_p[0] - sgn * 0.010 * s, ha_p[1] - 0.124 * s, -0.015 * s), 0.009 * stout * s, 0.019 * stout * s, [(b_ha, 1.0)]),
    ]
    cb.add_tube_along_path(mat_skin, wrist_pts, segs=8)
    thumb_pts = [
        ((ha_p[0] - sgn * 0.008 * s, ha_p[1] - 0.020 * s, -0.024 * s), 0.011 * stout * s, 0.011 * stout * s, [(b_ha, 1.0)]),
        ((ha_p[0] - sgn * 0.015 * s, ha_p[1] - 0.054 * s, -0.036 * s), 0.009 * stout * s, 0.009 * stout * s, [(b_ha, 1.0)]),
        ((ha_p[0] - sgn * 0.016 * s, ha_p[1] - 0.074 * s, -0.038 * s), 0.007 * stout * s, 0.007 * stout * s, [(b_ha, 1.0)]),
    ]
    cb.add_tube_along_path(mat_skin, thumb_pts, segs=6)


def add_sculpted_head_and_face(
    cb: CharacterBuilder,
    head_c: Vec3,
    radii: Vec3,
    b_head: int,
    hs: float,
    mat_skin: str,
    mat_hair: str,
    mat_brow: str,
    mat_eyew: str,
    mat_eyei: str,
    mat_eyes: str,
    mat_lip: str,
    jaw_width: float = 0.007,
    child: bool = False,
    elder: bool = False,
    male: bool = False,
) -> Tuple[float, float, float]:
    """Sculpts dignified oval head, integrated nose bridge, calm almond eyes, brows & lips.
    Returns (eye_x_abs, eye_y, eye_z) for optional glasses/beards."""
    rx, ry, rz = radii

    def head_deform(theta: float, phi: float, pos: Vec3) -> Vec3:
        x, y, z = pos
        front = max(0.0, math.sin(theta))
        side = abs(math.cos(theta))
        if phi < -0.22:
            t = smoothstep(-0.22, -1.25, phi)
            taper = 0.22 if (male or child) else 0.25
            x *= 1.0 - taper * t
            z -= 0.007 * hs * front * t
        if -0.55 < phi < -0.05:
            jaw = jaw_width * hs * side * math.exp(-((phi + 0.30) / 0.20) ** 2)
            x += (jaw if x >= 0 else -jaw)
        if -0.22 < phi < 0.06 and front > 0.35 and side > 0.45:
            z -= (0.003 if child else 0.0045) * hs * side * front * math.exp(-((phi + 0.08) / 0.14) ** 2)
        if -0.04 < phi < 0.28 and front > 0.45:
            for ex in (-rx * 0.38, rx * 0.38):
                d2 = ((x - ex) / (rx * 0.26)) ** 2 + ((phi - 0.11) / 0.14) ** 2
                if d2 < 1.0:
                    z += (0.0045 if child else 0.0068) * hs * (1.0 - d2)
        if 0.18 < phi < 0.44 and front > 0.55:
            brow_amp = (0.0062 if male else 0.0042) * hs
            z -= brow_amp * front * math.exp(-((phi - 0.30) / 0.09) ** 2)
        if -0.22 < phi < 0.16 and abs(x) < 0.019 * hs and front > 0.78:
            nx = math.exp(-(x / (0.012 * hs)) ** 2)
            ny = math.exp(-((phi + 0.04) / 0.14) ** 2)
            z -= (0.009 if child else (0.015 if male else 0.012)) * hs * nx * ny
        if math.sin(theta) < -0.3 and phi > -0.2:
            z += 0.014 * hs * (-math.sin(theta)) * math.cos(phi)
        return (x, y, z)

    cb.add_ellipsoid(mat_skin, head_c, radii, lambda _p: [(b_head, 1.0)], segs=20, rings=14, deform=head_deform)
    # Refined nose tip
    nose_z = head_c[2] - rz - (0.002 if child else 0.005) * hs
    nose_y = head_c[1] - ry * 0.20
    cb.add_ellipsoid(mat_skin, (0.0, nose_y, nose_z), ((0.010 if child else (0.013 if male else 0.011)) * hs, 0.012 * hs, 0.010 * hs), lambda _p: [(b_head, 1.0)], segs=8, rings=6)
    # Ears
    for sgn in (-1.0, 1.0):
        cb.add_ellipsoid(mat_skin, (sgn * (rx - 0.001), head_c[1] - ry * 0.07, head_c[2] + 0.012 * hs), (0.012 * hs, 0.023 * hs, 0.015 * hs), lambda _p: [(b_head, 1.0)], segs=7, rings=5)

    # Calm almond eyes
    ex_abs = rx * 0.40
    ey = head_c[1] + ry * (0.01 if child else 0.06)
    ez = head_c[2] - rz + 0.010 * hs
    eye_scale = 1.15 if child else (0.94 if elder else 1.0)
    for sgn in (-1.0, 1.0):
        ex = sgn * ex_abs
        cb.add_ellipsoid(mat_eyew, (ex, ey, ez), (0.0142 * eye_scale * hs, 0.0084 * eye_scale * hs, 0.0065 * hs), lambda _p: [(b_head, 1.0)], segs=8, rings=5)
        cb.add_ellipsoid(mat_eyei, (ex, ey, ez - 0.0040 * hs), (0.0072 * eye_scale * hs, 0.0068 * eye_scale * hs, 0.0038 * hs), lambda _p: [(b_head, 1.0)], segs=8, rings=5)
        cb.add_ellipsoid(mat_eyes, (ex - 0.0020 * hs, ey + 0.0022 * hs, ez - 0.0070 * hs), (0.0019 * hs, 0.0019 * hs, 0.0014 * hs), lambda _p: [(b_head, 1.0)], segs=5, rings=4)
        lash = [
            ((ex - 0.015 * hs, ey + 0.005 * hs, ez - 0.002 * hs), 0.0023 * hs, 0.0025 * hs, [(b_head, 1.0)]),
            ((ex, ey + 0.009 * hs, ez - 0.005 * hs), 0.0031 * hs, 0.0028 * hs, [(b_head, 1.0)]),
            ((ex + 0.015 * hs, ey + 0.0045 * hs, ez - 0.001 * hs), 0.0021 * hs, 0.0023 * hs, [(b_head, 1.0)]),
        ]
        cb.add_tube_along_path(mat_brow, lash, segs=5)
        bt = (0.0048 if male else 0.0034) * hs
        brow = [
            ((ex - sgn * 0.016 * hs, ey + (0.022 if male else 0.023) * hs, ez - 0.007 * hs), bt, bt, [(b_head, 1.0)]),
            ((ex + sgn * 0.001 * hs, ey + (0.025 if male else 0.026) * hs, ez - 0.008 * hs), bt * 1.12, bt, [(b_head, 1.0)]),
            ((ex + sgn * 0.018 * hs, ey + 0.020 * hs, ez + 0.002 * hs), bt * 0.80, bt * 0.80, [(b_head, 1.0)]),
        ]
        cb.add_tube_along_path(mat_brow, brow, segs=5)

    lip_y = head_c[1] - ry * 0.46
    lip_z = head_c[2] - rz + 0.001 * hs
    lip_pts = [
        ((-0.020 * hs, lip_y - 0.002 * hs, lip_z + 0.007 * hs), 0.0036 * hs, 0.0038 * hs, [(b_head, 1.0)]),
        ((0.0, lip_y + 0.001 * hs, lip_z), 0.0052 * hs, 0.0046 * hs, [(b_head, 1.0)]),
        ((0.020 * hs, lip_y - 0.002 * hs, lip_z + 0.007 * hs), 0.0036 * hs, 0.0038 * hs, [(b_head, 1.0)]),
    ]
    cb.add_tube_along_path(mat_lip, lip_pts, segs=6)
    return ex_abs, ey, ez


# ---------------------------------------------------------------------------
# Parametric Kurdish Woman / Girl Builder (avin, daye, xaltika_sirin, child_girl)
# ---------------------------------------------------------------------------

def build_woman(
    name: str,
    scale: float,
    head_scale: float,
    mat_kiras: str, col_kiras: str,
    mat_kiras_deep: str, col_kiras_deep: str,
    mat_elek: str, col_elek: str,
    mat_serpos: str, col_serpos: str,
    mat_serpos_shade: str, col_serpos_shade: str,
    mat_hair: str, col_hair: str,
    mat_skin: str, col_skin: str,
    mat_rib: str = "Mat_CrimsonRib", col_rib: str = "#7C2A32",
    mat_hevri: Optional[str] = None, col_hevri: Optional[str] = None,
    headwear: str = "kofi",  # "kofi", "elder_wrap", "headband", "braids"
    has_shawl: bool = False, mat_shawl: str = "Mat_CreamShade", col_shawl: str = "#3E3436",
    has_apron: bool = False, mat_apron: str = "Mat_ApronLinen", col_apron: str = "#D5CCB9",
    has_feqiyane: bool = True,
    elder: bool = False,
    child: bool = False,
    shoulder_w: float = 0.175,
) -> CharacterBuilder:
    cb = CharacterBuilder(name)
    s = scale
    hs = head_scale
    add_standard_skeleton(
        cb, s,
        pelvis_h=0.88, shoulder_w=shoulder_w, hip_w=0.090,
        torso_len=0.25, chest_len=0.245, neck_base=0.195, neck_len=0.075,
        upper_arm=0.255, forearm=0.230, thigh=0.405, shin=0.395,
        veil_offset=(0.0, 0.03 * hs / s, 0.125 * hs / s),
    )

    cb.add_texture("tex_kiras", "kiras")
    cb.add_texture("tex_elek", "elek")
    cb.add_texture("tex_serpos", "serpos")
    cb.add_texture("tex_hair", "hair")
    cb.add_texture("tex_skin", "skin")
    cb.add_texture("tex_kelas", "kelas")
    cb.add_texture("tex_sash", "sash")
    if has_apron:
        cb.add_texture("tex_apron", "apron")
    if has_shawl:
        cb.add_texture("tex_wool", "wool")

    cb.add_material(mat_kiras, col_kiras, roughness=0.90, tex_name="tex_kiras")
    cb.add_material(mat_kiras_deep, col_kiras_deep, roughness=0.92, tex_name="tex_kiras")
    cb.add_material(mat_elek, col_elek, roughness=0.86, tex_name="tex_elek", double_sided=True)
    cb.add_material("Mat_GoldTrim", "#B79048", roughness=0.52, metallic=0.38)
    cb.add_material("Mat_GoldCoin", "#C8A355", roughness=0.40, metallic=0.58)
    cb.add_material(mat_rib, col_rib, roughness=0.86)
    cb.add_material("Mat_KelimSash", "#FFFFFF", roughness=0.92, tex_name="tex_sash")
    cb.add_material(mat_serpos, col_serpos, roughness=0.91, tex_name="tex_serpos", double_sided=True)
    cb.add_material(mat_serpos_shade, col_serpos_shade, roughness=0.93, tex_name="tex_serpos", double_sided=True)
    cb.add_material(mat_skin, col_skin, roughness=0.78, tex_name="tex_skin")
    cb.add_material(mat_hair, col_hair, roughness=0.84, tex_name="tex_hair")
    if mat_hevri and col_hevri:
        cb.add_material(mat_hevri, col_hevri, roughness=0.86)
    if has_apron:
        cb.add_material(mat_apron, col_apron, roughness=0.92, tex_name="tex_apron", double_sided=True)
    if has_shawl:
        cb.add_material(mat_shawl, col_shawl, roughness=0.92, tex_name="tex_wool", double_sided=True)
    cb.add_material("Mat_EyeWhite", "#D6D0C4", roughness=0.55)
    cb.add_material("Mat_EyeIris", "#2A1E18", roughness=0.35)
    cb.add_material("Mat_EyeSpark", "#C9C3B6", roughness=0.30)
    cb.add_material("Mat_Lip", "#95625A" if not elder else "#8B6660", roughness=0.76)
    cb.add_material("Mat_KelasWhite", "#D8D1C2", roughness=0.90, tex_name="tex_kelas")
    cb.add_material("Mat_KelasSole", "#292522", roughness=0.96)
    cb.add_material("Mat_Leather", "#4A3528", roughness=0.82)

    b_pelvis, b_torso, b_chest = cb.b("Pelvis"), cb.b("Torso"), cb.b("Chest")
    b_neck, b_head, b_veil = cb.b("Neck"), cb.b("HeadPivot"), cb.b("VeilTail")
    b_sf, b_sb = cb.b("SkirtFront"), cb.b("SkirtBack")
    b_hl, b_kl, b_fl = cb.b("HipL"), cb.b("KneeL"), cb.b("FootL")
    b_hr, b_kr, b_fr = cb.b("HipR"), cb.b("KneeR"), cb.b("FootR")

    def spine_w(y: float) -> List[Tuple[int, float]]:
        ys = y / s
        if ys <= 0.94:
            return [(b_pelvis, 1.0)]
        if ys <= 1.04:
            t = smoothstep(0.94, 1.04, ys)
            return [(b_pelvis, 1.0 - t), (b_torso, t)]
        if ys <= 1.18:
            t = smoothstep(1.06, 1.18, ys)
            return [(b_torso, 1.0 - t), (b_chest, t)]
        if ys <= 1.38:
            return [(b_chest, 1.0)]
        t = smoothstep(1.38, 1.44, ys)
        return [(b_chest, 1.0 - t), (b_neck, t)]

    ellipse_ring = make_ring_fn(spine_w)

    # 1. Pleated kiras skirt
    def skirt_bw(pos: Vec3, _ang: float):
        x, y, z = pos[0] / s, pos[1] / s, pos[2] / s
        if y >= 0.91:
            return [(b_pelvis, 1.0)]
        down = smoothstep(0.91, 0.72, y)
        hip_t = smoothstep(0.89, 0.56, y)
        knee_t = smoothstep(0.56, 0.24, y)
        lw = smoothstep(0.06, -0.07, x)
        rw = 1.0 - lw
        fw = smoothstep(0.04, -0.08, z)
        bw = smoothstep(-0.04, 0.08, z)
        return [
            (b_pelvis, 1.0 - down * 0.80),
            (b_sf, fw * down * 0.28), (b_sb, bw * down * 0.28),
            (b_hl, lw * hip_t * (1.0 - knee_t * 0.55) * 0.55),
            (b_hr, rw * hip_t * (1.0 - knee_t * 0.55) * 0.55),
            (b_kl, lw * knee_t * 0.45), (b_kr, rw * knee_t * 0.45),
        ]

    flare = 1.06 if elder else (0.98 if child else 1.0)
    skirt_profile = [
        (0.085, 0.285 * flare, 0.245 * flare, 0.265 * flare, 0.018),
        (0.165, 0.270 * flare, 0.232 * flare, 0.252 * flare, 0.016),
        (0.285, 0.250 * flare, 0.214 * flare, 0.232 * flare, 0.014),
        (0.420, 0.228 * flare, 0.194 * flare, 0.212 * flare, 0.012),
        (0.560, 0.206 * flare, 0.175 * flare, 0.192 * flare, 0.010),
        (0.700, 0.188 * flare, 0.156 * flare, 0.174 * flare, 0.008),
        (0.820, 0.176, 0.142, 0.158, 0.005),
        (0.910, 0.158, 0.125, 0.135, 0.003),
        (0.960, 0.142, 0.112, 0.116, 0.002),
    ]
    SKIRT_SEGS = 26
    skirt_rings, skirt_vs = [], []
    for y, rx, rzf, rzb, amp in skirt_profile:
        def _sk_def(ang, x, z, _amp=amp * s, _y=y * s):
            wave = math.sin(ang * 9.0 + 0.35) * _amp + math.sin(ang * 5.0 - 0.6) * (_amp * 0.45)
            return x + math.cos(ang) * wave, _y + _amp * 0.22 * math.sin(ang * 9.0), z - math.sin(ang) * wave
        skirt_rings.append(ellipse_ring(y * s, rx * s, rzf * s, rzb * s, SKIRT_SEGS, 0.0, _sk_def, skirt_bw))
        skirt_vs.append(clamp((y - 0.085) / (0.960 - 0.085)))
    cb.add_loft(mat_kiras, skirt_rings, v_vals=skirt_vs, closed_u=True)

    hem_rings = []
    for y, rx, rzf, rzb, amp in [
        (0.082, 0.280 * flare, 0.240 * flare, 0.260 * flare, 0.017),
        (0.086, 0.292 * flare, 0.252 * flare, 0.272 * flare, 0.018),
        (0.145, 0.277 * flare, 0.238 * flare, 0.258 * flare, 0.017),
    ]:
        def _hm_def(ang, x, z, _amp=amp * s, _y=y * s):
            wave = math.sin(ang * 9.0 + 0.35) * _amp + math.sin(ang * 5.0 - 0.6) * (_amp * 0.45)
            return x + math.cos(ang) * wave, _y, z - math.sin(ang) * wave
        hem_rings.append(ellipse_ring(y * s, rx * s, rzf * s, rzb * s, SKIRT_SEGS, 0.0, _hm_def, skirt_bw))
    cb.add_loft(mat_kiras_deep, hem_rings, closed_u=True)
    under_rings = [ellipse_ring(y * s, rx * flare * s, rzf * flare * s, rzb * flare * s, SKIRT_SEGS, 0.0, None, skirt_bw)
                   for y, rx, rzf, rzb in [(0.085, 0.280, 0.240, 0.260), (0.14, 0.250, 0.212, 0.230)]]
    cb.add_loft(mat_kiras_deep, under_rings, closed_u=True, invert_winding=True)

    # Optional practical village linen apron (Xaltîka Şîrîn)
    if has_apron:
        ap_rings = []
        for y, rx, rzf, amp in [
            (0.24, 0.268, 0.234, 0.014),
            (0.42, 0.242, 0.210, 0.012),
            (0.62, 0.214, 0.184, 0.009),
            (0.80, 0.190, 0.158, 0.006),
            (0.91, 0.168, 0.138, 0.003),
        ]:
            row = []
            for ci in range(11):
                t = ci / 10.0
                ang = lerp(math.pi * 0.20, math.pi * 0.80, t)
                wave = math.sin(ang * 9.0 + 0.35) * amp * s
                pos = (math.cos(ang) * rx * s + math.cos(ang) * wave, y * s, -math.sin(ang) * rzf * s - math.sin(ang) * wave - 0.006 * s)
                row.append((pos, skirt_bw(pos, ang)))
            ap_rings.append(row)
        cb.add_loft(mat_apron, ap_rings, closed_u=False)

    # 2. Inner legs + ankles + klaş shoes
    for side, sgn, bh, bk, bf in [("L", -1.0, b_hl, b_kl, b_fl), ("R", 1.0, b_hr, b_kr, b_fr)]:
        cx = sgn * 0.090 * s

        def leg_bw(pos: Vec3, _ang: float, _bh=bh, _bk=bk, _bf=bf):
            y = pos[1] / s
            if y > 0.56:
                return [(_bh, 1.0)]
            if y > 0.42:
                t = smoothstep(0.56, 0.42, y)
                return [(_bh, 1.0 - t), (_bk, t)]
            if y > 0.14:
                return [(_bk, 1.0)]
            t = smoothstep(0.14, 0.06, y)
            return [(_bk, 1.0 - t), (_bf, t)]

        leg_rings = [[((cx + math.cos(i / 10.0 * math.tau) * rx * s, y * s, -math.sin(i / 10.0 * math.tau) * rz * s),
                       leg_bw((cx, y * s, 0.0), 0.0)) for i in range(10)]
                     for y, rx, rz in [(0.085, 0.036, 0.040), (0.155, 0.039, 0.042), (0.295, 0.049, 0.052),
                                       (0.450, 0.046, 0.048), (0.580, 0.056, 0.058), (0.750, 0.068, 0.070)]]
        cb.add_loft(mat_kiras_deep, leg_rings, closed_u=True)
        ank_rings = [[((cx + math.cos(i / 8.0 * math.tau) * r * s, y * s, -math.sin(i / 8.0 * math.tau) * r * s),
                       [(bf, 0.7), (bk, 0.3)]) for i in range(8)] for y, r in [(0.055, 0.031), (0.095, 0.032)]]
        cb.add_loft(mat_skin, ank_rings, closed_u=True)
        add_kelas_shoe(cb, cx, bf, s, "Mat_KelasSole", "Mat_KelasWhite", "Mat_Leather")

    # 3. Inner bodice (sloping shoulders, natural torso fullness)
    chest_amp = 0.008 if child else (0.020 if elder else 0.022)
    waist_w = 0.138 if elder else (0.130 if child else 0.128)
    broad = shoulder_w / 0.175

    def bodice_def(y: float):
        ys = y / s
        def _fn(ang, x, z):
            sa, ca = math.sin(ang), math.cos(ang)
            drop = -0.030 * s * (ca * ca) * smoothstep(1.30, 1.39, ys) if ys > 1.30 else 0.0
            chest_out = chest_amp * s * max(0.0, sa) * math.exp(-((ys - 1.245) / 0.080) ** 2)
            back_in = 0.014 * s * max(0.0, -sa) * math.exp(-((ys - 1.03) / 0.07) ** 2)
            upper_back = 0.012 * s * max(0.0, -sa) * math.exp(-((ys - 1.28) / 0.075) ** 2)
            return x, y + drop, z - chest_out - back_in + upper_back
        return _fn

    bod_rings = [ellipse_ring(y * s, rx * broad * s, rzf * s, rzb * s, 20, -0.004 * s, bodice_def(y * s))
                 for y, rx, rzf, rzb in [
                     (0.950, 0.146, 0.112, 0.118), (1.030, waist_w, 0.100, 0.102), (1.125, 0.140, 0.112, 0.110),
                     (1.225, 0.160, 0.126, 0.118), (1.315, 0.174, 0.114, 0.114), (1.375, 0.156, 0.094, 0.098),
                     (1.408, 0.082, 0.070, 0.072)]]
    cb.add_loft(mat_kiras, bod_rings, closed_u=True, cap_top=True)

    neck_trim = [ellipse_ring(1.384 * s, 0.076 * s, 0.074 * s, 0.066 * s, 14, -0.006 * s),
                 ellipse_ring(1.404 * s, 0.070 * s, 0.066 * s, 0.062 * s, 14, -0.006 * s)]
    cb.add_loft("Mat_GoldTrim", neck_trim, closed_u=True)

    # 4. Tailored open-front embroidered êlek vest
    vest_lower_prof = [(1.005, 0.141, 0.114, 0.118), (1.080, 0.145, 0.122, 0.121), (1.148, 0.148, 0.130, 0.125), (1.196, 0.148, 0.136, 0.128)]
    vest_rings, vest_le, vest_re = [], [], []
    for ri, (y, rx, rzf, rzb) in enumerate(vest_lower_prof):
        gap = 0.24 + 0.08 * smoothstep(1.02, 1.198, y)
        row = []
        for ci in range(17):
            ang = lerp(math.pi * 0.5 + gap, math.pi * 2.5 - gap, ci / 16.0)
            ca, sa = math.cos(ang), math.sin(ang)
            rz = rzf if sa >= 0.0 else rzb
            chest_out = chest_amp * max(0.0, sa) * math.exp(-((y - 1.245) / 0.080) ** 2)
            upper_back = 0.012 * max(0.0, -sa) * math.exp(-((y - 1.28) / 0.075) ** 2)
            yy = (y - (0.022 * max(0.0, -sa) if ri == 0 else 0.0)) * s
            pos = (ca * rx * broad * s, yy, (-sa * rz - 0.004 - chest_out + upper_back) * s)
            row.append((pos, spine_w(yy)))
            if ci == 0:
                vest_le.append((pos, 0.007 * s, 0.007 * s, spine_w(yy)))
            elif ci == 16:
                vest_re.append((pos, 0.007 * s, 0.007 * s, spine_w(yy)))
        vest_rings.append(row)
    cb.add_loft(mat_elek, vest_rings, closed_u=False)

    for sgn in (-1.0, 1.0):
        panel_rows = []
        for ri, (y, rx, rzf, gap, w_span) in enumerate([
            (1.196, 0.168, 0.140, 0.32, 0.62), (1.275, 0.172, 0.138, 0.36, 0.56),
            (1.348, 0.154, 0.120, 0.42, 0.46), (1.392, 0.122, 0.096, 0.46, 0.38),
        ]):
            row = []
            for ci in range(7):
                t = ci / 6.0
                ang = lerp(math.pi * 0.5 + gap, math.pi * 0.5 + gap + w_span, t) if sgn < 0 else lerp(math.pi * 0.5 - gap - w_span, math.pi * 0.5 - gap, t)
                ca, sa = math.cos(ang), math.sin(ang)
                chest_out = chest_amp * max(0.0, sa) * math.exp(-((y - 1.245) / 0.080) ** 2)
                drop = -0.022 * (ca * ca) * smoothstep(1.30, 1.39, y)
                pos = (ca * rx * broad * s, (y + drop) * s, (-sa * rzf - 0.004 - chest_out) * s)
                row.append((pos, spine_w(y * s)))
                if ri > 0 and ((sgn < 0 and ci == 0) or (sgn > 0 and ci == 6)):
                    (vest_le if sgn < 0 else vest_re).append((pos, 0.007 * s, 0.007 * s, spine_w(y * s)))
            panel_rows.append(row)
        cb.add_loft(mat_elek, panel_rows, closed_u=False)

    back_rows = []
    for y, rx, rzb, span in [(1.196, 0.166, 0.131, 0.90), (1.275, 0.162, 0.128, 0.80), (1.348, 0.146, 0.114, 0.68), (1.392, 0.116, 0.092, 0.58)]:
        row = []
        for ci in range(11):
            ang = lerp(math.pi * 1.5 - span, math.pi * 1.5 + span, ci / 10.0)
            ca, sa = math.cos(ang), math.sin(ang)
            upper_back = 0.012 * max(0.0, -sa) * math.exp(-((y - 1.28) / 0.075) ** 2)
            drop = -0.020 * (ca * ca) * smoothstep(1.30, 1.39, y)
            row.append(((ca * rx * broad * s, (y + drop) * s, (-sa * rzb - 0.004 + upper_back) * s), spine_w(y * s)))
        back_rows.append(row)
    cb.add_loft(mat_elek, back_rows, closed_u=False)
    cb.add_tube_along_path("Mat_GoldTrim", vest_le, segs=6)
    cb.add_tube_along_path("Mat_GoldTrim", vest_re, segs=6)
    if not elder:
        for t in [0.18, 0.36, 0.54, 0.72]:
            bp_pt, _, _, bwt = vest_le[min(len(vest_le) - 1, int(t * (len(vest_le) - 1)))]
            cb.add_ellipsoid("Mat_GoldCoin", (bp_pt[0] + 0.005 * s, bp_pt[1], bp_pt[2] - 0.007 * s),
                             (0.006 * s, 0.006 * s, 0.004 * s), lambda _p, _bw=bwt: _bw, segs=6, rings=4)

    # 5. Woven kelîm piştên waist sash
    sash_rings = []
    for y, rx, rzf, rzb in [(0.905, 0.163, 0.132, 0.140), (0.950, 0.152, 0.123, 0.128), (1.000, 0.142, 0.114, 0.116), (1.032, 0.136, 0.108, 0.109)]:
        def _sa_def(ang, x, z, _y=y * s):
            ripple = 0.004 * s * math.sin(ang * 3.0 + _y / s * 28.0)
            return x + math.cos(ang) * ripple, _y + 0.006 * s * math.sin(ang), z - math.sin(ang) * ripple
        sash_rings.append(ellipse_ring(y * s, rx * broad * s, rzf * s, rzb * s, 22, 0.0, _sa_def,
                                       lambda p, _a: [(b_pelvis, 0.7), (b_torso, 0.3)] if p[1] / s > 0.96 else [(b_pelvis, 1.0)]))
    cb.add_loft("Mat_KelimSash", sash_rings, closed_u=True, cap_bottom=True, cap_top=True)
    if not elder:
        tail_pts = [
            ((-0.148 * broad * s, 0.935 * s, -0.055 * s), 0.032 * s, 0.010 * s, [(b_pelvis, 1.0)]),
            ((-0.172 * broad * s, 0.855 * s, -0.045 * s), 0.036 * s, 0.009 * s, [(b_pelvis, 0.8), (b_sf, 0.2)]),
            ((-0.190 * broad * s, 0.765 * s, -0.038 * s), 0.040 * s, 0.008 * s, [(b_pelvis, 0.5), (b_hl, 0.5)]),
            ((-0.196 * broad * s, 0.715 * s, -0.034 * s), 0.042 * s, 0.007 * s, [(b_pelvis, 0.4), (b_hl, 0.6)]),
        ]
        cb.add_tube_along_path("Mat_KelimSash", tail_pts, segs=7)
        for fi in range(-2, 3):
            fx = (-0.196 * broad + fi * 0.013) * s
            cb.add_tube_along_path(mat_rib, [
                ((fx, 0.718 * s, -0.034 * s), 0.004 * s, 0.004 * s, [(b_pelvis, 0.4), (b_hl, 0.6)]),
                ((fx - 0.003 * s, 0.680 * s, -0.030 * s), 0.0025 * s, 0.0025 * s, [(b_pelvis, 0.4), (b_hl, 0.6)]),
            ], segs=5)

    # 6. Smooth SEAMLESS sleeves (rounded start cap directly integrated — no shelf crease!) + hands + feqiyane
    for side, sgn in [("L", -1.0), ("R", 1.0)]:
        b_cl, b_sh, b_fa, b_ha, b_fq = cb.b(f"Clavicle{side}"), cb.b(f"Shoulder{side}"), cb.b(f"Forearm{side}"), cb.b(f"Hand{side}"), cb.b(f"Feqiyane{side}")
        sh_p, fa_p, ha_p = cb.bp(f"Shoulder{side}"), cb.bp(f"Forearm{side}"), cb.bp(f"Hand{side}")
        arm_spine = [
            ((sgn * 0.132 * broad * s, sh_p[1] + 0.022 * s, 0.001 * s), 0.038 * s, 0.042 * s, [(b_chest, 0.65), (b_cl, 0.30), (b_sh, 0.05)]),
            ((sh_p[0] - sgn * 0.012 * s, sh_p[1] + 0.008 * s, 0.000), 0.048 * s, 0.051 * s, [(b_chest, 0.20), (b_cl, 0.35), (b_sh, 0.45)]),
            ((sh_p[0] + sgn * 0.008 * s, sh_p[1] - 0.018 * s, 0.001 * s), 0.049 * s, 0.051 * s, [(b_cl, 0.10), (b_sh, 0.90)]),
            ((sh_p[0] + sgn * 0.022 * s, sh_p[1] - 0.084 * s, 0.003 * s), 0.045 * s, 0.047 * s, [(b_sh, 1.0)]),
            ((sh_p[0] + sgn * 0.024 * s, sh_p[1] - 0.165 * s, 0.004 * s), 0.041 * s, 0.043 * s, [(b_sh, 0.90), (b_fa, 0.10)]),
            ((fa_p[0] + sgn * 0.011 * s, fa_p[1] + 0.026 * s, 0.004 * s), 0.039 * s, 0.041 * s, [(b_sh, 0.52), (b_fa, 0.48)]),
            ((fa_p[0] + sgn * 0.011 * s, fa_p[1] - 0.025 * s, 0.002 * s), 0.037 * s, 0.039 * s, [(b_sh, 0.14), (b_fa, 0.86)]),
            ((fa_p[0] + sgn * 0.012 * s, fa_p[1] - 0.118 * s, -0.002 * s), 0.034 * s, 0.036 * s, [(b_fa, 1.0)]),
            ((ha_p[0] + sgn * 0.008 * s, ha_p[1] + 0.022 * s, -0.004 * s), 0.031 * s, 0.033 * s, [(b_fa, 0.88), (b_ha, 0.12)]),
        ]
        cb.add_tube_along_path(mat_kiras, arm_spine, segs=12, cap_start=True, cap_end=True, round_start_cap=True)
        cb.add_tube_along_path("Mat_GoldTrim", [
            ((ha_p[0] + sgn * 0.008 * s, ha_p[1] + 0.036 * s, -0.004 * s), 0.033 * s, 0.035 * s, [(b_fa, 0.92), (b_ha, 0.08)]),
            ((ha_p[0] + sgn * 0.008 * s, ha_p[1] + 0.020 * s, -0.004 * s), 0.033 * s, 0.035 * s, [(b_fa, 0.85), (b_ha, 0.15)]),
        ], segs=10)
        if has_feqiyane:
            fq_top = (ha_p[0] + sgn * 0.022 * s, ha_p[1] + 0.032 * s, 0.016 * s)
            fq_pts = [
                (fq_top, 0.008 * s, 0.034 * s, [(b_fa, 0.85), (b_fq, 0.15)]),
                ((fq_top[0] + sgn * 0.028 * s, fq_top[1] - 0.095 * s, fq_top[2] + 0.018 * s), 0.009 * s, 0.052 * s, [(b_fq, 1.0)]),
                ((fq_top[0] + sgn * 0.040 * s, fq_top[1] - 0.215 * s, fq_top[2] + 0.030 * s), 0.007 * s, 0.042 * s, [(b_fq, 1.0)]),
                ((fq_top[0] + sgn * 0.034 * s, fq_top[1] - 0.315 * s, fq_top[2] + 0.036 * s), 0.005 * s, 0.022 * s, [(b_fq, 1.0)]),
                ((fq_top[0] + sgn * 0.026 * s, fq_top[1] - 0.365 * s, fq_top[2] + 0.040 * s), 0.003 * s, 0.007 * s, [(b_fq, 1.0)]),
            ]
            cb.add_tube_along_path(mat_kiras, fq_pts, segs=8)
            cb.add_tube_along_path("Mat_GoldTrim", [
                ((fq_top[0] + sgn * 0.036 * s, fq_top[1] - 0.200 * s, fq_top[2] + 0.036 * s), 0.0055 * s, 0.014 * s, [(b_fq, 1.0)]),
                ((fq_top[0] + sgn * 0.030 * s, fq_top[1] - 0.315 * s, fq_top[2] + 0.042 * s), 0.0045 * s, 0.009 * s, [(b_fq, 1.0)]),
            ], segs=6)
        add_sculpted_hand(cb, (ha_p[0] + sgn * 0.008 * s, ha_p[1], ha_p[2]), sgn, b_fa, b_ha, s, mat_skin)

    # Optional flush wool shoulder shawl (Dayê — rests naturally on shoulders/back, NOT a floating torus!)
    if has_shawl:
        sh_rows = []
        for y, rx, rzb, span, back_off in [
            (1.16, 0.184, 0.148, 0.85, 0.012),
            (1.27, 0.196, 0.142, 0.96, 0.016),
            (1.36, 0.214, 0.126, 1.05, 0.014),
            (1.40, 0.168, 0.104, 1.00, 0.008),
        ]:
            row = []
            for ci in range(13):
                ang = lerp(math.pi * 0.92, math.pi * 2.08, ci / 12.0)
                ca, sa = math.cos(ang), math.sin(ang)
                drop = -0.025 * (ca * ca) * smoothstep(1.32, 1.40, y)
                pos = (ca * rx * broad * s, (y + drop) * s, (-sa * rzb + back_off) * s)
                row.append((pos, spine_w(y * s)))
            sh_rows.append(row)
        cb.add_loft(mat_shawl, sh_rows, closed_u=False)

    # 7. Neck
    def neck_bw(pos: Vec3, _a: float):
        y = pos[1] / s
        if y < 1.402:
            return [(b_chest, 0.72), (b_neck, 0.28)]
        if y < 1.448:
            return [(b_neck, 1.0)]
        return [(b_neck, 0.35), (b_head, 0.65)]
    neck_rings = [ellipse_ring(y * s, r * hs, r * 0.96 * hs, r * 0.98 * hs, 12, -0.005 * s, None, neck_bw)
                  for y, r in [(1.372, 0.072), (1.408, 0.058), (1.442, 0.055), (1.472, 0.056)]]
    cb.add_loft(mat_skin, neck_rings, closed_u=True)

    # 8. Head & dignified face
    head_y = 1.472 * s + 0.066 * hs
    head_c = (0.0, head_y, -0.014 * s)
    add_sculpted_head_and_face(
        cb, head_c, (0.086 * hs, 0.112 * hs, 0.102 * hs), b_head, hs,
        mat_skin, mat_hair, mat_hair, "Mat_EyeWhite", "Mat_EyeIris", "Mat_EyeSpark", "Mat_Lip",
        jaw_width=0.007, child=child, elder=elder, male=False,
    )

    # 9. Hair & traditional headwear variants
    def hpt(x: float, dy: float, z: float) -> Vec3:
        return (x * hs, head_y + dy * hs, head_c[2] + z * hs)

    if headwear == "braids":
        # Hêvî / village girl: bareheaded dark hair + two swaying braids tied with colored ribbon!
        cb.add_ellipsoid(mat_hair, hpt(0.0, 0.022, 0.012), (0.090 * hs, 0.102 * hs, 0.106 * hs), lambda _p: [(b_head, 1.0)], segs=18, rings=12)
        for sgn in (-1.0, 1.0):
            # Side bangs framing temples
            cb.add_tube_along_path(mat_hair, [
                (hpt(sgn * 0.022, 0.082, -0.074), 0.020 * hs, 0.013 * hs, [(b_head, 1.0)]),
                (hpt(sgn * 0.068, 0.050, -0.052), 0.021 * hs, 0.015 * hs, [(b_head, 1.0)]),
                (hpt(sgn * 0.084, -0.010, -0.012), 0.018 * hs, 0.015 * hs, [(b_head, 1.0)]),
            ], segs=7)
            # Swinging braid weighted toward VeilTail so it moves naturally as she walks/runs!
            br_pts = [
                (hpt(sgn * 0.078, -0.025, 0.052), 0.021 * hs, 0.020 * hs, [(b_head, 0.85), (b_veil, 0.15)]),
                (hpt(sgn * 0.088, -0.105, 0.072), 0.019 * hs, 0.018 * hs, [(b_head, 0.35), (b_veil, 0.65)]),
                (hpt(sgn * 0.092, -0.205, 0.088), 0.016 * hs, 0.015 * hs, [(b_veil, 1.0)]),
                (hpt(sgn * 0.090, -0.295, 0.098), 0.013 * hs, 0.012 * hs, [(b_veil, 1.0)]),
            ]
            cb.add_tube_along_path(mat_hair, br_pts, segs=7)
            # Recolorable braid ribbon tie!
            cb.add_tube_along_path(mat_rib, [
                (hpt(sgn * 0.091, -0.258, 0.094), 0.018 * hs, 0.016 * hs, [(b_veil, 1.0)]),
                (hpt(sgn * 0.090, -0.278, 0.096), 0.017 * hs, 0.015 * hs, [(b_veil, 1.0)]),
            ], segs=7)
    else:
        # Adult women (Avîn, Dayê, Xaltîka Şîrîn): dark/silver hair tucked under serpoş wrap + veil tail
        cb.add_ellipsoid(mat_hair, hpt(0.0, 0.018, 0.020), (0.085 * hs, 0.092 * hs, 0.098 * hs), lambda _p: [(b_head, 1.0)], segs=16, rings=10)
        for sgn in (-1.0, 1.0):
            cb.add_tube_along_path(mat_hair, [
                (hpt(sgn * 0.028, 0.062, -0.074), 0.016 * hs, 0.012 * hs, [(b_head, 1.0)]),
                (hpt(sgn * 0.068, 0.038, -0.046), 0.018 * hs, 0.015 * hs, [(b_head, 1.0)]),
                (hpt(sgn * 0.079, -0.008, -0.012), 0.015 * hs, 0.014 * hs, [(b_head, 1.0)]),
                (hpt(sgn * 0.076, -0.052, 0.006), 0.010 * hs, 0.010 * hs, [(b_head, 0.8), (b_neck, 0.2)]),
            ], segs=7)

        wrap_rings = []
        for dy, rx, rzf, rzb in [(0.002, 0.097, 0.036, 0.114), (0.036, 0.102, 0.078, 0.118), (0.066, 0.100, 0.103, 0.114), (0.082, 0.096, 0.098, 0.108)]:
            def _wdef(ang, x, z, _y=head_y + dy * hs):
                fold = 0.003 * hs * math.sin(ang * 7.0 + dy * 45.0)
                lift = 0.008 * hs * max(0.0, math.sin(ang))
                return x + math.cos(ang) * fold, _y + lift, z - math.sin(ang) * fold
            wrap_rings.append(ellipse_ring(head_y + dy * hs, rx * hs, rzf * hs, rzb * hs, 20, head_c[2] + 0.018 * hs, _wdef, lambda _p, _a: [(b_head, 1.0)]))
        cb.add_loft(mat_serpos, wrap_rings, closed_u=True)

        if headwear == "kofi":
            cap_rings = [ellipse_ring(head_y + dy * hs, rx * hs, rzf * hs, rzb * hs, 20, head_c[2] + 0.016 * hs, None, lambda _p, _a: [(b_head, 1.0)])
                         for dy, rx, rzf, rzb in [(0.078, 0.101, 0.106, 0.112), (0.100, 0.095, 0.101, 0.106), (0.124, 0.084, 0.088, 0.094), (0.146, 0.052, 0.054, 0.056)]]
            cb.add_loft(mat_elek, cap_rings, closed_u=True, cap_top=True)
            cb.add_loft("Mat_GoldTrim", [ellipse_ring(head_y + 0.077 * hs, 0.102 * hs, 0.107 * hs, 0.113 * hs, 20, head_c[2] + 0.016 * hs, None, lambda _p, _a: [(b_head, 1.0)]),
                                         ellipse_ring(head_y + 0.084 * hs, 0.101 * hs, 0.106 * hs, 0.112 * hs, 20, head_c[2] + 0.016 * hs, None, lambda _p, _a: [(b_head, 1.0)])], closed_u=True)
            for i in range(7):
                t = (i / 6.0) - 0.5
                ang = math.pi * 0.5 + t * 1.12
                cb.add_ellipsoid("Mat_GoldCoin", hpt(math.cos(ang) * 0.102, 0.070 - abs(t) * 0.012, -math.sin(ang) * 0.113 + 0.016),
                                 (0.009 * hs, 0.009 * hs, 0.0036 * hs), lambda _p: [(b_head, 1.0)], segs=7, rings=4)
        else:
            # Soft rounded serpoş crown (elder Dayê or practical Şîrîn)
            crown_rings = [ellipse_ring(head_y + dy * hs, rx * hs, rzf * hs, rzb * hs, 18, head_c[2] + 0.018 * hs, None, lambda _p, _a: [(b_head, 1.0)])
                           for dy, rx, rzf, rzb in [(0.078, 0.098, 0.102, 0.110), (0.108, 0.082, 0.086, 0.092), (0.130, 0.044, 0.046, 0.050)]]
            cb.add_loft(mat_serpos, crown_rings, closed_u=True, cap_top=True)
            if headwear == "headband" and mat_hevri:
                cb.add_loft(mat_hevri, [
                    ellipse_ring(head_y + 0.068 * hs, 0.103 * hs, 0.108 * hs, 0.115 * hs, 20, head_c[2] + 0.017 * hs, None, lambda _p, _a: [(b_head, 1.0)]),
                    ellipse_ring(head_y + 0.084 * hs, 0.101 * hs, 0.106 * hs, 0.112 * hs, 20, head_c[2] + 0.017 * hs, None, lambda _p, _a: [(b_head, 1.0)]),
                ], closed_u=True)
                for i in range(5):
                    t = (i / 4.0) - 0.5
                    ang = math.pi * 0.5 + t * 0.90
                    cb.add_ellipsoid("Mat_GoldCoin", hpt(math.cos(ang) * 0.105, 0.074, -math.sin(ang) * 0.115 + 0.017),
                                     (0.007 * hs, 0.007 * hs, 0.0032 * hs), lambda _p: [(b_head, 1.0)], segs=6, rings=4)
            elif headwear == "elder_wrap" and mat_hevri:
                cb.add_loft(mat_hevri, [
                    ellipse_ring(head_y + 0.066 * hs, 0.102 * hs, 0.107 * hs, 0.114 * hs, 20, head_c[2] + 0.017 * hs, None, lambda _p, _a: [(b_head, 1.0)]),
                    ellipse_ring(head_y + 0.086 * hs, 0.100 * hs, 0.104 * hs, 0.110 * hs, 20, head_c[2] + 0.017 * hs, None, lambda _p, _a: [(b_head, 1.0)]),
                ], closed_u=True)

        # Gathered nape knot + layered veil hanging cleanly OUTSIDE the vest/shawl (zero clipping!)
        cb.add_ellipsoid(mat_serpos_shade, hpt(0.0, 0.002, 0.124), (0.072 * hs, 0.048 * hs, 0.038 * hs), lambda _p: [(b_head, 0.7), (b_veil, 0.3)], segs=12, rings=8)

        def veil_bw(y: float):
            ys = y / s
            if ys > 1.50:
                return [(b_head, 0.65), (b_veil, 0.35)]
            if ys > 1.36:
                t = smoothstep(1.50, 1.36, ys)
                return [(b_head, 0.65 * (1.0 - t)), (b_veil, 0.35 + 0.65 * t)]
            return [(b_veil, 1.0)]

        z_extra = 0.018 if has_shawl else 0.0
        veil_rings, veil_inner = [], []
        for y, hw, zc, cbk, wamp in [
            (1.552, 0.076, 0.116 + z_extra, 0.018, 0.004),
            (1.465, 0.098, 0.130 + z_extra, 0.020, 0.007),
            (1.365, 0.124, 0.146 + z_extra, 0.024, 0.010),
            (1.258, 0.140, 0.154 + z_extra, 0.025, 0.013),
            (1.150, 0.146, 0.156 + z_extra, 0.024, 0.015),
            (1.068, 0.136, 0.158 + z_extra, 0.020, 0.013),
        ]:
            row, row_in = [], []
            for ci in range(11):
                t = (ci / 10.0) * 2.0 - 1.0
                x = t * hw * s
                z = (zc - (t * t) * cbk + math.sin(t * math.pi * 2.5) * wamp) * s
                yy = (y - (1.0 - t * t) * 0.026) * s
                row.append(((x, yy, z), veil_bw(yy)))
                row_in.append(((x, yy, z - 0.006 * s), veil_bw(yy)))
            veil_rings.append(row)
            veil_inner.append(row_in)
        cb.add_loft(mat_serpos, veil_rings, closed_u=False)
        cb.add_loft(mat_serpos_shade, veil_inner, closed_u=False, invert_winding=True)

        for sgn in (-1.0, 1.0):
            cb.add_tube_along_path(mat_serpos, [
                ((sgn * 0.096 * hs, head_y + 0.002 * hs, head_c[2] + 0.058 * hs), 0.013 * hs, 0.026 * hs, [(b_head, 0.8), (b_veil, 0.2)]),
                ((sgn * 0.104 * s, 1.472 * s, 0.052 * s), 0.012 * s, 0.032 * s, [(b_head, 0.4), (b_neck, 0.3), (b_veil, 0.3)]),
                ((sgn * 0.114 * s, 1.398 * s, (0.074 + z_extra) * s), 0.011 * s, 0.034 * s, [(b_chest, 0.5), (b_veil, 0.5)]),
                ((sgn * 0.120 * s, 1.312 * s, (0.102 + z_extra) * s), 0.010 * s, 0.028 * s, [(b_chest, 0.4), (b_veil, 0.6)]),
            ], segs=7)

    return cb


# ---------------------------------------------------------------------------
# Parametric Kurdish Man / Boy Builder (villager, mam_rostem, bapir_hesen, child_boy)
# ---------------------------------------------------------------------------

def build_man(
    name: str,
    scale: float,
    head_scale: float,
    shoulder_w: float,
    mat_sapik: str, col_sapik: str,
    mat_dark: str, col_dark: str,
    mat_shirt: str, col_shirt: str,
    mat_cemedani: str, col_cemedani: str,
    mat_hair: str, col_hair: str,
    mat_skin: str, col_skin: str,
    mat_lapel: Optional[str] = None, col_lapel: Optional[str] = None,
    mat_sash: str = "Mat_KelimSash", sash_mode: str = "classic",
    mat_sole: str = "Mat_KelasSole", mat_kelas: str = "Mat_KelasWhite",
    has_cemedani: bool = True,
    cemedani_tex: str = "cemedani",
    mustache: bool = True,
    mustache_style: str = "standard",
    beard: bool = False, mat_beard: Optional[str] = None, col_beard: Optional[str] = None,
    has_shawl: bool = False, mat_shawl: str = "Mat_HesenShawl", col_shawl: str = "#8C806F",
    has_satchel: bool = False,
    child: bool = False,
    elder: bool = False,
) -> CharacterBuilder:
    cb = CharacterBuilder(name)
    s = scale
    hs = head_scale
    add_standard_skeleton(
        cb, s,
        pelvis_h=0.89, shoulder_w=shoulder_w, hip_w=0.100,
        torso_len=0.26, chest_len=0.255, neck_base=0.205, neck_len=0.072,
        upper_arm=0.265, forearm=0.240, thigh=0.415, shin=0.400,
        veil_offset=(0.0, 0.02, 0.11),
    )

    cb.add_texture("tex_wool", "wool")
    cb.add_texture("tex_serpos", "serpos")
    cb.add_texture("tex_hair", "hair")
    cb.add_texture("tex_skin", "skin")
    cb.add_texture("tex_kelas", "kelas")
    cb.add_texture("tex_sash", "sash_hesen" if sash_mode == "hesen" else "sash")
    if has_cemedani:
        cb.add_texture("tex_cemedani", cemedani_tex)
    if has_satchel:
        cb.add_texture("tex_satchel", "satchel")

    cb.add_material(mat_sapik, col_sapik, roughness=0.92, tex_name="tex_wool")
    cb.add_material(mat_dark, col_dark, roughness=0.93, tex_name="tex_wool")
    cb.add_material(mat_shirt, col_shirt, roughness=0.90, tex_name="tex_serpos")
    if has_cemedani:
        cb.add_material(mat_cemedani, col_cemedani, roughness=0.92, tex_name="tex_cemedani", double_sided=True)
    cb.add_material(mat_hair, col_hair, roughness=0.86, tex_name="tex_hair")
    if mat_beard and col_beard:
        cb.add_material(mat_beard, col_beard, roughness=0.88, tex_name="tex_hair")
    if mat_lapel and col_lapel:
        cb.add_material(mat_lapel, col_lapel, roughness=0.92, tex_name="tex_wool")
    if has_shawl:
        cb.add_material(mat_shawl, col_shawl, roughness=0.92, tex_name="tex_wool", double_sided=True)
    if has_satchel:
        cb.add_material("Mat_SatchelCloth", "#826C52", roughness=0.93, tex_name="tex_satchel")
    cb.add_material(mat_sash, "#FFFFFF", roughness=0.92, tex_name="tex_sash")
    cb.add_material(mat_skin, col_skin, roughness=0.80, tex_name="tex_skin")
    cb.add_material("Mat_EyeWhite", "#D6D0C4", roughness=0.55)
    cb.add_material("Mat_EyeIris", "#2A1E18", roughness=0.35)
    cb.add_material("Mat_EyeSpark", "#C9C3B6", roughness=0.30)
    cb.add_material("Mat_Lip", "#8F655D", roughness=0.78)
    cb.add_material(mat_kelas, "#D8D1C2", roughness=0.90, tex_name="tex_kelas")
    cb.add_material(mat_sole, "#292522", roughness=0.96)
    cb.add_material("Mat_Leather", "#4A3528", roughness=0.82)

    b_pelvis, b_torso, b_chest = cb.b("Pelvis"), cb.b("Torso"), cb.b("Chest")
    b_neck, b_head, b_veil = cb.b("Neck"), cb.b("HeadPivot"), cb.b("VeilTail")
    b_hl, b_kl, b_fl = cb.b("HipL"), cb.b("KneeL"), cb.b("FootL")
    b_hr, b_kr, b_fr = cb.b("HipR"), cb.b("KneeR"), cb.b("FootR")
    broad = shoulder_w / 0.205
    b_brow = mat_beard if (beard and mat_beard) else mat_hair

    def spine_w(y: float):
        ys = y / s
        if ys <= 0.95:
            return [(b_pelvis, 1.0)]
        if ys <= 1.05:
            t = smoothstep(0.95, 1.05, ys)
            return [(b_pelvis, 1.0 - t), (b_torso, t)]
        if ys <= 1.20:
            t = smoothstep(1.07, 1.20, ys)
            return [(b_torso, 1.0 - t), (b_chest, t)]
        if ys <= 1.41:
            return [(b_chest, 1.0)]
        t = smoothstep(1.41, 1.47, ys)
        return [(b_chest, 1.0 - t), (b_neck, t)]

    ellipse_ring = make_ring_fn(spine_w)

    # 1. Signature baggy pleated Kurdish trousers (şal)!
    # Pelvis seat connects smoothly into two wide, softly draped trouser legs gathered at the ankle.
    seat_rings = [ellipse_ring(y * s, rx * s, rzf * s, rzb * s, 20, 0.0, None, lambda _p, _a: [(b_pelvis, 1.0)])
                  for y, rx, rzf, rzb in [(0.74, 0.198, 0.152, 0.168), (0.83, 0.192, 0.142, 0.154), (0.93, 0.172, 0.128, 0.136)]]
    cb.add_loft(mat_sapik, seat_rings, closed_u=True, cap_bottom=True)

    baggy = 0.88 if child else 1.0
    for side, sgn, bh, bk, bf in [("L", -1.0, b_hl, b_kl, b_fl), ("R", 1.0, b_hr, b_kr, b_fr)]:
        cx = sgn * 0.100 * s

        def leg_bw(pos: Vec3, _ang: float, _bh=bh, _bk=bk, _bf=bf):
            y = pos[1] / s
            if y > 0.56:
                return [(_bh, 1.0)]
            if y > 0.42:
                t = smoothstep(0.56, 0.42, y)
                return [(_bh, 1.0 - t), (_bk, t)]
            if y > 0.14:
                return [(_bk, 1.0)]
            t = smoothstep(0.14, 0.06, y)
            return [(_bk, 1.0 - t), (_bf, t)]

        # Wide baggy Kurdish şal billowing at thigh/knee, gathered neatly into ankle cuff!
        sal_prof = [
            (0.088, 0.050, 0.052, 0.002),
            (0.145, 0.068 * baggy, 0.070 * baggy, 0.004),
            (0.285, 0.095 * baggy, 0.096 * baggy, 0.008),
            (0.455, 0.106 * baggy, 0.106 * baggy, 0.010),
            (0.625, 0.108 * baggy, 0.108 * baggy, 0.009),
            (0.790, 0.102 * baggy, 0.104 * baggy, 0.006),
            (0.865, 0.096, 0.098, 0.004),
        ]
        leg_rings = []
        for y, rx, rz, pamp in sal_prof:
            pts = []
            for i in range(14):
                ang = (i / 14.0) * math.tau
                fold = math.sin(ang * 5.0 + sgn * 0.4) * pamp * s
                px = cx + math.cos(ang) * (rx * s + fold)
                pz = -math.sin(ang) * (rz * s + fold)
                pos = (px, y * s, pz)
                pts.append((pos, leg_bw(pos, ang)))
            leg_rings.append(pts)
        cb.add_loft(mat_sapik, leg_rings, closed_u=True, cap_bottom=True)

        # Gathered dark ankle cuff band
        cuff_rings = [[((cx + math.cos(i / 10.0 * math.tau) * r * s, y * s, -math.sin(i / 10.0 * math.tau) * r * s), [(bk, 0.8), (bf, 0.2)])
                       for i in range(10)] for y, r in [(0.072, 0.044), (0.098, 0.052)]]
        cb.add_loft(mat_dark, cuff_rings, closed_u=True)
        ank_rings = [[((cx + math.cos(i / 8.0 * math.tau) * r * s, y * s, -math.sin(i / 8.0 * math.tau) * r * s), [(bf, 0.7), (bk, 0.3)])
                      for i in range(8)] for y, r in [(0.052, 0.034), (0.076, 0.035)]]
        cb.add_loft(mat_skin, ank_rings, closed_u=True)
        add_kelas_shoe(cb, cx, bf, s, mat_sole, mat_kelas, "Mat_Leather", wider=1.10)

    # 2. Inner cream shirt + tailored open-front şapik jacket
    torso_prof = [
        (0.955, 0.162, 0.120, 0.124),
        (1.055, 0.156, 0.118, 0.118),
        (1.185, 0.178, 0.130, 0.128),
        (1.305, 0.198, 0.126, 0.128),
        (1.385, 0.184, 0.106, 0.110),
        (1.425, 0.096, 0.078, 0.080),
    ]
    def m_bod_def(y: float):
        ys = y / s
        def _fn(ang, x, z):
            ca, sa = math.cos(ang), math.sin(ang)
            drop = -0.028 * s * (ca * ca) * smoothstep(1.32, 1.42, ys) if ys > 1.32 else 0.0
            chest = 0.012 * s * max(0.0, sa) * math.exp(-((ys - 1.28) / 0.08) ** 2)
            return x, y + drop, z - chest
        return _fn
    shirt_rings = [ellipse_ring(y * s, rx * broad * s, rzf * s, rzb * s, 20, -0.004 * s, m_bod_def(y * s)) for y, rx, rzf, rzb in torso_prof]
    cb.add_loft(mat_shirt, shirt_rings, closed_u=True, cap_top=True)

    # Wrapped şapik jacket (open V-neck showing cream shirt front!)
    sap_rings = []
    lap_l, lap_r = [], []
    sap_mat_lap = mat_lapel if mat_lapel else mat_dark
    for ri, (y, rx, rzf, rzb, gap) in enumerate([
        (0.960, 0.172, 0.129, 0.132, 0.16),
        (1.060, 0.168, 0.127, 0.128, 0.18),
        (1.190, 0.188, 0.140, 0.138, 0.24),
        (1.310, 0.205, 0.136, 0.138, 0.34),
        (1.390, 0.188, 0.116, 0.120, 0.42),
        (1.426, 0.120, 0.092, 0.094, 0.48),
    ]):
        row = []
        for ci in range(17):
            ang = lerp(math.pi * 0.5 + gap, math.pi * 2.5 - gap, ci / 16.0)
            ca, sa = math.cos(ang), math.sin(ang)
            rz = rzf if sa >= 0.0 else rzb
            chest = 0.012 * max(0.0, sa) * math.exp(-((y - 1.28) / 0.08) ** 2)
            drop = -0.026 * (ca * ca) * smoothstep(1.32, 1.42, y) if y > 1.32 else 0.0
            pos = (ca * rx * broad * s, (y + drop) * s, (-sa * rz - 0.004 - chest) * s)
            row.append((pos, spine_w(y * s)))
            if ci == 0:
                lap_l.append((pos, 0.012 * s, 0.009 * s, spine_w(y * s)))
            elif ci == 16:
                lap_r.append((pos, 0.012 * s, 0.009 * s, spine_w(y * s)))
        sap_rings.append(row)
    cb.add_loft(mat_sapik, sap_rings, closed_u=False)
    cb.add_tube_along_path(sap_mat_lap, lap_l, segs=6)
    cb.add_tube_along_path(sap_mat_lap, lap_r, segs=6)

    # 3. Wide layered woven Kurdish piştên waist sash
    sash_rings = []
    for y, rx, rzf, rzb in [(0.895, 0.194, 0.149, 0.158), (0.945, 0.184, 0.140, 0.146), (1.005, 0.178, 0.136, 0.140), (1.045, 0.176, 0.134, 0.136)]:
        def _sa_def(ang, x, z, _y=y * s):
            ripple = 0.005 * s * math.sin(ang * 3.0 + _y / s * 24.0)
            return x + math.cos(ang) * ripple, _y + 0.005 * s * math.sin(ang), z - math.sin(ang) * ripple
        sash_rings.append(ellipse_ring(y * s, rx * broad * s, rzf * s, rzb * s, 22, 0.0, _sa_def,
                                       lambda p, _a: [(b_pelvis, 0.68), (b_torso, 0.32)] if p[1] / s > 0.97 else [(b_pelvis, 1.0)]))
    cb.add_loft(mat_sash, sash_rings, closed_u=True, cap_bottom=True, cap_top=True)

    # 4. Seamless broad jacket sleeves + sculpted hands (natural sloping shoulders, no pads!)
    for side, sgn in [("L", -1.0), ("R", 1.0)]:
        b_cl, b_sh, b_fa, b_ha = cb.b(f"Clavicle{side}"), cb.b(f"Shoulder{side}"), cb.b(f"Forearm{side}"), cb.b(f"Hand{side}")
        sh_p, fa_p, ha_p = cb.bp(f"Shoulder{side}"), cb.bp(f"Forearm{side}"), cb.bp(f"Hand{side}")
        arm_spine = [
            ((sgn * 0.155 * broad * s, sh_p[1] + 0.018 * s, 0.001 * s), 0.042 * s, 0.046 * s, [(b_chest, 0.65), (b_cl, 0.30), (b_sh, 0.05)]),
            ((sh_p[0] - sgn * 0.014 * s, sh_p[1] + 0.004 * s, 0.000), 0.054 * s, 0.056 * s, [(b_chest, 0.20), (b_cl, 0.35), (b_sh, 0.45)]),
            ((sh_p[0] + sgn * 0.004 * s, sh_p[1] - 0.024 * s, 0.001 * s), 0.055 * s, 0.057 * s, [(b_cl, 0.10), (b_sh, 0.90)]),
            ((sh_p[0] + sgn * 0.016 * s, sh_p[1] - 0.092 * s, 0.003 * s), 0.051 * s, 0.053 * s, [(b_sh, 1.0)]),
            ((sh_p[0] + sgn * 0.018 * s, sh_p[1] - 0.175 * s, 0.004 * s), 0.047 * s, 0.049 * s, [(b_sh, 0.90), (b_fa, 0.10)]),
            ((fa_p[0] + sgn * 0.006 * s, fa_p[1] + 0.026 * s, 0.004 * s), 0.045 * s, 0.047 * s, [(b_sh, 0.52), (b_fa, 0.48)]),
            ((fa_p[0] + sgn * 0.006 * s, fa_p[1] - 0.028 * s, 0.002 * s), 0.043 * s, 0.045 * s, [(b_sh, 0.14), (b_fa, 0.86)]),
            ((fa_p[0] + sgn * 0.008 * s, fa_p[1] - 0.125 * s, -0.002 * s), 0.039 * s, 0.041 * s, [(b_fa, 1.0)]),
            ((ha_p[0] + sgn * 0.004 * s, ha_p[1] + 0.024 * s, -0.004 * s), 0.036 * s, 0.038 * s, [(b_fa, 0.88), (b_ha, 0.12)]),
        ]
        cb.add_tube_along_path(mat_sapik, arm_spine, segs=12, cap_start=True, cap_end=True, round_start_cap=True)
        add_sculpted_hand(cb, (ha_p[0] + sgn * 0.004 * s, ha_p[1], ha_p[2]), sgn, b_fa, b_ha, s, mat_skin, stout=1.10)

    # Optional flush wool blanket/shawl (Bapîr Hesen)
    if has_shawl:
        sh_rows = []
        for y, rx, rzb, back_off in [(1.18, 0.205, 0.158, 0.014), (1.30, 0.218, 0.150, 0.018), (1.39, 0.232, 0.132, 0.016), (1.43, 0.180, 0.112, 0.008)]:
            row = []
            for ci in range(13):
                ang = lerp(math.pi * 0.90, math.pi * 2.10, ci / 12.0)
                ca, sa = math.cos(ang), math.sin(ang)
                drop = -0.026 * (ca * ca) * smoothstep(1.34, 1.43, y)
                row.append(((ca * rx * broad * s, (y + drop) * s, (-sa * rzb + back_off) * s), spine_w(y * s)))
            sh_rows.append(row)
        cb.add_loft(mat_shawl, sh_rows, closed_u=False)

    # Optional flat woven satchel (xurcik) on a diagonal cloth strap (villager — NOT a floating sphere!)
    if has_satchel:
        strap = [
            ((-0.135 * broad * s, 1.41 * s, -0.04 * s), 0.016 * s, 0.006 * s, [(b_chest, 1.0)]),
            ((-0.02 * broad * s, 1.29 * s, -0.145 * s), 0.016 * s, 0.006 * s, [(b_chest, 1.0)]),
            ((0.125 * broad * s, 1.12 * s, -0.132 * s), 0.016 * s, 0.006 * s, [(b_torso, 0.7), (b_chest, 0.3)]),
            ((0.178 * broad * s, 1.01 * s, 0.00 * s), 0.016 * s, 0.006 * s, [(b_pelvis, 0.5), (b_torso, 0.5)]),
            ((0.06 * broad * s, 1.08 * s, 0.150 * s), 0.016 * s, 0.006 * s, [(b_torso, 0.8), (b_pelvis, 0.2)]),
            ((-0.12 * broad * s, 1.28 * s, 0.142 * s), 0.016 * s, 0.006 * s, [(b_chest, 1.0)]),
        ]
        cb.add_tube_along_path("Mat_Leather", strap, segs=6)
        # Flat folded woven pack resting snugly on lower back/hip
        pack_rings = []
        for y, hw, hd in [(0.98, 0.095, 0.032), (1.06, 0.105, 0.044), (1.16, 0.100, 0.038), (1.22, 0.088, 0.026)]:
            pts = [((0.01 * s + math.cos(i / 10.0 * math.tau) * hw * s, y * s, 0.168 * s - math.sin(i / 10.0 * math.tau) * hd * s),
                    [(b_torso, 0.7), (b_chest, 0.3)]) for i in range(10)]
            pack_rings.append(pts)
        cb.add_loft("Mat_SatchelCloth", pack_rings, closed_u=True, cap_bottom=True, cap_top=True)

    # 5. Neck & sculpted rugged head
    def neck_bw(pos: Vec3, _a: float):
        y = pos[1] / s
        if y < 1.43:
            return [(b_chest, 0.72), (b_neck, 0.28)]
        if y < 1.47:
            return [(b_neck, 1.0)]
        return [(b_neck, 0.35), (b_head, 0.65)]
    neck_rings = [ellipse_ring(y * s, r * hs, r * 0.96 * hs, r * 0.98 * hs, 12, -0.005 * s, None, neck_bw)
                  for y, r in [(1.40, 0.078), (1.435, 0.064), (1.468, 0.062), (1.498, 0.063)]]
    cb.add_loft(mat_skin, neck_rings, closed_u=True)

    head_y = 1.498 * s + 0.066 * hs
    head_c = (0.0, head_y, -0.014 * s)
    add_sculpted_head_and_face(
        cb, head_c, (0.090 * hs, 0.114 * hs, 0.104 * hs), b_head, hs,
        mat_skin, mat_hair, b_brow, "Mat_EyeWhite", "Mat_EyeIris", "Mat_EyeSpark", "Mat_Lip",
        jaw_width=0.010 if not child else 0.006, child=child, elder=elder, male=not child,
    )

    def hpt(x: float, dy: float, z: float) -> Vec3:
        return (x * hs, head_y + dy * hs, head_c[2] + z * hs)

    # Facial hair (dignified Kurdish mustache proudly over the full elder beard)
    if beard:
        cb.add_ellipsoid(b_brow, hpt(0.0, -0.088, -0.042), (0.068 * hs, 0.060 * hs, 0.056 * hs), lambda _p: [(b_head, 1.0)], segs=12, rings=8)
    if mustache:
        if mustache_style == "kurdish":
            # Full, proud curved Kurdish mustache (simbêl), seated cleanly beneath the nose
            # and sweeping downward past both corners of the mouth.
            mu_pts = [
                (hpt(-0.049, -0.072, -0.064), 0.0075 * hs, 0.0065 * hs, [(b_head, 1.0)]),
                (hpt(-0.043, -0.056, -0.080), 0.0105 * hs, 0.0085 * hs, [(b_head, 1.0)]),
                (hpt(-0.032, -0.044, -0.095), 0.0120 * hs, 0.0095 * hs, [(b_head, 1.0)]),
                (hpt(-0.016, -0.039, -0.106), 0.0120 * hs, 0.0095 * hs, [(b_head, 1.0)]),
                (hpt(0.0,    -0.038, -0.108), 0.0105 * hs, 0.0088 * hs, [(b_head, 1.0)]),
                (hpt(0.016,  -0.039, -0.106), 0.0120 * hs, 0.0095 * hs, [(b_head, 1.0)]),
                (hpt(0.032,  -0.044, -0.095), 0.0120 * hs, 0.0095 * hs, [(b_head, 1.0)]),
                (hpt(0.043,  -0.056, -0.080), 0.0105 * hs, 0.0085 * hs, [(b_head, 1.0)]),
                (hpt(0.049,  -0.072, -0.064), 0.0075 * hs, 0.0065 * hs, [(b_head, 1.0)]),
            ]
        else:
            mu_pts = [
                (hpt(-0.042, -0.042, -0.090), 0.010 * hs, 0.008 * hs, [(b_head, 1.0)]),
                (hpt(-0.018, -0.032, -0.109), 0.012 * hs, 0.010 * hs, [(b_head, 1.0)]),
                (hpt(0.0, -0.031, -0.111), 0.011 * hs, 0.009 * hs, [(b_head, 1.0)]),
                (hpt(0.018, -0.032, -0.109), 0.012 * hs, 0.010 * hs, [(b_head, 1.0)]),
                (hpt(0.042, -0.042, -0.090), 0.010 * hs, 0.008 * hs, [(b_head, 1.0)]),
            ]
        cb.add_tube_along_path(b_brow, mu_pts, segs=7 if mustache_style == "kurdish" else 6)

    # 6. Hair & solid checkered Kurdish cemedanî headwrap (zero slits, covers occipital curve cleanly!)
    cb.add_ellipsoid(mat_hair, hpt(0.0, 0.022, 0.022), (0.094 * hs, 0.100 * hs, 0.120 * hs), lambda _p: [(b_head, 1.0)], segs=18, rings=12)
    if child:
        # Clean rounded forehead hairline cap for boy
        cb.add_ellipsoid(mat_hair, hpt(0.0, 0.052, -0.012), (0.091 * hs, 0.072 * hs, 0.098 * hs), lambda _p: [(b_head, 1.0)], segs=16, rings=10)
    if has_cemedani:
        # Inner solid checkered wrap core + 3 overlapping sculpted folds (no gaps between bands!)
        core_rings = [ellipse_ring(head_y + dy * hs, rx * hs, rzf * hs, rzb * hs, 20, head_c[2] + 0.014 * hs, None, lambda _p, _a: [(b_head, 1.0)])
                      for dy, rx, rzf, rzb in [(0.040, 0.106, 0.112, 0.118), (0.082, 0.114, 0.120, 0.126), (0.120, 0.102, 0.106, 0.112), (0.142, 0.068, 0.072, 0.076)]]
        cb.add_loft(mat_cemedani, core_rings, closed_u=True, cap_top=True)
        for dy, rx, rzf, rzb, tilt in [(0.054, 0.116, 0.122, 0.128, -0.010), (0.088, 0.120, 0.126, 0.132, 0.008), (0.118, 0.106, 0.110, 0.116, -0.006)]:
            rings = []
            for ri in range(3):
                yy = head_y + (dy + (ri - 1) * 0.021) * hs
                rad = 0.94 if ri == 0 else (1.04 if ri == 1 else 0.94)
                def _cdef(ang, x, z, _y=yy, _t=tilt):
                    return x, _y + math.cos(ang) * _t * hs, z
                rings.append(ellipse_ring(yy, rx * rad * hs, rzf * rad * hs, rzb * rad * hs, 20, head_c[2] + 0.014 * hs, _cdef, lambda _p, _a: [(b_head, 1.0)]))
            cb.add_loft(mat_cemedani, rings, closed_u=True)
        cb.add_tube_along_path(mat_cemedani, [
            (hpt(-0.108, 0.056, 0.026), 0.012 * hs, 0.028 * hs, [(b_head, 0.8), (b_veil, 0.2)]),
            (hpt(-0.114, -0.020, 0.036), 0.011 * hs, 0.030 * hs, [(b_head, 0.5), (b_veil, 0.5)]),
            (hpt(-0.110, -0.082, 0.042), 0.009 * hs, 0.022 * hs, [(b_veil, 1.0)]),
        ], segs=7)

    return cb


# ---------------------------------------------------------------------------
# All 8 Cast Definitions
# ---------------------------------------------------------------------------

def build_avin() -> CharacterBuilder:
    return build_woman(
        "Avin", scale=1.00, head_scale=1.00,
        mat_kiras="Mat_TealKiras", col_kiras="#2D6472",
        mat_kiras_deep="Mat_TealDeep", col_kiras_deep="#1F4854",
        mat_elek="Mat_BurgundyElek", col_elek="#6B2A38",
        mat_serpos="Mat_CreamSerpos", col_serpos="#E2DACB",
        mat_serpos_shade="Mat_CreamShade", col_serpos_shade="#C7BDA9",
        mat_hair="Mat_HairDark", col_hair="#2A201D",
        mat_skin="Mat_Skin_Avin", col_skin="#CFA485",
        headwear="kofi",
    )


def build_daye() -> CharacterBuilder:
    return build_woman(
        "Daye", scale=0.96, head_scale=0.98, shoulder_w=0.180,
        mat_kiras="Mat_PlumKiras", col_kiras="#5D3D50",
        mat_kiras_deep="Mat_PlumVest", col_kiras_deep="#432A38",
        mat_elek="Mat_PlumVest", col_elek="#3D2634",
        mat_serpos="Mat_CreamSerpos", col_serpos="#DDD5C5",
        mat_serpos_shade="Mat_CreamShade", col_serpos_shade="#C0B6A2",
        mat_hair="Mat_HairSaltPep", col_hair="#7B777A",
        mat_skin="Mat_Skin_Daye", col_skin="#C8A084",
        mat_hevri="Mat_PlumHevri", col_hevri="#6E3B52",
        headwear="elder_wrap", has_shawl=True, mat_shawl="Mat_PlumVest", col_shawl="#3A2B30",
        elder=True,
    )


def build_xaltika_sirin() -> CharacterBuilder:
    return build_woman(
        "Sirin", scale=0.98, head_scale=0.99, shoulder_w=0.180,
        mat_kiras="Mat_MossKiras", col_kiras="#4F694B",
        mat_kiras_deep="Mat_MossKiras", col_kiras_deep="#3B4F38",
        mat_elek="Mat_SaffronElek", col_elek="#A77A38",
        mat_serpos="Mat_CreamSerpos", col_serpos="#E0D8C8",
        mat_serpos_shade="Mat_CreamShade", col_serpos_shade="#C2B8A4",
        mat_hair="Mat_HairChestnut", col_hair="#4E392E",
        mat_skin="Mat_Skin_Sirin", col_skin="#CCA283",
        mat_hevri="Mat_GreenHevri", col_hevri="#3E5C42",
        headwear="headband", has_apron=True, has_feqiyane=False,
    )


def build_child_girl() -> CharacterBuilder:
    return build_woman(
        "ChildGirl", scale=0.72, head_scale=0.86, shoulder_w=0.165,
        mat_kiras="Mat_TealKiras", col_kiras="#A85866",
        mat_kiras_deep="Mat_TealDeep", col_kiras_deep="#84424E",
        mat_elek="Mat_BurgundyElek", col_elek="#4B343D",
        mat_serpos="Mat_CreamSerpos", col_serpos="#E2DACB",
        mat_serpos_shade="Mat_CreamShade", col_serpos_shade="#C7BDA9",
        mat_hair="Mat_HairDark", col_hair="#2D221E",
        mat_skin="Mat_Skin_Avin", col_skin="#D1A687",
        headwear="braids", has_feqiyane=False, child=True,
    )


def build_villager() -> CharacterBuilder:
    return build_man(
        "Villager", scale=1.00, head_scale=1.00, shoulder_w=0.205,
        mat_sapik="Mat_OliveSapik", col_sapik="#5F6354",
        mat_dark="Mat_OliveDark", col_dark="#474A3E",
        mat_shirt="Mat_ShirtCream", col_shirt="#DFD8C8",
        mat_cemedani="Mat_Cemedani", col_cemedani="#DDD7CC",
        mat_hair="Mat_HairDark", col_hair="#2A211D",
        mat_skin="Mat_Skin_Villager", col_skin="#C4997B",
        has_cemedani=True, mustache=True, has_satchel=True,
    )


def build_mam_rostem() -> CharacterBuilder:
    return build_man(
        "Rostem", scale=1.03, head_scale=1.01, shoulder_w=0.214,
        mat_sapik="Mat_OliveSapik", col_sapik="#595E52",
        mat_dark="Mat_OliveDark", col_dark="#43473E",
        mat_lapel="Mat_OliveLapel", col_lapel="#4A4E43",
        mat_shirt="Mat_ShirtCream", col_shirt="#DDD5C6",
        mat_cemedani="Mat_Cemedani", col_cemedani="#DDD7CC",
        mat_hair="Mat_HairSaltPep", col_hair="#7A7779",
        mat_skin="Mat_Skin_Rostem", col_skin="#BE9476",
        has_cemedani=True, mustache=True, mustache_style="kurdish",
        beard=False, elder=True,
    )


def build_bapir_hesen() -> CharacterBuilder:
    return build_man(
        "Hesen", scale=0.97, head_scale=1.00, shoulder_w=0.198,
        mat_sapik="Mat_HesenSapik", col_sapik="#565F68",
        mat_dark="Mat_HesenLapel", col_dark="#434A52",
        mat_lapel="Mat_HesenLapel", col_lapel="#434A52",
        mat_shirt="Mat_HesenShirt", col_shirt="#D8D0C0",
        mat_cemedani="Mat_HesenCem", col_cemedani="#FFFFFF",
        mat_hair="Mat_HesenBeard", col_hair="#B6B2AC",
        mat_skin="Mat_HesenSkin", col_skin="#C49D80",
        mat_sash="Mat_HesenSash", sash_mode="hesen",
        mat_sole="Mat_HesenSole", mat_kelas="Mat_HesenKelas",
        has_cemedani=True, cemedani_tex="cemedani_red",
        mustache=True, beard=True,
        mat_beard="Mat_HesenBeard", col_beard="#B6B2AC",
        has_shawl=True, mat_shawl="Mat_HesenShawl", col_shawl="#7A6E60",
        elder=True,
    )


def build_child_boy() -> CharacterBuilder:
    return build_man(
        "ChildBoy", scale=0.71, head_scale=0.86, shoulder_w=0.180,
        mat_sapik="Mat_OliveSapik", col_sapik="#636E78",
        mat_dark="Mat_OliveDark", col_dark="#4D565E",
        mat_shirt="Mat_ShirtCream", col_shirt="#E2DACB",
        mat_cemedani="Mat_Cemedani", col_cemedani="#DDD7CC",
        mat_hair="Mat_HairDark", col_hair="#2E2420",
        mat_skin="Mat_Skin_Villager", col_skin="#CEA385",
        has_cemedani=False, mustache=False, child=True,
    )


BUILDERS = {
    "avin": build_avin,
    "daye": build_daye,
    "xaltika_sirin": build_xaltika_sirin,
    "mam_rostem": build_mam_rostem,
    "bapir_hesen": build_bapir_hesen,
    "villager": build_villager,
    "child_boy": build_child_boy,
    "child_girl": build_child_girl,
}


def main() -> None:
    atlas_bytes = write_shared_atlas()
    print(f"Wrote shared atlas {ATLAS_PATH}: {atlas_bytes / 1024.0:.1f} KB")
    targets = sys.argv[1:] if len(sys.argv) > 1 else list(BUILDERS.keys())
    tot_v = tot_t = 0
    tot_kb = 0.0
    for t in targets:
        if t not in BUILDERS:
            print(f"Unknown target: {t}")
            sys.exit(1)
        out_path = os.path.join(MODELS_DIR, f"{t}.glb")
        cb = BUILDERS[t]()
        verts, tris = cb.export_glb(out_path)
        kb = os.path.getsize(out_path) / 1024.0
        tot_v += verts
        tot_t += tris
        tot_kb += kb
        print(f"NEW {t:15s}: {len(cb.bones):2d} bones, {verts:5d} verts, {tris:5d} tris, {kb:6.1f} KB")
    if len(targets) > 1:
        print(f"TOTAL ({len(targets)} models): {tot_v} verts, {tot_t} tris, {tot_kb:.1f} KB")


if __name__ == "__main__":
    main()
