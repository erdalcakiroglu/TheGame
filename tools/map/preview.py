"""Paketin harita seçme resmini (preview.png) terrain.bin zemin renginden üretir. Python 3, yalnız stdlib.

    python tools/map/preview.py tools/maps/girit.json

Renk, kaya/kar dağılımı ve kabartma gölgesi oyunun arazisinden okunur. Ardından paket yeniden mühürlenir.
"""
import math
import struct
import sys
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import common  # noqa: E402
import level  # noqa: E402

WIDE, TALL = 1440, 810
SEA_DEEP, SEA_SHORE = (52, 84, 112), (66, 128, 140)
GRASS, ROCK, SAND, SNOW = (112, 138, 80), (158, 146, 122), (196, 180, 140), (240, 243, 246)


def render(terrain, config):
    map_wide, map_tall = config["size_units"]
    unit_m = float(config["unit_m"])
    scale = max(map_wide / WIDE, map_tall / TALL)   # harita resme sığar, oranı korunur
    left, top = (map_wide - WIDE * scale) / 2, (map_tall - TALL * scale) / 2
    step = scale
    rows = []
    for j in range(TALL):
        row = bytearray([0])
        y = top + (j + 0.5) * scale
        for i in range(WIDE):
            x = left + (i + 0.5) * scale
            col, line = int(x / common.STEP), int(y / common.STEP)
            inside = 0 <= col < terrain.cols and 0 <= line < terrain.rows
            key = (col // level.SIZE, line // level.SIZE)
            if not inside or key not in terrain.tiles or terrain.height(x, y) <= 0:
                near = terrain.coast[min(max(line // 4, 0), terrain.rows // 4 - 1) * (terrain.cols // 4)
                                     + min(max(col // 4, 0), terrain.cols // 4 - 1)] if inside else 255
                share = max(0.0, 1.0 - near / 60.0)
                row += bytes(int(d + (s - d) * share) for d, s in zip(SEA_DEEP, SEA_SHORE))
                continue
            _, control, tone = terrain.tile(key)
            at = (line % level.SIZE) * level.SIZE + col % level.SIZE
            bits = control[at]
            base, over, blend = (bits >> 27) & 31, (bits >> 22) & 31, ((bits >> 14) & 255) / 255.0
            colours = (GRASS, ROCK, SAND, SNOW)
            height = terrain.height(x, y)
            slope_x = (terrain.height(x + step, y) - terrain.height(x - step, y)) / (2 * step)
            slope_y = (terrain.height(x, y + step) - terrain.height(x, y - step)) / (2 * step)
            light = min(max(1.0 + (slope_x + slope_y) * unit_m * 0.09 + height * unit_m / 16000, 0.55), 1.35)
            for c in range(3):
                value = colours[base][c] * (1 - blend) + colours[over][c] * blend
                row.append(int(min(value * tone[at * 4 + c] / 235.0 * light, 255)))
        rows.append(bytes(row))
    return b"".join(rows)


def png(data):
    def chunk(tag, body):
        return struct.pack(">I", len(body)) + tag + body + struct.pack(">I", zlib.crc32(tag + body))
    head = struct.pack(">IIBBBBB", WIDE, TALL, 8, 2, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", head) + chunk(b"IDAT", zlib.compress(data, 9)) + chunk(b"IEND", b"")


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    config = common.load(sys.argv[1])
    package = common.package(config)
    path = package / "preview.png"
    path.write_bytes(png(render(level.Terrain(package / "terrain.bin"), config)))
    print(path.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
