"""Generates the tileable 64x64 pixel-art detail textures used by WorldStyle.

Every texture is a near-white greyscale pattern with a handful of value steps: the
material's own albedo colour still decides the hue, the texture only adds hand-drawn
structure (leaf clumps, rock cracks, wood grain, cloth weave). All drawing wraps
around the edges, so the textures tile seamlessly with triplanar mapping.

    python tools/gen_style_textures.py

Writes into assets/textures/style/. Deterministic (fixed seeds).
"""
from __future__ import annotations

import math
import os
import random

from PIL import Image

N = 64
OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "textures", "style")


def blank(value: float) -> list[list[float]]:
    return [[value] * N for _ in range(N)]


def put(img: list[list[float]], x: int, y: int, v: float) -> None:
    img[y % N][x % N] = v


def save(img: list[list[float]], name: str, warm: float = 0.0) -> None:
    out = Image.new("RGB", (N, N))
    px = out.load()
    for y in range(N):
        for x in range(N):
            v = max(0.0, min(1.0, img[y][x]))
            # A whisper of warmth in the lights and coolness in the darks, like the
            # existing ground_detail.png, so the pattern never reads as flat grey.
            r = v + warm * (v - 0.75)
            b = v - warm * (v - 0.75)
            px[x, y] = tuple(int(round(max(0.0, min(1.0, c)) * 255)) for c in (r, v, b))
    os.makedirs(OUT_DIR, exist_ok=True)
    out.save(os.path.join(OUT_DIR, name))
    print("wrote", name)


def value_noise(rng: random.Random, cells: int) -> list[list[float]]:
    """Tileable smooth value noise in [0, 1] on a `cells` x `cells` lattice."""
    grid = [[rng.random() for _ in range(cells)] for _ in range(cells)]
    img = blank(0.0)
    for y in range(N):
        for x in range(N):
            fx = x / N * cells
            fy = y / N * cells
            x0, y0 = int(fx), int(fy)
            tx, ty = fx - x0, fy - y0
            tx = tx * tx * (3 - 2 * tx)
            ty = ty * ty * (3 - 2 * ty)
            a = grid[y0 % cells][x0 % cells]
            b = grid[y0 % cells][(x0 + 1) % cells]
            c = grid[(y0 + 1) % cells][x0 % cells]
            d = grid[(y0 + 1) % cells][(x0 + 1) % cells]
            img[y][x] = (a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty
    return img


# ----------------------------------------------------------------------------
# Foliage: overlapping leaf clumps, lit from the upper left, dark gaps between.
# ----------------------------------------------------------------------------
def foliage() -> None:
    rng = random.Random(1988)
    GAP, SHADE, BODY, LIGHT, SPARK = 0.56, 0.72, 0.85, 0.96, 1.0
    img = blank(GAP)
    clumps = []
    for _ in range(92):
        clumps.append((rng.randrange(N), rng.randrange(N), rng.uniform(2.6, 5.4)))
    # Draw back to front by y so lower clumps overlap the ones above (canopy read).
    clumps.sort(key=lambda c: c[1])
    for cx, cy, r in clumps:
        ri = int(math.ceil(r)) + 1
        for dy in range(-ri, ri + 1):
            for dx in range(-ri, ri + 1):
                # Slightly flattened, lumpy outline.
                lump = 1.0 + 0.18 * math.sin(math.atan2(dy, dx) * 5 + cx)
                d = math.hypot(dx, dy * 1.12) / (r * lump)
                if d > 1.0:
                    continue
                # Light direction: upper left. `l` > 0 on the lit side.
                l = (-dx - dy) / (r * 1.4)
                if d > 0.82 and l < 0.1:
                    v = SHADE
                elif d > 0.72 and l > 0.45:
                    v = LIGHT
                else:
                    v = BODY
                put(img, cx + dx, cy + dy, v)
        # One or two bright leaf tips on the lit rim.
        for _ in range(rng.randint(1, 2)):
            a = rng.uniform(math.pi * 1.05, math.pi * 1.45)
            put(img, int(cx + math.cos(a) * r * 0.75), int(cy + math.sin(a) * r * 0.75), SPARK)
    # Single-pixel stray leaves in the gaps.
    for _ in range(40):
        x, y = rng.randrange(N), rng.randrange(N)
        if img[y][x] == GAP:
            put(img, x, y, SHADE)
    save(img, "foliage_leaves.png", warm=0.06)


# ----------------------------------------------------------------------------
# Rock: stratified Zagros sedimentary limestone — horizontal bedding planes,
# marl bands, vertical stress fractures, and dry chalky speckles.
# ----------------------------------------------------------------------------
def rock() -> None:
    rng = random.Random(4157)
    n = value_noise(rng, 4)
    n2 = value_noise(rng, 8)
    img = blank(0.0)
    # Bed heights (y-positions) for horizontal sedimentary limestone strata.
    strata_lines = [7, 17, 26, 38, 49, 59]
    for y in range(N):
        for x in range(N):
            v = n[y][x] * 0.55 + n2[y][x] * 0.45
            # Distinct horizontal sedimentary beds (limestone + softer marl bands).
            v += 0.14 * math.sin((y + 3.0 * n[y][x]) / N * math.tau * 6)
            img[y][x] = 0.82 if v < 0.36 else (0.90 if v < 0.62 else 0.97)
    # Crisp horizontal bedding-plane crevices with a chalky lit lower lip.
    for sy in strata_lines:
        y = sy
        for x in range(N):
            if rng.random() < 0.14:
                y = (y + rng.choice((-1, 1))) % N
            if rng.random() < 0.88:
                put(img, x, y, 0.64)
                put(img, x, y + 1, 1.0)
    # Vertical stress fractures breaking limestone beds into blocky slabs.
    for i, sy in enumerate(strata_lines):
        next_sy = strata_lines[(i + 1) % len(strata_lines)]
        bed_h = (next_sy - sy) % N
        for _ in range(rng.randint(2, 4)):
            fx = rng.randrange(N)
            for dy in range(1, max(2, bed_h)):
                put(img, fx, sy + dy, 0.66)
                put(img, fx + 1, sy + dy, 0.98)
                if rng.random() < 0.2:
                    fx += rng.choice((-1, 1))
    # Dry chalky speckles and dust pits.
    for _ in range(85):
        x, y = rng.randrange(N), rng.randrange(N)
        put(img, x, y, rng.choice((0.74, 0.78, 1.0)))
    save(img, "rock_detail.png", warm=0.07)


# ----------------------------------------------------------------------------
# Wood: vertical grain streaks with a couple of knots.
# ----------------------------------------------------------------------------
def wood() -> None:
    rng = random.Random(77)
    img = blank(0.0)
    col_base = value_noise(rng, 8)
    for y in range(N):
        for x in range(N):
            v = col_base[0][x] * 0.7 + col_base[y][x] * 0.3
            img[y][x] = 0.82 if v < 0.38 else (0.90 if v < 0.62 else 0.96)
    for _ in range(14):
        x = rng.randrange(N)
        y = rng.randrange(N)
        for _ in range(rng.randint(10, 40)):
            put(img, x, y, 0.66)
            y += 1
            if rng.random() < 0.08:
                x += rng.choice((-1, 1))
    for _ in range(3):
        cx, cy = rng.randrange(N), rng.randrange(N)
        # Small dark knot with the grain bending around it.
        for dy in (-1, 0, 1):
            put(img, cx, cy + dy, 0.60)
        put(img, cx + 1, cy, 0.66)
        for dy in (-3, -2, 2, 3):
            put(img, cx - 1 if dy < 0 else cx + 1, cy + dy, 0.74)
    save(img, "wood_grain.png", warm=0.08)


# ----------------------------------------------------------------------------
# Cloth: tight 2px weave with soft wear patches, for wool, felt and tarps.
# ----------------------------------------------------------------------------
def cloth() -> None:
    rng = random.Random(311)
    wear = value_noise(rng, 4)
    img = blank(0.0)
    for y in range(N):
        for x in range(N):
            weave = 0.93 if ((x // 2) + (y // 2)) % 2 == 0 else 0.86
            if (x + y) % 4 == 0:
                weave -= 0.03
            img[y][x] = weave + (0.05 if wear[y][x] > 0.66 else 0.0)
    save(img, "cloth_weave.png", warm=0.04)


# ----------------------------------------------------------------------------
# Ground tufts: 4 RGBA sprites (16x16) side by side, drawn bottom-centred.
#   0 dry-season / riparian grass   1 tall parched straw grass with seed heads
#   2 wild cehter / dry mountain thistle (muted dusty-lavender, no bright flowers)
#   3 thorny steppe cushion (gevan / astragalus)
# Grey pixels are tinted per instance by the shader; subtly saturated pixels
# (dusty-lavender cehter/thistle tips) keep their own muted colour.
# ----------------------------------------------------------------------------
def tufts() -> None:
    S = 16
    sheet = Image.new("RGBA", (S * 4, S), (0, 0, 0, 0))
    px = sheet.load()

    def g(v: float) -> tuple:
        c = int(round(max(0.0, min(1.0, v)) * 255))
        return (c, c, c, 255)

    def blade(ox: int, rng: random.Random, x0: int, height: int, lean: float, light: float) -> int:
        x = float(x0)
        tip = x0
        for i in range(height):
            y = S - 1 - i
            xi = int(round(x))
            if 0 <= xi < S:
                # Tips catch the light, bases sit in shade.
                v = light * (0.72 + 0.28 * i / max(1, height - 1))
                px[ox + xi, y] = g(v)
                tip = xi
            x += lean * (i / height) * 0.9
        return tip

    def outline(ox: int) -> None:
        # 1px dark outline around the sprite's opaque pixels (pixel-art sprite edge).
        solid = {(x, y) for x in range(S) for y in range(S) if px[ox + x, y][3] > 0}
        for x, y in list(solid):
            for dx, dy in ((1, 0), (-1, 0), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < S and 0 <= ny < S and (nx, ny) not in solid:
                    px[ox + nx, ny] = g(0.42)

    # 0: green grass
    rng = random.Random(5)
    for b in range(10):
        x0 = rng.randint(5, 10)
        blade(0, rng, x0, rng.randint(5, 11), (x0 - 7.5) * 0.45 + rng.uniform(-0.3, 0.3), rng.uniform(0.66, 1.0))
    outline(0)

    # 1: tall dry grass, seed heads
    rng = random.Random(9)
    ox = S
    for b in range(7):
        x0 = rng.randint(5, 10)
        h = rng.randint(8, 14)
        lean = (x0 - 7.5) * 0.4 + rng.uniform(-0.3, 0.3)
        tx = blade(ox, rng, x0, h, lean, rng.uniform(0.85, 1.0))
        ty = S - h
        for dy in (0, 1):
            if 0 <= tx < S and 0 <= ty + dy < S:
                px[ox + tx, ty + dy] = g(1.0)
    outline(ox)

    # 2: wild cehter / dry mountain thistle (silvery-green stems + muted dusty-lavender tips)
    rng = random.Random(13)
    ox = S * 2
    for b in range(8):
        x0 = rng.randint(4, 11)
        blade(ox, rng, x0, rng.randint(4, 8), (x0 - 7.5) * 0.45, rng.uniform(0.68, 0.94))
    # Muted dusty-lavender cehter / dried thistle buds (low saturation, never bright wildflowers)
    buds = [((154, 136, 158), (5, 7)), ((146, 130, 152), (10, 8)), ((162, 146, 166), (8, 5))]
    for col, (fx, fy) in buds:
        for x, y in ((fx, fy), (fx - 1, fy + 1), (fx + 1, fy + 1)):
            if 0 <= x < S and 0 <= y < S:
                px[ox + x, y] = col + (255,)
        for y in range(fy + 2, S):
            if px[ox + fx, y][3] == 0:
                px[ox + fx, y] = g(0.72)
    outline(ox)

    # 3: thorny cushion (gevan / astragalus): low dome, spiky rim, dry straw-grey tips
    rng = random.Random(21)
    ox = S * 3
    cx, cy, rx, ry = 7.5, 12.5, 6.2, 4.4
    for y in range(S):
        for x in range(S):
            d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
            if d <= 1.0 and y <= S - 1:
                l = (-(x - cx) / rx - (y - cy) / ry) * 0.5
                v = 0.92 if l > 0.25 else (0.78 if l > -0.2 else 0.62)
                if rng.random() < 0.18:
                    v -= 0.12
                px[ox + x, y] = g(v)
    for _ in range(14):
        a = rng.uniform(math.pi, math.tau)
        x = int(round(cx + math.cos(a) * (rx + 1)))
        y = int(round(cy + math.sin(a) * (ry + 1)))
        if 0 <= x < S and 0 <= y < S:
            px[ox + x, y] = g(0.85)
    for _ in range(4):
        x, y = rng.randint(4, 11), rng.randint(9, 12)
        px[ox + x, y] = (206, 196, 174, 255)
    outline(ox)

    os.makedirs(OUT_DIR, exist_ok=True)
    sheet.save(os.path.join(OUT_DIR, "ground_tufts.png"))
    print("wrote ground_tufts.png")


if __name__ == "__main__":
    foliage()
    rock()
    wood()
    cloth()
    tufts()
