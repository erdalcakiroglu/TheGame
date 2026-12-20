"""Dağ zirvelerini yükseltir (KURALLAR §140). Python 3, yalnız stdlib.

    python tools/map/peaks.py tools/maps/girit.json

`surface.peaks`: {"from_m", "top_m", "gain"}. `from_m` üstü yumuşak bir eğriyle yükselir; `top_m` yüksekliğindeki
nokta `gain × (top_m - from_m)` kadar artar. Harita `peak_m` üst sınırını zaten aşıyorsa yeniden yükseltilmez.
`terrain.py` sonunda da çağrılır. Ardından paint.py ve paket mührü (tools/content_pack.py seal).
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import common  # noqa: E402
import level  # noqa: E402


def raised(metres, rule):
    over = metres - rule["from_m"]
    if over <= 0:
        return metres
    return metres + rule["gain"] * over * over / (rule["top_m"] - rule["from_m"])


def peaks(terrain, config):
    rule = config["surface"].get("peaks")
    if rule is None:
        return 0
    unit_m = float(config["unit_m"])
    tiles = [terrain.tile(key)[0] for key in list(terrain.order)]
    if max(max(t) for t in tiles) * unit_m > config["peak_m"][1] + 1:
        return 0   # zaten yükseltilmiş
    floor = rule["from_m"] / unit_m
    changed = 0
    for heights in tiles:
        for i, value in enumerate(heights):
            if value > floor:
                heights[i] = raised(value * unit_m, rule) / unit_m
                changed += 1
    return changed


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    config = common.load(sys.argv[1])
    path = common.package(config) / "terrain.bin"
    terrain = level.Terrain(path)
    changed = peaks(terrain, config)
    terrain.save(path)
    print(changed, "samples raised")


if __name__ == "__main__":
    main()
