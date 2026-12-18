"""Build the Crete surface grid and hillshade from the public Copernicus GLO-30 tiles."""
from pathlib import Path
from contextlib import ExitStack
from urllib.request import urlretrieve
import numpy as np
import rasterio as rio
from rasterio.merge import merge
from rasterio.warp import reproject, Resampling
from rasterio.transform import from_origin

root = Path(__file__).resolve().parents[1]
src = root / 'build/girit-dem'
out = root / 'docs/girit'
src.mkdir(parents=True, exist_ok=True)
out.mkdir(parents=True, exist_ok=True)
credit = ('produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence '
          'and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved')
with ExitStack() as stack:
    tiles = []
    for lat in (34, 35):
        for lon in range(23, 27):
            key = f'Copernicus_DSM_COG_10_N{lat}_00_E0{lon}_00_DEM'
            path = src / (key + '.tif')
            if not path.exists():
                tmp = path.with_suffix('.part')
                urlretrieve(f'https://copernicus-dem-30m.s3.amazonaws.com/{key}/{path.name}', tmp)
                tmp.replace(path)
            tile = stack.enter_context(rio.open(path))
            assert tile.shape == (3600,3600) and tile.crs.to_epsg() == 4326
            tiles.append(tile)
    raw, tr = merge(tiles)
    assert np.isfinite(raw).all()
    for west, east in [(23.8,24.3),(24.5,25.0),(25.3,25.7)]:
        print(west,east,raw[0,:,round((west-23)*3600):round((east-23)*3600)].max())

# A local metric projection avoids stretching the east-west axis at 35 degrees north.
crs = '+proj=tmerc +lat_0=35.26 +lon_0=24.90 +k=1 +datum=WGS84 +units=m +no_defs'
affine = from_origin(-153600,61440,30,30)
h = np.empty((4096,10240), dtype='float32')
reproject(raw[0], h, src_transform=tr, src_crs='EPSG:4326', dst_transform=affine,
          dst_crs=crs, dst_nodata=np.nan, resampling=Resampling.bilinear, num_threads=2)
del raw
assert np.isfinite(h).all() and 2440 < h.max() < 2460
with rio.open(src/'girit-30m.tif','w',driver='GTiff',width=h.shape[1],height=h.shape[0],count=1,
              dtype='float32',transform=affine,crs=crs,tiled=True,compress='deflate',predictor=3) as dst:
    dst.write(h,1)
    dst.update_tags(credit=credit)
print('Grid',h.shape,h.min(),h.max())

def png(name, bands):
    with rio.open(out/name,'w',driver='PNG',width=bands.shape[2],height=bands.shape[1],
                  count=bands.shape[0],dtype=bands.dtype) as dst:
        dst.write(bands)
    with rio.open(out/name) as check:
        assert np.array_equal(bands,check.read())

# Unsigned 16 bit height field, 20 units per metre. Sea level = 0.
png('girit-height.png', np.rint(np.maximum(h,0)*20).astype('uint16')[None])
z = h.reshape(1024,4,2560,4).mean(axis=(1,3))
south,east = np.gradient(z,120)
illum = (0.56 + 1.8*east + 1.5*south) / np.sqrt(1+9*(east**2+south**2))
shade = np.clip(0.68 + 0.59*illum,0.37,1.48)
colors = np.array([[201,188,133],[146,162,97],[83,118,78],[105,117,79],
                   [159,137,97],[196,172,139],[235,225,196],[253,249,233]])
ramp = [0,100,390,800,1300,1800,2200,2500]
rgb = np.stack([np.interp(z,ramp,c)*shade for c in colors.T])
rgb[:,z<=0] = np.array([[12],[46],[66]])
png('girit-relief.png',rgb.clip(0,255).astype('uint8'))
