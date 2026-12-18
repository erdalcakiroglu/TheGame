"""Pack measured elevations as Terrain3D RF, RF, RGBA8 region maps."""
from pathlib import Path
import struct
import zlib

import numpy as np
import rasterio

root = Path(__file__).resolve().parents[1]
with rasterio.open(root / "docs/girit/girit-height.png") as src:
    assert src.shape == (4096, 10240) and src.dtypes == ("uint16",)
    heights = src.read(1)
size = 512
rows, cols = heights.shape
assert rows % size == cols % size == 0
dest = root / "content/girit_v2/terrain.bin"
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
            slope = np.hypot(pad[2:,1:-1]-pad[:-2,1:-1],pad[1:-1,2:]-pad[1:-1,:-2])/1200
            shore = h < 8
            rock = np.maximum((slope-.3)*1.7, (h-830)/1020)
            # Terrain3D 1.1: base texture 0 grass / 2 sand, overlay 1 limestone.
            blend = np.uint32(np.clip(rock,0,1)*255)
            control = (np.uint32(shore)*2 << 27) | (1 << 22) | (blend << 14)
            tone = np.empty((*h.shape,4),np.uint8)
            ramp = [0,8,100,300,800,1300,1800,2200,2500]
            # Summer tone (KURALLAR §107): dry, warm grey-beige at every height; no green band.
            palette = [[222,214,190],[246,230,198],[244,224,190],[232,222,192],
                       [216,215,194],[230,222,196],[246,236,214],[247,241,228],[255,255,253]]
            for channel, curve in enumerate(zip(*palette)):
                tone[:,:,channel] = np.interp(h,ramp,curve)
            tone[:,:,3] = 128
            # A synthetic bed below the sea plane prevents coplanar flicker.
            world = h * .1
            world[h == 0] = -3
            maps = world.astype("<f4").tobytes()+control.astype("<u4").tobytes()+tone.tobytes()
            data = zlib.compress(maps, 4)
            f.write(struct.pack("<iiI",(x-cols//2)//size,(y-rows//2)//size,len(data)))
            f.write(data)
            blocks += 1
    # Approximate distance to shore at 120 m/sample, only for water colour.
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
print(blocks,"regions",dest.stat().st_size,"bytes")
for a,b in [(1200,3300),(4200,5200),(6400,7400)]:
    part=heights[:,a:b]
    row,col=np.unravel_index(part.argmax(),part.shape)
    print("peak", (int(col)+a-cols//2)*3, (int(row)-rows//2)*3, part.max()/20)

