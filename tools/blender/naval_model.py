"""Deniz üssü (sabit yer hedefi "naval", 2.0 YER-3) görünüm modelini kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/naval_model.py -- assets/models/ground/naval.glb

Ölçüler metredir. Kara kısmı oyundaki beton rıhtıma sığar (görsel boyut 44 → ~35,2 x 29,9 m; üstü y = PAD); +x denize
bakar, rıhtım kenarı x = 17,6. "Afloat" grubundaki her şey (iskele, gemiler) deniz yüzeyine göre çizilir (y = 0 deniz
yüzeyi): oyun bu grubu deniz yüzeyine indirir (ground_target_view.gd › face_sea). Gerçek deniz üslerindeki gibi:
- karada oluklu sac bakım ambarı, iki katlı liman ofisi, raylı liman vinci (portal ayaklar, döner kabin, bom, kanca),
  konteynerler, rıhtım kenarında babalar ve sarı emniyet şeridi, aydınlatma direği;
- denize uzanan kazıklı iskele (babalar, dikey ve yüzer usturmaçalar, lambalar, uçta fener);
- iskelenin iki yanında bağlı iki hücumbot/korvet: V gövde, su hattında siyah şerit, gizli (eğik yüzlü) üst yapı,
  köprü camları, piramit direk, baca, baş topu, korkuluk, can salı kapları, palamar halatları.
  ShipA hava savunmalıdır: dikey atış hücreleri, yakın savunma topu (CIWS), ateş kontrol radarı ve direkte dönen
  3B arama radarı ("Dish"). ShipB'de gemisavar füze kanisterleri ve sabit seyir radarı vardır.

Gruplar (oyunda hasar sırası, target_models.gd › NAVAL_PARTS): ContA (1), ContB, Office (2), ShipA (+ Dish durur),
ShedRoof, Crane (3), ShipB, Shed (4). Afloat (iskele) yıkılmaz.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402
from structure_kit import solid, box, cbox, slab, prism_z, bar  # noqa: E402

from mathutils import Vector  # noqa: E402

PAD = 0.32
QUAY_X = 17.6
SHED = (-16.8, -5.0, -13.8, -3.6)
SHED_EAVE, SHED_RIDGE = 6.0, 7.6
PIER = (8.0, 50.0, 1.8, 2.5)   # x başı, x sonu, yarı genişlik, güverte üstü (deniz yüzeyinden)
SHIP_L = 30.0
SHIPS = [("ShipA", 18.0, -6.0, True), ("ShipB", 19.0, 6.0, False)]   # ad, kıç x, eksen z, hava savunmalı
CONTAINER = (6.06, 2.59, 2.44)

COLORS = {
    "concrete": (0.56, 0.55, 0.52, 1.0),
    "plaster": (0.6, 0.57, 0.5, 1.0),
    "sheet_x": (0.58, 0.6, 0.56, 1.0),
    "sheet_z": (0.58, 0.6, 0.56, 1.0),
    "roof": (0.42, 0.45, 0.43, 1.0),
    "steel": (0.32, 0.34, 0.33, 1.0),
    "door": (0.27, 0.31, 0.2, 1.0),
    "glass": (0.1, 0.13, 0.15, 1.0),
    "white": (0.8, 0.8, 0.78, 1.0),
    "hull": (0.5, 0.53, 0.55, 1.0),
    "deck": (0.27, 0.28, 0.29, 1.0),
    "boot": (0.07, 0.07, 0.07, 1.0),
    "crane": (0.78, 0.6, 0.12, 1.0),
    "yellow": (0.8, 0.62, 0.12, 1.0),
    "rubber": (0.04, 0.04, 0.04, 1.0),
    "cont_olive": (0.29, 0.33, 0.21, 1.0),
    "cont_sand": (0.6, 0.52, 0.36, 1.0),
    "cont_grey": (0.45, 0.47, 0.46, 1.0),
    "dark": (0.06, 0.06, 0.06, 1.0),
    "lamp": (0.85, 0.85, 0.8, 1.0),
    "red": (0.6, 0.1, 0.08, 1.0),
    "green": (0.1, 0.5, 0.2, 1.0),
}
model_kit.COLORS.update(COLORS)
model_kit.AO_DISTANCE = 2.5


# --- Kara ----------------------------------------------------------------------------------------------------------

def build_shed(root):
    x0, x1, z0, z1 = SHED
    xm = (x0 + x1) / 2
    base, eave, ridge = PAD + 0.4, PAD + SHED_EAVE, PAD + SHED_RIDGE
    box("ShedPlinth", (x0 - 0.05, PAD - 0.2, z0 - 0.05), (x1 + 0.05, base, z1 + 0.05), "concrete", root)
    t = 0.15
    # Mahya z boyunca (kapılar rıhtıma, doğuya bakar)
    for name, x in (("W", x0), ("E", x1 - t)):
        box("ShedWall" + name, (x, base, z0), (x + t, eave, z1), "sheet_z", root)
    zm = (z0 + z1) / 2
    for name, z in (("N", z0), ("S", z1 - t)):
        prism_z("ShedGable" + name, z, z + t, [(x0, base), (x1, base), (x1, eave), (xm, ridge), (x0, eave)], "sheet_x", root)
    for x in (x0, x1):
        for z in (z0, z1):
            cbox("ShedCorner%d%d" % (int(x), int(z)), (x, (base + eave) / 2, z), (0.22, eave - base, 0.22), "steel", root)
    for k, z in enumerate((-11.2, -6.4)):   # iki sarmal kepenk
        box("ShedShutter%d" % k, (x1, PAD + 0.02, z - 1.8), (x1 + 0.06, PAD + 4.4, z + 1.8), "sheet_x", root)
        cbox("ShedShutterBox%d" % k, (x1 + 0.2, PAD + 4.7, z), (0.4, 0.6, 4.0), "steel", root)
    for k, z in enumerate((-12.6, -8.8, -5.0)):
        cbox("ShedWindowW%d" % k, (x0 - 0.02, eave - 1.0, z), (0.06, 0.7, 2.0), "glass", root)
    cbox("ShedDoor", (x1 + 0.03, PAD + 1.05, -4.4), (0.06, 2.1, 1.0), "door", root)
    for z in (z0 + 0.3, z1 - 0.3):
        cbox("ShedPipe%d" % int(z), (x1 + 0.45, (PAD + eave) / 2, z), (0.1, eave - PAD, 0.1), "steel", root)
    marker("ShedAxis", (xm, PAD, zm), root)
    # Çatı: iki eğik levha, mahya, havalandırmalar, oluklar
    over = 0.35
    drop = over * (ridge - eave) / (xm - x0)
    for name, x in (("W", x0 - over), ("E", x1 + over)):
        slab("ShedRoof" + name, (x, eave - drop, z0 - 0.3), (x, eave - drop, z1 + 0.3), (xm, ridge, z0 - 0.3), 0.12, "roof", root)
    cbox("ShedRoofRidge", (xm, ridge + 0.1, zm), (0.5, 0.14, z1 - z0 + 0.6), "steel", root)
    for k, z in enumerate((-11.5, -6.0)):
        cbox("ShedRoofVent%d" % k, (xm, ridge + 0.45, z), (1.0, 0.55, 1.4), "steel", root)
    for name, x in (("W", x0 - over), ("E", x1 + over)):
        cbox("ShedRoofGutter" + name, (x, eave - drop - 0.08, zm), (0.16, 0.16, z1 - z0 + 0.6), "steel", root)
    marker("ShedRoofAxis", (xm, eave, zm), root)


def build_office(root):
    x0, x1, z0, z1 = -2.5, 3.5, -13.8, -9.0
    top = PAD + 6.4
    box("OfficeWalls", (x0, PAD - 0.2, z0), (x1, top, z1), "plaster", root)
    box("OfficeRoof", (x0 - 0.15, top, z0 - 0.15), (x1 + 0.15, top + 0.25, z1 + 0.15), "concrete", root)
    for name, lo, hi in (("N", (x0 - 0.15, z0 - 0.15), (x1 + 0.15, z0 + 0.03)), ("S", (x0 - 0.15, z1 - 0.03), (x1 + 0.15, z1 + 0.15)),
                         ("W", (x0 - 0.15, z0 - 0.15), (x0 + 0.03, z1 + 0.15)), ("E", (x1 - 0.03, z0 - 0.15), (x1 + 0.15, z1 + 0.15))):
        box("OfficeParapet" + name, (lo[0], top + 0.25, lo[1]), (hi[0], top + 0.7, hi[1]), "concrete", root)
    for floor in range(2):
        y = PAD + 1.7 + floor * 3.1
        cbox("OfficeBand%d" % floor, ((x0 + x1) / 2, y + 1.3, z1 + 0.02), (x1 - x0 + 0.04, 0.15, 0.06), "concrete", root)
        for k, x in enumerate((-1.4, 0.5, 2.4)):
            if floor == 0 and k == 1:
                continue
            cbox("OfficeWindowS%d%d" % (floor, k), (x, y, z1 + 0.02), (1.2, 1.0, 0.06), "glass", root)
        for k, z in enumerate((-12.4, -10.4)):
            cbox("OfficeWindowE%d%d" % (floor, k), (x1 + 0.02, y, z), (0.06, 1.0, 1.2), "glass", root)
    cbox("OfficeDoor", (0.5, PAD + 1.05, z1 + 0.03), (1.0, 2.1, 0.06), "door", root)
    cbox("OfficeCanopy", (0.5, PAD + 2.45, z1 + 0.5), (1.8, 0.1, 1.0), "concrete", root)
    # Çatıda anten direği ve sabit liman gözetleme radarı
    foot = Vector((2.4, top + 0.25, -12.8))
    cylinder("OfficeMast", foot, foot + Vector((0, 4.5, 0)), 0.06, "steel", root, sides=8)
    bar("OfficeMastYard", foot + Vector((0, 3.8, -0.8)), foot + Vector((0, 3.8, 0.8)), 0.03, "steel", root)
    cbox("OfficeRadar", foot + Vector((0, 4.65, 0)), (0.2, 0.18, 1.6), "white", root)
    marker("OfficeAxis", ((x0 + x1) / 2, PAD, (z0 + z1) / 2), root)


def container(name, centre, colour, root, yaw=0.0):
    L, H, W = CONTAINER
    c = Vector(centre)
    cbox(name, c + Vector((0, H / 2, 0)), (L, H, W), colour, root, yaw)
    cs, sn = math.cos(yaw), math.sin(yaw)
    for k, dz in enumerate((-0.85, -0.3, 0.3, 0.85)):
        p = c + Vector(((L / 2 + 0.02) * cs + dz * sn, H / 2, -(L / 2 + 0.02) * sn + dz * cs))
        cbox("%sBar%d" % (name, k), p, (0.04, H - 0.3, 0.04), "steel", root, yaw)


def build_containers(root):
    H = CONTAINER[1]
    container("ContA1", (-1.0, PAD, 10.8), "cont_olive", root)
    container("ContA2", (-1.0, PAD, 13.4), "cont_grey", root, 0.02)
    container("ContA3", (-1.0, PAD + H, 10.9), "cont_sand", root, -0.04)
    marker("ContAAxis", (-1.0, PAD, 12.1), root)
    container("ContB1", (5.6, PAD, 10.8), "cont_sand", root, -0.02)
    container("ContB2", (5.6, PAD, 13.4), "cont_olive", root)
    marker("ContBAxis", (5.6, PAD, 12.1), root)


def build_crane(root):
    """Raylı portal liman vinci: dört ayak, portal kirişleri, döner kabin ve makine dairesi, A çerçeve, denize uzanan
    bom ve kanca halatı. Raylar (sabit) rıhtım boyunca z yönündedir."""
    xa, xb, cz = 12.0, 15.6, 7.0
    for k, x in enumerate((xa, xb)):
        bar("RailQuay%d" % k, (x, PAD + 0.04, -3.0), (x, PAD + 0.04, 14.4), 0.06, "steel", root)
    top = PAD + 7.0
    legs = [(xa, cz - 1.8), (xa, cz + 1.8), (xb, cz - 1.8), (xb, cz + 1.8)]
    for k, (x, z) in enumerate(legs):
        cbox("CraneBogie%d" % k, (x, PAD + 0.35, z), (0.7, 0.6, 1.4), "crane", root)
        bar("CraneLeg%d" % k, (x, PAD + 0.6, z), ((xa + xb) / 2 + (x - (xa + xb) / 2) * 0.7, top, z), 0.22, "crane", root)
    for k, z in enumerate((cz - 1.8, cz + 1.8)):
        bar("CranePortalX%d" % k, (xa + 0.5, top, z), (xb - 0.5, top, z), 0.25, "crane", root)
        bar("CraneBrace%d" % k, (xa, PAD + 2.0, z), (xb, PAD + 2.0, z), 0.12, "crane", root)
    for k, x in enumerate((xa + 0.55, xb - 0.55)):
        bar("CranePortalZ%d" % k, (x, top, cz - 1.8), (x, top, cz + 1.8), 0.25, "crane", root)
    xm = (xa + xb) / 2
    cylinder("CraneSlew", (xm, top + 0.25, cz), (xm, top + 0.65, cz), 1.4, "steel", root, sides=20)
    cbox("CraneHouse", (xm - 0.6, top + 1.75, cz), (3.4, 2.2, 2.6), "crane", root)
    cbox("CraneCab", (xm + 1.6, top + 1.4, cz + 1.0), (1.2, 1.5, 1.1), "crane", root)
    cbox("CraneCabGlass", (xm + 2.22, top + 1.6, cz + 1.0), (0.04, 0.8, 0.9), "glass", root)
    cbox("CraneCounter", (xm - 2.6, top + 1.4, cz), (1.0, 1.6, 2.2), "concrete", root)
    apex = Vector((xm - 0.4, top + 6.0, cz))
    for s in (-1, 1):
        bar("CraneAFrame%d" % (s + 1), (xm - 1.6, top + 2.8, cz + s * 0.9), apex, 0.12, "crane", root)
        bar("CraneAFrameB%d" % (s + 1), (xm + 0.8, top + 2.8, cz + s * 0.9), apex, 0.12, "crane", root)
    pivot = Vector((xm + 1.0, top + 1.2, cz))
    tip = Vector((QUAY_X + 12.0, top + 9.0, cz))
    for s in (-1, 1):   # kafes bom: iki ana çubuk, aralarında bağlar
        a, b = pivot + Vector((0, 0, s * 0.45)), tip + Vector((0, 0, s * 0.2))
        bar("CraneBoom%d" % (s + 1), a, b, 0.14, "crane", root)
    for i in range(1, 8):
        p = pivot.lerp(tip, i / 8)
        w = 0.45 + (0.2 - 0.45) * i / 8
        bar("CraneBoomTie%d" % i, p + Vector((0, 0, -w)), p + Vector((0, 0, w)), 0.06, "crane", root)
    bar("CraneStay", apex, tip, 0.04, "dark", root)
    cylinder("CraneHook", tip, tip - Vector((0, 8.0, 0)), 0.03, "dark", root, sides=6)
    cbox("CraneHookBlock", tip - Vector((0, 8.3, 0)), (0.4, 0.6, 0.3), "crane", root)
    marker("CraneAxis", (xm, PAD, cz), root)


def build_quay(root):
    """Rıhtım kenarı (sabit): sarı emniyet şeridi, babalar, aydınlatma direği."""
    hz = 14.6
    box("QuayStripe", (QUAY_X - 0.6, PAD, -hz), (QUAY_X - 0.3, PAD + 0.01, hz), "yellow", root)
    for k, z in enumerate((-12.5, -8.0, -4.0, 4.0, 11.0)):
        p = Vector((QUAY_X - 0.5, PAD, z))
        cylinder("QuayBollard%d" % k, p, p + Vector((0, 0.5, 0)), 0.2, "dark", root, sides=12)
        cylinder("QuayBollardCap%d" % k, p + Vector((0, 0.5, 0)), p + Vector((0, 0.6, 0)), 0.28, "dark", root, sides=12)
    foot = Vector((-3.5, PAD, 3.0))
    tube("QuayLampPole", [(foot, 0.14), (foot + Vector((0, 10.0, 0)), 0.08)], "steel", root, sides=10)
    for s in (-1, 1):
        cbox("QuayLamp%d" % (s + 1), foot + Vector((s * 0.5, 9.9, 0)), (0.6, 0.3, 0.4), "lamp", root)


# --- Deniz (Afloat: y = 0 deniz yüzeyi) ------------------------------------------------------------------------------

def build_pier(root):
    x0, x1, hw, top = PIER
    box("AfloatPierDeck", (x0, top - 0.6, -hw), (x1, top, hw), "concrete", root)
    box("AfloatPierCurbN", (x0, top, -hw), (x1, top + 0.2, -hw + 0.25), "concrete", root)
    box("AfloatPierCurbS", (x0, top, hw - 0.25), (x1, top + 0.2, hw), "concrete", root)
    x = x0 + 10.0
    i = 0
    while x <= x1:   # kazıklar
        for s in (-1, 1):
            cylinder("AfloatPile%d_%d" % (i, s + 1), (x, -8.0, s * (hw - 0.4)), (x, top - 0.6, s * (hw - 0.4)), 0.3, "concrete", root, sides=12)
        x += 4.0
        i += 1
    for k, x in enumerate((22.0, 30.0, 38.0, 46.0)):   # babalar
        for s in (-1, 1):
            p = Vector((x, top + 0.2, s * (hw - 0.45)))
            cylinder("AfloatBollard%d_%d" % (k, s + 1), p, p + Vector((0, 0.45, 0)), 0.17, "dark", root, sides=12)
            cylinder("AfloatBollardCap%d_%d" % (k, s + 1), p + Vector((0, 0.45, 0)), p + Vector((0, 0.53, 0)), 0.24, "dark", root, sides=12)
    for k, x in enumerate((20.0, 26.0, 32.0, 38.0, 44.0)):   # dikey ve yüzer usturmaçalar
        for s in (-1, 1):
            cylinder("AfloatFender%d_%d" % (k, s + 1), (x, 0.3, s * (hw + 0.2)), (x, top - 0.1, s * (hw + 0.2)), 0.2, "rubber", root, sides=10)
            cylinder("AfloatFloat%d_%d" % (k, s + 1), (x - 1.0, 0.25, s * (hw + 0.6)), (x + 1.0, 0.25, s * (hw + 0.6)), 0.42, "rubber", root, sides=14)
    for k, x in enumerate((24.0, 36.0, 48.0)):   # lambalar
        p = Vector((x, top, 0))
        cylinder("AfloatLampPole%d" % k, p, p + Vector((0, 6.0, 0)), 0.08, "steel", root, sides=8)
        cbox("AfloatLamp%d" % k, p + Vector((0, 6.0, 0)), (0.5, 0.25, 0.35), "lamp", root)
    cylinder("AfloatBeacon", (x1 - 0.6, top + 0.2, 0), (x1 - 0.6, top + 2.2, 0), 0.15, "white", root, sides=10)
    cylinder("AfloatBeaconLight", (x1 - 0.6, top + 2.2, 0), (x1 - 0.6, top + 2.5, 0), 0.2, "green", root, sides=10)
    marker("AfloatAxis", (0, 0, 0), root)


def _hull_dims(t):
    """Gövde kesiti: t 0 kıç, 1 baş. Yarı genişlik, güverte yüksekliği, omurga y'si (deniz yüzeyi 0)."""
    if t < 0.45:
        b = 2.9 + 0.35 * math.sin(t / 0.45 * math.pi / 2)
    else:
        b = 3.25 * max(math.cos((t - 0.45) / 0.55 * math.pi / 2), 0.0) ** 0.8
    b = max(b, 0.05)
    d = 2.0 + 0.7 * max(0.0, (t - 0.5) / 0.5) ** 2
    keel = -1.4 if t < 0.75 else -1.4 + 2.6 * ((t - 0.75) / 0.25) ** 1.5
    return b, d, keel


def _hull_ring(x0, z0, x):
    b, d, yk = _hull_dims(x / SHIP_L)
    yc = max(0.35, yk + 0.3 * (d - yk))
    yb = yk + 0.45 * (yc - yk)
    prof = [(b, d), (b * 0.99, (d + yc) / 2), (b * 0.93, yc), (b * 0.62, yb), (0.0, yk)]
    prof = prof + [(-zz, yy) for zz, yy in reversed(prof[:-1])]
    return [Vector((x0 + x, yy, z0 + zz)) for zz, yy in prof]


def deck_y(x):
    return _hull_dims(x / SHIP_L)[1]


def build_ship(name, x0, z0, air_defense, root):
    stations = [0.0, 1.0, 4.0, 8.0, 12.0, 16.0, 20.0, 23.0, 25.5, 27.5, 29.0, 30.0]
    loft(name + "Hull", [_hull_ring(x0, z0, x) for x in stations], "hull", root, sharp_deg=50.0)
    # Su hattında siyah şerit (kıçtan başa doğru, omurga su altındayken)
    rings = []
    for x in [s for s in stations if s <= 24.0]:
        b, d, yk = _hull_dims(x / SHIP_L)
        yb = yk + 0.45 * (0.35 - yk)
        f = 0.45 / (0.35 - yb)
        w_top, w_low = b * 0.93 + 0.012, b * 0.93 + (b * 0.62 - b * 0.93) * f + 0.012
        rings.append([Vector((x0 + x, 0.35, z0 + w_top)), Vector((x0 + x, -0.1, z0 + w_low)),
                      Vector((x0 + x, -0.1, z0 - w_low)), Vector((x0 + x, 0.35, z0 - w_top))])
    loft(name + "Boot", rings, "boot", root, sharp_deg=50.0)
    # Güverte kaplaması (koyu, kaymaz)
    pts = []
    for x in (0.4, 6.0, 12.0, 18.0, 23.0, 26.5):
        b, d, _ = _hull_dims(x / SHIP_L)
        for s in (-1, 1):
            pts += [(x0 + x, d + 0.005, z0 + s * (b - 0.1)), (x0 + x, d + 0.03, z0 + s * (b - 0.1))]
    solid(name + "Deck", pts, "deck", root)
    # Korkuluk: güverte kenarında dikmeler ve iki tel
    for s in (-1, 1):
        prev = None
        for i in range(14):
            x = 0.6 + i * 2.0
            b, d, _ = _hull_dims(x / SHIP_L)
            p = Vector((x0 + x, d, z0 + s * (b - 0.12)))
            bar("%sStanchion%d_%d" % (name, i, s + 1), p, p + Vector((0, 1.0, 0)), 0.02, "steel", root)
            if prev is not None:
                for h in (0.5, 1.0):
                    bar("%sRail%d_%d_%d" % (name, i, s + 1, int(h * 10)), prev + Vector((0, h, 0)), p + Vector((0, h, 0)), 0.015, "steel", root)
            prev = p
    # Üst yapı: eğik yüzlü ana blok, köprü, piramit direk, baca
    d = deck_y(14.0)
    X = lambda x: x0 + x
    solid(name + "Super", [(X(8.0), d, z0 + s * 2.7) for s in (-1, 1)] + [(X(19.0), d, z0 + s * 2.7) for s in (-1, 1)]
          + [(X(8.6), d + 2.6, z0 + s * 2.2) for s in (-1, 1)] + [(X(18.2), d + 2.6, z0 + s * 2.2) for s in (-1, 1)], "hull", root)
    y0, y1 = d + 2.6, d + 4.6
    solid(name + "Bridge", [(X(13.5), y0, z0 + s * 2.2) for s in (-1, 1)] + [(X(18.2), y0, z0 + s * 2.2) for s in (-1, 1)]
          + [(X(13.8), y1, z0 + s * 1.8) for s in (-1, 1)] + [(X(17.4), y1, z0 + s * 1.8) for s in (-1, 1)], "hull", root)
    ya, yb = d + 3.4, d + 4.2
    xa, xb = 18.2 - 0.8 * (ya - y0) / 2.0 + 0.03, 18.2 - 0.8 * (yb - y0) / 2.0 + 0.03
    slab(name + "BridgeGlass", (X(xa), ya, z0 - 1.75), (X(xa), ya, z0 + 1.75), (X(xb), yb, z0 - 1.65), 0.03, "glass", root)
    for s in (-1, 1):
        cbox("%sBridgeSide%d" % (name, s + 1), (X(16.6), d + 3.8, z0 + s * 2.03), (1.4, 0.6, 0.04), "glass", root)
        cbox("%sWing%d" % (name, s + 1), (X(16.4), y0 + 0.05, z0 + s * 2.6), (1.4, 0.1, 0.8), "hull", root)   # köprü kanadı
        bar("%sGun%d" % (name, s + 1), (X(16.2), y0 + 0.9, z0 + s * 2.75), (X(17.4), y0 + 1.0, z0 + s * 2.75), 0.03, "dark", root)
        cylinder("%sGunMount%d" % (name, s + 1), (X(16.3), y0 + 0.1, z0 + s * 2.75), (X(16.3), y0 + 0.9, z0 + s * 2.75), 0.05, "steel", root, sides=6)
    m0, m1 = y1, y1 + 3.2
    solid(name + "Mast", [(X(14.2), m0, z0 + s * 1.2) for s in (-1, 1)] + [(X(16.6), m0, z0 + s * 1.2) for s in (-1, 1)]
          + [(X(14.9), m1, z0 + s * 0.5) for s in (-1, 1)] + [(X(15.9), m1, z0 + s * 0.5) for s in (-1, 1)], "hull", root)
    bar(name + "Yard", (X(15.4), m1 - 0.6, z0 - 1.9), (X(15.4), m1 - 0.6, z0 + 1.9), 0.04, "steel", root)
    for s in (-1, 1):
        tube("%sWhip%d" % (name, s + 1), [((X(15.4), m1 - 0.6, z0 + s * 1.85), 0.025), ((X(15.4), m1 + 2.4, z0 + s * 1.85), 0.008)], "dark", root, sides=6)
    solid(name + "Funnel", [(X(5.6), d, z0 + s * 1.5) for s in (-1, 1)] + [(X(8.2), d, z0 + s * 1.5) for s in (-1, 1)]
          + [(X(6.0), d + 2.6, z0 + s * 1.1) for s in (-1, 1)] + [(X(7.6), d + 2.6, z0 + s * 1.1) for s in (-1, 1)], "hull", root)
    cbox(name + "FunnelTop", (X(6.8), d + 2.63, z0), (1.4, 0.06, 2.0), "dark", root)
    # Baş topu: gizli (eğik yüzlü) kule, namlu
    dg = deck_y(23.5)
    cylinder(name + "GunRing", (X(23.5), dg, z0), (X(23.5), dg + 0.3, z0), 1.0, "hull", root, sides=20)
    solid(name + "Turret", [(X(22.4), dg + 0.3, z0 + s * 1.05) for s in (-1, 1)] + [(X(24.6), dg + 0.3, z0 + s * 0.9) for s in (-1, 1)]
          + [(X(22.7), dg + 1.35, z0 + s * 0.75) for s in (-1, 1)] + [(X(24.0), dg + 1.35, z0 + s * 0.55) for s in (-1, 1)], "hull", root)
    cylinder(name + "Barrel", (X(24.2), dg + 0.85, z0), (X(27.8), dg + 0.97, z0), 0.08, "hull", root, sides=10)
    cylinder(name + "Muzzle", (X(27.6), dg + 0.96, z0), (X(27.9), dg + 0.98, z0), 0.11, "dark", root, sides=10)
    # Can salı kapları (beyaz silindirler) ve baş/kıç babaları, palamar halatları (iskeleye)
    for k, x in enumerate((9.0, 10.4, 11.8)):
        for s in (-1, 1):
            p = Vector((X(x), d + 0.25, z0 + s * 2.85))
            cylinder("%sRaft%d_%d" % (name, k, s + 1), p - Vector((0.55, 0, 0)), p + Vector((0.55, 0, 0)), 0.25, "white", root, sides=10)
    pier_side = 1 if z0 < 0 else -1
    for k, (x, px) in enumerate(((2.0, -3.0), (6.0, 2.0), (21.0, 26.0), (26.5, 30.0))):
        b, dd, _ = _hull_dims(x / SHIP_L)
        p = Vector((X(x), dd, z0 + pier_side * (b - 0.35)))
        cylinder("%sBitt%d" % (name, k), p, p + Vector((0, 0.35, 0)), 0.12, "dark", root, sides=8)
        q = Vector((min(X(px), PIER[1] - 1.0), PIER[3] + 0.6, -pier_side * (PIER[2] - 0.45)))   # iskeledeki baba
        bar("%sLine%d" % (name, k), p + Vector((0, 0.3, 0)), q, 0.03, "dark", root)
    if air_defense:
        _air_defense(name, x0, z0, d, m1, X, root)
    else:
        _surface_fit(name, x0, z0, d, m1, X, root)
    marker(name + "Axis", (X(SHIP_L / 2), 0, z0), root)


def _air_defense(name, x0, z0, d, m1, X, root):
    """Hava savunmalı gemi: dikey atış hücreleri, yakın savunma topu, ateş kontrol radarı, dönen 3B arama radarı."""
    dv = deck_y(20.5)
    box(name + "Vls", (X(19.6), dv, z0 - 1.25), (X(21.5), dv + 0.55, z0 + 1.25), "hull", root)
    for i in range(4):
        for j in range(2):
            cbox("%sVlsHatch%d%d" % (name, i, j), (X(19.85 + j * 0.85 + 0.0), dv + 0.56, z0 - 0.9 + i * 0.6), (0.7, 0.02, 0.5), "dark", root)
    # Yakın savunma topu (CIWS): üst yapının kıç ucunda, kaide, beyaz radar gövdesi ve kubbe, namlu demeti
    c = Vector((X(9.4), d + 2.6, z0))
    cylinder(name + "CiwsBase", c, c + Vector((0, 0.45, 0)), 0.6, "hull", root, sides=16)
    cylinder(name + "CiwsBody", c + Vector((0, 0.45, 0)), c + Vector((0, 1.45, 0)), 0.42, "white", root, sides=16)
    sphere(name + "CiwsDome", c + Vector((0, 1.45, 0)), 0.42, "white", root, stacks=8, sides=16)
    cbox(name + "CiwsMount", c + Vector((0.35, 0.75, 0)), (0.6, 0.55, 0.7), "white", root)
    cylinder(name + "CiwsGun", c + Vector((0.6, 0.72, 0)), c + Vector((2.0, 0.78, 0)), 0.11, "dark", root, sides=10)
    cbox(name + "CiwsDrum", c + Vector((-0.1, 0.65, 0.55)), (0.5, 0.45, 0.3), "hull", root)
    # Ateş kontrol radarı (direğin önünde kubbe) ve dönen arama radarı ("Dish": direk tepesinde)
    sphere(name + "Director", (X(17.0), d + 5.4, z0), 0.45, "white", root, stacks=10, sides=16)
    cylinder(name + "DirectorBase", (X(17.0), d + 4.6, z0), (X(17.0), d + 5.1, z0), 0.25, "hull", root, sides=12)
    for s in (-1, 1):   # aldatıcı atıcılar
        for k in range(3):
            cylinder("%sDecoy%d_%d" % (name, k, s + 1), (X(13.2), d + 2.7 + k * 0.18, z0 + s * 1.9), (X(13.2), d + 3.1 + k * 0.18, z0 + s * 2.3),
                     0.07, "steel", root, sides=6)
    hub = Vector((X(15.4), m1, z0))
    cylinder("DishPedestal", hub, hub + Vector((0, 0.35, 0)), 0.32, "steel", root, sides=14)
    cbox("DishYoke", hub + Vector((0, 0.55, 0)), (0.5, 0.4, 0.6), "steel", root)
    solid("DishArray", [hub + Vector((dx - (0.15 if dy > 0 else 0.0), 0.75 + dy, dz)) for dx in (-0.13, 0.13)
                        for dy in (0.0, 1.0) for dz in (-1.1, 1.1)], "white", root)   # geriye yatık düzlem dizi
    cbox("DishIff", hub + Vector((-0.05, 1.9, 0)), (0.12, 0.14, 2.0), "white", root)
    marker("DishAxis", hub, root)


def _surface_fit(name, x0, z0, d, m1, X, root):
    """Hava savunmasız gemi: gemisavar füze kanisterleri (kıç güvertede çapraz iki çift), sabit seyir radarı."""
    da = deck_y(3.0)
    for k, s in enumerate((-1, 1)):
        for j in range(2):
            z = z0 + s * (0.55 + j * 0.6)
            bar("%sCanister%d%d" % (name, k, j), (X(1.4), da + 0.55, z), (X(4.8), da + 1.5, z), 0.24, "hull", root)
        cbox("%sCanisterFrame%d" % (name, k), (X(2.0), da + 0.3, z0 + s * 0.85), (0.3, 0.6, 1.5), "steel", root)
        cbox("%sCanisterFrameF%d" % (name, k), (X(4.3), da + 0.6, z0 + s * 0.85), (0.3, 1.2, 1.5), "steel", root)
    hub = Vector((X(15.4), m1, z0))
    cylinder(name + "NavPedestal", hub, hub + Vector((0, 0.3, 0)), 0.2, "steel", root, sides=12)
    cbox(name + "NavRadar", hub + Vector((0, 0.42, 0)), (0.18, 0.2, 1.9), "white", root)
    cylinder(name + "Lantern", hub + Vector((0.5, 0, 0)), hub + Vector((0.5, 0.25, 0)), 0.1, "white", root, sides=8)


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    root = empty("Naval")
    marker("NavalOrigin", (0, 0, 0), root)
    build_shed(root)
    build_office(root)
    build_containers(root)
    build_crane(root)
    build_quay(root)
    build_pier(root)
    for name, x0, z0, ad in SHIPS:
        build_ship(name, x0, z0, ad, root)
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("NAVAL parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


main()
