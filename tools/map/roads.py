"""Askerî tesisler arasındaki servis yollarını araziye göre hesaplayıp paketin vegetation.json dosyasına yazar
(KURALLAR §147). Yalnız stdlib.

    python tools/map/roads.py tools/maps/girit.json

`roads`: {"grid", "max_slope", "slope_cost", "min_height_m", "base_margin", "step", "links": [[ad, [x, y], [x, y]]]}.
Uçlar tesislerin çit dışındaki kapılarıdır (dünya birimi). Yol denizden ve dik yamaçtan kaçınır; rastgelelik yoktur.
`service_roads`: her biri harita ortasına göre [x, y] noktaları. Sonra paket mührü çalıştırılır.
"""
import heapq
import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import common  # noqa: E402
import level  # noqa: E402


def base_areas(map_data):
    """Yolun girmeyeceği üs alanları: hava üslerinin düzlenen alanı ve deniz üslerinin rıhtım kutuları."""
    areas = []
    for base in map_data.get("air_bases", []):
        areas += [clear["points"] for clear in base["clear"]]
    for base in map_data.get("naval_bases", []):
        for yard in base["yards"]:
            x0, y0, x1, y1 = yard["points"] if isinstance(yard, dict) else yard
            areas.append([[x0, y0], [x1, y0], [x1, y1], [x0, y1]])
    return areas


def inside(point, areas, margin):
    """Nokta bir alanın içinde ya da kenarına `margin` birimden yakın mı."""
    x, y = point
    for area in areas:
        odd = False
        for (ax, ay), (bx, by) in zip(area, area[1:] + area[:1]):
            if (ay > y) != (by > y) and x < ax + (y - ay) / (by - ay) * (bx - ax):
                odd = not odd
            dx, dy = bx - ax, by - ay
            t = max(0.0, min(1.0, ((x - ax) * dx + (y - ay) * dy) / max(dx * dx + dy * dy, 1e-9)))
            if math.hypot(x - ax - dx * t, y - ay - dy * t) < margin:
                return True
        if odd:
            return True
    return False


def route(terrain, rule, size, unit_m, start, end, areas=()):
    grid = rule["grid"]
    columns, rows = int(size[0] // grid), int(size[1] // grid)
    lowest = rule["min_height_m"] / unit_m
    heights = {}

    def height(cell):
        if cell not in heights:
            heights[cell] = terrain.height(cell[0] * grid, cell[1] * grid)
        return heights[cell]

    def cell_of(point):
        return (round(point[0] / grid), round(point[1] / grid))

    first, goal = cell_of(start), cell_of(end)
    best, came = {first: 0.0}, {}
    queue = [(0.0, first)]
    while queue:
        _, here = heapq.heappop(queue)
        if here == goal:
            path = [here]
            while here in came:
                here = came[here]
                path.append(here)
            return [(c[0] * grid, c[1] * grid) for c in reversed(path)]
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            there = (here[0] + dx, here[1] + dy)
            if not (0 <= there[0] < columns and 0 <= there[1] < rows):
                continue
            length = grid * math.hypot(dx, dy)
            slope = abs(height(there) - height(here)) / length
            if there != goal and (height(there) < lowest or slope > rule["max_slope"]
                                  or inside((there[0] * grid, there[1] * grid), areas, rule["base_margin"])):
                continue
            cost = best[here] + length * (1.0 + rule["slope_cost"] * slope * slope)
            if cost < best.get(there, math.inf):
                best[there] = cost
                came[there] = here
                heapq.heappush(queue, (cost + math.dist(there, goal) * grid, there))
    return []


def smooth(points, passes=2):
    """Köşeleri yuvarlar (Chaikin); uçlar yerinde kalır."""
    for _ in range(passes):
        result = [points[0]]
        for a, b in zip(points, points[1:]):
            result.append((a[0] * 0.75 + b[0] * 0.25, a[1] * 0.75 + b[1] * 0.25))
            result.append((a[0] * 0.25 + b[0] * 0.75, a[1] * 0.25 + b[1] * 0.75))
        result.append(points[-1])
        points = result
    return points


def resample(points, step):
    result, left = [points[0]], step
    for a, b in zip(points, points[1:]):
        length, at = math.dist(a, b), 0.0
        while length - at >= left:
            at += left
            left = step
            t = at / length
            result.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
        left -= length - at
    if math.dist(result[-1], points[-1]) > 0.5:
        result.append(points[-1])
    return result


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    config = common.load(sys.argv[1])
    package = common.package(config)
    terrain = level.Terrain(package / "terrain.bin")
    rule, size = config["roads"], config["size_units"]
    areas = base_areas(json.loads((package / "map.json").read_text(encoding="utf-8")))
    roads = []
    for name, start, end in rule["links"]:
        path = route(terrain, rule, size, float(config["unit_m"]), start, end, areas)
        if not path:
            sys.exit("yol bulunamadı: " + name)
        path = [tuple(start)] + path[1:-1] + [tuple(end)]
        points = resample(smooth(path), rule["step"])
        crossing = sum(inside(p, areas, 0.0) for p in points)
        if crossing:
            sys.exit("yol üs alanından geçiyor (%d nokta): %s" % (crossing, name))
        length = sum(math.dist(a, b) for a, b in zip(points, points[1:]))
        print("%-28s %6.1f km, %d nokta" % (name, length * config["unit_m"] / 1000, len(points)))
        roads.append([[round(x - size[0] / 2), round(y - size[1] / 2)] for x, y in points])
    path = package / "vegetation.json"
    plants = json.loads(path.read_text(encoding="utf-8"))
    plants["service_roads"] = roads
    lines = ["  %s: %s" % (json.dumps(k), json.dumps(v, separators=(",", ":") if k in ("forests", "service_roads") else (", ", ": ")))
             for k, v in plants.items()]
    path.write_text("{\n" + ",\n".join(lines) + "\n}\n", encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
