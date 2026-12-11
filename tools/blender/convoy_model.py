"""Konvoy (hareketli yer hedefi "convoy", 2.0 YER-4) görünüm modelini kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/convoy_model.py -- assets/models/ground/convoy.glb

Ölçüler metredir, koordinatlar Godot düzenindedir: +x gidiş yönü, y yukarı, teker altı y = 0. Dört araç sık düzende
(aralar ~2 m; konvoy ~32 m) arka arkaya gider. Gerçek askeri konvoylardaki gibi (genel tipler, işaret ve yazı yok):
- Öncü ("Lead"): mayına karşı korumalı zırhlı 4x4 (V taban, motor kaputu, eğik kalın camlar, zırh kapılar, arka kapıda
  yedek teker, tavanda uzaktan kumandalı silah istasyonu ve kamçı antenler);
- "TruckA", "TruckC": 4x4 askeri yük kamyonu (düz burunlu kabin, kasada çember üstüne branda, yan kapaklar, yakıt
  deposu, alet kutusu, çamurluklar, çamurluk paspasları);
- "Tanker": aynı şasi üstünde elips kesitli yakıt tankı (kuşak bantları, üstte yürüme yolu, korkuluk ve kapaklar,
  arkada hortum dolabı).

Gruplar (oyunda hasar sırası, target_models.gd › CONVOY_PARTS): TruckA (1), Tanker (2), Lead (3), TruckC (4); her
araç yerinde yanar (wreck). İşaretçiler "<Grup>Axis" aracın ortasında, zeminde.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402
from structure_kit import solid, box, cbox, slab, bar, ladder  # noqa: E402

from mathutils import Vector  # noqa: E402

COLORS = {
    "paint": (0.29, 0.32, 0.2, 1.0),     # zeytin yeşili (kamuflaj lekeleri oyunda boyanır)
    "tarp": (0.36, 0.37, 0.27, 1.0),
    "dark": (0.06, 0.06, 0.06, 1.0),
    "metal": (0.3, 0.3, 0.28, 1.0),
    "rubber": (0.03, 0.03, 0.03, 1.0),
    "glass": (0.02, 0.05, 0.08, 1.0),
    "grille": (0.1, 0.1, 0.09, 1.0),
    "lamp": (0.85, 0.85, 0.8, 1.0),
    "red": (0.6, 0.1, 0.08, 1.0),
}
model_kit.COLORS.update(COLORS)
model_kit.AO_DISTANCE = 1.2

# Araçların ortası (x) ve tipi; öncü önde
VEHICLES = [("Lead", 13.2, "lead"), ("TruckA", 4.8, "cargo"), ("Tanker", -4.0, "tanker"), ("TruckC", -12.8, "cargo")]


def wheel(name, centre, radius, width, root):
    """Teker: lastik (yanak basık), jant, göbek kapağı ve bijonlar; dingil z boyunca."""
    c = Vector(centre)
    side = 1 if c.z > 0 else -1
    torus(name + "Tire", c, (0, 0, 1), radius - width * 0.42, width * 0.5, "rubber", root, sides=24, tube_sides=10, flat=1.0)
    cylinder(name + "Rim", c - Vector((0, 0, width * 0.44)), c + Vector((0, 0, width * 0.44)), radius * 0.55, "metal", root, sides=16)
    cylinder(name + "Cap", c + Vector((0, 0, side * width * 0.44)), c + Vector((0, 0, side * (width * 0.44 + 0.05))), radius * 0.22, "dark", root, sides=10)
    for k in range(6):
        a = 2 * math.pi * k / 6
        p = c + Vector((math.cos(a) * radius * 0.34, math.sin(a) * radius * 0.34, side * width * 0.45))
        cylinder("%sNut%d" % (name, k), p, p + Vector((0, 0, side * 0.03)), 0.025, "dark", root, sides=6)


# --- Kamyon -----------------------------------------------------------------------------------------------------------

T_WHEEL_R, T_WHEEL_W, T_TRACK = 0.58, 0.42, 0.98
T_AXLES = (2.25, -1.85)
CAB = (1.55, 3.35)        # kabin arka, ön (x)
CAB_TOP = 2.95
BED = (-3.4, 1.25)        # kasa arka, ön (x)


def build_chassis(p, cx, root):
    for sgn in (-1, 1):
        box("%sRail%d" % (p, sgn + 1), (cx - 3.3, 0.76, sgn * 0.52 - 0.07), (cx + 3.2, 1.02, sgn * 0.52 + 0.07), "dark", root)
    for k, ax in enumerate(T_AXLES):
        cylinder("%sAxle%d" % (p, k), (cx + ax, T_WHEEL_R, -T_TRACK), (cx + ax, T_WHEEL_R, T_TRACK), 0.08, "dark", root, sides=8)
        cbox("%sDiff%d" % (p, k), (cx + ax, T_WHEEL_R, 0), (0.35, 0.35, 0.4), "dark", root)
        for sgn in (-1, 1):
            wheel("%sWheel%d_%d" % (p, k, sgn + 1), (cx + ax, T_WHEEL_R, sgn * T_TRACK), T_WHEEL_R, T_WHEEL_W, root)
    # Arka çamurluklar ve paspaslar
    ax = T_AXLES[1]
    for sgn in (-1, 1):
        z0, z1 = sorted((sgn * (T_TRACK - T_WHEEL_W * 0.6), sgn * (T_TRACK + T_WHEEL_W * 0.65)))
        box("%sFenderR%d" % (p, sgn + 1), (cx + ax - 0.75, 1.2, z0), (cx + ax + 0.75, 1.27, z1), "paint", root)
        box("%sFlap%d" % (p, sgn + 1), (cx + ax - 0.78, 0.35, z0), (cx + ax - 0.74, 1.2, z1), "rubber", root)
    # Yakıt deposu (sol) ve alet kutusu (sağ), kabinle kasa arasında
    cylinder(p + "FuelTank", (cx + 0.1, 0.92, -1.0), (cx + 1.35, 0.92, -1.0), 0.28, "paint", root, sides=14)
    box(p + "ToolBox", (cx + 0.15, 0.68, 0.72), (cx + 1.3, 1.15, 1.12), "paint", root)


def build_cab(p, cx, root):
    x0, x1 = cx + CAB[0], cx + CAB[1]
    solid(p + "Cab", [(x0, 1.15, s * 1.22) for s in (-1, 1)] + [(x1, 1.15, s * 1.22) for s in (-1, 1)]
          + [(x0, CAB_TOP, s * 1.18) for s in (-1, 1)] + [(x1 - 0.2, CAB_TOP, s * 1.15) for s in (-1, 1)], "paint", root)
    cbox(p + "CabRoof", (cx + 2.4, CAB_TOP + 0.03, 0), (1.6, 0.06, 2.2), "paint", root)
    cylinder(p + "Hatch", (cx + 2.2, CAB_TOP + 0.05, -0.35), (cx + 2.2, CAB_TOP + 0.16, -0.35), 0.36, "paint", root, sides=14)
    # Ön cam (iki parça), yan camlar, kapı ek yerleri
    fy0, fy1 = 2.05, 2.75
    fx = lambda y: x1 + (x1 - 0.2 - x1) * (y - 1.15) / (CAB_TOP - 1.15) + 0.015
    for k, (z0, z1) in enumerate(((-1.08, -0.06), (0.06, 1.08))):
        slab("%sScreen%d" % (p, k), (fx(fy0), fy0, z0), (fx(fy0), fy0, z1), (fx(fy1), fy1, z0), 0.02, "glass", root)
    for sgn in (-1, 1):
        cbox("%sSideGlass%d" % (p, sgn + 1), (cx + 2.75, 2.38, sgn * 1.21), (0.85, 0.62, 0.03), "glass", root)
        cbox("%sDoorSeam%d" % (p, sgn + 1), (cx + 2.15, 1.85, sgn * 1.215), (0.03, 1.3, 0.02), "grille", root)
        cbox("%sStep%d" % (p, sgn + 1), (cx + 2.75, 0.85, sgn * 1.12), (0.55, 0.06, 0.3), "dark", root)
        # Ön çamurluk: tekerin üstünde kabine yapışık
        ax = T_AXLES[0]
        box("%sFenderF%d" % (p, sgn + 1), (cx + ax - 0.72, 1.1, min(sgn * 0.75, sgn * 1.25)), (cx + ax + 0.72, 1.22, max(sgn * 0.75, sgn * 1.25)), "paint", root)
        # Ayna kolu ve aynası
        bar("%sMirrorArm%d" % (p, sgn + 1), (cx + 3.0, 2.3, sgn * 1.2), (cx + 3.1, 2.4, sgn * 1.42), 0.015, "dark", root)
        cbox("%sMirror%d" % (p, sgn + 1), (cx + 3.08, 2.4, sgn * 1.45), (0.05, 0.32, 0.18), "dark", root)
        # Farlar ve sinyal
        cylinder("%sHeadlight%d" % (p, sgn + 1), (x1 - 0.01, 1.35, sgn * 0.88), (x1 + 0.04, 1.35, sgn * 0.88), 0.11, "lamp", root, sides=10)
    cbox(p + "Grille", (x1 + 0.005, 1.6, 0), (0.03, 0.55, 1.1), "grille", root)
    box(p + "Bumper", (x1, 0.88, -1.2), (x1 + 0.14, 1.12, 1.2), "metal", root)
    for sgn in (-1, 1):
        cbox("%sTowHook%d" % (p, sgn + 1), (x1 + 0.17, 1.0, sgn * 0.55), (0.1, 0.12, 0.08), "dark", root)
    # Kabin arkası: hava emiş borusu (sağ) ve yedek teker (dik)
    tube(p + "Snorkel", [((cx + 1.62, 1.6, 0.95), 0.08), ((cx + 1.55, 3.2, 0.95), 0.08)], "dark", root, sides=8)
    torus(p + "SpareTire", (cx + 1.42, 1.95, 0.0), (1, 0, 0), 0.4, 0.17, "rubber", root, sides=20, tube_sides=8)
    cylinder(p + "SpareRim", (cx + 1.32, 1.95, 0.0), (cx + 1.52, 1.95, 0.0), 0.3, "metal", root, sides=14)


def build_cargo(p, cx, root):
    x0, x1 = cx + BED[0], cx + BED[1]
    box(p + "BedFloor", (x0, 1.1, -1.25), (x1, 1.3, 1.25), "paint", root)
    for sgn in (-1, 1):
        z0, z1 = sorted((sgn * 1.2, sgn * 1.27))
        box("%sBedSide%d" % (p, sgn + 1), (x0, 1.3, z0), (x1, 1.78, z1), "paint", root)
        for k in range(4):   # yan kapak menteşeleri / dikmeler
            x = x0 + 0.3 + k * (x1 - x0 - 0.6) / 3
            cbox("%sStake%d_%d" % (p, k, sgn + 1), (x, 1.54, sgn * 1.285), (0.08, 0.48, 0.03), "metal", root)
    box(p + "Tailgate", (x0 - 0.06, 1.1, -1.25), (x0, 1.78, 1.25), "paint", root)
    for sgn in (-1, 1):
        cbox("%sTailLight%d" % (p, sgn + 1), (x0 - 0.08, 1.0, sgn * 1.0), (0.04, 0.1, 0.18), "red", root)
    # Branda: çemberler arasında hafif sarkan kumaş
    shape = [(1.27, 1.7), (1.27, 2.75), (1.17, 3.0), (0.9, 3.12), (0.0, 3.17)]
    hoops = [x0 + 0.02 + k * (x1 - x0 - 0.04) / 5 for k in range(6)]
    rings = []
    for k, x in enumerate(hoops):
        rings.append(_tarp_ring(x, shape, 0.0))
        if k < len(hoops) - 1:
            rings.append(_tarp_ring((x + hoops[k + 1]) / 2, shape, 1.0))
    loft(p + "Tarp", rings, "tarp", root, sharp_deg=70.0)
    for k, x in enumerate(hoops[1:-1]):   # çember izleri (kumaşın altından kabarık)
        ring = _tarp_ring(x, [(z + 0.02, y + 0.02 * (1 if y > 2.0 else 0)) for z, y in shape], 0.0)
        tube("%sHoop%d" % (p, k), [(q, 0.05) for q in ring], "tarp", root, sides=6)
    # Arka branda kapağı bağları
    for sgn in (-1, 1):
        bar("%sTie%d" % (p, sgn + 1), (x0 - 0.01, 1.85, sgn * 0.6), (x0 - 0.01, 2.9, sgn * 0.55), 0.02, "dark", root)


def _tarp_ring(x, shape, sag):
    pts = [(z - 0.03 * sag, y - (0.05 * sag if y > 2.9 else 0.0)) for z, y in shape]
    full = pts + [(-z, y) for z, y in reversed(pts[:-1])]
    return [Vector((x, y, z)) for z, y in full]


def build_tanker(p, cx, root):
    x0, x1 = cx - 3.3, cx + 1.2
    yc, hw, hh = 2.05, 1.15, 0.82
    box(p + "Subframe", (x0, 1.02, -0.65), (x1, 1.2, 0.65), "dark", root)
    rings = []
    stations = [(x0, 0.82), (x0 + 0.08, 0.96), (x0 + 0.22, 1.0), (x1 - 0.22, 1.0), (x1 - 0.08, 0.96), (x1, 0.82)]
    for x, k in stations:
        ring = superellipse_ring(0.0, yc, 0.0, hw * k, hh * k, hh * k, n=28, p_top=2.4, p_bottom=2.4)
        rings.append([Vector((x, q.y, q.x)) for q in ring])
    loft(p + "Tank", rings, "paint", root, sharp_deg=50.0)
    for k in range(3):   # kuşak bantları
        x = x0 + 0.6 + k * (x1 - x0 - 1.2) / 2
        ring = superellipse_ring(0.0, yc, 0.0, hw + 0.02, hh + 0.02, hh + 0.02, n=28, p_top=2.4, p_bottom=2.4)
        rings = [[Vector((x - 0.06, q.y, q.x)) for q in ring], [Vector((x + 0.06, q.y, q.x)) for q in ring]]
        loft("%sBand%d" % (p, k), rings, "dark", root, sharp_deg=50.0)
    # Üstte yürüme yolu, kapaklar, korkuluk
    top = yc + hh
    box(p + "Walkway", (x0 + 0.3, top - 0.02, -0.3), (x1 - 0.3, top + 0.04, 0.3), "metal", root)
    for k in range(2):
        x = x0 + 1.2 + k * 1.9
        cylinder("%sManhole%d" % (p, k), (x, top - 0.02, 0), (x, top + 0.14, 0), 0.28, "metal", root, sides=14)
    for sgn in (-1, 1):
        bar("%sRail%d" % (p, sgn + 1), (x0 + 0.4, top + 0.6, sgn * 0.42), (x1 - 0.4, top + 0.6, sgn * 0.42), 0.02, "metal", root)
        for k in range(4):
            x = x0 + 0.4 + k * (x1 - x0 - 0.8) / 3
            bar("%sPost%d_%d" % (p, k, sgn + 1), (x, top - 0.05, sgn * 0.42), (x, top + 0.6, sgn * 0.42), 0.02, "metal", root)
    # Arkada hortum dolabı, merdiven; yanda hortum borusu
    box(p + "Cabinet", (x0 - 0.5, 1.05, -1.1), (x0 - 0.02, 2.1, 1.1), "paint", root)
    cbox(p + "CabinetSeam", (x0 - 0.51, 1.58, 0), (0.02, 0.95, 0.02), "grille", root)
    ladder(p + "Ladder", (x0 - 0.52, 1.1, 0.75), (x0 - 0.52, top + 0.4, 0.75), 0.4, 0.3, "metal", root, normal=(-1, 0, 0))
    cylinder(p + "Hose", (x0 + 0.3, 1.15, 1.12), (x1 - 0.4, 1.15, 1.12), 0.07, "dark", root, sides=8)
    for sgn in (-1, 1):
        cbox("%sTailLight%d" % (p, sgn + 1), (x0 - 0.53, 1.0, sgn * 1.0), (0.04, 0.1, 0.18), "red", root)
        cbox("%sExtinguisher%d" % (p, sgn + 1), (x1 - 0.15, 1.35, sgn * 1.05), (0.15, 0.4, 0.15), "red", root)


def build_truck(p, cx, kind, root):
    build_chassis(p, cx, root)
    build_cab(p, cx, root)
    if kind == "tanker":
        build_tanker(p, cx, root)
    else:
        build_cargo(p, cx, root)
    marker(p + "Axis", (cx, 0, 0), root)


# --- Öncü zırhlı araç ---------------------------------------------------------------------------------------------------

L_WHEEL_R, L_WHEEL_W, L_TRACK = 0.6, 0.45, 1.0
L_AXLES = (1.85, -1.75)
L_TOP = 2.35


def build_lead(p, cx, root):
    # V taban (alt gövde), kaput, kabin-arka gövde (tek parça zırh)
    solid(p + "Belly", [(cx + x, 0.55, 0.0) for x in (-2.75, 2.6)] + [(cx + x, 0.95, s * 1.05) for x in (-2.95, 2.9) for s in (-1, 1)], "paint", root)
    solid(p + "Hood", [(cx + 1.5, 0.92, s * 1.18) for s in (-1, 1)] + [(cx + 3.0, 0.92, s * 1.08) for s in (-1, 1)]
          + [(cx + 3.0, 1.45, s * 1.0) for s in (-1, 1)] + [(cx + 1.5, 1.72, s * 1.12) for s in (-1, 1)], "paint", root)
    solid(p + "Body", [(cx - 3.0, 0.92, s * 1.25) for s in (-1, 1)] + [(cx + 1.6, 0.92, s * 1.25) for s in (-1, 1)]
          + [(cx + 1.6, 1.72, s * 1.22) for s in (-1, 1)] + [(cx + 1.05, L_TOP, s * 1.1) for s in (-1, 1)]
          + [(cx - 3.0, L_TOP, s * 1.12) for s in (-1, 1)], "paint", root)
    # Eğik, kalın ön camlar; yan zırh camları; kapılar
    a, b = Vector((cx + 1.58, 1.8, 0)), Vector((cx + 1.1, 2.27, 0))
    n = Vector((0.7, 0.71, 0)) * 0.015
    for k, (z0, z1) in enumerate(((-1.02, -0.06), (0.06, 1.02))):
        slab("%sScreen%d" % (p, k), a + n + Vector((0, 0, z0)), a + n + Vector((0, 0, z1)), b + n + Vector((0, 0, z0)), 0.02, "glass", root)
    for sgn in (-1, 1):
        for k, x in enumerate((0.75, -0.55)):
            cbox("%sSideGlass%d_%d" % (p, k, sgn + 1), (cx + x, 1.95, sgn * 1.215), (0.62, 0.42, 0.03), "glass", root)
            cbox("%sDoorSeam%d_%d" % (p, k, sgn + 1), (cx + x - 0.5, 1.55, sgn * 1.255), (0.03, 1.15, 0.02), "grille", root)
        cbox("%sHandle%d" % (p, sgn + 1), (cx + 0.3, 1.6, sgn * 1.27), (0.22, 0.05, 0.04), "dark", root)
        cbox("%sStep%d" % (p, sgn + 1), (cx + 0.1, 0.72, sgn * 1.12), (1.2, 0.06, 0.3), "dark", root)
        # Çamurluklar (açılı, gövdeden taşar)
        for k, ax in enumerate(L_AXLES):
            z0, z1 = sorted((sgn * 0.9, sgn * 1.36))
            solid("%sFender%d_%d" % (p, k, sgn + 1), [(cx + ax - 0.75, 1.2, z) for z in (z0, z1)] + [(cx + ax + 0.75, 1.2, z) for z in (z0, z1)]
                  + [(cx + ax - 0.55, 1.34, z) for z in (z0, z1)] + [(cx + ax + 0.55, 1.34, z) for z in (z0, z1)], "paint", root)
        # Farlar (koruma ızgaralı), ayna
        cylinder("%sHeadlight%d" % (p, sgn + 1), (cx + 2.98, 1.25, sgn * 0.75), (cx + 3.04, 1.25, sgn * 0.75), 0.1, "lamp", root, sides=10)
        cbox("%sLampGuard%d" % (p, sgn + 1), (cx + 3.06, 1.25, sgn * 0.75), (0.03, 0.24, 0.26), "grille", root)
        bar("%sMirrorArm%d" % (p, sgn + 1), (cx + 1.5, 1.85, sgn * 1.2), (cx + 1.6, 1.95, sgn * 1.42), 0.015, "dark", root)
        cbox("%sMirror%d" % (p, sgn + 1), (cx + 1.6, 1.95, sgn * 1.45), (0.05, 0.28, 0.16), "dark", root)
        cbox("%sTailLight%d" % (p, sgn + 1), (cx - 3.01, 1.25, sgn * 1.0), (0.03, 0.12, 0.16), "red", root)
    cbox(p + "Grille", (cx + 3.005, 1.15, 0), (0.03, 0.35, 1.0), "grille", root)
    box(p + "Bumper", (cx + 3.0, 0.75, -1.15), (cx + 3.2, 1.0, 1.15), "metal", root)
    for sgn in (-1, 1):   # çalı demiri
        bar("%sGuard%d" % (p, sgn + 1), (cx + 3.15, 1.0, sgn * 0.5), (cx + 3.15, 1.4, sgn * 0.5), 0.03, "metal", root)
    bar(p + "GuardTop", (cx + 3.15, 1.4, -0.5), (cx + 3.15, 1.4, 0.5), 0.03, "metal", root)
    # Arka kapı ve yedek teker
    cbox(p + "RearDoor", (cx - 3.01, 1.6, -0.25), (0.03, 1.2, 0.95), "grille", root)
    torus(p + "SpareTire", (cx - 3.25, 1.55, 0.55), (1, 0, 0), 0.42, 0.19, "rubber", root, sides=20, tube_sides=8)
    cylinder(p + "SpareRim", (cx - 3.33, 1.55, 0.55), (cx - 3.12, 1.55, 0.55), 0.32, "metal", root, sides=14)
    # Tavan: kapak, uzaktan kumandalı silah istasyonu, antenler
    cylinder(p + "Hatch", (cx - 1.8, L_TOP, 0.0), (cx - 1.8, L_TOP + 0.1, 0.0), 0.35, "paint", root, sides=14)
    rws = Vector((cx - 0.3, L_TOP, 0))
    cylinder(p + "RwsRing", rws, rws + Vector((0, 0.15, 0)), 0.38, "paint", root, sides=16)
    cbox(p + "RwsBody", rws + Vector((0, 0.42, 0)), (0.75, 0.4, 0.55), "paint", root)
    cbox(p + "RwsSensor", rws + Vector((0.05, 0.42, 0.42)), (0.4, 0.32, 0.25), "paint", root)
    cbox(p + "RwsLens", rws + Vector((0.26, 0.45, 0.42)), (0.03, 0.14, 0.16), "glass", root)
    cbox(p + "RwsAmmo", rws + Vector((-0.1, 0.38, -0.4)), (0.45, 0.3, 0.22), "paint", root)
    cylinder(p + "RwsGun", rws + Vector((0.3, 0.5, 0)), rws + Vector((1.45, 0.52, 0)), 0.035, "dark", root, sides=8)
    cylinder(p + "RwsReceiver", rws + Vector((-0.1, 0.5, 0)), rws + Vector((0.35, 0.5, 0)), 0.07, "dark", root, sides=8)
    for sgn in (-1, 1):
        tube("%sWhip%d" % (p, sgn + 1), [((cx - 2.75, L_TOP, sgn * 0.9), 0.025), ((cx - 2.9, L_TOP + 2.4, sgn * 0.9), 0.007)], "dark", root, sides=6)
    # Tekerler ve dingiller
    for k, ax in enumerate(L_AXLES):
        cylinder("%sAxle%d" % (p, k), (cx + ax, L_WHEEL_R, -L_TRACK), (cx + ax, L_WHEEL_R, L_TRACK), 0.09, "dark", root, sides=8)
        for sgn in (-1, 1):
            wheel("%sWheel%d_%d" % (p, k, sgn + 1), (cx + ax, L_WHEEL_R, sgn * L_TRACK), L_WHEEL_R, L_WHEEL_W, root)
    marker(p + "Axis", (cx, 0, 0), root)


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    root = empty("Convoy")
    marker("ConvoyOrigin", (0, 0, 0), root)
    for name, cx, kind in VEHICLES:
        if kind == "lead":
            build_lead(name, cx, root)
        else:
            build_truck(name, cx, kind, root)
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("CONVOY parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


main()
