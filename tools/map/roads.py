"""Askerî tesisler arasındaki servis yollarını araziye göre hesaplayıp paketin vegetation.json dosyasına yazar
(KURALLAR §147). Yalnız stdlib.

    python tools/map/roads.py tools/maps/girit.json [tesviye edilmemiş terrain.bin]

`roads`: {"grid", "max_slope", "slope_cost", "min_height_m", "base_margin", "step", "links": [[ad, [x, y], [x, y]]]}.
Uçlar tesislerin çit dışındaki kapılarıdır (dünya birimi). Yol denizden ve dik yamaçtan kaçınır; rastgelelik yoktur.
`service_roads`: her biri harita ortasına göre [x, y] noktaları. Sonra paket mührü çalıştırılır.

`roads.bridges` verilmişse (KURALLAR §171) adı geçen yolların vadi geçişleri bulunur ve harita ayarının yanına
`<harita>_bridges.json` yazılır: [{"id", "position": [x, y], "facing_deg", "span"}] (dünya birimi). Köprü, yolun
`span_points` nokta arayla iki ucunu düz bir tabliyeyle bağlar; altındaki arazi en az `min_depth` birim aşağıdadır,
iki uç arasındaki kot farkı en çok `max_rise`, tabliye hiçbir yerde araziye `min_clearance`'tan çok girmez; aynı yolda
köprüler arasında en az `spacing_points` nokta vardır. Yol köprünün iki yakasında ayrı parçalara bölünür (tabliyenin
altında yol çizilmez). Bu liste görev paketinin `scenery` listesine elle işlenir.

`roads.grade` verilmişse (§172) yol boyunca arazi tesviye edilir ve terrain.bin yeniden yazılır: yolun kotu arazi
kesitinin yumuşatılmışıdır (`passes`, kollarda `spur_passes`), yarma ve dolgu `max_cut` / `max_fill` birimle sınırlıdır.
Ana yolda `tunnel.min_cut` birimden derin yarma isteyen sırtlar tünel olur (`road_tunnels`: [x1, y1, x2, y2]); tünelin
içinde arazi değişmez, yol çizilmez. `service_road_classes` her yol parçasının sınıfıdır ("motorway" ana yol, "road" kol).
DİKKAT: araç tesviye edilmemiş araziyle çalıştırılmalıdır: ikinci bağımsız değişken o arazinin dosyasıdır (Girit için
`git show d952100:content/girit_v2/terrain.bin`); sonuç paketin terrain.bin dosyasına yazılır. Tesviyeli araziyle
çalıştırılırsa köprü ve tünel yerleri kayar.

`roads.straight` verilmişse (§173) güzergâh uzun düz hatlara indirgenir: {"relief": [birim, ...] (sırayla denenir),
"max_segment": birim, "curve": köşede iki yandan kesilen boy (birim)}.

`roads.depots` verilmişse (§181) dağ depoları yamaca gömülür: [{"id", "at": [x, y], "facing_deg"}]; ölçüler
`roads.depot_yard`: avlu (`yard_half_width`, kapının `yard_back` gerisinden `yard_front` önüne) düzlenir, kaya kabuğunun
çevresinde (`rock_*`) arazi kabartılır. Depoya giden kol `links` listesine elle yazılır (uç: kapının önü).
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


def straighten(terrain, rule, unit_m, points, areas, relief):
    """Güzergâhı uzun düz hatlara indirger (KURALLAR §173): her noktadan, doğrusu denize ve üs alanına girmeyen, arazisi
    iki ucu birleştiren doğrudan en çok `relief` birim sapan en uzak noktaya gidilir. Fark tesviye, köprü ve tünelle
    kapatılır."""
    lowest = rule["min_height_m"] / unit_m
    reach = float(rule["straight"]["max_segment"])
    boxes = [(min(p[0] for p in area) - 20, min(p[1] for p in area) - 20, max(p[0] for p in area) + 20, max(p[1] for p in area) + 20)
             for area in areas]

    margin = float(rule["straight"]["curve"]) * 0.4

    def clear(a, b, relief=relief, margin=margin):
        ha, hb = sample(terrain, *a), sample(terrain, *b)
        length = max(math.dist(a, b), 1e-6)
        nx, ny = (b[1] - a[1]) / length, (a[0] - b[0]) / length
        parts = max(1, int(math.dist(a, b) / 6.0))
        for k in range(1, parts):
            t = k / parts
            x, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
            h = sample(terrain, x, y)
            if h < lowest or abs(h - (ha + (hb - ha) * t)) > relief:
                return False
            if any(sample(terrain, x + side * nx, y + side * ny) < 0.1 for side in (-margin, margin)):   # kurp payı: kıyıdan uzak
                return False
            if any(x0 <= x <= x1 and y0 <= y <= y1 for x0, y0, x1, y1 in boxes) and inside((x, y), areas, rule["base_margin"]):
                return False
        return True

    result, i = [points[0]], 0
    while i < len(points) - 1:
        j = len(points) - 1
        while j > i + 1 and (math.dist(points[i], points[j]) > reach or not clear(points[i], points[j])):
            j -= 1
        result.append(points[j])
        i = j
    # Ters kurplar (§193): kıyıda düz hat kurulamayınca güzergâh ızgara zikzağına düşer. Bir köşe, komşularını
    # birleştiren doğru `merge.shore` birimlik kıyı payıyla ve `merge.relief` katı sapmayla geçerliyse atılır.
    merge = rule["straight"].get("merge")
    changed = merge is not None
    while changed:
        changed = False
        for k in range(1, len(result) - 1):
            if math.dist(result[k - 1], result[k + 1]) <= reach \
                    and clear(result[k - 1], result[k + 1], relief * float(merge["relief"]), float(merge["shore"])):
                del result[k]
                changed = True
                break
    return result


def fillet(points, reach):
    """Köşeleri geniş kurpla yuvarlar: her köşede iki yandan en çok `reach` birim (komşu parçanın yarısını geçmeden)
    kesilir, araya ikinci derece eğri konur. Düz hatlar düz kalır."""
    result = [points[0]]
    for before, corner, after in zip(points, points[1:], points[2:]):
        cut = min(reach, math.dist(before, corner) / 2, math.dist(corner, after) / 2)
        a = tuple(corner[k] + (before[k] - corner[k]) * cut / math.dist(before, corner) for k in (0, 1))
        b = tuple(corner[k] + (after[k] - corner[k]) * cut / math.dist(corner, after) for k in (0, 1))
        for step in range(9):
            t = step / 8.0
            result.append(tuple(a[k] * (1 - t) ** 2 + corner[k] * 2 * t * (1 - t) + b[k] * t * t for k in (0, 1)))
    result.append(points[-1])
    return result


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


def bridges(terrain, rule, name, points, passes, unit_m):
    """Yolun vadi geçişleri: en derinden başlayarak, aralık kuralına uyanlar. Derinlik yolun kotundan (yumuşatılmış
    kesit) ölçülür: köprü, tesviyeden sonra da altında boşluk kalan yere kurulur."""
    span = int(rule["span_points"])
    heights = soften([sample(terrain, x, y) for x, y in points], passes)
    found = []
    for i in range(span, len(points) - 2 * span):
        a, b = points[i], points[i + span]
        deepest, tightest = 0.0, math.inf
        for k in range(1, 16):
            t = k / 16.0
            gap = heights[i] + (heights[i + span] - heights[i]) * t - sample(terrain, a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
            deepest, tightest = max(deepest, gap), min(tightest, gap)
        if deepest >= rule["min_depth"] and tightest >= rule["min_clearance"] and abs(heights[i] - heights[i + span]) <= rule["max_rise"]:
            found.append((deepest, i))
    chosen = []
    for depth, i in sorted(found, reverse=True):
        if all(abs(i - other) >= rule["spacing_points"] for _, other in chosen):
            chosen.append((depth, i))
    result = []
    for depth, i in sorted(chosen, key=lambda item: item[1]):
        a, b = points[i], points[i + span]
        result.append({"from": i, "position": [round((a[0] + b[0]) / 2), round((a[1] + b[1]) / 2)],
                       "facing_deg": round(math.degrees(math.atan2(b[0] - a[0], a[1] - b[1])) % 360.0, 1),
                       "span": round(math.dist(a, b), 1)})
        print("  bridge %-22s (%d, %d) span %.0f m, depth %.0f m" % (name, *result[-1]["position"],
              result[-1]["span"] * unit_m, depth * unit_m))
    return result


def sample(terrain, x, y):
    """Arazi yüksekliği, örnekler arasında doğrusal (oyunun okuduğu gibi)."""
    col, row = x / level.STEP, y / level.STEP
    c, r = int(col), int(row)
    fx, fy = col - c, row - r
    return (terrain.get(c, r) * (1 - fx) + terrain.get(c + 1, r) * fx) * (1 - fy) \
        + (terrain.get(c, r + 1) * (1 - fx) + terrain.get(c + 1, r + 1) * fx) * fy


def soften(values, passes, fixed=()):
    """Boyuna kesiti yumuşatır; uçlar ve `fixed` aralıkları ([baş, son], uçlar dahil) yerinde kalır."""
    locked = {0, len(values) - 1}
    for first, last in fixed:
        locked.update(range(first, last + 1))
    for _ in range(passes):
        values = [values[i] if i in locked else (values[i - 1] + 2 * values[i] + values[i + 1]) / 4 for i in range(len(values))]
    return values


def profile(heights, spans, rule, main):
    """Yolun kotu (KURALLAR §172): arazi kesitinin yumuşatılmışı. Köprü açıklığında iki yaka düz bağlanır. Ana yolda
    derin yarma gereken sırtlar tünel olur; başka yerde yarma ve dolgu `max_cut` / `max_fill` ile sınırlıdır.
    Döndürür: (kot listesi, tüneller [(baş, son)])."""
    def bridge_lines(values):
        for first, last in spans:
            for i in range(first + 1, last):
                values[i] = values[first] + (values[last] - values[first]) * (i - first) / (last - first)
        return values

    smooth = bridge_lines(soften(heights[:], rule["passes"] if main else rule["spur_passes"]))
    tunnels = []
    if main:
        tunnel = rule["tunnel"]
        i = tunnel["edge_points"]
        while i < len(smooth) - tunnel["edge_points"]:
            if smooth[i] - heights[i] > -tunnel["portal_cut"]:
                i += 1
                continue
            last = i
            while last + 1 < len(smooth) - tunnel["edge_points"] and smooth[last + 1] - heights[last + 1] <= -tunnel["portal_cut"]:
                last += 1
            deepest = min(smooth[k] - heights[k] for k in range(i, last + 1))
            clear = all(last < first - 4 or i > end + 4 for first, end in spans)
            if clear and deepest <= -tunnel["min_cut"] and last - i + 1 >= tunnel["min_points"]:
                tunnels.append((i, last))
            i = last + 1
    held = [list(t) for t in tunnels]
    inside = {k for first, last in tunnels for k in range(first, last + 1)}
    bridged = {k for first, last in spans for k in range(first + 1, last)}
    for _ in range(3):   # sınırla, köşeleri yeniden yumuşat
        smooth = [smooth[k] if k in inside or k in bridged else min(max(smooth[k], heights[k] - rule["max_cut"]), heights[k] + rule["max_fill"])
                  for k in range(len(smooth))]
        smooth = bridge_lines(soften(smooth, rule["finish_passes"], held))
    return smooth, tunnels


def grade(terrain, jobs, rule, areas):
    """Yol boyunca araziyi tesviye eder: `core` yarıçapında yol kotu, `blend` kuşağında eski araziye karışır.
    Köprü açıklığı ve tünel içi atlanır; deniz ve üs alanları değişmez. Döndürür: değişen örnekler."""
    step = level.STEP
    core, blend = float(rule["core"]), float(rule["blend"])
    reach = core + blend
    best = {}   # (col, row) → (uzaklık, kot)
    for points, heights, skipped in jobs:
        for i in range(len(points) - 1):
            if any(first <= i < last for first, last in skipped):
                continue
            a, b = points[i], points[i + 1]
            parts = max(1, int(math.dist(a, b) / 1.5))
            for k in range(parts + 1):
                t = k / parts
                x, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                h = heights[i] + (heights[i + 1] - heights[i]) * t
                for row in range(int((y - reach) / step), int((y + reach) / step) + 2):
                    for col in range(int((x - reach) / step), int((x + reach) / step) + 2):
                        away = math.hypot(col * step - x, row * step - y)
                        if away < reach and away < best.get((col, row), (math.inf, 0.0))[0]:
                            best[(col, row)] = (away, h)
    touched = set()
    for (col, row), (away, h) in best.items():
        if not (0 <= col < terrain.cols and 0 <= row < terrain.rows):
            continue
        old = terrain.get(col, row)
        if old <= 0.0 or inside((col * step, row * step), areas, 0.0):
            continue
        share = 1.0 if away <= core else 1.0 - (away - core) / blend
        share = share * share * (3 - 2 * share)
        new = max(old + (h - old) * share, 0.05)
        if abs(new - old) < 1e-3:
            continue
        terrain.tile((col // level.SIZE, row // level.SIZE))[0][(row % level.SIZE) * level.SIZE + col % level.SIZE] = new
        touched.add((col, row))
    return touched


def bury(terrain, depots, rule):
    """Dağ depoları (§181): depo yamaca gömülür. Önce modelin kaya kabuğunun çevresinde arazi kabartılır (kaya dağın
    parçası olur), sonra kapının önündeki avlu, avlunun doğal kotuna düzlenir. Döndürür: değişen örnekler."""
    step = level.STEP
    half_w, back, front, blend = rule["yard_half_width"], rule["yard_back"], rule["yard_front"], rule["blend"]
    rock_w, rock_d, rock_c, rock_h = rule["rock_half_width"], rule["rock_half_depth"], rule["rock_center"], rule["rock_height"]
    reach = max(rock_w, rock_d + abs(rock_c), front) + blend + step
    touched = set()
    for depot in depots:
        x0, y0 = depot["at"]
        angle = math.radians(depot["facing_deg"])
        fx, fy = math.sin(angle), -math.cos(angle)   # kapının baktığı yön
        base = sample(terrain, x0 + fx * front * 0.7, y0 + fy * front * 0.7)
        changes = []
        for row in range(int((y0 - reach) / step), int((y0 + reach) / step) + 2):
            for col in range(int((x0 - reach) / step), int((x0 + reach) / step) + 2):
                dx, dy = col * step - x0, row * step - y0
                z, x = dx * fx + dy * fy, dx * fy - dy * fx
                old = terrain.get(col, row)
                new = old
                dome = 1.0 - (x / rock_w) ** 2 - ((z - rock_c) / rock_d) ** 2
                if dome > 0.0:
                    share = min(1.0, dome / 0.6)
                    new = max(new, base + rock_h * share * share * (3 - 2 * share))
                out = math.hypot(max(0.0, abs(x) - half_w), max(0.0, z - front, -back - z)) / blend
                if out < 1.0:
                    share = 1.0 - out * out * (3 - 2 * out)
                    new += (base - new) * share
                if abs(new - old) > 1e-3:
                    changes.append((col, row, new))
        for col, row, new in changes:
            terrain.tile((col // level.SIZE, row // level.SIZE))[0][(row % level.SIZE) * level.SIZE + col % level.SIZE] = new
            touched.add((col, row))
        print("depo %-14s avlu kotu %.1f, %d ornek" % (depot["id"], base, len(changes)))
    return touched


def main():
    if len(sys.argv) not in (2, 3):
        sys.exit(__doc__)
    config = common.load(sys.argv[1])
    package = common.package(config)
    terrain = level.Terrain(sys.argv[2] if len(sys.argv) == 3 else package / "terrain.bin")   # tesviye edilmemiş arazi
    rule, size = config["roads"], config["size_units"]
    areas = base_areas(json.loads((package / "map.json").read_text(encoding="utf-8")))
    half = (size[0] / 2, size[1] / 2)
    roads, classes, crossings, tunnels, jobs = [], [], [], [], []
    known = {}   # tesviye edilmiş yol noktası → kot
    buried = bury(terrain, rule["depots"], rule["depot_yard"]) if "depots" in rule else set()   # yollardan önce: kol avluya bağlanır
    for name, start, end in rule["links"]:
        if ": hub" in name and known and "hub_snap" in rule:   # kol, güzergâhı değişen ana yolun üstünden başlar (§194)
            near = min(known, key=lambda p: math.dist(p, start))
            if math.dist(near, start) <= rule["hub_snap"]:
                start = list(near)
        path = route(terrain, rule, size, float(config["unit_m"]), start, end, areas)
        if not path:
            sys.exit("yol bulunamadi: " + name)
        path = [tuple(start)] + path[1:-1] + [tuple(end)]
        lowest = rule["min_height_m"] / float(config["unit_m"])
        for relief in rule.get("straight", {}).get("relief", []) + [None]:   # düzleştirilemezse arazi güzergâhı kalır
            line = fillet(straighten(terrain, rule, float(config["unit_m"]), path, areas, relief), rule["straight"]["curve"]) \
                if relief is not None else smooth(path)
            points = [(round(x, 1), round(y, 1)) for x, y in resample(line, rule["step"])]   # tam sayıya yuvarlama çizgiyi dalgalandırır (§192)
            crossing = sum(inside(p, areas, 0.0) for p in points)
            wet = sum(sample(terrain, *p) < min(lowest, 0.1) for p in points[1:-1])   # kıyıda alçak düzlük olur, deniz olmaz
            if not crossing and not wet:
                print("  relief", relief)
                break
        if crossing or wet:
            sys.exit("yol us alanindan ya da denizden geciyor (%d, %d nokta): %s" % (crossing, wet, name))
        length = sum(math.dist(a, b) for a, b in zip(points, points[1:]))
        print("%-28s %6.1f km, %d nokta" % (name.encode("ascii", "replace").decode(), length * config["unit_m"] / 1000, len(points)))
        main_road = name in rule.get("bridges", {}).get("roads", [])
        found = bridges(terrain, rule["bridges"], name, points, rule["grade"]["passes"], float(config["unit_m"])) if main_road and "grade" in rule else []
        spans = [(item["from"], item["from"] + int(rule["bridges"]["span_points"])) for item in found]
        heights = [sample(terrain, x, y) for x, y in points]
        for end in (0, -1):   # kol, bağlandığı yolun tesviye kotundan başlar (yol ağzında basamak olmaz)
            near = min(known, key=lambda p: math.dist(p, points[end]), default=None)
            if near is not None and math.dist(near, points[end]) <= rule["step"]:
                heights[end] = known[near]
        heights, holes = profile(heights, spans, rule["grade"], main_road) if "grade" in rule else (heights, [])
        for first, last in holes:
            print("  tunnel (%d, %d) - (%d, %d), %.0f m" % (*points[first], *points[last], math.dist(points[first], points[last]) * config["unit_m"]))
            tunnels.append([round(points[first][0] - half[0]), round(points[first][1] - half[1]),
                            round(points[last][0] - half[0]), round(points[last][1] - half[1])])
        gaps = sorted(spans + holes)
        known.update(zip(points, heights))
        jobs.append((points, heights, gaps))
        start_at = 0
        for first, last in gaps:   # yol köprünün altında ve tünelin içinde çizilmez
            roads.append(points[start_at:first + 1])
            start_at = last
        roads.append(points[start_at:])
        classes += ["motorway" if main_road else "road"] * (len(gaps) + 1)
        for item in found:
            item.pop("from")
        crossings += found
    if "grade" in rule:
        touched = grade(terrain, jobs, rule["grade"], areas) | buried
        level.repaint(terrain, touched, config)
        terrain.save(package / "terrain.bin")
        print(len(touched), "arazi ornegi tesviye edildi")
    if "bridges" in rule:
        for index, item in enumerate(crossings):
            item["id"] = "bridge_%d" % (index + 1)
        Path(sys.argv[1]).with_name(config["id"] + "_bridges.json").write_text(json.dumps(crossings, indent=1) + "\n", encoding="utf-8", newline="\n")
    path = package / "vegetation.json"
    plants = json.loads(path.read_text(encoding="utf-8"))
    plants["service_roads"] = [[[round(x - half[0], 1), round(y - half[1], 1)] for x, y in road] for road in roads]
    plants["service_road_classes"] = classes
    plants["road_tunnels"] = tunnels
    lines = ["  %s: %s" % (json.dumps(k), json.dumps(v, separators=(",", ":") if k in ("forests", "service_roads", "road_tunnels") else (", ", ": ")))
             for k, v in plants.items()]
    path.write_text("{\n" + ",\n".join(lines) + "\n}\n", encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
