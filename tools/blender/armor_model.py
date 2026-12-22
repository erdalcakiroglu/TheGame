"""Kara birlikleri (2.0 ARAZİ-1) görünüm modelini kurar ve .glb olarak kaydeder: tank, obüs, toprak siper.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/armor_model.py -- assets/models/ground/armor.glb

Tanklar gerçek tiplerin ölçü ve biçimine göre kurulur (kullanıcı kararı, 22 Aralık 2026); obüs ve siper genel tiptir.
İşaret ve yazı yoktur. Koordinatlar Godot düzenindedir (x sağ, y yukarı, burun -z, metre); palet altı y = 0. Palet ve
tekerler korkut_model.py'den ölçüleri değiştirilerek kullanılır. Modeller tek dosyadadır, AO pişirmesinde birbirini
gölgelemesin diye x boyunca aralıklı kurulur; her birinin yeri "<ad>Origin" noktasıdır:
- "TankM60": M60A3 (gövde 6,95 m). Yüksek döküm gövde, eteksiz altı teker, iğne burunlu yuvarlak kule, iri kubbe, 105 mm.
- "TankLeopard": Leopard 2A4 (7,72 m). Alçak gövde, önü kalın etekler, iki yuvarlak fan, dik yüzlü kutu kule, 120 mm.
- "TankAbrams": M1A2 Abrams (7,93 m). Çok alçak geniş gövde, boydan boya etek, eğik yanaklı geniş kule, uzun sepet, 120 mm.
- "Howitzer": paletli kundağı motorlu 155 mm obüs; iri köşeli arka kule, uzun namlu ve çift bölmeli namlu ağzı freni,
  yürüyüş desteği, yan dolaplar, tavanda makineli tüfek.
- "Berm": aracın çevresinde arkası açık, at nalı biçimli toprak siper ve önünde kum torbaları.

Dönen gruplar: "Turret*" (işaretçi TurretRing), "Gun*" (GunTrunnion; namlu modelde yataydır, açısını oyun verir).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402
import korkut_model as kk  # noqa: E402
from structure_kit import solid, box  # noqa: E402

import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

model_kit.COLORS.update({
    "paint": (0.29, 0.31, 0.2, 1.0),
    "dark": (0.06, 0.06, 0.06, 1.0),
    "metal": (0.30, 0.30, 0.28, 1.0),
    "rubber": (0.03, 0.03, 0.03, 1.0),
    "glass": (0.02, 0.05, 0.08, 1.0),
    "grille": (0.10, 0.10, 0.09, 1.0),
    "tarp": (0.36, 0.37, 0.27, 1.0),
    "soil": (0.36, 0.31, 0.22, 1.0),
    "bag": (0.55, 0.5, 0.38, 1.0),
})

P, mirrored = kk.P, kk.mirrored


def sym(points):
    return [p + kk.OFFSET for p in mirrored([Vector(p) for p in points])]


def gear(track_x, track_w, wheels, road_r, sprocket, idler):
    """korkut_model'in palet ölçülerini bu araca göre ayarlar."""
    kk.TRACK_X, kk.TRACK_W, kk.ROAD_WHEELS, kk.ROAD_R = track_x, track_w, wheels, road_r
    kk.SPROCKET, kk.IDLER = sprocket, idler


def turret_marks(ring, trunnion, root):
    marker("TurretRing", P(*ring), root)
    marker("GunTrunnion", P(*trunnion), root)


def machine_gun(name, at, root):
    """Kundaklı makineli tüfek (kule tavanı)."""
    a = P(*at)
    cylinder(name + "Post", a, a + Vector((0, 0.28, 0)), 0.04, "dark", root, sides=8)
    box(name + "Body", a + Vector((-0.06, 0.26, -0.3)), a + Vector((0.06, 0.42, 0.3)), "dark", root)
    cylinder(name + "Tube", a + Vector((0, 0.36, -0.28)), a + Vector((0, 0.38, -1.15)), 0.025, "dark", root, sides=8)
    box(name + "Can", a + Vector((-0.28, 0.24, -0.12)), a + Vector((-0.08, 0.42, 0.14)), "paint", root)


def hatch(name, at, r, root):
    a = P(*at)
    cylinder(name + "Ring", a, a + Vector((0, 0.14, 0)), r, "paint", root, sides=20)
    cylinder(name + "Lid", a + Vector((0, 0.14, 0)), a + Vector((0, 0.19, 0)), r * 0.8, "paint", root, sides=20)
    for k in range(6):
        ang = 2 * math.pi * k / 6
        c = a + Vector((math.cos(ang) * r * 0.98, 0.09, math.sin(ang) * r * 0.98))
        box("%sPeri%d" % (name, k), c - Vector((0.07, 0.04, 0.07)), c + Vector((0.07, 0.04, 0.07)), "glass", root)


def smoke(name, at, side, root, count=4):
    aim = Vector((side * 0.6, 0.5, -0.62)).normalized()
    for k in range(count):
        base = P(*at) + Vector((0, (k % 2) * 0.16, (k // 2) * 0.17))
        cylinder("%s%d" % (name, k), base - aim * 0.05, base + aim * 0.24, 0.055, "dark", root, sides=8)


def antenna(name, at, root, height=2.4):
    foot = P(*at)
    cylinder(name + "Base", foot, foot + Vector((0, 0.18, 0)), 0.05, "dark", root, sides=8)
    cylinder(name, foot, foot + Vector((0, height, 0.15)), 0.014, "dark", root, sides=5)


# --- Tanklar ------------------------------------------------------------------------------------

def gun(root, trun, tip_z, radius, evacuator, bands, shield):
    """Yatay namlu: kalkan (shield: [(z, r), ...]), namlu, duman tahliye şişkinliği (z0, z1, r), kuşaklar, ağız."""
    g = P(*trun)
    tube("GunShield", [(g + Vector((0, 0, z)), r) for z, r in shield], "paint", root, sides=16)
    start = shield[-1][0] + 0.1
    tube("GunBarrel", [(g + Vector((0, 0, start)), radius * 1.12), (g + Vector((0, 0, (start + tip_z) * 0.5)), radius * 1.05),
                       (g + Vector((0, 0, tip_z)), radius)], "paint", root, sides=14)
    z0, z1, r = evacuator
    tube("GunEvacuator", [(g + Vector((0, 0, z0 + 0.12)), radius), (g + Vector((0, 0, z0)), r), (g + Vector((0, 0, z1)), r),
                          (g + Vector((0, 0, z1 - 0.12)), radius)], "paint", root, sides=14)
    for k, z in enumerate(bands):
        cylinder("GunBand%d" % k, g + Vector((0, 0, z)), g + Vector((0, 0, z - 0.06)), radius * 1.2, "dark", root, sides=12)
    cylinder("GunMuzzle", g + Vector((0, 0, tip_z + 0.05)), g + Vector((0, 0, tip_z - 0.12)), radius * 1.1, "dark", root, sides=14)


def lamps(root, x, y, z):
    for side, tag in ((-1, "L"), (1, "R")):
        box("HullLamp" + tag, P(side * x - 0.12, y, z - 0.14), P(side * x + 0.12, y + 0.16, z), "glass", root)
        box("HullLampGuard" + tag, P(side * x - 0.17, y - 0.06, z - 0.06), P(side * x + 0.17, y + 0.22, z + 0.08), "paint", root)


def rack(root, x, y, z0, z1, rows=5):
    """Kule arkası sepet: yatay çubuklar ve içinde branda rulosu."""
    for k in range(rows):
        yy = y + k * 0.13
        box("TurretRack%d" % k, P(-x, yy, z0), P(x, yy + 0.03, z1), "dark", root)
    solid("TurretRoll", sym([(x - 0.25, y + 0.04, z0 + 0.05), (x - 0.25, y + 0.04, z1 - 0.07), (x - 0.3, y + 0.46, z0 + 0.1),
                             (x - 0.3, y + 0.46, z1 - 0.12)]), "tarp", root)


def build_m60(root):
    """M60A3: yüksek döküm gövde, kayık burun, eteksiz altı teker ve üç taşıyıcı makara, iğne burunlu yuvarlak
    döküm kule, sağda iri komutan kubbesi, 105 mm namlu (şişkinlik ortada), kule arkasında sepet."""
    gear(1.44, 0.6, [-2.2, -1.36, -0.52, 0.32, 1.16, 2.0], 0.34, (2.95, 0.72, 0.32), (-3.0, 0.66, 0.3))
    deck = 1.58
    solid("HullUpper", sym([(0.55, 0.92, -3.5), (1.15, 1.0, -3.28), (0.6, 1.32, -3.3), (1.3, 1.38, -2.85), (1.48, 1.28, -2.6),
                            (1.5, deck, -1.85), (1.5, deck, 1.25), (1.5, deck + 0.2, 1.55), (1.5, deck + 0.2, 3.42),
                            (1.5, 1.02, 3.5), (1.5, 1.02, -2.5)]), "paint", root)
    solid("HullLower", sym([(1.06, 0.48, -2.7), (1.06, 0.95, -3.45), (1.06, 1.05, -3.3), (1.06, 1.05, 3.45), (1.06, 0.48, 3.0)]), "paint", root)
    for side, tag in ((-1, "L"), (1, "R")):
        lo, hi = sorted((side * 1.1, side * 1.78))
        box("HullFender" + tag, P(lo, 1.2, -3.25), P(hi, 1.25, 3.45), "paint", root)
        lo, hi = sorted((side * 1.52, side * 1.78))
        box("HullBinA" + tag, P(lo, 1.25, -2.3), P(hi, 1.55, -1.2), "paint", root)
        box("HullBinB" + tag, P(lo, 1.25, -1.1), P(hi, 1.55, 0.0), "paint", root)
        box("HullAirCleaner" + tag, P(lo, 1.25, 0.3), P(hi, 1.68, 1.35), "paint", root)
        for k, z in enumerate((-1.3, 0.0, 1.3)):   # taşıyıcı makaralar
            cylinder("HullRoller%s%d" % (tag, k), P(side * 1.44 - 0.2, 1.02, z), P(side * 1.44 + 0.2, 1.02, z), 0.13, "rubber", root, sides=12)
        box("HullTow" + tag, P(side * 0.6 - 0.08, 0.78, -3.5), P(side * 0.6 + 0.08, 0.92, -3.36), "dark", root)
        box("HullGrilleDoor" + tag, P(side * 0.7 - 0.62, 1.04, 3.5), P(side * 0.7 + 0.62, 1.74, 3.58), "grille", root)
    lamps(root, 1.2, 1.3, -3.05)
    for k in range(9):
        box("HullSlat%d" % k, P(-1.3, deck + 0.2, 1.7 + k * 0.19), P(1.3, deck + 0.23, 1.8 + k * 0.19), "grille", root)
    box("HullHatch", P(-0.32, deck - 0.02, -2.5), P(0.32, deck + 0.06, -1.95), "paint", root)
    for k in range(3):
        box("HullPeriscope%d" % k, P(-0.27 + k * 0.19, deck + 0.02, -2.58), P(-0.14 + k * 0.19, deck + 0.09, -2.5), "glass", root)
    kk.build_running_gear("", root)
    ring = (0.0, deck, -0.5)
    trun = (0.0, deck + 0.62, -2.05)
    turret_marks(ring, trun, root)
    b = deck + 0.04
    cylinder("TurretRingBase", P(0, deck - 0.02, -0.5), P(0, b + 0.12, -0.5), 1.12, "paint", root, sides=28)
    tube("TurretBody", [(P(0, b + 0.58, -2.5), 0.4), (P(0, b + 0.6, -2.0), 0.85), (P(0, b + 0.6, -1.1), 1.28), (P(0, b + 0.6, -0.2), 1.46),
                        (P(0, b + 0.6, 0.7), 1.4), (P(0, b + 0.58, 1.5), 1.12), (P(0, b + 0.55, 2.15), 0.72)], "paint", root, sides=22, squash=0.4)
    top = b + 1.14
    cylinder("TurretCupola", P(0.55, top - 0.12, 0.15), P(0.55, top + 0.38, 0.15), 0.44, "paint", root, sides=18)   # M19 kubbesi
    cylinder("TurretCupolaTop", P(0.55, top + 0.38, 0.15), P(0.55, top + 0.5, 0.15), 0.34, "paint", root, sides=18)
    for k in range(6):
        ang = 2 * math.pi * k / 6
        c = P(0.55, top + 0.26, 0.15) + Vector((math.cos(ang) * 0.43, 0, math.sin(ang) * 0.43))
        box("TurretCupolaGlass%d" % k, c - Vector((0.07, 0.05, 0.07)), c + Vector((0.07, 0.05, 0.07)), "glass", root)
    cylinder("TurretCupolaGun", P(0.55, top + 0.26, -0.2), P(0.55, top + 0.3, -1.35), 0.03, "dark", root, sides=8)
    hatch("TurretHatchB", (-0.6, top - 0.1, 0.25), 0.34, root)
    for side, tag in ((-1, "L"), (1, "R")):   # telemetre kulakları, sis atıcılar
        cylinder("TurretEar" + tag, P(side * 1.2, b + 0.92, -0.75), P(side * 1.52, b + 0.92, -0.75), 0.13, "paint", root, sides=12)
        smoke("TurretSmoke" + tag, (side * 1.45, b + 0.55, -0.1), side, root, count=6)
    box("TurretSight", P(0.2, top - 0.1, -1.15), P(0.6, top + 0.12, -0.75), "paint", root)
    box("TurretSightGlass", P(0.26, top - 0.04, -1.17), P(0.54, top + 0.08, -1.14), "glass", root)
    rack(root, 1.15, b + 0.2, 1.95, 2.75)
    antenna("TurretAntennaL", (-0.95, top - 0.2, 1.6), root)
    antenna("TurretAntennaR", (0.95, top - 0.2, 1.6), root)
    gun(root, trun, -5.35, 0.08, (-2.75, -3.45, 0.14), (-1.4, -2.1, -4.0, -4.7), [(0.25, 0.42), (-0.25, 0.36), (-0.75, 0.16)])


def build_leopard(root):
    """Leopard 2A4: alçak gövde, uzun eğik ön zırh, yedi teker, önü kalın yan etekler, motor güvertesinde iki yuvarlak
    fan; dik yüzlü kutu kule, önde sağda nişangâh oyuğu, solda komutan periskopu, 120 mm namlu."""
    gear(1.42, 0.63, [-2.62, -1.76, -0.9, -0.04, 0.82, 1.68, 2.54], 0.35, (3.38, 0.66, 0.33), (-3.38, 0.64, 0.31))
    deck = 1.46
    solid("HullUpper", sym([(1.2, 0.98, -3.86), (1.2, 1.1, -3.84), (1.76, 1.08, -3.4), (1.76, deck - 0.06, -2.05), (1.66, deck, -1.95),
                            (1.66, deck, 3.7), (1.76, deck - 0.08, 3.75), (1.76, 1.0, 3.8), (1.76, 1.0, -3.3)]), "paint", root)
    solid("HullLower", sym([(1.04, 0.46, -2.9), (1.04, 0.95, -3.82), (1.04, 1.05, -3.7), (1.04, 1.05, 3.75), (1.04, 0.46, 3.3)]), "paint", root)
    for side, tag in ((-1, "L"), (1, "R")):
        x = side * 1.78
        for k in range(7):
            z0 = -3.4 + k * 1.02
            heavy = k < 3
            lo, hi = sorted((x, x + side * (0.11 if heavy else 0.04)))
            box("HullSkirt%s%d" % (tag, k), P(lo, 0.6 if heavy else 0.78, z0), P(hi, 1.38, z0 + 0.99), "paint", root)
        cylinder("HullFan" + tag, P(side * 0.8, deck, 2.75), P(side * 0.8, deck + 0.05, 2.75), 0.62, "grille", root, sides=24)
        cylinder("HullFanHub" + tag, P(side * 0.8, deck + 0.05, 2.75), P(side * 0.8, deck + 0.08, 2.75), 0.18, "paint", root, sides=14)
        cylinder("HullExhaust" + tag, P(side * 1.2, 1.2, 3.78), P(side * 1.2, 1.2, 3.86), 0.24, "grille", root, sides=16)
        box("HullTow" + tag, P(side * 0.7 - 0.08, 0.78, -3.86), P(side * 0.7 + 0.08, 0.92, -3.7), "dark", root)
        cylinder("HullCable" + tag, P(side * 1.5, deck + 0.04, 0.4), P(side * 1.5, deck + 0.04, 2.0), 0.03, "dark", root, sides=6)
    lamps(root, 1.3, 1.16, -3.55)
    box("HullRearGrille", P(-0.75, 1.02, 3.78), P(0.75, 1.4, 3.84), "grille", root)
    box("HullHatch", P(0.45, deck - 0.02, -2.15), P(1.1, deck + 0.07, -1.55), "paint", root)
    for k in range(3):
        box("HullPeriscope%d" % k, P(0.5 + k * 0.2, deck + 0.02, -2.22), P(0.64 + k * 0.2, deck + 0.09, -2.15), "glass", root)
    kk.build_running_gear("", root)
    ring = (0.0, deck, -0.3)
    trun = (0.0, deck + 0.48, -2.1)
    turret_marks(ring, trun, root)
    b = deck + 0.06
    cylinder("TurretRingBase", P(0, deck - 0.02, -0.3), P(0, b + 0.06, -0.3), 1.15, "paint", root, sides=28)
    solid("TurretBody", sym([(1.5, b + 0.02, -2.3), (1.5, b + 0.84, -2.22), (1.62, b + 0.02, 0.9), (1.62, b + 0.9, 0.9), (1.5, b + 0.9, -1.9)]), "paint", root)
    solid("TurretBustle", sym([(1.5, b + 0.14, 0.9), (1.5, b + 0.9, 0.9), (1.38, b + 0.14, 2.5), (1.38, b + 0.86, 2.5)]), "paint", root)
    box("TurretMantlet", P(-0.4, b + 0.1, -2.42), P(0.4, b + 0.72, -2.2), "paint", root)
    box("TurretEmes", P(0.6, b + 0.52, -2.33), P(1.2, b + 0.82, -2.2), "glass", root)        # nişancı nişangâhı oyuğu
    box("TurretEmesHood", P(0.55, b + 0.82, -2.32), P(1.25, b + 0.9, -1.9), "paint", root)
    cylinder("TurretPeri", P(-0.45, b + 0.9, -1.0), P(-0.45, b + 1.32, -1.0), 0.17, "paint", root, sides=14)   # PERI R17
    box("TurretPeriGlass", P(-0.55, b + 1.08, -1.2), P(-0.35, b + 1.26, -1.15), "glass", root)
    hatch("TurretHatchA", (0.55, b + 0.9, -0.1), 0.37, root)
    hatch("TurretHatchB", (-0.6, b + 0.9, 0.2), 0.34, root)
    machine_gun("TurretMg", (-0.6, b + 1.05, -0.25), root)
    for side, tag in ((-1, "L"), (1, "R")):
        smoke("TurretSmoke" + tag, (side * 1.6, b + 0.4, 1.3), side, root, count=8)
        lo, hi = sorted((side * 1.4, side * 1.62))
        box("TurretSideBox" + tag, P(lo, b + 0.25, 2.5), P(hi, b + 0.8, 3.05), "paint", root)
    box("TurretRearBox", P(-1.3, b + 0.2, 2.5), P(1.3, b + 0.82, 2.95), "paint", root)
    antenna("TurretAntennaL", (-1.2, b + 0.88, 2.2), root)
    antenna("TurretAntennaR", (1.2, b + 0.88, 2.2), root)
    gun(root, trun, -3.75, 0.105, (-1.55, -2.25, 0.18), (-0.85, -1.4, -2.75, -3.3), [(0.1, 0.34), (-0.35, 0.3), (-0.6, 0.2)])


def build_abrams(root):
    """M1A2 Abrams: çok alçak ve geniş gövde, neredeyse yatay ön zırh, yedi teker, boydan boya zırh etek, arkada büyük
    egzoz ızgarası; geriye süpürülmüş eğik yanaklı alçak geniş kule, uzun arka sepet, solda bağımsız termal görüş
    kulesi, sağda komutan kubbesi ve ağır makineli tüfek, 120 mm namlu."""
    gear(1.42, 0.63, [-2.78, -1.9, -1.02, -0.14, 0.74, 1.62, 2.5], 0.32, (3.42, 0.7, 0.33), (-3.52, 0.62, 0.3))
    deck = 1.36
    solid("HullUpper", sym([(1.25, 0.94, -3.96), (1.25, 1.04, -3.94), (1.76, 1.06, -3.5), (1.76, deck - 0.05, -2.75), (1.66, deck, -2.6),
                            (1.66, deck, 1.3), (1.66, deck + 0.14, 1.6), (1.66, deck + 0.14, 3.85), (1.76, deck, 3.9),
                            (1.76, 0.98, 3.96), (1.76, 0.98, -3.4)]), "paint", root)
    solid("HullLower", sym([(1.04, 0.44, -3.0), (1.04, 0.9, -3.92), (1.04, 1.02, -3.8), (1.04, 1.02, 3.9), (1.04, 0.44, 3.4)]), "paint", root)
    for side, tag in ((-1, "L"), (1, "R")):
        x = side * 1.78
        for k in range(7):
            z0 = -3.5 + k * 1.04
            lo, hi = sorted((x, x + side * 0.07))
            box("HullSkirt%s%d" % (tag, k), P(lo, 0.62, z0), P(hi, 1.32, z0 + 1.01), "paint", root)
        box("HullTow" + tag, P(side * 0.75 - 0.08, 0.74, -3.96), P(side * 0.75 + 0.08, 0.88, -3.8), "dark", root)
        box("HullGrilleSide" + tag, P(side * 1.12 - 0.42, 1.02, 3.94), P(side * 1.12 + 0.42, 1.44, 4.0), "grille", root)
    lamps(root, 1.35, 1.1, -3.6)
    box("HullGrille", P(-0.62, 1.0, 3.94), P(0.62, 1.48, 4.02), "grille", root)
    for k in range(10):
        box("HullSlat%d" % k, P(-1.4, deck + 0.14, 1.75 + k * 0.2), P(1.4, deck + 0.17, 1.86 + k * 0.2), "grille", root)
    box("HullHatch", P(-0.34, deck - 0.02, -2.95), P(0.34, deck + 0.06, -2.4), "paint", root)   # sürücü ortada
    for k in range(3):
        box("HullPeriscope%d" % k, P(-0.28 + k * 0.2, deck + 0.02, -3.02), P(-0.14 + k * 0.2, deck + 0.09, -2.95), "glass", root)
    kk.build_running_gear("", root)
    ring = (0.0, deck, -0.55)
    trun = (0.0, deck + 0.42, -2.35)
    turret_marks(ring, trun, root)
    b = deck + 0.05
    cylinder("TurretRingBase", P(0, deck - 0.02, -0.55), P(0, b + 0.05, -0.55), 1.15, "paint", root, sides=28)
    solid("TurretBody", sym([(0.48, b + 0.02, -2.8), (0.48, b + 0.6, -2.6), (1.78, b + 0.02, -1.0), (1.72, b + 0.78, -0.85), (0.6, b + 0.8, -1.3),
                             (1.78, b + 0.02, 1.3), (1.72, b + 0.82, 1.3)]), "paint", root)
    solid("TurretBustle", sym([(1.72, b + 0.16, 1.3), (1.72, b + 0.82, 1.3), (1.6, b + 0.16, 3.0), (1.55, b + 0.78, 3.0)]), "paint", root)
    box("TurretMantlet", P(-0.46, b + 0.08, -2.85), P(0.46, b + 0.6, -2.5), "paint", root)
    box("TurretDoghouse", P(0.45, b + 0.8, -1.25), P(1.05, b + 1.12, -0.6), "paint", root)       # nişancı birincil nişangâhı
    box("TurretDoghouseGlass", P(0.52, b + 0.86, -1.27), P(0.98, b + 1.06, -1.24), "glass", root)
    cylinder("TurretCitv", P(-0.75, b + 0.8, -0.9), P(-0.75, b + 1.3, -0.9), 0.2, "paint", root, sides=14)   # bağımsız termal görüş
    box("TurretCitvGlass", P(-0.87, b + 1.02, -1.13), P(-0.63, b + 1.24, -1.08), "glass", root)
    hatch("TurretHatchA", (0.6, b + 0.82, 0.25), 0.4, root)
    hatch("TurretHatchB", (-0.62, b + 0.82, 0.45), 0.34, root)
    machine_gun("TurretMg", (0.6, b + 1.02, -0.2), root)
    machine_gun("TurretMgB", (-0.62, b + 0.98, 0.0), root)
    for side, tag in ((-1, "L"), (1, "R")):
        lo, hi = sorted((side * 1.74, side * 1.9))
        box("TurretSmoke" + tag, P(lo, b + 0.3, -0.5), P(hi, b + 0.62, 0.0), "dark", root)       # sis atıcı kutusu
        box("TurretSideBox" + tag, P(lo, b + 0.22, 0.3), P(hi, b + 0.66, 1.6), "paint", root)
        box("TurretRailSide" + tag, P(lo - 0.02, b + 0.74, 1.4), P(hi, b + 0.78, 3.55), "dark", root)
    rack(root, 1.55, b + 0.2, 3.0, 3.55)
    cylinder("TurretWind", P(0, b + 0.8, 2.6), P(0, b + 1.35, 2.6), 0.035, "dark", root, sides=6)   # rüzgâr algılayıcı
    antenna("TurretAntennaL", (-1.4, b + 0.8, 2.8), root)
    antenna("TurretAntennaR", (1.4, b + 0.8, 2.8), root)
    gun(root, trun, -3.5, 0.105, (-1.5, -2.2, 0.19), (-0.9, -2.7, -3.1), [(0.1, 0.36), (-0.4, 0.3), (-0.65, 0.2)])


# --- Obüs ---------------------------------------------------------------------------------------

def build_howitzer(root):
    gear(1.36, 0.5, [-2.1, -1.28, -0.46, 0.36, 1.18, 2.0], 0.36, (-2.95, 0.72, 0.33), (2.85, 0.62, 0.3))
    deck = 1.72
    solid("HullUpper", sym([(1.6, 1.02, -3.4), (1.6, 1.2, -3.45), (1.6, deck - 0.06, -2.2), (1.55, deck, -2.1), (1.55, deck, 3.3),
                            (1.6, deck - 0.06, 3.35), (1.6, 1.02, 3.35)]), "paint", root)
    solid("HullLower", sym([(1.04, 0.5, -2.5), (1.04, 0.95, -3.3), (1.04, 1.05, -3.3), (1.04, 1.05, 3.3), (1.04, 0.5, 2.9)]), "paint", root)
    for side, tag in ((-1, "L"), (1, "R")):
        box("HullLamp" + tag, P(side * 1.3 - 0.13, 1.28, -3.44), P(side * 1.3 + 0.13, 1.44, -3.28), "glass", root)
        box("HullLampGuard" + tag, P(side * 1.3 - 0.18, 1.2, -3.36), P(side * 1.3 + 0.18, 1.52, -3.16), "paint", root)
        box("HullTow" + tag, P(side * 0.6 - 0.08, 0.8, -3.42), P(side * 0.6 + 0.08, 0.94, -3.28), "dark", root)
        lo, hi = sorted((side * 1.6, side * 1.66))
        for k in range(4):
            box("HullPanel%s%d" % (tag, k), P(lo, 1.12, -2.0 + k * 1.3), P(hi, 1.62, -0.85 + k * 1.3), "paint", root)
    box("HullGrille", P(0.1, deck - 0.01, -2.0), P(1.35, deck + 0.04, -1.0), "grille", root)
    for k in range(9):
        box("HullSlat%d" % k, P(0.14, deck + 0.04, -1.95 + k * 0.105), P(1.31, deck + 0.07, -1.91 + k * 0.105), "paint", root)
    hatch("HullHatch", (-0.85, deck - 0.02, -1.5), 0.33, root)
    box("HullRearDoor", P(-0.6, 0.75, 3.34), P(0.6, 1.66, 3.43), "paint", root)
    for side in (-1, 1):   # arka mahmuz (atışta yere basan ayak)
        box("HullSpade%d" % (side + 1), P(side * 1.0 - 0.35, 0.1, 3.4), P(side * 1.0 + 0.35, 0.95, 3.5), "metal", root)
    # Yürüyüş desteği (önde katlı)
    for side in (-1, 1):
        cylinder("HullLock%d" % (side + 1), P(side * 0.3, deck, -2.25), P(side * 0.08, deck + 0.5, -2.75), 0.04, "dark", root, sides=6)
    kk.build_running_gear("", root)
    ring = (0.0, deck, 1.0)
    trun = (0.0, deck + 0.78, -0.75)
    turret_marks(ring, trun, root)
    b = deck + 0.05
    cylinder("TurretRingBase", P(0, deck - 0.02, 1.0), P(0, b + 0.05, 1.0), 1.3, "paint", root, sides=28)
    solid("TurretBody", sym([(1.2, b + 0.04, -1.25), (1.0, b + 0.45, -1.35), (1.1, b + 1.45, -0.55), (1.52, b + 0.04, -0.8), (1.55, b + 0.7, -0.7),
                             (1.35, b + 1.52, -0.3), (1.55, b + 0.04, 3.1), (1.58, b + 0.7, 3.15), (1.4, b + 1.52, 3.0)]), "paint", root)
    for side, tag in ((-1, "L"), (1, "R")):
        lo, hi = sorted((side * 1.5, side * 1.72))
        box("TurretBin%sA" % tag, P(lo, b + 0.2, 0.0), P(hi, b + 0.85, 1.2), "paint", root)
        box("TurretBin%sB" % tag, P(lo, b + 0.2, 1.3), P(hi, b + 0.85, 2.7), "paint", root)
        smoke("TurretSmoke" + tag, (side * 1.25, b + 0.9, -0.75), side, root)
        box("TurretDoor" + tag, P(side * 0.75 - 0.5, b + 0.15, 3.1), P(side * 0.75 + 0.5, b + 1.3, 3.2), "paint", root)
    hatch("TurretHatchA", (0.75, b + 1.5, 0.9), 0.38, root)
    hatch("TurretHatchB", (-0.75, b + 1.5, 1.3), 0.34, root)
    box("TurretSight", P(-0.95, b + 1.48, -0.1), P(-0.55, b + 1.82, 0.35), "paint", root)
    box("TurretSightGlass", P(-0.9, b + 1.56, -0.12), P(-0.6, b + 1.76, -0.09), "glass", root)
    machine_gun("TurretMg", (0.75, b + 1.66, 0.35), root)
    solid("TurretRoll", sym([(1.1, b + 1.5, 2.1), (1.1, b + 1.5, 2.6), (1.05, b + 1.8, 2.2), (1.05, b + 1.8, 2.5)]), "tarp", root)
    antenna("TurretAntennaL", (-1.2, b + 1.5, 2.8), root, 2.8)
    antenna("TurretAntennaR", (1.2, b + 1.5, 2.8), root, 2.8)
    g = P(*trun)
    tube("GunShield", [(g + Vector((0, 0, 0.1)), 0.46), (g + Vector((0, 0, -0.65)), 0.36), (g + Vector((0, 0, -0.9)), 0.24)], "paint", root, sides=16)
    for side in (-1, 1):   # geri tepme silindirleri
        cylinder("GunRecoil%d" % (side + 1), g + Vector((side * 0.2, 0.2, -0.5)), g + Vector((side * 0.2, 0.2, -1.75)), 0.075, "metal", root, sides=10)
    tube("GunBarrel", [(g + Vector((0, 0, -0.8)), 0.19), (g + Vector((0, 0, -2.6)), 0.165), (g + Vector((0, 0, -2.7)), 0.14), (g + Vector((0, 0, -7.2)), 0.115)],
         "paint", root, sides=14)
    tube("GunEvacuator", [(g + Vector((0, 0, -4.1)), 0.14), (g + Vector((0, 0, -4.25)), 0.22), (g + Vector((0, 0, -5.0)), 0.22), (g + Vector((0, 0, -5.15)), 0.13)],
         "paint", root, sides=14)
    for k, z in enumerate((-7.15, -7.5)):   # iki bölmeli namlu ağzı freni
        solid("GunBrake%d" % k, [g + Vector((x, y, z + dz)) for dz, w in ((0.0, 0.17), (-0.26, 0.26)) for x in (-w, w) for y in (-0.15, 0.15)], "dark", root)
    cylinder("GunMuzzle", g + Vector((0, 0, -7.1)), g + Vector((0, 0, -7.86)), 0.13, "dark", root, sides=14)


# --- Toprak siper -------------------------------------------------------------------------------

def build_berm(root):
    """Arkası (+z) açık at nalı tümsek; taban zemine gömülür (eğimli arazide boşluk kalmasın)."""
    rng = random.Random(7)
    rings = []
    count = 30
    for i in range(count + 1):
        t = i / count
        ang = math.radians(-215 + 250 * t)   # sol arkadan önden dolaşıp sağ arkaya
        taper = min(1.0, math.sin(math.pi * t) * 3.2 + 0.12)
        r = 6.1 + rng.uniform(-0.15, 0.15)
        h = (1.5 + rng.uniform(-0.12, 0.12)) * taper
        w = 1.75 * (0.55 + 0.45 * taper)
        out = Vector((math.cos(ang), 0, math.sin(ang)))
        c = P(0, 0, -0.3) + out * r
        c.z += 0.0
        ring = []
        for dr, y in ((-w, -1.6), (-w * 0.85, 0.0), (-w * 0.42, h * 0.78), (-0.12, h), (0.25, h * 0.97), (w * 0.6, h * 0.55), (w * 1.1, 0.0), (w * 1.15, -1.6)):
            ring.append(c + out * dr + Vector((0, y, 0)))
        rings.append(ring)
    loft("BermSoil", rings, "soil", root, sharp_deg=75.0)
    for row in range(2):   # ön tepede kum torbaları
        for k in range(13 - row):
            ang = math.radians(-125 + (k + row * 0.5) * 5.6)
            out = Vector((math.cos(ang), 0, math.sin(ang)))
            side = Vector((-out.z, 0, out.x))
            c = P(0, 0, -0.3) + out * 5.95 + Vector((0, 1.47 + row * 0.17, 0))
            tube("BermBag%d_%d" % (row, k), [(c - side * 0.31, 0.06), (c - side * 0.2, 0.13), (c + side * 0.2, 0.13), (c + side * 0.31, 0.06)],
                 "bag", root, sides=8, squash=0.75)


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for i, (name, build) in enumerate((("TankM60", build_m60), ("TankLeopard", build_leopard), ("TankAbrams", build_abrams),
                                       ("Howitzer", build_howitzer), ("Berm", build_berm))):
        kk.OFFSET = Vector((i * 20.0, 0, 0))
        root = empty(name)
        marker(name + "Origin", P(0, 0, 0), root)
        build(root)
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("ARMOR parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


main()
