"""Orman kümelerinin yerlerini seçip paketin vegetation.json dosyasına yazar (KURALLAR §140). Yalnız stdlib.

    python tools/map/forests.py tools/maps/girit.json

`forests`: {"seed", "count", "discs", "radius": [en az, en çok], "height_m": [alt, üst], "max_slope", "keep": birim}.
Her orman üst üste binen `discs` daireden oluşur; daire [x, y, yarıçap], harita ortasına göre yazılır.
Üs alanlarından (`pads`) en az `keep` birim uzakta, düz sayılabilecek karada kurulur. Zemin koyuluğunu
paint.py, ağaçları oyun bu listeden üretir: bu araçtan sonra paint.py ve paket mührü çalıştırılır.
"""
import json
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import common  # noqa: E402
import level  # noqa: E402


def place(terrain, config):
    rule = config["forests"]
    unit_m = float(config["unit_m"])
    wide, tall = config["size_units"]
    rng = random.Random(rule["seed"])
    low, high = (v / unit_m for v in rule["height_m"])

    def fits(x, y):
        h = terrain.height(x, y)
        if not low <= h <= high:
            return False
        slope = math.hypot(terrain.height(x + 30, y) - terrain.height(x - 30, y),
                           terrain.height(x, y + 30) - terrain.height(x, y - 30)) / 60
        return slope <= rule["max_slope"]

    centres, discs = [], []
    for _ in range(200000):
        if len(centres) >= rule["count"]:
            break
        x, y = rng.uniform(0, wide), rng.uniform(0, tall)
        if not fits(x, y) or any(math.dist((x, y), c) < rule["radius"][1] * 4 for c in centres):
            continue
        if any(math.dist((x, y), p["at"]) < rule["keep"] for p in config.get("pads", [])):
            continue
        centres.append((x, y))
        px, py = x, y
        for _ in range(rule["discs"]):
            r = rng.uniform(*rule["radius"])
            discs.append([round(px - wide / 2), round(py - tall / 2), round(r)])
            angle = rng.uniform(0, math.tau)
            nx, ny = px + math.cos(angle) * r, py + math.sin(angle) * r
            if fits(nx, ny):
                px, py = nx, ny
    return len(centres), discs


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    config = common.load(sys.argv[1])
    package = common.package(config)
    forests, discs = place(level.Terrain(package / "terrain.bin"), config)
    path = package / "vegetation.json"
    plants = json.loads(path.read_text(encoding="utf-8"))
    plants["forests"] = discs
    lines = ["  %s: %s" % (json.dumps(k), json.dumps(v, separators=(",", ":") if k in ("forests", "service_roads") else (", ", ": ")))
             for k, v in plants.items()]
    path.write_text("{\n" + ",\n".join(lines) + "\n}\n", encoding="utf-8", newline="\n")
    print(forests, "forests,", len(discs), "discs")


if __name__ == "__main__":
    main()
