"""Uydu görüntüsünden üs ölçümü: görüntü indirir, pist çerçevesine çevirir, yerleşimi üstüne çizer.

Görüntü yalnız ölçüm içindir; pakete ve depoya girmez (çıktılar build/base-imagery altındadır).
Gerekenler: numpy, Pillow, rasterio (PYTHONPATH=build/girit-deps).

    # 1) Bölgenin görüntüsünü indir (kuzeybatı ve güneydoğu köşe, enlem boylam; z: karo yakınlığı, 16–18)
    python tools/base/imagery.py fetch kastelli 17 35.200 25.310 35.180 25.345
    # 2) Pist çerçevesine çevir: u0 u1 v0 v1 (metre), piksel/metre; ızgara çizgileri metre etiketlidir
    python tools/base/imagery.py rectify tools/maps/girit.json kastelli "[19208.4,7003.1]" "[19289.4,6777.1]" -400 2800 -300 600 0.5
    # 3) Yerleşim dosyasını aynı çerçevede görüntünün üstüne çiz
    python tools/base/imagery.py overlay tools/maps/girit.json kastelli tools/base/layouts/girit/kastelli.json
    # Yardımcı: bir enlem boylamın harita koordinatı (eşik noktası bulmak için)
    python tools/base/imagery.py locate tools/maps/girit.json 35.1920 25.3270

Eşikler (pistin iki ucu) önce `locate` ile kabaca bulunur, `rectify` çıktısında düzeltilir: pist ekseni
v = 0 çizgisine, birinci eşik u = 0 çizgisine oturmalıdır.
"""
import io
import json
import math
import sys
import urllib.request
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "build" / "base-imagery"
TILES = "https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}"
sys.path.insert(0, str(Path(__file__).parent))
import layout as layouts  # noqa: E402


def to_map(config, lats, lons):
    """Enlem boylam → harita koordinatı (oyun birimi): x doğuya, y güneye artar."""
    from rasterio.crs import CRS
    from rasterio.warp import transform
    p = config["projection"]
    crs = CRS.from_proj4("+proj=%s +lat_0=%s +lon_0=%s +k=1 +datum=WGS84 +units=m +no_defs" % (p["proj"], p["lat_0"], p["lon_0"]))
    east, north = transform(CRS.from_epsg(4326), crs, list(lons), list(lats))
    unit = float(config["unit_m"])
    return np.stack([(np.array(east) - config["origin_m"][0]) / unit, (config["origin_m"][1] - np.array(north)) / unit], 1)


def fetch(name, z, lat0, lon0, lat1, lon1):
    def tile(lat, lon):
        n = 2 ** z
        return (lon + 180) / 360 * n, (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * n
    x0, y0 = tile(lat0, lon0)
    x1, y1 = tile(lat1, lon1)
    xs, ys = range(int(x0), int(x1) + 1), range(int(y0), int(y1) + 1)
    image = Image.new("RGB", (256 * len(xs), 256 * len(ys)))
    for i, x in enumerate(xs):
        for j, y in enumerate(ys):
            request = urllib.request.Request(TILES.format(z=z, x=x, y=y), headers={"User-Agent": "map-reference"})
            image.paste(Image.open(io.BytesIO(urllib.request.urlopen(request, timeout=30).read())), (256 * i, 256 * j))
    OUT.mkdir(parents=True, exist_ok=True)
    image.save(OUT / (name + ".jpg"), quality=90)
    (OUT / (name + ".json")).write_text(json.dumps({"z": z, "tx": xs[0], "ty": ys[0]}))
    print("saved", OUT / (name + ".jpg"), image.size)


def pixel_from_map(config, name):
    """Harita koordinatından görüntü pikseline doğrusal dönüşüm (küçük alanda yeterli)."""
    meta = json.loads((OUT / (name + ".json")).read_text())
    source = np.asarray(Image.open(OUT / (name + ".jpg"))).astype(float)
    h, w = source.shape[:2]
    corners = np.array([[0, 0], [w, 0], [0, h], [w, h], [w / 2, h / 2]], float)
    n = 2 ** meta["z"]
    x, y = meta["tx"] + corners[:, 0] / 256, meta["ty"] + corners[:, 1] / 256
    lat = np.degrees(np.arctan(np.sinh(np.pi * (1 - 2 * y / n))))
    lon = x / n * 360 - 180
    fit = np.linalg.lstsq(np.c_[corners, np.ones(5)], to_map(config, lat, lon), rcond=None)[0]
    return source, np.linalg.inv(np.r_[fit.T, [[0, 0, 1]]])


def rectify(config, name, t1, t2, u0, u1, v0, v1, scale):
    source, inverse = pixel_from_map(config, name)
    unit = float(config["unit_m"])
    t1, t2 = np.array(t1, float), np.array(t2, float)
    along = (t2 - t1) / np.linalg.norm(t2 - t1)
    side = np.array([-along[1], along[0]])
    width, height = int((u1 - u0) * scale), int((v1 - v0) * scale)
    uu, vv = np.meshgrid(u0 + np.arange(width) / scale, v0 + np.arange(height) / scale)
    gx = t1[0] + (uu * along[0] + vv * side[0]) / unit
    gy = t1[1] + (uu * along[1] + vv * side[1]) / unit
    p = np.stack([gx, gy, np.ones_like(gx)], -1) @ inverse.T
    x, y = p[..., 0], p[..., 1]
    x0 = np.clip(np.floor(x).astype(int), 0, source.shape[1] - 2)
    y0 = np.clip(np.floor(y).astype(int), 0, source.shape[0] - 2)
    fx, fy = (x - x0)[..., None], (y - y0)[..., None]
    pixels = source[y0, x0] * (1 - fx) * (1 - fy) + source[y0, x0 + 1] * fx * (1 - fy) \
        + source[y0 + 1, x0] * (1 - fx) * fy + source[y0 + 1, x0 + 1] * fx * fy
    image = Image.fromarray(pixels.clip(0, 255).astype(np.uint8))
    draw = ImageDraw.Draw(image)
    step = 100
    for u in range(int(math.ceil(u0 / step)) * step, int(u1) + 1, step):
        at = (u - u0) * scale
        draw.line([(at, 0), (at, height)], fill=(255, 255, 0) if u % 500 == 0 else (150, 150, 0))
        draw.text((at + 2, 2 + (u // step % 2) * 10), str(u), fill=(255, 255, 0))
    for v in range(int(math.ceil(v0 / step)) * step, int(v1) + 1, step):
        at = (v - v0) * scale
        draw.line([(0, at), (width, at)], fill=(0, 255, 255) if v % 500 == 0 else (0, 150, 150))
        draw.text((2, at + 2), str(v), fill=(0, 255, 255))
    image.save(OUT / (name + "_frame.jpg"), quality=90)
    (OUT / (name + "_frame.json")).write_text(json.dumps({"t1": t1.tolist(), "t2": t2.tolist(), "u0": u0, "v0": v0, "scale": scale}))
    print("saved", OUT / (name + "_frame.jpg"), image.size)


def overlay(config, name, layout_path):
    meta = json.loads((OUT / (name + "_frame.json")).read_text())
    unit = float(config["unit_m"])
    site = layouts.build(layouts.load(layout_path), unit)
    t1, t2 = np.array(meta["t1"]), np.array(meta["t2"])
    along = (t2 - t1) / np.linalg.norm(t2 - t1)
    side = np.array([-along[1], along[0]])
    heading = math.degrees(math.atan2(along[0], -along[1]))
    scale = meta["scale"]

    def pixel(point):
        d = (np.array(point) - t1) * unit
        return ((d @ along - meta["u0"]) * scale, (d @ side - meta["v0"]) * scale)

    base = Image.open(OUT / (name + "_frame.jpg")).convert("RGBA")
    layer = Image.new("RGBA", base.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    for apron in site.get("aprons", []):
        draw.polygon([pixel(p) for p in apron["points"]], fill=(255, 0, 0, 70), outline=(255, 0, 0, 200))
    for taxiway in site.get("taxiways", []):
        draw.line([pixel(p) for p in taxiway["points"]], fill=(0, 120, 255, 140), width=max(1, int(taxiway["width_m"] * scale)))
    for runway in site["runways"]:
        draw.line([pixel(runway["from"]), pixel(runway["to"])], fill=(255, 255, 0, 140), width=int(runway["width_m"] * scale))
    boxes = [(b, b["size_m"]) for b in site.get("buildings", [])] + [(s, site["shelter_size_m"]) for s in site.get("shelters", [])] \
        + [(a, [10, 15, 5]) for a in site.get("aircraft", [])]
    for item, size in boxes:
        centre = np.array(pixel(item["at"]))
        turn = math.radians(item["heading_deg"] - heading)
        forward = np.array([math.cos(turn), math.sin(turn)])
        right = np.array([-forward[1], forward[0]])
        w, l = size[0] / 2 * scale, size[1] / 2 * scale
        draw.polygon([tuple(centre + forward * l + right * w), tuple(centre + forward * l - right * w),
                      tuple(centre - forward * l - right * w), tuple(centre - forward * l + right * w)], outline=(255, 128, 0, 255), width=2)
    Image.alpha_composite(base, layer).convert("RGB").save(OUT / (name + "_overlay.jpg"), quality=90)
    print("saved", OUT / (name + "_overlay.jpg"))


def main(argv):
    if len(argv) < 2 or argv[1] not in ("fetch", "rectify", "overlay", "locate"):
        sys.exit(__doc__)
    if argv[1] == "fetch":
        fetch(argv[2], int(argv[3]), *map(float, argv[4:8]))
        return
    config = layouts.load(argv[2])
    if argv[1] == "locate":
        print([round(float(v), 1) for v in to_map(config, [float(argv[3])], [float(argv[4])])[0]])
    elif argv[1] == "rectify":
        rectify(config, argv[3], json.loads(argv[4]), json.loads(argv[5]), *map(float, argv[6:11]))
    else:
        overlay(config, argv[3], argv[4])


if __name__ == "__main__":
    main(sys.argv)
