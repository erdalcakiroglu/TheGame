"""İleri havaalanı (sabit yer hedefi "airfield", 2.0 YER-3) görünüm modelini kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/airfield_model.py -- assets/models/ground/airfield.glb

Ölçüler metredir ve oyundaki beton zemine sığar (görsel boyut 60 → zemin ~48 x 40,8 m; zeminin üstü y = PAD).
Koordinatlar Godot düzenindedir (x sağ, y yukarı, +z ön). Gerçek askeri hava üslerindeki gibi:
- zemini boydan boya geçen pist kesiti (asfalt; kenar çizgileri, kesikli orta çizgi, kenar ışıkları);
- pistin kenarında beton apron, uçaklara giden sarı taksi çizgileri; burunları piste dönük üç savaş uçağı
  (tek motorlu genel bir avcı: kabarcık kanopi, karın hava alığı, yamuk kanat, kanat ucu füzeleri, gövde altı tankı);
- korunaklı uçak sığınağı (HAS: beton kemer, önde sürgülü çelik kapılar ve rayları, arkada egzoz saptırıcı);
- kontrol kulesi (beton gövde, camlı kabin, dış merdiven, anten), rüzgâr tulumu;
- set duvarı içinde iki dik yakıt tankı;
- pistte hasarla beliren krater izleri (yanık ortası, kalkmış asfalt parçaları, saçılan moloz).

Gruplar (oyunda hasar sırası, target_models.gd › AIRFIELD_PARTS): Jet1, Crater1 (1), Tower, Jet2, TankA, Crater2 (2),
Jet3, TankB, HasDoor, Crater3 (3), Has (4). Krater grupları yıkılmaz, hasarla görünür ("appear").
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402
from structure_kit import solid, box, cbox, prism_z, bar, ladder  # noqa: E402

from mathutils import Vector, Matrix  # noqa: E402

PAD = 0.32   # beton zeminin üstü
HALF = (24.0, 20.4)

RUNWAY = (-19.5, -7.5)       # pistin z aralığı
RWY_TOP = PAD + 0.06
APRON = (-23.5, 6.5, -7.5, 11.5)
APRON_TOP = PAD + 0.05
JETS = [("Jet1", -18.5), ("Jet2", -8.5), ("Jet3", 1.5)]
JET_Z = 3.0                  # uçak gövde ortası (burun -z)
HAS = (8.0, 23.0, -2.0, 17.0)   # sığınak x0, x1, ön z, arka z
HAS_H = 7.0
TOWER = (-20.0, 15.5)
TANKS = [("TankA", (-11.3, 16.2)), ("TankB", (-6.7, 16.2))]
TANK_R, TANK_H = 1.6, 3.6
CRATERS = [("Crater1", (-12.0, -14.2), 2.3), ("Crater2", (14.0, -11.0), 2.0), ("Crater3", (1.5, -15.8), 2.6)]

COLORS = {
    "concrete": (0.56, 0.55, 0.52, 1.0),
    "asphalt": (0.14, 0.14, 0.15, 1.0),
    "apron": (0.5, 0.49, 0.46, 1.0),
    "marking": (0.85, 0.85, 0.8, 1.0),
    "yellow": (0.8, 0.62, 0.12, 1.0),
    "jet": (0.45, 0.48, 0.5, 1.0),
    "steel": (0.32, 0.34, 0.33, 1.0),
    "door": (0.27, 0.31, 0.2, 1.0),
    "glass": (0.1, 0.13, 0.15, 1.0),
    "tank": (0.7, 0.71, 0.66, 1.0),
    "white": (0.8, 0.8, 0.78, 1.0),
    "plaster": (0.6, 0.57, 0.5, 1.0),
    "rubber": (0.04, 0.04, 0.04, 1.0),
    "dark": (0.06, 0.06, 0.06, 1.0),
    "ash": (0.09, 0.085, 0.08, 1.0),
    "soil": (0.27, 0.23, 0.17, 1.0),
    "pit": (0.025, 0.024, 0.022, 1.0),
    "lamp": (0.85, 0.85, 0.8, 1.0),
    "red": (0.6, 0.1, 0.08, 1.0),
}
model_kit.COLORS.update(COLORS)
model_kit.AO_DISTANCE = 2.5


def chunk(name, centre, size, yaw, tilt, mat, root):
    """Yatık kutu (kalkmış asfalt, moloz): önce x ekseninde tilt, sonra dikeyde yaw."""
    c, h = Vector(centre), Vector(size) / 2
    turn = Matrix.Rotation(yaw, 3, "Y") @ Matrix.Rotation(tilt, 3, "X")
    pts = [c + turn @ Vector((dx, dy, dz)) for dx in (-h.x, h.x) for dy in (-h.y, h.y) for dz in (-h.z, h.z)]
    return solid(name, pts, mat, root)


def build_runway(root):
    z0, z1 = RUNWAY
    x0, x1 = -HALF[0] + 0.2, HALF[0] - 0.2
    box("RunwayDeck", (x0, PAD - 0.05, z0), (x1, RWY_TOP, z1), "asphalt", root)
    for k, z in enumerate((z0 + 0.6, z1 - 0.6)):   # kenar çizgileri
        box("RunwayEdge%d" % k, (x0, RWY_TOP, z - 0.25), (x1, RWY_TOP + 0.01, z + 0.25), "marking", root)
    zm = (z0 + z1) / 2
    x = x0 + 1.0
    i = 0
    while x + 6.0 < x1:   # kesikli orta çizgi (6 m çizgi, 5 m boşluk)
        box("RunwayCentre%d" % i, (x, RWY_TOP, zm - 0.22), (x + 6.0, RWY_TOP + 0.01, zm + 0.22), "marking", root)
        x += 11.0
        i += 1
    for i in range(9):   # güney kenarında pist ışıkları
        p = Vector((x0 + 1.5 + i * 5.6, PAD, z0 - 0.35))
        cylinder("RunwayLightPost%d" % i, p, p + Vector((0, 0.35, 0)), 0.05, "steel", root, sides=6)
        cylinder("RunwayLight%d" % i, p + Vector((0, 0.35, 0)), p + Vector((0, 0.45, 0)), 0.09, "lamp", root, sides=8)


def build_apron(root):
    x0, x1, z0, z1 = APRON
    box("ApronSlab", (x0, PAD - 0.05, z0), (x1, APRON_TOP, z1), "apron", root)
    hx0, hx1, hz0, hz1 = HAS
    box("HasApron", (hx0 - 0.5, PAD - 0.05, RUNWAY[1]), (hx1 + 0.5, APRON_TOP, hz0), "apron", root)
    for name, x in JETS:   # taksi çizgisi: pistten burna, sonunda durma çizgisi
        box("TaxiLine" + name, (x - 0.08, APRON_TOP, z0 + 0.1), (x + 0.08, APRON_TOP + 0.01, JET_Z - 8.3), "yellow", root)
        box("TaxiStop" + name, (x - 1.0, APRON_TOP, JET_Z - 8.45), (x + 1.0, APRON_TOP + 0.01, JET_Z - 8.3), "yellow", root)
    box("TaxiLineHas", ((hx0 + hx1) / 2 - 0.08, APRON_TOP, RUNWAY[1] + 0.1), ((hx0 + hx1) / 2 + 0.08, APRON_TOP + 0.01, hz0 - 0.3),
        "yellow", root)


def build_jet(prefix, cx, root):
    """Genel tek motorlu avcı uçağı: burun -z, iniş takımı üstünde (gövde ekseni y = 2,0)."""
    cy = PAD + 2.0
    z = lambda d: JET_Z + d   # gövde ortasından uzaklık
    rows = [(-7.6, 0.03, 0.03, 0.03), (-7.0, 0.22, 0.22, 0.22), (-6.0, 0.45, 0.45, 0.42), (-4.8, 0.62, 0.66, 0.55),
            (-3.4, 0.72, 0.85, 0.62), (-2.0, 0.82, 0.8, 0.7), (0.0, 0.92, 0.72, 0.75), (2.5, 0.92, 0.7, 0.72),
            (5.0, 0.8, 0.6, 0.6), (6.6, 0.6, 0.52, 0.52), (7.3, 0.52, 0.5, 0.5)]
    loft(prefix + "Body", [superellipse_ring(cx, cy, z(d), hw, top, bottom, n=24) for d, hw, top, bottom in rows], "jet", root)
    cylinder(prefix + "Nozzle", (cx, cy, z(7.25)), (cx, cy, z(7.8)), 0.47, "dark", root, sides=20)
    sphere(prefix + "Canopy", (cx, cy + 0.72, z(-3.3)), 1.0, "glass", root, scale=(0.48, 0.42, 1.55), stacks=10, sides=20)
    # Karın hava alığı
    loft(prefix + "Intake", [superellipse_ring(cx, cy - 0.85, z(d), hw, 0.32, bottom, n=16) for d, hw, bottom in
                             ((-2.6, 0.55, 0.42), (-1.0, 0.6, 0.45), (1.5, 0.5, 0.3), (3.0, 0.3, 0.12))], "jet", root)
    cbox(prefix + "IntakeMouth", (cx, cy - 0.95, z(-2.62)), (0.95, 0.65, 0.04), "dark", root)
    # Kanatlar: yamuk, ince
    for s in (-1, 1):
        root_le, root_te, tip_le, tip_te = z(-1.6), z(3.4), z(2.0), z(3.6)
        yw = cy - 0.05
        pts = []
        for (x, zz, t) in ((cx + s * 0.8, root_le, 0.12), (cx + s * 0.8, root_te, 0.06), (cx + s * 4.75, tip_le, 0.04), (cx + s * 4.75, tip_te, 0.03)):
            pts += [(x, yw - t, zz), (x, yw + t, zz)]
        solid(prefix + "Wing%d" % (s + 1), pts, "jet", root)
        pts = []
        for (x, zz, t) in ((cx + s * 0.6, z(4.8), 0.06), (cx + s * 0.6, z(7.0), 0.04), (cx + s * 2.9, z(6.4), 0.03), (cx + s * 2.9, z(7.3), 0.03)):
            pts += [(x, cy - 0.15 - t, zz), (x, cy - 0.15 + t, zz)]
        solid(prefix + "Tail%d" % (s + 1), pts, "jet", root)
        # Kanat ucu füzesi (beyaz gövde, koyu baş)
        mx = cx + s * 4.85
        cylinder(prefix + "Missile%d" % (s + 1), (mx, yw, z(0.6)), (mx, yw, z(3.6)), 0.065, "white", root, sides=8)
        tube(prefix + "Seeker%d" % (s + 1), [((mx, yw, z(0.25)), 0.01), ((mx, yw, z(0.6)), 0.065)], "dark", root, sides=8)
        cbox(prefix + "MissileFin%d" % (s + 1), (mx, yw, z(3.4)), (0.36, 0.02, 0.3), "white", root)
    # Dikey kuyruk
    pts = []
    for (zz, y) in ((z(3.4), cy + 0.5), (z(7.0), cy + 0.45), (z(5.9), cy + 3.1), (z(7.2), cy + 3.1)):
        pts += [(cx - 0.06, y, zz), (cx + 0.06, y, zz)]
    solid(prefix + "Fin", pts, "jet", root)
    cylinder(prefix + "FinLight", (cx, cy + 3.05, z(7.2)), (cx, cy + 3.05, z(7.35)), 0.05, "white", root, sides=6)
    # Gövde altı yakıt tankı
    tube(prefix + "DropTank", [((cx, cy - 1.45, z(-1.4)), 0.05), ((cx, cy - 1.45, z(-0.8)), 0.3), ((cx, cy - 1.45, z(1.8)), 0.3),
                               ((cx, cy - 1.45, z(2.6)), 0.06)], "jet", root, sides=12)
    cbox(prefix + "DropPylon", (cx, cy - 1.12, z(0.5)), (0.06, 0.4, 1.4), "jet", root)
    # İniş takımı: burun ve iki ana bacak
    gear = [(cx, z(-4.9), 0.3, 0.16), (cx - 1.15, z(1.2), 0.38, 0.22), (cx + 1.15, z(1.2), 0.38, 0.22)]
    for k, (gx, gz, r, w) in enumerate(gear):
        y_top = cy - (0.5 if k == 0 else 0.6)
        cylinder(prefix + "Strut%d" % k, (gx, PAD + r, gz), (gx, y_top, gz), 0.06, "steel", root, sides=8)
        cylinder(prefix + "Wheel%d" % k, (gx - w / 2, PAD + r, gz), (gx + w / 2, PAD + r, gz), r, "rubber", root, sides=16)
    for k, s in enumerate((-1, 1)):   # ana takım kapakları
        cbox(prefix + "GearDoor%d" % k, (cx + s * 0.75, cy - 0.95, z(1.2)), (0.04, 0.6, 1.1), "jet", root)
    marker(prefix + "Axis", (cx, PAD, JET_Z), root)


def build_has(root):
    x0, x1, zf, zb = HAS
    xm, w = (x0 + x1) / 2, (x1 - x0) / 2
    arch = lambda grow: [(xm + math.cos(math.pi * i / 16) * (w + grow), PAD - 0.2 + math.sin(math.pi * i / 16) * (HAS_H + grow))
                         for i in range(17)]
    prism_z("HasShell", zf, zb, arch(0.0), "concrete", root)
    # Ön duvar (kapı çerçevesi) ve kapı üstü kiriş
    prism_z("HasFront", zf - 0.5, zf, arch(0.4), "concrete", root)
    cbox("HasLintel", (xm, PAD + 5.9, zf - 0.75), (w * 2 - 1.0, 0.6, 0.5), "concrete", root)
    for s in (-1, 1):
        cbox("HasJamb%d" % (s + 1), (xm + s * (w - 0.4), PAD + 2.8, zf - 0.75), (0.8, 5.6, 0.5), "concrete", root)
    cbox("HasRail", (xm, PAD + 0.03, zf - 1.3), (w * 2 + 1.0, 0.06, 0.3), "steel", root)   # zeminin içinde kalır
    # Arka egzoz saptırıcı
    cbox("HasExhaust", (xm, PAD + 2.2, zb + 0.6), (4.0, 2.4, 1.2), "concrete", root)
    cbox("HasExhaustPort", (xm, PAD + 2.2, zb + 1.22), (3.0, 1.6, 0.04), "dark", root)
    for k in range(3):   # kabuk üstünde havalandırma
        cbox("HasVent%d" % k, (xm, PAD + HAS_H - 0.1, zf + 4 + k * 5.5), (0.8, 0.5, 0.8), "steel", root)
    marker("HasAxis", (xm, PAD, (zf + zb) / 2), root)
    # İki kanatlı sürgülü çelik kapı (biri hafif açık)
    for k, (dx, dz) in enumerate(((-3.3, -1.3), (3.9, -1.75))):
        cbox("HasDoor%d" % k, (xm + dx, PAD + 2.8, zf + dz), (6.6, 5.5, 0.35), "door", root)
        for j in range(3):
            cbox("HasDoorRib%d_%d" % (k, j), (xm + dx, PAD + 0.9 + j * 1.9, zf + dz - 0.2), (6.6, 0.12, 0.06), "steel", root)
    marker("HasDoorAxis", (xm, PAD, zf - 1.5), root)


def build_tower(root):
    cx, cz = TOWER
    top = PAD + 7.0
    box("TowerBody", (cx - 2.0, PAD - 0.2, cz - 2.0), (cx + 2.0, top, cz + 2.0), "plaster", root)
    for k in range(2):   # kat bantları ve pencereler
        y = PAD + 1.8 + k * 2.6
        cbox("TowerBand%d" % k, (cx, y + 0.95, cz), (4.06, 0.15, 4.06), "concrete", root)
        cbox("TowerWindowF%d" % k, (cx, y, cz - 2.02), (1.4, 0.9, 0.06), "glass", root)
        cbox("TowerWindowE%d" % k, (cx + 2.02, y, cz), (0.06, 0.9, 1.4), "glass", root)
    cbox("TowerDoor", (cx + 0.8, PAD + 1.05, cz + 2.03), (1.0, 2.1, 0.06), "door", root)
    # Camlı kabin: dışa taşan döşeme, dışa eğik camlar, düz çatı
    box("TowerCabFloor", (cx - 2.6, top, cz - 2.6), (cx + 2.6, top + 0.3, cz + 2.6), "concrete", root)
    solid("TowerCabGlass", [(cx + sx * 2.3, top + 0.3, cz + sz * 2.3) for sx in (-1, 1) for sz in (-1, 1)]
          + [(cx + sx * 2.55, top + 2.3, cz + sz * 2.55) for sx in (-1, 1) for sz in (-1, 1)], "glass", root)
    for sx in (-1, 1):
        for sz in (-1, 1):
            bar("TowerMullion%d%d" % (sx + 1, sz + 1), (cx + sx * 2.32, top + 0.3, cz + sz * 2.32), (cx + sx * 2.57, top + 2.3, cz + sz * 2.57),
                0.05, "steel", root)
    box("TowerCabRoof", (cx - 2.8, top + 2.3, cz - 2.8), (cx + 2.8, top + 2.55, cz + 2.8), "concrete", root)
    cylinder("TowerMast", (cx + 1.5, top + 2.55, cz + 1.5), (cx + 1.5, top + 5.0, cz + 1.5), 0.04, "steel", root, sides=6)
    cylinder("TowerBeacon", (cx - 1.5, top + 2.55, cz - 1.5), (cx - 1.5, top + 2.85, cz - 1.5), 0.15, "red", root, sides=10)
    # Dış çelik merdiven (batı yüzü)
    for k, z in enumerate((cz - 1.6, cz + 1.0)):
        p0, p1 = (cx - 2.15, PAD + (0 if k == 0 else 3.5), z), (cx - 2.15, PAD + (3.5 if k == 0 else 7.0), z + (2.6 if k == 0 else -2.6))
        bar("TowerStair%d" % k, Vector(p0) + Vector((-0.6, 0, 0)), Vector(p1) + Vector((-0.6, 0, 0)), 0.06, "steel", root)
        bar("TowerStairOut%d" % k, Vector(p0) + Vector((-1.4, 0, 0)), Vector(p1) + Vector((-1.4, 0, 0)), 0.06, "steel", root)
        bar("TowerStairHand%d" % k, Vector(p0) + Vector((-1.4, 0.95, 0)), Vector(p1) + Vector((-1.4, 0.95, 0)), 0.025, "steel", root)
        for i in range(1, 12):
            t = i / 12
            p = Vector(p0).lerp(Vector(p1), t)
            cbox("TowerTread%d_%d" % (k, i), p + Vector((-1.0, 0, 0)), (0.8, 0.04, 0.24), "steel", root)
    box("TowerLanding", (cx - 3.6, PAD + 3.42, cz + 0.9), (cx - 2.0, PAD + 3.5, cz + 1.9), "steel", root)
    marker("TowerAxis", (cx, PAD, cz), root)


def build_windsock(root):
    foot = Vector((-23.0, PAD, -5.4))
    cylinder("SockPole", foot, foot + Vector((0, 5.0, 0)), 0.06, "steel", root, sides=8)
    ring = foot + Vector((0, 4.9, 0))
    for k in range(4):   # beyaz-kırmızı kuşaklı, rüzgârda yarım şişik tulum (+x yönüne)
        a, b = ring + Vector((0.15 + k * 0.55, -k * 0.12, 0)), ring + Vector((0.15 + (k + 1) * 0.55, -(k + 1) * 0.12, 0))
        tube("Sock%d" % k, [(a, 0.32 - k * 0.05), (b, 0.32 - (k + 1) * 0.05)], "red" if k % 2 == 0 else "white", root, sides=12)


def build_fuel(root):
    bx0, bx1, bz0, bz1 = -13.8, -4.2, 13.4, 19.4
    box("BundFloor", (bx0, PAD - 0.1, bz0), (bx1, PAD + 0.05, bz1), "concrete", root)
    for name, lo, hi in (("N", (bx0, bz0), (bx1, bz0 + 0.25)), ("S", (bx0, bz1 - 0.25), (bx1, bz1)),
                         ("W", (bx0, bz0), (bx0 + 0.25, bz1)), ("E", (bx1 - 0.25, bz0), (bx1, bz1))):
        box("Bund" + name, (lo[0], PAD - 0.2, lo[1]), (hi[0], PAD + 0.9, hi[1]), "concrete", root)
    for prefix, (cx, cz) in TANKS:
        c = Vector((cx, 0, cz))
        top = PAD + 0.2 + TANK_H
        cylinder(prefix + "Shell", c + Vector((0, PAD + 0.05, 0)), c + Vector((0, top, 0)), TANK_R, "tank", root, sides=32)
        tube(prefix + "Roof", [(c + Vector((0, top - 0.02, 0)), TANK_R + 0.04), (c + Vector((0, top + 0.4, 0)), 0.25)], "tank", root, sides=32)
        torus(prefix + "Seam", c + Vector((0, PAD + 0.2 + TANK_H / 2, 0)), (0, 1, 0), TANK_R + 0.005, 0.02, "steel", root, sides=32, tube_sides=6)
        torus(prefix + "Rail", c + Vector((0, top + 0.8, 0)), (0, 1, 0), TANK_R - 0.1, 0.03, "steel", root, sides=32, tube_sides=6)
        ladder(prefix + "Ladder", c + Vector((0, PAD + 0.1, -TANK_R - 0.2)), c + Vector((0, top + 0.8, -TANK_R - 0.2)), 0.45, 0.35,
               "steel", root, normal=(0, 0, -1))
        cylinder(prefix + "Pipe", c + Vector((0, PAD + 0.5, -TANK_R + 0.1)), Vector((cx, PAD + 0.5, bz0 - 0.4)), 0.08, "steel", root, sides=10)
        marker(prefix + "Axis", (cx, PAD, cz), root)


def build_craters(root):
    """Pistte bomba krateri izi: yanık leke, kalkık toprak ve asfalt sırtı, koyu çukur, kalkmış asfalt plakaları, moloz.
    Biçim düzensizdir; sapmalar sabit formüllerden gelir (her kurulumda aynı)."""
    wobble = lambda k, n: math.sin(k * 2.3 + n * 1.7) * 0.5 + math.sin(k * 5.1 + n) * 0.5   # -1..1
    for n, (prefix, (cx, cz), r) in enumerate(CRATERS):
        y = RWY_TOP
        pts = []
        for k in range(14):   # düzensiz yanık lekesi
            a = 2 * math.pi * k / 14
            d = r * 1.3 * (0.85 + 0.2 * wobble(k, n))
            pts += [(cx + math.cos(a) * d, y, cz + math.sin(a) * d), (cx + math.cos(a) * d, y + 0.02, cz + math.sin(a) * d)]
        solid(prefix + "Ash", pts, "ash", root)
        # Sırt: açıya göre yüksekliği ve yarıçapı değişen kalkık toprak halkası (iç yamaç, tepe, dış etek)
        m = 24
        rings = []
        for share, lift in ((0.5, -0.03), (0.64, 0.75), (0.8, 1.0), (0.96, 0.55), (1.18, -0.02)):
            ring = []
            for k in range(m):
                a = 2 * math.pi * k / m
                rr = r * share * (1.0 + 0.12 * wobble(k, n))
                h = (0.18 + 0.2 * (0.5 + 0.5 * wobble(k + 11, n))) * r / 2.3
                ring.append(Vector((cx + math.cos(a) * rr, y + (lift * h if lift > 0 else lift), cz + math.sin(a) * rr)))
            rings.append(ring)
        loft(prefix + "Rim", rings, "soil", root, caps=(False, False), sharp_deg=70.0)
        pts = []
        for k in range(12):   # koyu çukur (sırtın iç yamacının dibi)
            a = 2 * math.pi * k / 12
            d = r * 0.56 * (1.0 + 0.1 * wobble(k, n))
            pts += [(cx + math.cos(a) * d, y, cz + math.sin(a) * d), (cx + math.cos(a) * d, y + 0.04, cz + math.sin(a) * d)]
        solid(prefix + "Pit", pts, "pit", root)
        for k in range(6):   # kalkmış asfalt plakaları: sırtın üstünde, dışa eğik, düzensiz
            a = 2 * math.pi * (k + 0.35 * wobble(k, n)) / 6 + n
            d = r * (0.82 + 0.16 * wobble(k + 3, n))
            size = (0.6 + 0.5 * (0.5 + 0.5 * wobble(k + 1, n)), 0.16, 0.6 + 0.6 * (0.5 + 0.5 * wobble(k + 5, n)))
            chunk("%sLip%d" % (prefix, k), (cx + math.cos(a) * d, y + 0.16, cz + math.sin(a) * d), size,
                  math.atan2(math.cos(a), math.sin(a)) + 0.4 * wobble(k + 2, n), -0.25 - 0.3 * (0.5 + 0.5 * wobble(k + 4, n)), "asphalt", root)
        for k in range(10):   # saçılan moloz
            a = 2 * math.pi * (k * 0.61 + 0.2 * n)
            d = r * (1.4 + 1.0 * (0.5 + 0.5 * wobble(k + 7, n)))
            size = (0.3 + 0.3 * (0.5 + 0.5 * wobble(k, n + 2)), 0.14, 0.25 + 0.3 * (0.5 + 0.5 * wobble(k + 9, n)))
            chunk("%sDebris%d" % (prefix, k), (cx + math.cos(a) * d, y + 0.06, cz + math.sin(a) * d), size, a * 1.7, 0.25 * wobble(k, n),
                  "asphalt" if k % 2 else "soil", root)
        marker(prefix + "Axis", (cx, PAD, cz), root)


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    root = empty("Airfield")
    marker("AirfieldOrigin", (0, 0, 0), root)
    build_runway(root)
    build_apron(root)
    for prefix, x in JETS:
        build_jet(prefix, x, root)
    build_has(root)
    build_tower(root)
    build_windsock(root)
    build_fuel(root)
    build_craters(root)
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("AIRFIELD parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


main()
