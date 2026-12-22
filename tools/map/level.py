"""terrain.bin içinde üs alanlarını düzler ve liman önünü denize açar (KURALLAR §132). Python 3, yalnız stdlib.

    python tools/map/level.py tools/maps/girit.json

Alanlar harita ayarının `pads` listesindedir: {"at": [x, y], "heading_deg": a, "half": [boy, en],
"height": birim (0 = deniz), "blend": birim}. `at` harita koordinatı, `heading_deg` boy ekseninin yönü
(0 kuzey, 90 doğu). Alanın içi `height` yüksekliğine gelir, `blend` kadar kuşakta eski araziye karışır.
Sıra önemlidir: sonraki alan öncekinin üstüne yazar. `terrain.py` sonunda da çağrılır. Ardından paket
yeniden mühürlenir (tools/content_pack.py seal).
"""
import math
import struct
import sys
import zlib
from array import array
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import common  # noqa: E402

SIZE = common.REGION
STEP = common.STEP
SEA_BED = -3.0


class Terrain:
    def __init__(self, path):
        data = Path(path).read_bytes()
        assert data[:4] == b"GRT2"
        self.cols, self.rows, size, count = struct.unpack_from("<IIII", data, 4)
        assert size == SIZE
        self.tiles = {}      # (tx, ty) → sıkıştırılmış veri
        self.open = {}       # (tx, ty) → [height 'f', control 'I', tone bytearray]
        self.order = []
        offset = 20
        for _ in range(count):
            x, y, length = struct.unpack_from("<iiI", data, offset)
            offset += 12
            key = (x + self.cols // 2 // SIZE, y + self.rows // 2 // SIZE)
            self.tiles[key] = data[offset:offset + length]
            self.order.append(key)
            offset += length
        self.coast = bytearray(zlib.decompress(data[offset:]))

    def tile(self, key):
        if key not in self.open:
            stride = SIZE * SIZE * 4
            if key in self.tiles:
                raw = zlib.decompress(self.tiles[key])
                heights = array("f", raw[:stride])
                control = array("I", raw[stride:stride * 2])
                tone = bytearray(raw[stride * 2:])
            else:   # tümü deniz olan bölge
                heights = array("f", [SEA_BED]) * (SIZE * SIZE)
                control = array("I", [(2 << 27) | (1 << 22)]) * (SIZE * SIZE)
                tone = bytearray(bytes([222, 214, 190, 128]) * (SIZE * SIZE))
                self.order.append(key)
            self.open[key] = [heights, control, tone]
        return self.open[key]

    def get(self, col, row):
        """Örnek yüksekliği (oyun birimi); deniz negatiftir."""
        col = min(max(col, 0), self.cols - 1)
        row = min(max(row, 0), self.rows - 1)
        key = (col // SIZE, row // SIZE)
        if key not in self.tiles and key not in self.open:
            return SEA_BED
        return self.tile(key)[0][(row % SIZE) * SIZE + col % SIZE]

    def height(self, x, y):
        return self.get(int(x / STEP), int(y / STEP))

    def save(self, path):
        out = bytearray(b"GRT2")
        out += struct.pack("<IIII", self.cols, self.rows, SIZE, len(self.order))
        for key in self.order:
            if key in self.open:
                heights, control, tone = self.open[key]
                payload = zlib.compress(heights.tobytes() + control.tobytes() + bytes(tone), 4)
            else:
                payload = self.tiles[key]
            out += struct.pack("<iiI", key[0] - self.cols // 2 // SIZE, key[1] - self.rows // 2 // SIZE, len(payload))
            out += payload
        out += zlib.compress(bytes(self.coast))
        Path(path).write_bytes(out)


def _interp(value, stops, curve):
    if value <= stops[0]:
        return curve[0]
    for i in range(1, len(stops)):
        if value <= stops[i]:
            share = (value - stops[i - 1]) / (stops[i] - stops[i - 1])
            return curve[i - 1] + (curve[i] - curve[i - 1]) * share
    return curve[-1]


def level(terrain, pads, config):
    unit_m = float(config["unit_m"])
    surface = config["surface"]
    ramp, palette = surface["ramp_m"], surface["tone"]
    touched = set()
    for pad in pads:
        cx, cy = pad["at"]
        angle = math.radians(pad["heading_deg"])
        ax, ay = math.sin(angle), -math.cos(angle)
        half_u, half_v = pad["half"]
        blend = float(pad["blend"])
        target = float(pad["height"])
        reach = math.hypot(half_u + blend, half_v + blend)
        for row in range(max(int((cy - reach) / STEP), 0), min(int((cy + reach) / STEP) + 1, terrain.rows)):
            for col in range(max(int((cx - reach) / STEP), 0), min(int((cx + reach) / STEP) + 1, terrain.cols)):
                dx, dy = col * STEP - cx, row * STEP - cy
                u = abs(dx * ax + dy * ay) - half_u
                v = abs(-dx * ay + dy * ax) - half_v
                out = math.hypot(max(u, 0.0), max(v, 0.0))
                if out >= blend:
                    continue
                share = 1.0 - out / blend
                share = share * share * (3 - 2 * share)
                old = terrain.get(col, row)
                new = old + ((target if target > 0 else SEA_BED) - old) * share
                if abs(new - old) < 1e-4:
                    continue
                if 0.0 < new < 0.05:
                    new = 0.05
                elif new <= 0.0:
                    new = SEA_BED
                heights = terrain.tile((col // SIZE, row // SIZE))[0]
                heights[(row % SIZE) * SIZE + col % SIZE] = new
                touched.add((col, row))
    repaint(terrain, touched, config)
    return len(touched)


def repaint(terrain, touched, config):
    """Zemin tonu, doku ve kıyı uzaklığı: değişen örnekler ve komşuları (eğim onlardan hesaplanır)."""
    unit_m = float(config["unit_m"])
    surface = config["surface"]
    ramp, palette = surface["ramp_m"], surface["tone"]
    around = {(c + dc, r + dr) for c, r in touched for dc in (-1, 0, 1) for dr in (-1, 0, 1)
              if 0 <= c + dc < terrain.cols and 0 <= r + dr < terrain.rows}
    rock_slope, rock_height = surface["rock_slope"], surface["rock_height_m"]
    metres = lambda c, r: max(terrain.get(c, r), 0.0) * unit_m
    sample_m = STEP * unit_m
    for col, row in around:
        h = metres(col, row)
        slope = math.hypot(metres(col, row + 1) - metres(col, row - 1), metres(col + 1, row) - metres(col - 1, row)) / (2 * sample_m)
        rock = max((slope - rock_slope[0]) * rock_slope[1], (h - rock_height[0]) / rock_height[1])
        shore = h < surface["sand_below_m"]
        _, control, tone = terrain.tile((col // SIZE, row // SIZE))
        index = (row % SIZE) * SIZE + col % SIZE
        control[index] = ((2 if shore else 0) << 27) | (1 << 22) | (int(min(max(rock, 0), 1) * 255) << 14)
        for channel in range(3):
            tone[index * 4 + channel] = int(_interp(h, ramp, [p[channel] for p in palette]))
    # Kıyı uzaklığı (yalnız su rengi): değişen alanların çevresinde yeniden.
    _coast(terrain, touched)


def _coast(terrain, touched):
    if not touched:
        return
    wide, tall = terrain.cols // 4, terrain.rows // 4
    cells = {(c // 4, r // 4) for c, r in touched}
    margin = 22
    window = {(x + dx, y + dy) for x, y in {(x // 8 * 8, y // 8 * 8) for x, y in cells}
              for dx in range(-margin, margin + 8) for dy in range(-margin, margin + 8)
              if 0 <= x + dx < wide and 0 <= y + dy < tall}
    land = {}

    def is_land(x, y):
        if (x, y) not in land:
            land[(x, y)] = any(terrain.get(x * 4 + i, y * 4 + j) > 0 for i in range(4) for j in range(4))
        return land[(x, y)]

    distance = {p: (0.0 if is_land(*p) else 255.0) for p in window}
    steps = [(dx, dy, 12 * math.hypot(dx, dy)) for dx in (-1, 0, 1) for dy in (-1, 0, 1) if dx or dy]
    for _ in range(20):
        for (x, y), value in distance.items():
            if value == 0.0:
                continue
            for dx, dy, cost in steps:
                near = distance.get((x + dx, y + dy), terrain.coast[min(max(y + dy, 0), tall - 1) * wide + min(max(x + dx, 0), wide - 1)])
                if near + cost < value:
                    value = near + cost
            distance[(x, y)] = value
    for (x, y), value in distance.items():
        terrain.coast[y * wide + x] = int(min(value, 255))


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    config = common.load(sys.argv[1])
    path = common.package(config) / "terrain.bin"
    terrain = Terrain(path)
    changed = level(terrain, config.get("pads", []), config)
    terrain.save(path)
    print(changed, "samples levelled,", path.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
