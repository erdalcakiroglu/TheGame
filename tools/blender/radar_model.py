"""Radar istasyonu (sabit yer hedefi "radar", 2.0 YER-3) görünüm modelini kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/radar_model.py -- assets/models/ground/radar.glb

Ölçüler metredir ve oyundaki beton zemine sığar (görsel boyut 30 → zemin ~24 x 20,4 m; zeminin üstü y = PAD).
Koordinatlar Godot düzenindedir (x sağ, y yukarı, +z ön). Gerçek sabit hava gözetleme radar mevzilerindeki gibi:
- dört ayaklı çelik kafes kule (çapraz bağlar, ızgara platform, korkuluk, iç merdiven), tepede döner kaide;
- dönen arama anteni ("Dish"): yatayda ve dikeyde eğri, kırpılmış paraboloit yansıtıcı, arka kafes, önde besleme
  boynuzu ve kolları, üstte IFF (dost-düşman tanıma) anten dizisi;
- harekât binası (sıvalı, düz çatı, korkuluk duvarı; çatıda küçük radom), verici kabini, jeneratör ve yakıt tankı;
- binadan kuleye ayaklı kablo kanalı, zemin kenarında tel örgü çit (direkler, teller, dikenli tel kolları).

Gruplar (oyunda hasar sırası, target_models.gd › RADAR_PARTS): Gen, Fuel (1), Radome, Shelter (2), Dish, Ops (3),
Tower (4). Grup dışındaki parçalar (kablo kanalı, çit, kule temelleri) sabittir. "Dish" oyunda kendi dikey ekseni
(DishAxis) çevresinde döner.
"""
import math
import os
import sys

import bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402
from structure_kit import solid, box, cbox, slab, bar, ladder  # noqa: E402

from mathutils import Vector  # noqa: E402

PAD = 0.32   # beton zeminin üstü (oyunda 0,75 birim)
HALF = (12.0, 10.2)   # zeminin yarı boyları

# Kule: merkez, taban ve tepe yarı genişliği, platform yüksekliği, bölme sayısı.
TOWER = (4.0, -1.0)
TOWER_W = (2.4, 1.4)
TOWER_H = 12.0
TOWER_BAYS = 6
# Anten: yansıtıcı genişliği, yüksekliği, yatay ve dikey eğrilik derinliği.
REFLECTOR = (9.0, 3.6, 1.0, 0.45)
# Harekât binası (x0, x1, z0, z1) ve yüksekliği.
OPS = (-11.0, -3.0, 2.0, 8.6)
OPS_H = 3.4

COLORS = {
    "concrete": (0.56, 0.55, 0.52, 1.0),
    "plaster": (0.6, 0.57, 0.5, 1.0),
    "steel": (0.32, 0.34, 0.33, 1.0),
    "reflector": (0.66, 0.68, 0.66, 1.0),
    "door": (0.27, 0.31, 0.2, 1.0),
    "glass": (0.1, 0.13, 0.15, 1.0),
    "white": (0.8, 0.8, 0.78, 1.0),
    "olive": (0.29, 0.33, 0.21, 1.0),
    "sheet_x": (0.58, 0.6, 0.56, 1.0),
    "dark": (0.06, 0.06, 0.06, 1.0),
    "lamp": (0.85, 0.85, 0.8, 1.0),
    "red": (0.6, 0.1, 0.08, 1.0),
}
model_kit.COLORS.update(COLORS)
model_kit.AO_DISTANCE = 2.5


def _leg(k, y):
    """Kule ayağı k (0..3) üzerinde, zeminden y yüksekliğindeki nokta."""
    w = TOWER_W[0] + (TOWER_W[1] - TOWER_W[0]) * y / TOWER_H
    sx, sz = (-1, -1, 1, 1)[k], (-1, 1, 1, -1)[k]
    return Vector((TOWER[0] + sx * w, PAD + y, TOWER[1] + sz * w))


def build_tower(root):
    for k in range(4):   # ayak temelleri (sabit)
        p = _leg(k, 0)
        cbox("Footing%d" % k, (p.x, PAD + 0.2, p.z), (0.9, 0.5, 0.9), "concrete", root)
    for k in range(4):
        bar("TowerLeg%d" % k, _leg(k, 0) + Vector((0, 0.45, 0)), _leg(k, TOWER_H), 0.09, "steel", root)
    bay = TOWER_H / TOWER_BAYS
    for i in range(TOWER_BAYS):
        y0, y1 = i * bay + (0.45 if i == 0 else 0.0), (i + 1) * bay
        for k in range(4):
            n = (k + 1) % 4
            bar("TowerRung%d_%d" % (i, k), _leg(k, y1), _leg(n, y1), 0.04, "steel", root)
            bar("TowerBraceA%d_%d" % (i, k), _leg(k, y0), _leg(n, y1), 0.03, "steel", root)
            bar("TowerBraceB%d_%d" % (i, k), _leg(n, y0), _leg(k, y1), 0.03, "steel", root)
    top = PAD + TOWER_H
    cx, cz = TOWER
    half = TOWER_W[1] + 0.5
    box("TowerDeck", (cx - half, top, cz - half), (cx + half, top + 0.15, cz + half), "steel", root)
    for k, (a, b) in enumerate((((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1)))):
        pa = Vector((cx + a[0] * half, top + 0.15, cz + a[1] * half))
        pb = Vector((cx + b[0] * half, top + 0.15, cz + b[1] * half))
        for i in range(3):
            p = pa + (pb - pa) * (i / 3)
            bar("TowerRailPost%d_%d" % (k, i), p, p + Vector((0, 1.05, 0)), 0.025, "steel", root)
        for h in (0.5, 1.05):
            bar("TowerRail%d_%d" % (k, int(h * 10)), pa + Vector((0, h, 0)), pb + Vector((0, h, 0)), 0.025, "steel", root)
        cbox("TowerToe%d" % k, (pa + pb) / 2 + Vector((0, 0.08, 0)), (abs(pb.x - pa.x) + 0.04, 0.15, abs(pb.z - pa.z) + 0.04),
             "steel", root)
    ladder("TowerLadder", (cx + 0.5, PAD + 0.1, cz + 0.9), (cx + 0.5, top + 1.0, cz + 0.9), 0.5, 0.3, "steel", root, normal=(0, 0, 1))
    # Döner kaide (sabit kısım): kaide gövdesi, dişli kutusu, kablo dönüş kutusu
    cylinder("TowerPedestal", (cx, top + 0.15, cz), (cx, top + 1.0, cz), 0.75, "steel", root, sides=20)
    cbox("TowerGearbox", (cx + 0.9, top + 0.55, cz), (0.6, 0.7, 0.5), "steel", root)
    cbox("TowerJunction", (cx - 0.8, top + 0.45, cz + 0.6), (0.5, 0.5, 0.3), "steel", root)
    cylinder("TowerBeacon", (cx - half + 0.1, top + 1.05, cz - half + 0.1), (cx - half + 0.1, top + 1.3, cz - half + 0.1), 0.08, "red",
             root, sides=10)
    marker("TowerAxis", (cx, PAD, cz), root)


def _reflector_point(u, v):
    """Yansıtıcı ön yüzü: u -1..1 yatay, v 0..1 dikey; içbükey yüz -z'ye bakar (merkez en arkada)."""
    w, h, dh, dv = REFLECTOR
    x = u * w / 2
    y = v * h
    z = -dh * u * u - dv * (2 * v - 1) ** 2 + 0.35 * v   # hafif geriye yatık
    return Vector((x, y, z))


def build_reflector(name, origin, mat, root, nu=14, nv=5, thick=0.08):
    bm = bmesh.new()
    front = [[bm.verts.new(to_blender(origin + _reflector_point(-1 + 2 * i / nu, j / nv))) for j in range(nv + 1)] for i in range(nu + 1)]
    back = [[bm.verts.new(to_blender(origin + _reflector_point(-1 + 2 * i / nu, j / nv) + Vector((0, 0, thick))))
             for j in range(nv + 1)] for i in range(nu + 1)]
    for i in range(nu):
        for j in range(nv):
            bm.faces.new((front[i][j], front[i + 1][j], front[i + 1][j + 1], front[i][j + 1]))
            bm.faces.new((back[i][j + 1], back[i + 1][j + 1], back[i + 1][j], back[i][j]))
    for i in range(nu):   # alt ve üst kenar
        bm.faces.new((front[i + 1][0], front[i][0], back[i][0], back[i + 1][0]))
        bm.faces.new((front[i][nv], front[i + 1][nv], back[i + 1][nv], back[i][nv]))
    for j in range(nv):   # yan kenarlar
        bm.faces.new((front[0][j + 1], front[0][j], back[0][j], back[0][j + 1]))
        bm.faces.new((front[nu][j], front[nu][j + 1], back[nu][j + 1], back[nu][j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return finish(name, bm, mat, root, 50.0, recalc=False)


def build_dish(root):
    cx, cz = TOWER
    hub = Vector((cx, PAD + TOWER_H + 1.0, cz))
    cylinder("DishTurntable", hub, hub + Vector((0, 0.35, 0)), 0.8, "steel", root, sides=20)
    cbox("DishYoke", hub + Vector((0, 0.75, 0.4)), (1.4, 0.8, 1.0), "steel", root)
    w, h, dh, dv = REFLECTOR
    origin = hub + Vector((0, 0.6, 1.1))
    build_reflector("DishReflector", origin, "reflector", root)
    # Arka kafes: göbekten yansıtıcının arkasına
    back = lambda u, v: origin + _reflector_point(u, v) + Vector((0, 0, 0.22))   # yansıtıcının arkasında, sac içine girmez
    spine = hub + Vector((0, 1.0, 0.9))
    for k, (u, v) in enumerate(((-0.95, 0.5), (0.95, 0.5), (-0.5, 0.1), (0.5, 0.1), (-0.5, 0.9), (0.5, 0.9), (0, 0.0), (0, 1.0))):
        bar("DishTruss%d" % k, spine, back(u, v), 0.04, "steel", root)
    for k, v in enumerate((0.15, 0.85)):
        pts = [back(-1 + 2 * i / 6, v) for i in range(7)]
        for i in range(6):
            bar("DishRib%d_%d" % (k, i), pts[i], pts[i + 1], 0.035, "steel", root)
    # Besleme boynuzu: yansıtıcının altından öne uzanan kolların ucunda, odakta
    feed = origin + Vector((0, 0.55, -2.6))
    cbox("DishFeed", feed, (0.7, 0.55, 0.6), "steel", root)
    solid("DishHorn", [feed + Vector((sx * 0.35, sy * 0.28, -0.3)) for sx in (-1, 1) for sy in (-1, 1)]
          + [feed + Vector((sx * 0.6, sy * 0.45, -0.75)) for sx in (-1, 1) for sy in (-1, 1)], "steel", root)
    for k, u in enumerate((-0.35, 0.35)):
        bar("DishFeedArm%d" % k, origin + _reflector_point(u, 0.0) + Vector((0, 0.02, 0)), feed + Vector((u * 0.6, -0.2, 0.25)), 0.05, "steel", root)
    bar("DishFeedStay", hub + Vector((0, 0.5, -0.3)), feed + Vector((0, -0.25, 0.2)), 0.05, "steel", root)
    # IFF dizisi: yansıtıcının üstünde uzun ince anten ve dipol çubukları
    top = origin + _reflector_point(0, 1.0)
    iff = top + Vector((0, 0.55, -0.15))
    for k, u in enumerate((-0.6, 0.0, 0.6)):
        p = origin + _reflector_point(u, 1.0)
        bar("DishIffPost%d" % k, p, Vector((p.x, iff.y - 0.2, iff.z)), 0.03, "steel", root)
    cbox("DishIff", iff, (7.2, 0.4, 0.22), "white", root)
    for i in range(12):
        x = -3.3 + i * 0.6
        cbox("DishIffEl%d" % i, iff + Vector((x, 0, -0.17)), (0.06, 0.34, 0.12), "dark", root)
    marker("DishAxis", hub, root)


def build_ops(root):
    x0, x1, z0, z1 = OPS
    top = PAD + OPS_H
    box("OpsWalls", (x0, PAD - 0.2, z0), (x1, top, z1), "plaster", root)
    box("OpsPlinth", (x0 - 0.05, PAD - 0.2, z0 - 0.05), (x1 + 0.05, PAD + 0.4, z1 + 0.05), "concrete", root)
    box("OpsRoof", (x0 - 0.15, top, z0 - 0.15), (x1 + 0.15, top + 0.25, z1 + 0.15), "concrete", root)
    t, hp = 0.18, 0.5
    for name, lo, hi in (("N", (x0 - 0.15, z0 - 0.15), (x1 + 0.15, z0 - 0.15 + t)), ("S", (x0 - 0.15, z1 + 0.15 - t), (x1 + 0.15, z1 + 0.15)),
                         ("W", (x0 - 0.15, z0 - 0.15), (x0 - 0.15 + t, z1 + 0.15)), ("E", (x1 + 0.15 - t, z0 - 0.15), (x1 + 0.15, z1 + 0.15))):
        box("OpsParapet" + name, (lo[0], top + 0.25, lo[1]), (hi[0], top + 0.25 + hp, hi[1]), "concrete", root)
    cbox("OpsDoor", (-4.6, PAD + 1.05, z1 + 0.03), (1.0, 2.1, 0.06), "door", root)
    cbox("OpsDoorHood", (-4.6, PAD + 2.4, z1 + 0.4), (1.6, 0.1, 0.8), "concrete", root)
    for i, x in enumerate((-9.6, -7.8, -6.2)):
        cbox("OpsWindowS%d" % i, (x, PAD + 1.9, z1 + 0.02), (1.1, 0.9, 0.06), "glass", root)
        cbox("OpsSillS%d" % i, (x, PAD + 1.42, z1 + 0.08), (1.25, 0.06, 0.16), "concrete", root)
    for i, z in enumerate((3.6, 6.8)):
        cbox("OpsWindowW%d" % i, (x0 - 0.02, PAD + 1.9, z), (0.06, 0.9, 1.1), "glass", root)
    for i, x in enumerate((-9.0, -6.6)):   # duvar tipi klimalar (kuzey yüzü)
        cbox("OpsAC%d" % i, (x, PAD + 0.6, z0 - 0.45), (1.0, 0.75, 0.4), "white", root)
        cylinder("OpsACFan%d" % i, (x, PAD + 0.6, z0 - 0.66), (x, PAD + 0.6, z0 - 0.68), 0.28, "dark", root, sides=14)
    cbox("OpsCableBox", (x1 + 0.12, PAD + 1.3, 4.5), (0.2, 0.8, 0.6), "steel", root)
    for i, z in enumerate((3.2, 7.4)):   # çatı havalandırması
        cbox("OpsVent%d" % i, (-4.0, top + 0.6, z), (0.6, 0.5, 0.6), "steel", root)
    marker("OpsAxis", ((x0 + x1) / 2, PAD, (z0 + z1) / 2), root)


def build_radome(root):
    """Binanın çatısında silindir kaide üstünde küçük radom (uydu/yükseklik bulucu anteni)."""
    c = Vector((-8.4, PAD + OPS_H + 0.25, 4.6))
    cylinder("RadomeDrum", c, c + Vector((0, 0.9, 0)), 1.35, "white", root, sides=28)
    cylinder("RadomeRing", c + Vector((0, 0.88, 0)), c + Vector((0, 0.98, 0)), 1.42, "steel", root, sides=28)
    rings = []
    for i in range(9):
        a = math.pi / 2 * i / 8
        r, y = 1.35 * math.cos(a), 1.35 * math.sin(a)
        rings.append([c + Vector((math.cos(2 * math.pi * j / 28) * max(r, 0.02), 0.98 + y, math.sin(2 * math.pi * j / 28) * max(r, 0.02)))
                      for j in range(28)])
    loft("RadomeDome", rings, "white", root, sharp_deg=70.0)
    marker("RadomeAxis", c, root)


def build_shelter(root):
    """Verici kabini: kuleye yakın sac kaplı kabin, klima, kapı."""
    c = Vector((8.6, PAD, 5.8))
    L, H, W = 4.0, 2.6, 2.6
    box("ShelterBase", c + Vector((-L / 2 - 0.1, -0.1, -W / 2 - 0.1)), c + Vector((L / 2 + 0.1, 0.12, W / 2 + 0.1)), "concrete", root)
    cbox("ShelterBox", c + Vector((0, 0.12 + H / 2, 0)), (L, H, W), "sheet_x", root)
    cbox("ShelterRoof", c + Vector((0, 0.12 + H + 0.05, 0)), (L + 0.2, 0.1, W + 0.2), "steel", root)
    cbox("ShelterDoor", c + Vector((-0.8, 0.12 + 1.0, W / 2 + 0.03)), (0.9, 2.0, 0.06), "door", root)
    cbox("ShelterAC", c + Vector((L / 2 + 0.25, 0.12 + 1.5, 0)), (0.5, 0.9, 1.1), "white", root)
    cbox("ShelterACGrille", c + Vector((L / 2 + 0.51, 0.12 + 1.5, 0)), (0.02, 0.6, 0.8), "dark", root)
    cbox("ShelterWaveguide", c + Vector((-L / 2 - 0.1, 0.12 + 2.2, -0.6)), (0.2, 0.3, 0.3), "steel", root)
    marker("ShelterAxis", c, root)


def build_gen(root):
    c = Vector((-8.5, PAD, -6.4))
    L, H, W = 3.4, 1.9, 1.5
    cbox("GenSkid", c + Vector((0, 0.08, 0)), (L + 0.2, 0.16, W + 0.1), "steel", root)
    cbox("GenBox", c + Vector((0, 0.16 + H / 2, 0)), (L, H, W), "olive", root)
    for s in (-1, 1):
        cbox("GenLouvre%d" % (s + 1), c + Vector((s * (L / 2 + 0.02), 0.16 + 1.0, 0)), (0.04, 1.1, 1.0), "dark", root)
    for i, x in enumerate((-0.8, 0.6)):
        cbox("GenPanel%d" % i, c + Vector((x, 0.16 + 1.0, W / 2 + 0.02)), (1.1, 1.4, 0.04), "olive", root)
    p = c + Vector((1.0, 0.16 + H, -0.3))
    cylinder("GenExhaust", p, p + Vector((0, 0.9, 0)), 0.08, "steel", root, sides=10)
    cbox("GenExhaustCap", p + Vector((0, 0.95, 0.05)), (0.22, 0.04, 0.26), "steel", root)
    marker("GenAxis", c, root)


def build_fuel(root):
    t = Vector((-4.2, PAD, -7.6))
    for x in (-0.8, 0.8):
        cbox("FuelSaddle%d" % int(x > 0), t + Vector((x, 0.25, 0)), (0.2, 0.5, 1.0), "steel", root)
    cylinder("FuelTank", t + Vector((-1.3, 0.85, 0)), t + Vector((1.3, 0.85, 0)), 0.55, "olive", root, sides=24)
    cylinder("FuelCap", t + Vector((0.6, 1.38, 0)), t + Vector((0.6, 1.52, 0)), 0.14, "steel", root, sides=10)
    tube("FuelLine", [(t + Vector((-1.3, 0.5, 0.2)), 0.03), (Vector((-6.8, PAD + 0.3, -6.4)), 0.03)], "dark", root, sides=6)
    marker("FuelAxis", t, root)


def build_cable_tray(root):
    """Binadan kuleye ayaklı kablo kanalı (sabit)."""
    path = [Vector((-2.85, 0, 4.5)), Vector((2.6, 0, 4.5)), Vector((2.6, 0, 1.6))]
    y = PAD + 0.9
    for k in range(len(path) - 1):
        a, b = path[k], path[k + 1]
        lo = Vector((min(a.x, b.x) - 0.2, y, min(a.z, b.z) - 0.2))
        hi = Vector((max(a.x, b.x) + 0.2, y + 0.12, max(a.z, b.z) + 0.2))
        box("CableTray%d" % k, lo, hi, "steel", root)
        n = max(1, int((b - a).length / 1.5))
        for i in range(n + 1):
            p = a + (b - a) * (i / n)
            bar("CablePost%d_%d" % (k, i), Vector((p.x, PAD, p.z)), Vector((p.x, y, p.z)), 0.04, "steel", root)


def build_fence(root):
    """Zemin kenarında tel örgü çit: direkler, gerili teller, üstte dışa eğik dikenli tel kolları; güneyde kapı boşluğu."""
    hx, hz = HALF[0] - 0.4, HALF[1] - 0.4
    corners = [(-hx, -hz), (hx, -hz), (hx, hz), (2.0, hz), (-2.0, hz), (-hx, hz), (-hx, -hz)]
    runs = [(0, 1), (1, 2), (2, 3), (4, 5), (5, 6)]
    for k, (ia, ib) in enumerate(runs):
        a = Vector((corners[ia][0], PAD, corners[ia][1]))
        b = Vector((corners[ib][0], PAD, corners[ib][1]))
        run = b - a
        out = Vector((run.z, 0, -run.x)).normalized()
        if out.dot(Vector((a.x + b.x, 0, a.z + b.z))) < 0:
            out = -out
        n = max(1, int(run.length / 2.5))
        for i in range(n + 1):
            p = a + run * (i / n)
            cylinder("FencePost%d_%d" % (k, i), p, p + Vector((0, 2.0, 0)), 0.04, "steel", root, sides=6)
            bar("FenceArm%d_%d" % (k, i), p + Vector((0, 2.0, 0)), p + Vector((0, 2.4, 0)) + out * 0.35, 0.02, "steel", root)
        for h in (0.1, 0.7, 1.35, 1.95):
            bar("FenceWire%d_%d" % (k, int(h * 100)), a + Vector((0, h, 0)), b + Vector((0, h, 0)), 0.012, "steel", root)
        for j, (h, o) in enumerate(((2.13, 0.12), (2.26, 0.23), (2.39, 0.34))):
            bar("FenceBarb%d_%d" % (k, j), a + Vector((0, h, 0)) + out * o, b + Vector((0, h, 0)) + out * o, 0.012, "steel", root)


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    root = empty("Radar")
    marker("RadarOrigin", (0, 0, 0), root)
    build_tower(root)
    build_dish(root)
    build_ops(root)
    build_radome(root)
    build_shelter(root)
    build_gen(root)
    build_fuel(root)
    build_cable_tray(root)
    build_fence(root)
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("RADAR parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


main()
