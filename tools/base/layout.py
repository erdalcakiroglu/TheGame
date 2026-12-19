"""Hava üssü yerleşimi: pist çerçevesinde metreyle yazılmış tanımı harita paketinin `air_bases` kaydına çevirir.

Yerleşim dosyası (tools/base/layouts/<harita>/<üs>.json) pist çerçevesindedir: u ekseni birinci eşikten
ikinciye, v ekseni pistin sağına doğrudur; bütün `_m` değerleri metredir. `thresholds` iki eşiğin harita
koordinatıdır (oyun birimi). Harita ayarı (tools/maps/<harita>.json) ölçeği (`unit_m`) ve paketi verir.

    python tools/base/layout.py check tools/maps/girit.json     # paket yerleşimlerle aynı mı
    python tools/base/layout.py apply tools/maps/girit.json     # map.json › air_bases yeniden yazılır
    python tools/base/layout.py build tools/maps/girit.json tools/base/layouts/girit/kastelli.json

`apply` sonrası paketi mühürleyin: python tools/content_pack.py seal <paket>
"""
import json
import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def tidy(value):
    """Bir ondalığa yuvarlar; tam sayıyı tam sayı olarak yazar (8305, 8305.0 değil)."""
    value = round(value, 1)
    return int(value) if value == int(value) else value


def frame(layout, unit_m):
    (x1, y1), (x2, y2) = layout["thresholds"]
    length = math.hypot(x2 - x1, y2 - y1)
    ux, uy = (x2 - x1) / length, (y2 - y1) / length
    vx, vy = -uy, ux

    def place(point_m):
        u, v = point_m[0] / unit_m, point_m[1] / unit_m
        return [tidy(x1 + u * ux + v * vx), tidy(y1 + u * uy + v * vy)]

    def heading(du, dv):
        gx, gy = du * ux + dv * vx, du * uy + dv * vy
        return round(math.degrees(math.atan2(gx, -gy)) % 360, 1)

    return place, heading


def nearest(point, lines):
    """En yakın taksi yolu noktası: (uzaklık, nokta), metre."""
    best = None
    for line in lines:
        for a, b in zip(line, line[1:]):
            dx, dy = b[0] - a[0], b[1] - a[1]
            t = max(0.0, min(1.0, ((point[0] - a[0]) * dx + (point[1] - a[1]) * dy) / (dx * dx + dy * dy)))
            q = (a[0] + dx * t, a[1] + dy * t)
            dist = math.hypot(q[0] - point[0], q[1] - point[1])
            if best is None or dist < best[0]:
                best = (dist, q)
    return best


def build(layout, unit_m):
    place, heading = frame(layout, unit_m)
    runway_heading = heading(1, 0)
    site = {"id": layout["id"]}
    if layout.get("scale"):
        site["scale"] = layout["scale"]
    site["runways"] = [{"from": place(r["from_m"]), "to": place(r["to_m"]), "width_m": r["width_m"], "overrun_m": r["overrun_m"]}
                       for r in layout["runways"]]
    taxiways = [{"width_m": t["width_m"], "points": [place(p) for p in t["points_m"]]} for t in layout.get("taxiways", [])]
    shelters = []
    if layout.get("shelters_m"):
        # Sığınak kapısı en yakın halka taksi yoluna bakar; yakınsa kısa bir bağlantı yolu eklenir.
        loops = [layout["taxiways"][i]["points_m"] for i in layout["shelter_loops"]]
        spur = layout.get("spur", {})
        for point in layout["shelters_m"]:
            dist, q = nearest(point, loops)
            shelters.append({"at": place(point), "heading_deg": heading((q[0] - point[0]) / dist, (q[1] - point[1]) / dist)})
            if spur and dist <= spur["max_m"]:
                taxiways.append({"width_m": spur["width_m"], "points": [place(point), place([round(q[0], 1), round(q[1], 1)])]})
    site["taxiways"] = taxiways
    site["aprons"] = [{"points": [place(p) for p in poly]} for poly in layout.get("aprons", [])]
    if shelters:
        site["shelter_size_m"] = layout["shelter_size_m"]
        site["shelters"] = shelters
    if layout.get("buildings"):
        site["buildings"] = [{"kind": b["kind"], "at": place(b["at_m"]),
                              "heading_deg": round((runway_heading + b.get("turn_deg", 0)) % 360, 1), "size_m": b["size_m"]}
                             for b in layout["buildings"]]
    if layout.get("aircraft"):
        site["aircraft"] = [{"at": place(a["at_m"]), "heading_deg": heading(*a["facing"])} for a in layout["aircraft"]]
    site["clear"] = [{"points": [place(p) for p in poly]} for poly in layout.get("clear", [])]
    site["fence"] = [{"points": [place(p) for p in line]} for line in layout.get("fence", [])]
    site["props"] = [{"kind": p["kind"], "at": place(p["at_m"]), "heading_deg": round((runway_heading + p.get("turn_deg", 0)) % 360, 1)}
                     for p in layout.get("props", [])]
    return {key: value for key, value in site.items() if value or key == "id"}


def text(sites):
    """`map.json` içindeki elle okunur biçim: her öğe tek satır."""
    dump = lambda value: json.dumps(value, ensure_ascii=False)
    out = ['  "air_bases": [']
    for n, site in enumerate(sites):
        out.append('    {"id": %s,' % dump(site["id"]))
        keys = [key for key in site if key != "id"]
        for j, key in enumerate(keys):
            end = "" if j == len(keys) - 1 else ","
            if key in ("shelter_size_m", "scale"):
                out.append('     "%s": %s%s' % (key, dump(site[key]), end))
                continue
            out.append('     "%s": [' % key)
            out += ["       %s%s" % (dump(item), "" if q == len(site[key]) - 1 else ",") for q, item in enumerate(site[key])]
            out.append("     ]" + end)
        out.append("    }" + ("" if n == len(sites) - 1 else ","))
    return "\n".join(out + ["  ]"])


def load(path):
    return json.loads((ROOT / path).read_text(encoding="utf-8"))


def main(argv):
    if len(argv) < 3 or argv[1] not in ("check", "apply", "build"):
        sys.exit(__doc__)
    config = load(argv[2])
    unit_m = float(config["unit_m"])
    if argv[1] == "build":
        print(json.dumps(build(load(argv[3]), unit_m), ensure_ascii=False, indent=1))
        return
    sites = [build(load(path), unit_m) for path in config["base_layouts"]]
    target = ROOT / config["package"] / "map.json"
    source = target.read_text(encoding="utf-8")
    current = json.loads(source).get("air_bases", [])
    if argv[1] == "check":
        different = [site["id"] for site, old in zip(sites, current) if site != old]
        if different or len(sites) != len(current):
            sys.exit("air_bases differs from layouts: %s" % (different or "site count"))
        print("air_bases matches %d layouts" % len(sites))
        return
    start = source.index('  "air_bases": [')
    depth, end = 0, start
    for end in range(source.index("[", start), len(source)):
        depth += {"[": 1, "]": -1}.get(source[end], 0)
        if depth == 0:
            break
    target.write_text(source[:start] + text(sites) + source[end + 1:], encoding="utf-8", newline="\n")
    print("air_bases written: %s" % ", ".join(site["id"] for site in sites))


if __name__ == "__main__":
    main(sys.argv)
