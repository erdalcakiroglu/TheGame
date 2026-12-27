"""Yükseklik resminden oyunun okuduğu terrain.bin dosyasını üretir (Terrain3D RF, RF, RGBA8 bölgeleri).

    python tools/map/terrain.py tools/maps/girit.json

Girdi: <docs>/<id>-height.png (tools/map/dem.py üretir). Çıktı: <package>/terrain.bin. Zemin tonu ve kaya
eşikleri harita ayar dosyasının `surface` bölümünden okunur. Paketin map.json dosyasında `base.island`
varsa kurgusal üs adası denize eklenir. Ardından paket yeniden mühürlenir (tools/content_pack.py seal).
"""
from pathlib import Path
import json
import struct
import sys
import zlib

import numpy as np
import rasterio

sys.path.insert(0, str(Path(__file__).parent))
import common  # noqa: E402

if len(sys.argv) != 2:
    sys.exit(__doc__)
root = common.ROOT
config = common.load(sys.argv[1])
unit_m = float(config["unit_m"])
sample_m = config["sample_m"]
surface = config["surface"]
with rasterio.open(common.docs(config, "height")) as src:
    assert src.shape == config["grid"][::-1] and src.dtypes == ("uint16",)
    heights = src.read(1)
size = common.REGION
rows, cols = heights.shape
assert rows % size == cols % size == 0


def value_noise(rng, shape, cell):
    """Smooth noise in [-1, 1]: a random grid every `cell` samples, bilinearly interpolated."""
    grid = rng.uniform(-1, 1, (shape[0] // cell + 2, shape[1] // cell + 2))
    y = np.arange(shape[0]) / cell
    x = np.arange(shape[1]) / cell
    y0, x0 = y.astype(int), x.astype(int)
    fy, fx = (y - y0)[:, None], (x - x0)[None, :]
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    g = lambda dy, dx: grid[np.ix_(y0 + dy, x0 + dx)]
    return (g(0, 0) * (1 - fx) + g(0, 1) * fx) * (1 - fy) + (g(1, 0) * (1 - fx) + g(1, 1) * fx) * fy


def add_base_island(heights):
    """Fictional base island (KURALLAR §109), only when map.json › base has an `island` entry. Runway and
    base area are flattened with the same sizes the game uses for its other maps (view3d.json,
    terrain_defaults.json). Island heights are metres; game sizes are units."""
    spec = json.loads((common.package(config) / "map.json").read_text(encoding="utf-8")).get("base")
    if spec is None or "island" not in spec:
        return
    view = json.loads((root / "data/view3d.json").read_text(encoding="utf-8"))
    runway_length = json.loads((root / "data/terrain_defaults.json").read_text(encoding="utf-8"))["runway_length"]
    isl = spec["island"]
    step = float(common.STEP)                    # game units per DEM sample
    half = np.array([cols, rows]) * step / 2
    base = np.array(spec["position"], float) - half   # centred game coordinates
    angle = np.radians(spec["runway_heading_deg"])
    ahead = np.array([np.sin(angle), -np.cos(angle)])  # Vector2.UP rotated: 0 = north, 90 = east
    side = np.array([-ahead[1], ahead[0]])
    centre = base - ahead * isl["center_back"]
    a, b = isl["radii"]
    reach = max(a, b) * 1.3
    c0, c1 = [int((centre[0] - reach + half[0]) / step), int((centre[0] + reach + half[0]) / step)]
    r0, r1 = [int((centre[1] - reach + half[1]) / step), int((centre[1] + reach + half[1]) / step)]
    ys, xs = np.mgrid[r0:r1, c0:c1]
    px = xs * step - half[0] + step / 2
    py = ys * step - half[1] + step / 2
    rel = np.stack([px - centre[0], py - centre[1]], -1)
    along = rel @ ahead
    across = rel @ side
    theta = np.arctan2(across, along)
    rng = np.random.default_rng(isl["seed"])
    wobble = sum(rng.uniform(0.3, 1.0) / k * np.sin(k * theta + rng.uniform(0, 2 * np.pi)) for k in range(2, 25))
    edge = np.hypot(along / a, across / b) / (1 + isl["coast_noise"] * wobble)
    land = np.clip((1.0 - edge) / 0.18, 0, 1)
    land = land * land * (3 - 2 * land)
    rb = rel - ahead * isl["center_back"]        # relative to the base point (centre = base - ahead * back)
    ra = rb @ ahead
    rs = rb @ side
    # Hills rise away from the runway, highest behind it (east); the take-off side stays low.
    to_runway = np.hypot(np.clip(ra, -runway_length * 0.35, runway_length * 0.65) - ra, rs)
    rise = np.clip((to_runway - 150) / 280, 0, 1)
    rise = rise * rise * (3 - 2 * rise)
    behind = np.clip((200 - ra) / 500, 0.2, 1)
    ridge = 0.55 + 0.45 * np.sin(across / 60 + 1.3) * np.cos(along / 75) + 0.15 * np.sin((along + across) / 23)
    # Ridged multi-scale relief so the slopes read like the measured island next door.
    shape = xs.shape
    swell = 0.5 + 0.5 * value_noise(rng, shape, 48)
    detail = sum(m * (1 - np.abs(value_noise(rng, shape, cell))) for cell, m in isl["detail"])
    metres = land * (isl["base_m"] + isl["hill_m"] * rise * behind * ridge * (0.6 + 0.8 * swell)
                     + detail * (0.3 + 0.7 * rise))
    # Flat base and runway (same shape as terrain_model.gd).
    flat_core, flat_radius = view["base_flat_core"], view["base_flat_radius"]
    disc = 1 - np.clip((np.hypot(ra, rs) - flat_core) / (flat_radius - flat_core), 0, 1)
    rf = view["runway_flat"]
    inside = (ra >= -runway_length * 0.35 - rf["margin"]) & (ra <= runway_length * 0.65 + rf["margin"])
    strip = np.where(inside, 1 - np.clip((np.abs(rs) - rf["core"]) / (rf["radius"] - rf["core"]), 0, 1), 0)
    flat = np.maximum(disc, strip)
    metres = metres * (1 - flat) + isl["base_m"] * flat
    window = heights[r0:r1, c0:c1]
    assert not (window[flat > 0] > 0).any(), "base island overlaps measured land"
    heights[r0:r1, c0:c1] = np.where(window > 0, window, np.round(metres * 20).astype(np.uint16))


add_base_island(heights)
dest = common.package(config) / "terrain.bin"
ramp = surface["ramp_m"]
palette = surface["tone"]
assert len(ramp) == len(palette)
rock_slope, rock_height = surface["rock_slope"], surface["rock_height_m"]
blocks = 0
with dest.open("wb") as f:
    f.write(b"GRT2")
    f.write(struct.pack("<IIII",cols,rows,size,0))
    for y in range(0,rows,size):
        for x in range(0,cols,size):
            tile = heights[y:y+size,x:x+size]
            if not tile.any():
                continue
            h = tile.astype(np.float32) / 20
            # Include a one-sample border so slope textures meet at region edges.
            pad = heights.take(range(y-1,y+size+1),0,mode="clip").take(range(x-1,x+size+1),1,mode="clip").astype(np.float32)
            slope = np.hypot(pad[2:,1:-1]-pad[:-2,1:-1],pad[1:-1,2:]-pad[1:-1,:-2])/(2 * common.HEIGHT_SCALE * sample_m)
            shore = h < surface["sand_below_m"]
            rock = np.maximum((slope-rock_slope[0])*rock_slope[1], (h-rock_height[0])/rock_height[1])
            # Terrain3D 1.1: base texture 0 grass / 2 sand, overlay 1 limestone.
            blend = np.uint32(np.clip(rock,0,1)*255)
            control = (np.uint32(shore)*2 << 27) | (1 << 22) | (blend << 14)
            tone = np.empty((*h.shape,4),np.uint8)
            for channel, curve in enumerate(zip(*palette)):
                tone[:,:,channel] = np.interp(h,ramp,curve)
            tone[:,:,3] = 128
            # A synthetic bed below the sea plane prevents coplanar flicker.
            world = h * (1 / unit_m)              # metres to game units
            world[h == 0] = -3
            maps = world.astype("<f4").tobytes()+control.astype("<u4").tobytes()+tone.tobytes()
            data = zlib.compress(maps, 4)
            f.write(struct.pack("<iiI",(x-cols//2)//size,(y-rows//2)//size,len(data)))
            f.write(data)
            blocks += 1
    # Approximate distance to shore, one value per 4 samples (12 game units), only for water colour.
    land = heights.reshape(rows//4,4,cols//4,4).max(axis=(1,3)) > 0
    distance = np.where(land,0,255).astype("float32")
    for _ in range(20):
        halo = np.pad(distance,1,mode="edge")
        for dy,dx in [(0,1),(0,-1),(1,0),(-1,0),(1,1),(1,-1),(-1,1),(-1,-1)]:
            near = halo[1+dy:1+dy+rows//4,1+dx:1+dx+cols//4]
            np.minimum(distance,near+12*np.hypot(dx,dy),out=distance)
    f.write(zlib.compress(distance.astype("uint8").tobytes()))
    f.seek(16)
    f.write(struct.pack("<I",blocks))
import level  # noqa: E402  (üs alanları, KURALLAR §132)

field = level.Terrain(dest)
print(level.level(field, config.get("pads", []), config), "samples levelled")
import paint  # noqa: E402  (zemin rengi ve kar, KURALLAR §139–§140)
import peaks  # noqa: E402

if __name__ == "__main__":
    # Windows'ta işçi süreçler ana betiği yeniden içe aktarır; bu betik korumasız olduğu için her işçi araziyi
    # baştan pişirip aynı dosyaya yazardı (yarış, bozuk terrain.bin). Yol gizlenince işçiler yalnız paint modülünü yükler.
    del sys.modules["__main__"].__file__
    print(peaks.peaks(field, config), "samples raised")
    print(paint.paint(field, config), "regions painted")
field.save(dest)
print(blocks,"regions",dest.stat().st_size,"bytes")
row, col = np.unravel_index(heights.argmax(), heights.shape)
print("peak at map", int(col) * common.STEP, int(row) * common.STEP, heights.max() / common.HEIGHT_SCALE, "m")

