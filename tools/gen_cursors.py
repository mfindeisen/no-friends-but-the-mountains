#!/usr/bin/env python3
"""Generates handcrafted 32x32 (16x16 @ 2x) pixel-art mouse cursors for
'no friends but the mountains':
  - assets/ui/cursor_default.png   (hotspot: 2, 2)
  - assets/ui/cursor_interact.png  (hotspot: 10, 2)
"""

import os
import struct
import zlib

PALETTE = {
    ".": (0, 0, 0, 0),
    "K": (20, 18, 24, 255),      # crisp dark ink outline
    "W": (254, 253, 250, 255),   # pure warm white highlight
    "B": (244, 241, 234, 255),   # bright white fill
    "S": (198, 192, 180, 255),   # soft stone shadow
    "G": (224, 163, 72, 255),    # warm ochre/saffron gold accent
    "R": (125, 51, 56, 255),     # muted Kurdish wine/burgundy cuff
}

# 16x16 pixel-art default arrow cursor (hotspot at logical pixel 1,1 -> 2,2 at 2x)
DEFAULT_GRID = [
    "KK..............",
    "KWK.............",
    "KWWK............",
    "KWBWK...........",
    "KWBBWK..........",
    "KWBBBWK.........",
    "KWBBBBWK........",
    "KWBBBBBWK.......",
    "KWBBSBBBWK......",
    "KWBBGGBBBWK.....",
    "KWBBSSKKKKK.....",
    "KWBKSWK.........",
    "KWK.KSWK........",
    "KK...KSWK.......",
    ".....KSWK.......",
    "......KK........",
]

# 16x16 pixel-art pointing hand interact cursor (hotspot at logical pixel 5,1 -> 10,2 at 2x)
INTERACT_GRID = [
    "....KK..........",
    "...KWWK.........",
    "...KWBK.........",
    "...KWBKKK.......",
    "...KWBKWBKK.....",
    ".KKKWBKWBKBK....",
    "KWWKWBKWBKWBK...",
    "KWBKBBBBBBBBK...",
    "KWBWBBBBBBBSK...",
    ".KBBBBBBBBBSK...",
    ".KBBBBBBBBBSK...",
    "..KBBBBBBBSK....",
    "..KBBBBBBBSK....",
    "...KGGGGGGK.....",
    "...KRRRRRRK.....",
    "...KKKKKKKK.....",
]


def write_png(path: str, grid: list[str], scale: int = 2) -> None:
    h = len(grid)
    w = len(grid[0])
    out_w = w * scale
    out_h = h * scale
    rows = bytearray()
    for y in range(h):
        row = bytearray([0])  # filter type 0
        for x in range(w):
            rgba = PALETTE[grid[y][x]]
            for _ in range(scale):
                row.extend(rgba)
        for _ in range(scale):
            rows.extend(row)

    def chunk(tag: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    ihdr = struct.pack(">IIBBBBB", out_w, out_h, 8, 6, 0, 0, 0)
    png = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", ihdr)
        + chunk(b"IDAT", zlib.compress(bytes(rows), 9))
        + chunk(b"IEND", b"")
    )
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(png)


def main() -> None:
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    write_png(os.path.join(root, "assets", "ui", "cursor_default.png"), DEFAULT_GRID, scale=2)
    write_png(os.path.join(root, "assets", "ui", "cursor_interact.png"), INTERACT_GRID, scale=2)
    print("Generated 32x32 white assets/ui/cursor_default.png and assets/ui/cursor_interact.png")


if __name__ == "__main__":
    main()
