"""Ölçülmüş yükseklik: Copernicus GLO-30 karolarından haritanın yükseklik ızgarası ve kabartma resmi.

    python tools/map/dem.py tools/maps/girit.json

Bölge, ölçek ve izdüşüm harita ayar dosyasından okunur; gereken karolar hesaplanır ve eksikse indirilir
(build/<id>-dem, depoya girmez). Çıktı: <docs>/<id>-height.png (16 bit, metre × 20, deniz = 0) ve
<docs>/<id>-relief.png. Gerekenler: numpy, rasterio.
"""
import math
import sys
from contextlib import ExitStack
from pathlib import Path
from urllib.error import HTTPError
from urllib.request import urlretrieve

import numpy as np
import rasterio as rio
from rasterio.crs import CRS
from rasterio.merge import merge
from rasterio.transform import from_origin
from rasterio.warp import Resampling, reproject, transform

sys.path.insert(0, str(Path(__file__).parent))
import common  # noqa: E402

CREDIT = ('produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence '
          'and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved')
SOURCE = 'https://copernicus-dem-30m.s3.amazonaws.com/{key}/{key}.tif'


def tile_keys(config):
    """Harita dikdörtgeninin kenarlarını enlem boylama çevirir; değdiği bir derecelik karoları verir."""
    cols, rows = config["grid"]
    west, north = config["origin_m"]
    east, south = west + cols * config["sample_m"], north - rows * config["sample_m"]
    xs = list(np.linspace(west, east, 33))
    ys = list(np.linspace(south, north, 33))
    edge_x = xs + xs + [west] * 33 + [east] * 33
    edge_y = [south] * 33 + [north] * 33 + ys + ys
    lon, lat = transform(CRS.from_proj4(common.proj4(config)), CRS.from_epsg(4326), edge_x, edge_y)
    for a in range(math.floor(min(lat)), math.floor(max(lat)) + 1):
        for o in range(math.floor(min(lon)), math.floor(max(lon)) + 1):
            yield 'Copernicus_DSM_COG_10_%s%02d_00_%s%03d_00_DEM' % ('N' if a >= 0 else 'S', abs(a), 'E' if o >= 0 else 'W', abs(o))


def png(path, bands):
    with rio.open(path, 'w', driver='PNG', width=bands.shape[2], height=bands.shape[1],
                  count=bands.shape[0], dtype=bands.dtype) as dst:
        dst.write(bands)
    with rio.open(path) as check:
        assert np.array_equal(bands, check.read())


def main(config_path):
    config = common.load(config_path)
    cols, rows = config["grid"]
    sample = config["sample_m"]
    cache = common.ROOT / 'build' / (config["id"] + '-dem')
    cache.mkdir(parents=True, exist_ok=True)
    common.docs(config, 'height').parent.mkdir(parents=True, exist_ok=True)
    with ExitStack() as stack:
        tiles = []
        for key in tile_keys(config):
            path = cache / (key + '.tif')
            if not path.exists():
                tmp = path.with_suffix('.part')
                try:
                    urlretrieve(SOURCE.format(key=key), tmp)
                except HTTPError as error:
                    if error.code not in (403, 404):
                        raise
                    print('no tile (open sea):', key)   # tamamı deniz olan karolar yayımlanmaz
                    continue
                tmp.replace(path)
            tile = stack.enter_context(rio.open(path))
            assert tile.crs.to_epsg() == 4326
            tiles.append(tile)
        assert tiles, 'bölgede hiç kara karosu yok'
        raw, tr = merge(tiles)
    # Yerel metrik izdüşüm: doğu-batı ekseni enleme göre esnemez.
    crs = common.proj4(config)
    affine = from_origin(config["origin_m"][0], config["origin_m"][1], sample, sample)
    h = np.empty((rows, cols), dtype='float32')
    reproject(raw[0], h, src_transform=tr, src_crs='EPSG:4326', dst_transform=affine,
              dst_crs=crs, dst_nodata=np.nan, resampling=Resampling.bilinear, num_threads=2)
    del raw
    h[~np.isfinite(h)] = 0   # karosu olmayan yer denizdir
    low, high = config.get("peak_m", [0, 65535 / common.HEIGHT_SCALE])
    assert low < h.max() < high, 'en yüksek nokta %.0f m, beklenen %s–%s' % (h.max(), low, high)
    with rio.open(cache / (config["id"] + '-%dm.tif' % sample), 'w', driver='GTiff', width=cols, height=rows, count=1,
                  dtype='float32', transform=affine, crs=crs, tiled=True, compress='deflate', predictor=3) as dst:
        dst.write(h, 1)
        dst.update_tags(credit=CREDIT)
    print('Grid', h.shape, h.min(), h.max())

    # İşaretsiz 16 bit yükseklik alanı, metre başına 20 değer. Deniz seviyesi = 0.
    png(common.docs(config, 'height'), np.rint(np.maximum(h, 0) * common.HEIGHT_SCALE).astype('uint16')[None])
    z = h.reshape(rows // 4, 4, cols // 4, 4).mean(axis=(1, 3))
    south, east = np.gradient(z, sample * 4)
    illum = (0.56 + 1.8 * east + 1.5 * south) / np.sqrt(1 + 9 * (east ** 2 + south ** 2))
    shade = np.clip(0.68 + 0.59 * illum, 0.37, 1.48)
    colors = np.array([[201, 188, 133], [146, 162, 97], [83, 118, 78], [105, 117, 79],
                       [159, 137, 97], [196, 172, 139], [235, 225, 196], [253, 249, 233]])
    ramp = [0, 100, 390, 800, 1300, 1800, 2200, 2500]
    rgb = np.stack([np.interp(z, ramp, c) * shade for c in colors.T])
    rgb[:, z <= 0] = np.array([[12], [46], [66]])
    png(common.docs(config, 'relief'), rgb.clip(0, 255).astype('uint8'))


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
