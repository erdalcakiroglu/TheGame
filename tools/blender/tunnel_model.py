"""Dağ içi mühimmat deposu (sabit yer hedefi "tunnel", 2.0 ARAZİ-2) görünüm modelini kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/tunnel_model.py -- assets/models/ground/tunnel.glb

Ölçüler metredir; tünel ağzı +z yönüne bakar, dağ -z yönündedir. Kök (y = 0) ağzın önündeki sahanın üstüdür ve beton
ön duvarın ayağı z = 0'dadır. Görsel boyut 40 → yapı ~32 m enindedir. Gerçek sığınak ağızlarındaki gibi:
- yamaca gömülü beton ön duvar ve öne açılan kanat duvarları, kemerli ağız, içeri çekik çift kanatlı çelik patlama
  kapısı, ağzın üstünde beton saçak;
- ağzın üstünü ve yanlarını örten toprak tümsek ve kaya blokları (arkaya, yamacın içine uzanır), havalandırma bacaları;
- önde beton saha, iki yanda tel kafes (hesco) koruma duvarı, nöbetçi kulübesi, yol bariyeri, sandık yığınları,
  direkler üstünde ağzı yukarıdan gizleyen kamuflaj ağı.

Gruplar (oyunda hasar sırası, target_models.gd › TUNNEL_PARTS): Crate (1), Net (2), Hut (2), DoorL (3), DoorR (4),
Brow (4). Toprak, kaya, ön duvar ve kanat duvarları sabittir.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402
from structure_kit import solid, box, cbox, bar  # noqa: E402

import bmesh  # noqa: E402
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

model_kit.COLORS.update({
    "concrete": (0.5, 0.49, 0.45, 1.0),
    "door": (0.27, 0.31, 0.2, 1.0),
    "steel": (0.32, 0.34, 0.33, 1.0),
    "earth": (0.36, 0.38, 0.24, 1.0),
    "rock": (0.42, 0.39, 0.33, 1.0),
    "hesco": (0.6, 0.54, 0.4, 1.0),
    "crate": (0.3, 0.34, 0.2, 1.0),
    "wood": (0.5, 0.4, 0.27, 1.0),
    "net": (0.24, 0.28, 0.15, 1.0),
    "pit": (0.02, 0.02, 0.02, 1.0),
    "plaster": (0.6, 0.57, 0.5, 1.0),
    "glass": (0.1, 0.13, 0.15, 1.0),
    "lamp": (0.85, 0.85, 0.8, 1.0),
    "red": (0.6, 0.1, 0.08, 1.0),
    "white": (0.8, 0.8, 0.78, 1.0),
    "dark": (0.06, 0.06, 0.06, 1.0),
    "yellow": (0.8, 0.62, 0.12, 1.0),
})
model_kit.AO_DISTANCE = 2.5

HALF = 3.0        # ağız yarı genişliği
SPRING = 3.2      # kemerin başladığı yükseklik
CROWN = SPRING + 2.0
WALL_H = 7.4
WALL_HALF = 8.2
DEEP = -9.0       # yapının zemine gömülen altı


def arch(n=14):
    """Ağız kenarı: sağ ayaktan kemerle sol ayağa (x, y)."""
    pts = [(HALF, 0.0)]
    for k in range(n + 1):
        a = math.pi * k / n
        pts.append((HALF * math.cos(a), SPRING + (CROWN - SPRING) * math.sin(a)))
    pts.append((-HALF, 0.0))
    return pts


def build_headwall(root):
    z0, z1 = -1.4, 0.0
    for s in (-1, 1):   # ayaklar
        x0, x1 = sorted((s * HALF, s * WALL_HALF))
        box("Wall%d" % (s + 1), (x0, DEEP, z0), (x1, WALL_H - 1.2, z1), "concrete", root)
        solid("WallTop%d" % (s + 1), [(s * HALF, y, z) for y in (WALL_H - 1.2, WALL_H) for z in (z0, z1)]
              + [(s * WALL_HALF, WALL_H - 1.2, z) for z in (z0, z1)] + [(s * (WALL_HALF - 2.5), WALL_H - 0.35, z) for z in (z0, z1)], "concrete", root)
    pts = arch()[1:-1]
    for k in range(len(pts) - 1):   # kemer üstü: dilim dilim
        (xa, ya), (xb, yb) = pts[k], pts[k + 1]
        solid("WallArch%d" % k, [(x, y, z) for x, y in ((xa, ya), (xb, yb), (xa, WALL_H), (xb, WALL_H)) for z in (z0, z1)], "concrete", root)
    # Kanat duvarları: öne ve dışa açılır, yükseklik azalır
    for s in (-1, 1):
        a, b = Vector((s * WALL_HALF, 0, -0.4)), Vector((s * 13.6, 0, 8.6))
        n = Vector((b.z - a.z, 0, -(b.x - a.x))).normalized() * 0.45
        solid("Wing%d" % (s + 1), [p + o + Vector((0, y, 0)) for p, h in ((a, WALL_H - 1.3), (b, 1.5)) for o in (n, -n) for y in (DEEP, h)], "concrete", root)
        solid("WingCap%d" % (s + 1), [p + o * 1.35 + Vector((0, y, 0)) for p, h in ((a, WALL_H - 1.3), (b, 1.5)) for o in (n, -n) for y in (h, h + 0.22)],
              "concrete", root)
    # Ağzın iç yüzü (koyu) ve eşik
    box("ThroatBack", (-HALF, 0, -4.2), (HALF, CROWN, -4.0), "pit", root)
    for s in (-1, 1):
        x0, x1 = sorted((s * HALF, s * (HALF + 0.1)))
        box("Throat%d" % (s + 1), (x0, 0, -4.0), (x1, CROWN, -1.4), "pit", root)
    box("ThroatTop", (-HALF, CROWN, -4.0), (HALF, CROWN + 0.1, -1.4), "pit", root)
    box("ThroatFloor", (-HALF, -0.3, -4.0), (HALF, 0.02, 0.0), "concrete", root)
    for s in (-1, 1):   # ağız kenarında sarı uyarı şeridi, duvar lambaları
        cbox("Edge%d" % (s + 1), (s * (HALF + 0.12), 1.2, 0.012), (0.24, 2.4, 0.03), "yellow", root)
        cbox("WallLamp%d" % (s + 1), (s * 4.4, 4.4, 0.16), (0.5, 0.22, 0.3), "lamp", root)
        cylinder("Vent%d" % (s + 1), (s * 5.2, WALL_H - 1.0, -5.0), (s * 5.2, WALL_H + 2.2, -5.0), 0.38, "steel", root, sides=14)
        cylinder("VentCap%d" % (s + 1), (s * 5.2, WALL_H + 2.3, -5.0), (s * 5.2, WALL_H + 2.55, -5.0), 0.62, "steel", root, sides=14)
    # Saçak (grup)
    box("BrowSlab", (-HALF - 1.4, CROWN + 0.75, -0.2), (HALF + 1.4, CROWN + 1.2, 2.3), "concrete", root)
    for k, x in enumerate((-HALF - 1.0, 0.0, HALF + 1.0)):
        solid("BrowRib%d" % k, [(x + d, CROWN + 0.8, z) for d in (-0.15, 0.15) for z in (0.0, 1.9)] + [(x + d, CROWN - 0.15 if k != 1 else CROWN + 0.45, 0.0) for d in (-0.15, 0.15)],
              "concrete", root)
    marker("BrowAxis", (0, CROWN + 0.75, 0), root)


def build_doors(root):
    """Çift kanatlı çelik patlama kapısı: kemerin düz kısmı ve üstü tek levhada; kaburgalar, menteşeler, kilit kolları."""
    z = -1.0
    for s, tag in ((-1, "DoorL"), (1, "DoorR")):
        pts = [(0.03 * s, 0.05), (s * (HALF - 0.05), 0.05)]
        for k in range(8):
            a = math.pi / 2 * k / 7
            pts.append((s * (HALF - 0.05) * math.cos(a) if k < 7 else 0.03 * s, SPRING + (CROWN - SPRING - 0.05) * math.sin(a)))
        solid(tag + "Leaf", [(x, y, zz) for x, y in pts for zz in (z - 0.2, z + 0.12)], "door", root)
        for k, y in enumerate((0.5, 1.6, 2.7, 3.7)):
            half = HALF - 0.2 if y <= SPRING else (HALF - 0.3) * 0.94
            cbox("%sRib%d" % (tag, k), (s * (half / 2 + 0.06), y, z + 0.19), (half - 0.1, 0.16, 0.14), "door", root)
        for k, y in enumerate((0.9, 2.2, 3.2)):
            cylinder("%sHinge%d" % (tag, k), (s * (HALF - 0.14), y - 0.16, z + 0.2), (s * (HALF - 0.14), y + 0.16, z + 0.2), 0.11, "steel", root, sides=10)
        bar(tag + "Lever", (s * 0.35, 1.1, z + 0.3), (s * 0.35, 2.3, z + 0.3), 0.05, "steel", root)
        cbox(tag + "Sign", (s * 1.6, 2.15, z + 0.14), (0.7, 0.5, 0.04), "red", root)
        marker(tag + "Axis", (s * 1.5, 0.05, z), root)


def lumpy(name, rings_spec, mat, root, seed):
    """Düzensiz tümsek: z boyunca kesitler (z, yarı en, yükseklik, öteleme)."""
    rng = random.Random(seed)
    rings = []
    n = 26
    for z, hw, h, dx in rings_spec:
        ring = []
        for j in range(n + 1):
            a = math.pi * j / n
            c, s = math.cos(a), math.sin(a)
            k = 1.0 + rng.uniform(-0.05, 0.05)
            ring.append(Vector((dx + math.copysign(abs(c) ** 0.8, c) * hw * k, (DEEP if j in (0, n) else 0) + abs(s) ** 0.75 * h * k, z + rng.uniform(-0.3, 0.3))))
        rings.append(ring)
    return loft(name, rings, mat, root, sharp_deg=80.0)


def build_cover(root):
    """Toprak örtü ve kaya blokları: ön duvarın arkasından yamaca girer."""
    lumpy("Cover", [(-0.9, 10.2, 7.0, 0), (-3.0, 12.4, 9.3, 0), (-6.5, 13.6, 11.2, 0.4), (-11, 13.4, 12.2, 0.2), (-16, 11.8, 12.0, -0.3), (-20, 8.5, 9.0, 0),
                    (-22.5, 3.5, 3.0, 0)], "rock", root, 3)
    rng = random.Random(11)
    spots = []
    for s in (-1, 1):
        for k in range(7):
            t = k / 6
            spots.append((s * (9.3 + 4.6 * t + rng.uniform(-0.6, 0.8)), 4.2 * (1 - t) + rng.uniform(-0.6, 0.4), 0.4 + 8.2 * t + rng.uniform(-1.2, 0.4), rng.uniform(1.3, 2.4)))
        for k in range(5):
            spots.append((s * rng.uniform(3.5, 11.5), rng.uniform(7.2, 9.6), rng.uniform(-5.5, -1.8), rng.uniform(1.0, 2.1)))
        for k in range(4):
            spots.append((s * rng.uniform(12.5, 15.0), rng.uniform(-0.2, 2.0), rng.uniform(-10, -1), rng.uniform(1.6, 2.8)))
    for k in range(3):
        spots.append((rng.uniform(-3, 3), rng.uniform(8.6, 10.2), rng.uniform(-7, -3), rng.uniform(1.1, 1.8)))
    for i, (x, y, z, r) in enumerate(spots):
        bm = bmesh.new()
        pts = []
        for k in range(16):
            d = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))).normalized()
            pts.append((x + d.x * r * rng.uniform(0.8, 1.15), y + d.y * r * 0.75, z + d.z * r * rng.uniform(0.75, 1.1)))
        bm.free()
        solid("Rock%d" % i, pts, "rock", root, 20.0)


def build_yard(root):
    box("Yard", (-8.0, DEEP, 0.0), (8.0, 0.0, 11.5), "concrete", root)
    for s in (-1, 1):   # tel kafes koruma duvarları (hesco): sahanın iki yanında
        for k in range(5):
            h = 1.5 if k < 4 else 1.2
            cbox("Hesco%d_%d" % (s + 1, k), (s * 7.3, h / 2, 3.6 + k * 1.6), (1.15, h, 1.5), "hesco", root)
            cbox("HescoFill%d_%d" % (s + 1, k), (s * 7.3, h + 0.04, 3.6 + k * 1.6), (1.0, 0.16, 1.35), "earth", root)
    # Nöbetçi kulübesi (sağ ön)
    hx, hz = 5.4, 9.8
    box("HutBody", (hx - 1.0, 0, hz - 1.0), (hx + 1.0, 2.3, hz + 1.0), "plaster", root)
    box("HutRoof", (hx - 1.25, 2.3, hz - 1.25), (hx + 1.25, 2.46, hz + 1.25), "steel", root)
    for k, (cx, cz, sx, sz) in enumerate(((hx - 1.01, hz, 0.03, 1.2), (hx, hz + 1.01, 1.2, 0.03), (hx, hz - 1.01, 1.0, 0.03))):
        cbox("HutGlass%d" % k, (cx, 1.55, cz), (sx, 0.75, sz), "glass", root)
    marker("HutAxis", (hx, 0, hz), root)
    # Yol bariyeri: kırmızı beyaz kol
    cbox("GatePost", (3.6, 0.55, 10.9), (0.3, 1.1, 0.3), "steel", root)
    for k in range(7):
        x0 = 3.5 - k * 1.0
        box("GateArm%d" % k, (x0 - 1.0, 0.95, 10.85), (x0, 1.07, 10.95), "red" if k % 2 else "white", root)
    # Sandık yığınları (sol) ve palet
    rng = random.Random(5)
    for a in range(3):
        for b in range(2):
            px, pz = -5.7 + b * 1.35, 3.4 + a * 1.7
            box("CratePallet%d%d" % (a, b), (px - 0.6, 0, pz - 0.6), (px + 0.6, 0.15, pz + 0.6), "wood", root)
            for lev in range(rng.choice((2, 3))):
                for s in (-1, 1):
                    cbox("CrateBox%d%d%d%d" % (a, b, lev, s + 1), (px + s * 0.28, 0.33 + lev * 0.36, pz), (0.5, 0.33, 1.1), "crate", root)
    marker("CrateAxis", (-5.0, 0, 5.0), root)


def build_net(root):
    """Kamuflaj ağı: direklerin arasında sarkan, kenarı düzensiz kumaş; ağzı ve sahanın yarısını yukarıdan örter."""
    rng = random.Random(9)
    nx, nz = 14, 9
    x0, x1, z0, z1 = -7.6, 7.6, 1.2, 8.2
    bm = bmesh.new()
    grid = []
    for i in range(nx + 1):
        row = []
        for j in range(nz + 1):
            u, v = i / nx, j / nz
            top = 6.4 - 2.0 * v
            sag = 0.55 * math.sin(math.pi * ((u * 3) % 1.0)) + 0.35 * math.sin(math.pi * ((v * 2) % 1.0))
            edge = rng.uniform(-0.35, 0.35) if i in (0, nx) or j in (0, nz) else 0.0
            row.append(bm.verts.new(to_blender((x0 + (x1 - x0) * u + edge, top - sag + rng.uniform(-0.08, 0.08), z0 + (z1 - z0) * v + edge))))
        grid.append(row)
    for i in range(nx):
        for j in range(nz):
            if rng.random() < 0.1:   # ağdaki yırtık ve boşluklar
                continue
            bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
    finish("NetCloth", bm, "net", root, 80.0)
    for i, u in enumerate((0.0, 1 / 3, 2 / 3, 1.0)):
        for j, v in enumerate((0.5, 1.0)):
            x, z, y = x0 + (x1 - x0) * u, z0 + (z1 - z0) * v, 6.4 - 2.0 * v
            if abs(x) < HALF and j == 0:
                continue
            cylinder("NetPole%d%d" % (i, j), (x, -0.2, z), (x, y + 0.1, z), 0.05, "steel", root, sides=8)
    marker("NetAxis", (0, 0, 5.0), root)


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    root = empty("Tunnel")
    marker("TunnelOrigin", (0, 0, 0), root)
    build_headwall(root)
    build_doors(root)
    build_cover(root)
    build_yard(root)
    build_net(root)
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("TUNNEL parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


main()
