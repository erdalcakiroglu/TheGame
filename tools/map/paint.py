"""terrain.bin zemin rengini ve kaya dağılımını yeniden boyar (KURALLAR §139). Python 3, yalnız stdlib.

    python tools/map/paint.py tools/maps/girit.json

Harita ayarında `surface.paint` yoksa hiçbir şey yapmaz (renk `ramp_m`/`tone` ile kalır). Renk ve kaya yalnız
yüksekliklerden hesaplanır: yeniden çalıştırmak aynı sonucu verir. `terrain.py` sonunda da çağrılır.
Ardından paket yeniden mühürlenir (tools/content_pack.py seal).
"""
import json
import math
import os
import sys
import zlib
from array import array
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import common  # noqa: E402
import level  # noqa: E402

SIZE = common.REGION
STEP = common.STEP
CELL = 4   # gürültü bu kadar örnekte bir hesaplanır, arası değerlenir


def _lattice(x, y, seed):
    n = (x * 374761393 + y * 668265263 + seed * 2246822519) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return (n ^ (n >> 16)) / 0x7FFFFFFF - 1.0


def _noise(x, y, seed):
    x0, y0 = math.floor(x), math.floor(y)
    fx, fy = x - x0, y - y0
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    top = _lattice(x0, y0, seed) * (1 - fx) + _lattice(x0 + 1, y0, seed) * fx
    bottom = _lattice(x0, y0 + 1, seed) * (1 - fx) + _lattice(x0 + 1, y0 + 1, seed) * fx
    return top * (1 - fy) + bottom * fy


def _fbm(x, y, period, octaves, seed):
    total = scale = 0.0
    for i in range(octaves):
        amp = 0.5 ** i
        total += amp * _noise(x * 2 ** i / period, y * 2 ** i / period, seed + i)
        scale += amp
    return total / scale * 1.2


def _smooth(a, b, value):
    t = min(max((value - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def _tile(job):
    key, raw, border, surface, unit_m, discs = job
    paint = surface["paint"]
    heights = array("f")
    heights.frombytes(raw)
    side = SIZE + 2
    metres = [0.0] * (side * side)
    above, below, left, right = (array("f", part) for part in border)
    for y in range(SIZE):
        base = (y + 1) * side
        metres[base + 1:base + 1 + SIZE] = [max(v, 0.0) * unit_m for v in heights[y * SIZE:(y + 1) * SIZE]]
        metres[base] = max(left[y], 0.0) * unit_m
        metres[base + side - 1] = max(right[y], 0.0) * unit_m
    metres[1:side - 1] = [max(v, 0.0) * unit_m for v in above]
    metres[(side - 1) * side + 1:side * side - 1] = [max(v, 0.0) * unit_m for v in below]

    seed = paint["seed"]
    coarse = SIZE // CELL + 1
    patches, moisture = [], []
    for j in range(coarse):
        for i in range(coarse):
            x = (key[0] * SIZE + i * CELL) * STEP
            y = (key[1] * SIZE + j * CELL) * STEP
            patches.append(_fbm(x, y, paint["patch_units"], 3, seed))
            moisture.append(_fbm(x, y, paint["moisture_units"], 2, seed + 31))

    rock_slope, rock_height = surface["rock_slope"], surface["rock_height_m"]
    sand_below = surface["sand_below_m"]
    # Kıyı eğimi (KURALLAR §154): dik kıyıda kum şeridi daralır ve kaya suya iner; ayar yoksa kum yalnız yüksekliğe bakar.
    sand_slope = surface.get("sand_slope")
    shore_rock = surface.get("shore_rock")
    base_shade, noise_shade = paint["shade"]
    blue = paint["shade_blue"]
    dry, damp_tint = paint["dry"], paint["damp"]
    valley_low, valley_high = paint["valley_m"]
    double = 2 * STEP * unit_m
    snow_low, snow_high = paint["snow_m"]
    flat, steep = paint["snow_slope"]
    dark = paint["forest_dark"]
    # Ormanlı zemin: bu bölgeye değen daireler, örnek örnek koyuluk payı.
    shadow = {}
    for cx, cy, r in discs:
        reach = r * 1.3
        for y in range(max(int((cy - reach) / STEP) - key[1] * SIZE, 0), min(int((cy + reach) / STEP) - key[1] * SIZE + 1, SIZE)):
            for x in range(max(int((cx - reach) / STEP) - key[0] * SIZE, 0), min(int((cx + reach) / STEP) - key[0] * SIZE + 1, SIZE)):
                px, py = (key[0] * SIZE + x) * STEP, (key[1] * SIZE + y) * STEP
                share = 1.0 - _smooth(0.75, 1.2, math.hypot(px - cx, py - cy) / r + 0.25 * _noise(px / 35, py / 35, seed + 63))
                at = y * SIZE + x
                if share > shadow.get(at, 0.0):
                    shadow[at] = share
    # Kurak taşlık (KURALLAR §213, isteğe bağlı): kuru lekelerde kireçtaşı çimenin arasından görünür; `stone` taşın rengidir.
    bare, stone = paint.get("bare"), paint.get("stone", [1.0, 1.0, 1.0])
    control = array("I", [0]) * (SIZE * SIZE)
    tone = bytearray(SIZE * SIZE * 4)
    for y in range(SIZE):
        j, fy = y // CELL, (y % CELL) / CELL
        row_p, row_m = [], []
        for i in range(coarse):
            a, b = j * coarse + i, (j + 1) * coarse + i
            row_p.append(patches[a] + (patches[b] - patches[a]) * fy)
            row_m.append(moisture[a] + (moisture[b] - moisture[a]) * fy)
        for x in range(SIZE):
            i, fx = x // CELL, (x % CELL) / CELL
            noise = row_p[i] + (row_p[i + 1] - row_p[i]) * fx
            wet = row_m[i] + (row_m[i + 1] - row_m[i]) * fx
            at = (y + 1) * side + x + 1
            h = metres[at]
            slope = math.hypot(metres[at + side] - metres[at - side], metres[at + 1] - metres[at - 1]) / double
            rock = max((slope - rock_slope[0]) * rock_slope[1], (h - rock_height[0]) / rock_height[1], 0.0)
            rock = min(rock, 1.0)
            shore = h < sand_below
            if h > 0.0:   # su altı kum kalır
                if sand_slope:
                    shore = h < sand_below * (1.0 - _smooth(sand_slope[0], sand_slope[1], slope))
                if shore_rock:
                    low = 1.0 - _smooth(shore_rock["below_m"] * 0.5, shore_rock["below_m"], h)
                    rock = max(rock, low * _smooth(shore_rock["slope"][0], shore_rock["slope"][1], slope))
            if bare and not shore:
                rock = max(rock, bare["share"] * _smooth(bare["from"], bare["to"], noise - wet * bare["damp"]))
            index = y * SIZE + x
            snow = 0.0
            if h + noise * 150 > snow_low:
                snow = _smooth(snow_low, snow_high, h + noise * 150) * (1.0 - _smooth(flat, steep, slope))
            if h + noise * 150 > snow_low:   # kaya üstüne kar
                control[index] = (1 << 27) | (3 << 22) | (int(snow * 255) << 14)
            else:
                control[index] = ((2 if shore else 0) << 27) | (1 << 22) | (int(rock * 255) << 14)
            shade = base_shade + noise * noise_shade
            colour = [shade, shade, shade * blue]
            if not shore:
                damp = _smooth(-0.55, 0.55, wet + noise * 0.32) + (1.0 - _smooth(valley_low, valley_high, h)) * 0.22
                damp = min(max(damp, 0.0), 1.0)
                for c in range(3):
                    grass = dry[c] + (damp_tint[c] - dry[c]) * damp
                    colour[c] *= grass + (stone[c] - grass) * rock
            forest = shadow.get(index, 0.0)
            if forest:
                colour = [v * (1.0 - dark * forest * f) for v, f in zip(colour, (1.15, 0.8, 1.1))]
            if snow:
                colour = [v + (1.0 - v) * snow for v in colour]
            out = index * 4
            for c in range(3):
                tone[out + c] = int(min(max(colour[c], 0.0), 1.0) * 255) & 0xF8   # 8'lik adım: dosya küçük kalır
            tone[out + 3] = 128
    return key, zlib.compress(raw + control.tobytes() + bytes(tone), 6)


def paint(terrain, config):
    surface = config["surface"]
    if "paint" not in surface:
        return 0
    heights = {key: terrain.tile(key)[0] for key in list(terrain.order)}
    sea = array("f", [level.SEA_BED]) * SIZE

    def border(key):
        x, y = key
        above, below = heights.get((x, y - 1)), heights.get((x, y + 1))
        left, right = heights.get((x - 1, y)), heights.get((x + 1, y))
        return (above[-SIZE:].tolist() if above else sea.tolist(),
                below[:SIZE].tolist() if below else sea.tolist(),
                left[SIZE - 1::SIZE].tolist() if left else sea.tolist(),
                right[0::SIZE].tolist() if right else sea.tolist())

    wide, tall = config["size_units"]
    path = common.package(config) / "vegetation.json"
    listed = json.loads(path.read_text(encoding="utf-8")).get("forests", []) if path.exists() else []
    discs = [(x + wide / 2, y + tall / 2, r) for x, y, r in listed]

    def near(key):
        x0, y0 = key[0] * SIZE * STEP, key[1] * SIZE * STEP
        span = SIZE * STEP
        return [d for d in discs if x0 - d[2] * 1.3 < d[0] < x0 + span + d[2] * 1.3
                and y0 - d[2] * 1.3 < d[1] < y0 + span + d[2] * 1.3]

    jobs = [(key, heights[key].tobytes(), border(key), surface, float(config["unit_m"]), near(key)) for key in terrain.order]
    with ProcessPoolExecutor(max_workers=max(1, (os.cpu_count() or 2) // 2)) as pool:
        for key, payload in pool.map(_tile, jobs):
            terrain.tiles[key] = payload
            terrain.open.pop(key, None)
    shelf(terrain, config)
    return len(jobs)


def shelf(terrain, config):
    """Sığ su kuşağını (kıyı uzaklığı haritası, yalnız su rengi) kıyının dikliğine göre daraltır (KURALLAR §155).

    `surface.shelf`: {"reach": hücre, "slope": [alt, üst], "narrow": 0–255}. Hücre 4 arazi örneğidir. Kara hücresinin
    dikliği, `reach` hücre içindeki en yüksek noktanın o uzaklığa oranıdır; dik kıyıda uzaklık `narrow` kadar
    ileriden başlar, turkuaz kuşak daralır. Ayar yoksa harita olduğu gibi kalır.
    """
    rule = config["surface"].get("shelf")
    if not rule:
        return
    unit_m = float(config["unit_m"])
    wide, tall = terrain.cols // 4, terrain.rows // 4
    per = SIZE // 4
    top = [[0.0] * wide for _ in range(tall)]   # hücredeki en yüksek nokta (m); deniz 0
    for kx, ky in list(terrain.order):
        heights = terrain.tile((kx, ky))[0]
        for by in range(per):
            rows = [heights[(by * 4 + i) * SIZE:(by * 4 + i + 1) * SIZE] for i in range(4)]
            best = list(map(max, *rows))
            y, x = ky * per + by, kx * per
            if 0 <= y < tall and 0 <= x and x + per <= wide:
                top[y][x:x + per] = [max(v, 0.0) * unit_m for v in map(max, best[0::4], best[1::4], best[2::4], best[3::4])]
        if (kx, ky) in terrain.tiles:
            terrain.open.pop((kx, ky), None)   # yalnız okundu: sıkıştırılmış hali aynen kalır
    reach = int(rule["reach"])
    # Çevredeki en yüksek nokta: önce satır boyunca, sonra sütun boyunca en büyük.
    wide_max = []
    for row in top:
        padded = [0.0] * reach + row + [0.0] * reach
        wide_max.append(list(map(max, *[padded[i:i + wide] for i in range(2 * reach + 1)])))
    blank = [0.0] * wide
    padded = [blank] * reach + wide_max + [blank] * reach
    low, high = rule["slope"]
    narrow = float(rule["narrow"])
    span_m = reach * 4 * STEP * unit_m
    big = 255.0
    field = []
    for y in range(tall):
        around = map(max, *padded[y:y + 2 * reach + 1])
        field.append([narrow * _smooth(low, high, peak / span_m) if here > 0.0 else big
                      for here, peak in zip(top[y], around)])
    # İki geçişli uzaklık: komşu 12, çapraz 17 (eski haritayla aynı ölçek).
    for order in (1, -1):
        ys = range(tall) if order == 1 else range(tall - 1, -1, -1)
        xs = range(wide) if order == 1 else range(wide - 1, -1, -1)
        for y in ys:
            row = field[y]
            prev = field[y - order] if 0 <= y - order < tall else None
            for x in xs:
                value = row[x]
                if value <= 12.0:
                    continue
                back = x - order
                inside = 0 <= back < wide
                if inside and row[back] + 12.0 < value:
                    value = row[back] + 12.0
                if prev is not None:
                    if prev[x] + 12.0 < value:
                        value = prev[x] + 12.0
                    if inside and prev[back] + 17.0 < value:
                        value = prev[back] + 17.0
                    ahead = x + order
                    if 0 <= ahead < wide and prev[ahead] + 17.0 < value:
                        value = prev[ahead] + 17.0
                row[x] = value
    out = bytearray(wide * tall)
    for y in range(tall):
        out[y * wide:(y + 1) * wide] = bytes(int(min(v, big)) for v in field[y])
    terrain.coast = out


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    config = common.load(sys.argv[1])
    path = common.package(config) / "terrain.bin"
    terrain = level.Terrain(path)
    painted = paint(terrain, config)
    terrain.save(path)
    print(painted, "regions painted,", path.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
