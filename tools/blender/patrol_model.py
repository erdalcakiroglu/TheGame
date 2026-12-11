"""Devriye gemisi (hareketli yer hedefi "ship", 2.0 YER-4) görünüm modelini kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/patrol_model.py -- assets/models/ground/patrol.glb

Ölçüler metredir, koordinatlar Godot düzenindedir: +x baş (gidiş yönü), y yukarı, y = 0 deniz yüzeyi. Gemi görsel
boyuta (40 → yarı boy 16 m) sığar: 32 m boyunda, 6,6 m genişliğinde sert omurgalı hızlı devriye botu. Gerçek
devriye botlarındaki gibi:
- V tabanlı, sert kenarlı (chine) gövde, eğik baş bodoslaması, düz ayna kıç, su hattında siyah şerit, su altı kırmızı
  zehirli boya; baş kasarada parapet, kıçta korkuluk;
- eğik yüzlü üst yapı, öne eğik (yansıma önleyici) köprü camları, köprü kanatlarında iki makineli tüfek, köprü
  üstünde elektro-optik nişangâh ve projektörler, baca, can salı kapları;
- dört ayaklı kafes direk, direk üstünde dönen yüzey arama radarı ("Dish"), seren, seyir fenerleri, kamçı antenler;
- baş güvertede gizli (eğik yüzlü) kuleli top, namlu ("Barrel");
- kıç güvertede kısa menzilli hava savunma fırlatıcısı ("Shorad": kaide, iki yanda ikişer füze tüpü, ortada
  elektro-optik kafa); en kıçta beşikte botu (RHIB, "Rhib") ve bot vinci;
- "Wake": baş dalgası, gövde yanında köpük, kıçta dümen suyu ve iki yana açılan Kelvin dalgaları (oyun gemi
  durunca ya da batınca gizler).

Gruplar (oyunda hasar sırası, target_models.gd › PATROL_PARTS): Dish (1, durur), Shorad (1), Mast, Rhib (2), Super,
Barrel (3), Ship (4: yan yatıp batar). İç içe: Super, Barrel, Shorad, Rhib → Ship; Mast → Super; Dish → Mast.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402
from structure_kit import solid, box, cbox, slab, bar  # noqa: E402

from mathutils import Vector  # noqa: E402

L = 32.0
STERN = -16.0
CUT = -0.08          # su hattı rengi ayrımı (altı kırmızı)
STATIONS = [0.0, 0.5, 2.0, 5.0, 9.0, 13.0, 17.0, 20.0, 23.0, 25.5, 27.5, 29.0, 30.4, 31.4, 32.0]
FOAM_Y = 0.15

COLORS = {
    "hull": (0.5, 0.53, 0.55, 1.0),
    "deck": (0.27, 0.28, 0.29, 1.0),
    "boot": (0.07, 0.07, 0.07, 1.0),
    "anti": (0.42, 0.12, 0.09, 1.0),
    "steel": (0.32, 0.34, 0.33, 1.0),
    "glass": (0.1, 0.13, 0.15, 1.0),
    "white": (0.8, 0.8, 0.78, 1.0),
    "dark": (0.06, 0.06, 0.06, 1.0),
    "tube": (0.18, 0.19, 0.2, 1.0),
    "lamp": (0.85, 0.85, 0.8, 1.0),
    "red": (0.6, 0.1, 0.08, 1.0),
    "green": (0.1, 0.5, 0.2, 1.0),
    "foam": (0.86, 0.9, 0.92, 1.0),
}
model_kit.COLORS.update(COLORS)
model_kit.AO_DISTANCE = 2.0


def _smooth(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


# --- Gövde -----------------------------------------------------------------------------------------------------------

def dims(t):
    """t 0 kıç aynası, 1 baş. Yarı genişlik, güverte y'si, kenar (chine) y'si, omurga y'si."""
    if t < 0.45:
        b = 3.0 + 0.3 * math.sin(t / 0.45 * math.pi / 2)
    else:
        b = 3.3 * max(math.cos((t - 0.45) / 0.55 * math.pi / 2), 0.0) ** 0.75
    b = max(b, 0.04)
    d = 2.3 + (1.0 * ((t - 0.4) / 0.6) ** 2 if t > 0.4 else 0.0)
    keel = -1.5 + 0.3 * max(0.0, 1.0 - t / 0.2)
    if t > 0.7:
        keel = -1.5 + 2.0 * ((t - 0.7) / 0.3) ** 1.6
    chine = max(0.25 + 0.9 * _smooth(0.5, 1.0, t), keel + 0.3)
    return b, d, chine, keel


def deck_y(x):
    return dims((x - STERN) / L)[1]


def half_beam(x):
    return dims((x - STERN) / L)[0]


def _side(t):
    """Gövde kesitinin +z yarısı, güverteden omurgaya (z, y)."""
    b, d, chine, keel = dims(t)
    return [(b, d), (b * 0.985, (d + chine) / 2), (b * 0.94, chine), (b * 0.5, keel + (chine - keel) * 0.35), (0.0, keel)]


def _length(pts):
    return sum(math.dist(pts[i], pts[i + 1]) for i in range(len(pts) - 1))


def _resample(pts, n):
    """Kırık çizgiyi boyunca eşit aralıklı n noktaya böler (uçlar dahil)."""
    total = max(_length(pts), 1e-6)
    out = []
    for k in range(n):
        target = total * k / (n - 1)
        acc = 0.0
        for i in range(len(pts) - 1):
            seg = math.dist(pts[i], pts[i + 1])
            if acc + seg >= target - 1e-9 or i == len(pts) - 2:
                f = 0.0 if seg < 1e-9 else min(max((target - acc) / seg, 0.0), 1.0)
                out.append((pts[i][0] + (pts[i + 1][0] - pts[i][0]) * f, pts[i][1] + (pts[i + 1][1] - pts[i][1]) * f))
                break
            acc += seg
    return out


def _split(t):
    """Kesitin su hattı rengi ayrımının (CUT) üstü ve altı; ikisi de kenardan geçer, sabit nokta sayısıyla."""
    side = _side(t)
    below = side[2:]
    cut_at = None
    for i in range(len(below) - 1):
        (z0, y0), (z1, y1) = below[i], below[i + 1]
        if y0 >= CUT > y1:
            f = (y0 - CUT) / (y0 - y1)
            cut_at = (i, (z0 + (z1 - z0) * f, CUT))
            break
    if cut_at is None:   # başta omurga su üstünde: alt kısım omurgada tek noktaya düşer
        upper = side[:3] + _resample(below, 4)[1:]
        lower = [below[-1]] * 4
    else:
        i, p = cut_at
        upper = side[:3] + _resample(below[:i + 1] + [p], 4)[1:]
        lower = _resample([p] + below[i + 1:], 4)
    return upper, lower


def _ring(x, half):
    return [Vector((x, y, z)) for z, y in half] + [Vector((x, y, -z)) for z, y in reversed(half)]


def _rake(x, y, t):
    """Baş bodoslaması eğik: başta alttaki noktalar kıça kayar."""
    return x - 0.55 * _smooth(0.8, 1.0, t) * (dims(t)[1] - y)


def build_hull(root):
    ups, lows = [], []
    for s in STATIONS:
        t = s / L
        upper, lower = _split(t)
        ups.append([Vector((_rake(STERN + s, p.y, t), p.y, p.z)) for p in _ring(0.0, upper)])
        lows.append([Vector((_rake(STERN + s, p.y, t), p.y, p.z)) for p in _ring(0.0, lower)])
    loft("ShipHull", ups, "hull", root, sharp_deg=32.0)
    loft("ShipBottom", lows, "anti", root, sharp_deg=32.0)
    # Su hattında siyah şerit (CUT'tan 0,45 m yukarı), gövdenin biraz dışında
    rings = []
    for s in STATIONS:
        t = s / L
        b, d, chine, keel = dims(t)
        if keel > CUT - 0.05:
            break
        side = _side(t)
        zs = [_z_at(side, y) + 0.014 for y in (0.45, CUT - 0.02)]
        x = STERN + s
        rings.append([Vector((_rake(x, 0.45, t), 0.45, zs[0])), Vector((_rake(x, CUT - 0.02, t), CUT - 0.02, zs[1])),
                      Vector((_rake(x, CUT - 0.02, t), CUT - 0.02, -zs[1])), Vector((_rake(x, 0.45, t), 0.45, -zs[0]))])
    loft("ShipBoot", rings, "boot", root, sharp_deg=50.0)
    # Güverte kaplaması (koyu, kaymaz), kıç aynadan başa
    rings = []
    for s in [0.15, 3.0, 8.0, 13.0, 18.0, 22.0, 25.5, 28.0, 29.8]:
        x = STERN + s
        b, d, _, _ = dims(s / L)
        w = max(b - 0.09, 0.05)
        rings.append([Vector((x, d + 0.035, w)), Vector((x, d - 0.03, w)), Vector((x, d - 0.03, -w)), Vector((x, d + 0.035, -w))])
    loft("ShipDeck", rings, "deck", root, sharp_deg=50.0)


def _z_at(side, y):
    for i in range(len(side) - 1):
        (z0, y0), (z1, y1) = side[i], side[i + 1]
        if y0 >= y >= y1:
            f = 0.0 if y0 == y1 else (y0 - y) / (y0 - y1)
            return z0 + (z1 - z0) * f
    return side[-1][0]


def build_fittings(root):
    # Baş kasarada parapet (dolu sac) ve üstünde küpeşte; kıçta korkuluk (dikmeler ve iki tel)
    for sgn in (-1, 1):
        outer, inner = [], []
        for s in [17.0, 20.0, 23.0, 25.5, 27.5, 29.0, 30.4, 31.2]:
            x = STERN + s
            b, d, _, _ = dims(s / L)
            outer.append(Vector((x, d, sgn * b)))
            inner.append(Vector((x, d, sgn * max(b - 0.05, 0.0))))
        rings = [[o, o + Vector((0, 0.6, 0)), i + Vector((0, 0.6, 0)), i] for o, i in zip(outer, inner)]
        loft("ShipBulwark%d" % (sgn + 1), rings, "hull", root, sharp_deg=50.0)
        tube("ShipCapRail%d" % (sgn + 1), [(o + Vector((0, 0.62, 0)), 0.04) for o in outer], "steel", root, sides=6)
        prev = None
        for i in range(12):
            x = STERN + 0.3 + i * 1.5
            b, d, _, _ = dims((x - STERN) / L)
            p = Vector((x, d, sgn * (b - 0.1)))
            bar("ShipStanchion%d_%d" % (i, sgn + 1), p, p + Vector((0, 1.0, 0)), 0.02, "steel", root)
            if prev is not None:
                for h in (0.5, 1.0):
                    bar("ShipRail%d_%d_%d" % (i, sgn + 1, int(h * 10)), prev + Vector((0, h, 0)), p + Vector((0, h, 0)), 0.014, "steel", root)
            prev = p
    # Kıç aynada egzoz çıkışları, baş tarafta çapa ve loça
    for sgn in (-1, 1):
        cylinder("ShipExhaust%d" % (sgn + 1), (STERN - 0.02, 0.55, sgn * 1.6), (STERN + 0.05, 0.55, sgn * 1.6), 0.22, "dark", root, sides=12)
        x = 12.6
        b = half_beam(x)
        cbox("ShipAnchor%d" % (sgn + 1), (x, deck_y(x) - 0.45, sgn * (b + 0.02)), (0.6, 0.5, 0.06), "dark", root)
        cylinder("ShipHawse%d" % (sgn + 1), (x + 0.1, deck_y(x) + 0.02, sgn * (b - 0.4)), (x + 0.1, deck_y(x) + 0.12, sgn * (b - 0.4)), 0.14, "dark", root, sides=10)
    # Babalar (koçbaşı)
    for k, x in enumerate((-15.2, -9.5, 2.0, 11.5)):
        for sgn in (-1, 1):
            p = Vector((x, deck_y(x), sgn * (half_beam(x) - 0.35)))
            cylinder("ShipBitt%d_%d" % (k, sgn + 1), p, p + Vector((0, 0.3, 0)), 0.09, "dark", root, sides=8)
    # Baş direği ve fener
    x = 15.0
    bar("ShipJack", (x, deck_y(x) + 0.3, 0), (x, deck_y(x) + 2.0, 0), 0.03, "steel", root)


# --- Üst yapı, direk, radar --------------------------------------------------------------------------------------------

HOUSE = (-4.0, 5.5)
HOUSE_TOP = 4.7
BRIDGE = (0.6, 4.7, 5.1)   # köprü kıç ucu, ön alt, ön üst (öne eğik camlar)
BRIDGE_TOP = 6.9


def _front_x(y):
    return BRIDGE[1] + (BRIDGE[2] - BRIDGE[1]) * (y - HOUSE_TOP) / (BRIDGE_TOP - HOUSE_TOP)


def build_super(root):
    x0, x1 = HOUSE
    solid("SuperHouse", [(x0, 2.1, s * 2.45) for s in (-1, 1)] + [(x1, 2.1, s * 2.35) for s in (-1, 1)]
          + [(x0 + 0.4, HOUSE_TOP, s * 2.1) for s in (-1, 1)] + [(x1 - 0.5, HOUSE_TOP, s * 2.05) for s in (-1, 1)], "hull", root)
    solid("SuperBridge", [(BRIDGE[0], HOUSE_TOP - 0.05, s * 2.05) for s in (-1, 1)] + [(BRIDGE[1], HOUSE_TOP - 0.05, s * 2.05) for s in (-1, 1)]
          + [(BRIDGE[0] + 0.2, BRIDGE_TOP, s * 1.9) for s in (-1, 1)] + [(BRIDGE[2], BRIDGE_TOP, s * 1.9) for s in (-1, 1)], "hull", root)
    cbox("SuperRoof", ((BRIDGE[0] + BRIDGE[2]) / 2 + 0.1, BRIDGE_TOP + 0.04, 0), (BRIDGE[2] - BRIDGE[0] + 0.1, 0.08, 4.0), "steel", root)
    # Köprü camları: önde beş pencere (koyu dikmeler), yanlarda ikişer pencere
    ya, yb = 5.55, 6.5
    for k in range(5):
        z0, z1 = -1.75 + k * 0.7 + 0.04, -1.75 + (k + 1) * 0.7 - 0.04
        slab("SuperGlassF%d" % k, (_front_x(ya) + 0.025, ya, z0), (_front_x(ya) + 0.025, ya, z1), (_front_x(yb) + 0.025, yb, z0), 0.02, "glass", root)
    for sgn in (-1, 1):
        for k in range(2):
            cbox("SuperGlassS%d_%d" % (k, sgn + 1), (2.6 + k * 1.15, 6.02, sgn * 1.99), (0.95, 0.85, 0.04), "glass", root)
        cbox("SuperDoor%d" % (sgn + 1), (-1.6, 3.45, sgn * 2.3), (0.75, 1.75, 0.05), "steel", root)
        cbox("SuperDoorB%d" % (sgn + 1), (1.6, 3.45, sgn * 2.27), (0.75, 1.75, 0.05), "steel", root)
        # Köprü kanadı: platform, korkuluk, makineli tüfek
        cbox("SuperWing%d" % (sgn + 1), (4.0, HOUSE_TOP + 0.03, sgn * 2.45), (1.4, 0.1, 0.8), "hull", root)
        bar("SuperWingRail%d" % (sgn + 1), (3.3, HOUSE_TOP + 1.0, sgn * 2.83), (4.7, HOUSE_TOP + 1.0, sgn * 2.83), 0.02, "steel", root)
        for x in (3.3, 4.7):
            bar("SuperWingPost%d_%d" % (int(x * 10), sgn + 1), (x, HOUSE_TOP, sgn * 2.83), (x, HOUSE_TOP + 1.0, sgn * 2.83), 0.02, "steel", root)
        p = Vector((4.3, HOUSE_TOP, sgn * 2.55))
        cylinder("SuperMgPost%d" % (sgn + 1), p, p + Vector((0, 1.0, 0)), 0.05, "steel", root, sides=8)
        cbox("SuperMgBody%d" % (sgn + 1), p + Vector((0.1, 1.1, 0)), (0.7, 0.16, 0.14), "dark", root)
        cylinder("SuperMgBarrel%d" % (sgn + 1), p + Vector((0.45, 1.12, 0)), p + Vector((1.45, 1.12, 0)), 0.025, "dark", root, sides=6)
        cbox("SuperMgShield%d" % (sgn + 1), p + Vector((0.4, 1.15, 0)), (0.04, 0.4, 0.45), "steel", root)
        # Can salı kapları (beyaz) üst yapının kıç üstünde
        for k in range(2):
            q = Vector((-3.0 + k * 1.3, HOUSE_TOP + 0.3, sgn * 1.5))
            cylinder("SuperRaft%d_%d" % (k, sgn + 1), q - Vector((0.5, 0, 0)), q + Vector((0.5, 0, 0)), 0.27, "white", root, sides=10)
            cbox("SuperRaftRack%d_%d" % (k, sgn + 1), q - Vector((0, 0.22, 0)), (0.9, 0.08, 0.5), "steel", root)
    # Köprü üstü: elektro-optik nişangâh, projektörler; korkuluk
    eo = Vector((4.4, BRIDGE_TOP + 0.08, 0))
    cylinder("SuperEoBase", eo, eo + Vector((0, 0.35, 0)), 0.16, "hull", root, sides=10)
    sphere("SuperEoBall", eo + Vector((0, 0.62, 0)), 0.3, "white", root, stacks=10, sides=16)
    cbox("SuperEoWindow", eo + Vector((0.27, 0.64, 0)), (0.06, 0.18, 0.26), "glass", root)
    for sgn in (-1, 1):
        q = Vector((4.2, BRIDGE_TOP + 0.08, sgn * 1.4))
        cylinder("SuperLightPost%d" % (sgn + 1), q, q + Vector((0, 0.3, 0)), 0.04, "steel", root, sides=6)
        cylinder("SuperLight%d" % (sgn + 1), q + Vector((-0.1, 0.42, 0)), q + Vector((0.22, 0.42, 0)), 0.13, "steel", root, sides=10)
        cylinder("SuperLightLens%d" % (sgn + 1), q + Vector((0.22, 0.42, 0)), q + Vector((0.24, 0.42, 0)), 0.11, "lamp", root, sides=10)
        tube("SuperWhip%d" % (sgn + 1), [((BRIDGE[0] + 0.35, BRIDGE_TOP, sgn * 1.7), 0.025), ((BRIDGE[0] + 0.35, BRIDGE_TOP + 3.2, sgn * 1.7), 0.007)],
             "dark", root, sides=6)
        bar("SuperRoofRail%d" % (sgn + 1), (BRIDGE[0] + 0.3, BRIDGE_TOP + 0.9, sgn * 1.85), (BRIDGE[2] - 0.2, BRIDGE_TOP + 0.9, sgn * 1.85), 0.018, "steel", root)
    # Baca: üst yapının kıç ucunda eğik gövde, koyu ağız
    solid("SuperFunnel", [(-3.5, HOUSE_TOP - 0.1, s * 0.75) for s in (-1, 1)] + [(-1.8, HOUSE_TOP - 0.1, s * 0.75) for s in (-1, 1)]
          + [(-3.6, HOUSE_TOP + 1.4, s * 0.55) for s in (-1, 1)] + [(-2.4, HOUSE_TOP + 1.4, s * 0.55) for s in (-1, 1)], "hull", root)
    cbox("SuperFunnelTop", (-3.0, HOUSE_TOP + 1.43, 0), (1.1, 0.06, 1.0), "dark", root)


MAST_X = 2.0
MAST_FOOT, MAST_TOP = BRIDGE_TOP + 0.08, 10.0
POLE_TOP = 11.2


def build_mast(root):
    """Dört ayaklı kafes direk, platform, direk üstünde dönen yüzey arama radarı ("Dish")."""
    def leg(sx, sz, y):
        f = (y - MAST_FOOT) / (MAST_TOP - MAST_FOOT)
        w = 0.65 - 0.4 * f
        return Vector((MAST_X + sx * w, y, sz * w))
    levels = [MAST_FOOT, 7.9, 8.9, MAST_TOP]
    corners = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    for k, (sx, sz) in enumerate(corners):
        bar("MastLeg%d" % k, leg(sx, sz, MAST_FOOT), leg(sx, sz, MAST_TOP), 0.05, "hull", root)
    for i in range(len(levels) - 1):
        for k in range(4):
            a, b = corners[k], corners[(k + 1) % 4]
            bar("MastBrace%d_%d" % (i, k), leg(a[0], a[1], levels[i]), leg(b[0], b[1], levels[i + 1]), 0.022, "hull", root)
            bar("MastRing%d_%d" % (i, k), leg(a[0], a[1], levels[i + 1]), leg(b[0], b[1], levels[i + 1]), 0.025, "hull", root)
    cbox("MastPlatform", (MAST_X, MAST_TOP + 0.04, 0), (1.3, 0.08, 1.3), "steel", root)
    cylinder("MastPole", (MAST_X, MAST_TOP, 0), (MAST_X, POLE_TOP, 0), 0.09, "hull", root, sides=10)
    yard = MAST_TOP + 0.55
    bar("MastYard", (MAST_X, yard, -1.25), (MAST_X, yard, 1.25), 0.04, "steel", root)
    for sgn, col in ((-1, "red"), (1, "green")):
        sphere("MastLight%d" % (sgn + 1), (MAST_X, yard + 0.12, sgn * 1.2), 0.07, col, root, stacks=6, sides=8)
    for sgn in (-1, 1):   # direk önünde küçük anten kutuları
        cbox("MastBox%d" % (sgn + 1), (MAST_X + 0.55, 8.9, sgn * 0.35), (0.25, 0.4, 0.25), "white", root)
    marker("MastAxis", (MAST_X, MAST_FOOT, 0), root)
    # Dönen radar: kaide, dişli kutusu, yarıklı dalga kılavuzu dizisi (uzun, ince)
    hub = Vector((MAST_X, POLE_TOP, 0))
    cylinder("DishPedestal", hub, hub + Vector((0, 0.22, 0)), 0.17, "steel", root, sides=12)
    cbox("DishGearbox", hub + Vector((0, 0.32, 0)), (0.45, 0.2, 0.35), "white", root)
    cbox("DishArray", hub + Vector((0, 0.55, 0)), (0.16, 0.3, 2.6), "white", root)
    cbox("DishFace", hub + Vector((0.085, 0.55, 0)), (0.01, 0.22, 2.5), "dark", root)
    marker("DishAxis", hub, root)


# --- Silahlar, bot -----------------------------------------------------------------------------------------------------

GUN_X = 9.6


def build_gun(root):
    """Baş topu: halka, eğik yüzlü kule (sabit, gövdeyle), namlu ve namlu kalkanı ("Barrel")."""
    y = deck_y(GUN_X) + 0.2   # alçak kaide üstünde: namlu parapetin üstünden geçer
    cylinder("ShipGunRing", (GUN_X, y - 0.3, 0), (GUN_X, y + 0.25, 0), 0.95, "hull", root, sides=20)
    solid("ShipGunHouse", [(GUN_X - 1.1, y + 0.25, s * 1.0) for s in (-1, 1)] + [(GUN_X + 1.15, y + 0.25, s * 0.8) for s in (-1, 1)]
          + [(GUN_X - 0.9, y + 1.35, s * 0.72) for s in (-1, 1)] + [(GUN_X + 0.55, y + 1.2, s * 0.5) for s in (-1, 1)], "hull", root)
    cbox("ShipGunHatch", (GUN_X - 0.4, y + 1.37, 0), (0.5, 0.04, 0.5), "steel", root)
    pivot = Vector((GUN_X + 0.75, y + 0.72, 0))
    solid("BarrelMantlet", [pivot + Vector((dx, dy, dz)) for dx in (-0.2, 0.35) for dy in (-0.22, 0.22) for dz in (-0.2, 0.2)], "hull", root)
    cylinder("BarrelTube", pivot + Vector((0.3, 0, 0)), pivot + Vector((3.3, 0.28, 0)), 0.065, "hull", root, sides=10)
    cylinder("BarrelMuzzle", pivot + Vector((3.2, 0.27, 0)), pivot + Vector((3.55, 0.3, 0)), 0.095, "dark", root, sides=10)
    marker("BarrelAxis", pivot, root)


SHORAD_X = -7.2


def build_shorad(root):
    """Kısa menzilli hava savunma fırlatıcısı: kaide, döner tabla, iki yanda ikişer füze tüpü, ortada E/O kafa."""
    y = deck_y(SHORAD_X)
    base = Vector((SHORAD_X, y, 0))
    cylinder("ShoradBase", base, base + Vector((0, 0.25, 0)), 0.55, "hull", root, sides=16)
    cylinder("ShoradPedestal", base + Vector((0, 0.25, 0)), base + Vector((0, 1.0, 0)), 0.3, "hull", root, sides=14)
    cbox("ShoradYoke", base + Vector((0, 1.15, 0)), (0.55, 0.3, 0.7), "hull", root)
    cbox("ShoradSensor", base + Vector((0.05, 1.45, 0)), (0.45, 0.4, 0.35), "white", root)
    cbox("ShoradLens", base + Vector((0.29, 1.47, 0)), (0.03, 0.2, 0.22), "glass", root)
    pitch = math.radians(12.0)
    axis = Vector((math.cos(pitch), math.sin(pitch), 0))
    for sgn in (-1, 1):
        for j in range(2):
            c = base + Vector((0.0, 1.35 + j * 0.24, sgn * (0.55 + 0.04)))
            a, b = c - axis * 0.85, c + axis * 0.85
            cylinder("ShoradTube%d_%d" % (j, sgn + 1), a, b, 0.11, "hull", root, sides=10)
            cylinder("ShoradCap%d_%d" % (j, sgn + 1), b, b + axis * 0.02, 0.1, "dark", root, sides=10)
        cbox("ShoradArm%d" % (sgn + 1), base + Vector((0, 1.47, sgn * 0.36)), (0.3, 0.12, 0.18), "steel", root)
    marker("ShoradAxis", base, root)


RHIB = (-14.7, -9.2)


def build_rhib(root):
    """Kıç güvertede beşikte sert gövdeli şişme bot: koyu şişme yaka, gri gövde, konsol ve camı, dıştan takma motor."""
    y = deck_y(-12.0) + 0.45
    x0, x1 = RHIB
    solid("RhibHull", [(x0, y + 0.05, s * 0.85) for s in (-1, 1)] + [(x1 - 0.8, y + 0.05, s * 0.75) for s in (-1, 1)]
          + [(x1, y + 0.45, 0)] + [(x0, y + 0.55, s * 1.0) for s in (-1, 1)] + [(x1 - 0.9, y + 0.6, s * 0.95) for s in (-1, 1)]
          + [((x0 + x1) / 2, y - 0.25, 0)], "hull", root)
    pts = []
    cx, r = x1 - 1.6, 0.95
    for k in range(4):   # iskele yanı: kıçtan başa
        pts.append((x0 + 0.1 + (cx - x0 - 0.1) * k / 3, y + 0.72, -r))
    for k in range(1, 8):   # baş: yarım daire, uç biraz kalkık
        ang = -math.pi / 2 + math.pi * k / 8
        pts.append((cx + r * math.cos(ang), y + 0.72 + 0.14 * math.cos(ang), r * math.sin(ang)))
    for k in range(4):   # sancak yanı: baştan kıça
        pts.append((cx - (cx - x0 - 0.1) * k / 3, y + 0.72, r))
    tube("RhibTube", [(Vector(p), 0.25) for p in pts], "tube", root, sides=10)
    cbox("RhibConsole", ((x0 + x1) / 2 + 0.3, y + 0.85, 0), (0.6, 0.7, 0.7), "hull", root)
    slab("RhibScreen", ((x0 + x1) / 2 + 0.6, y + 1.2, -0.35), ((x0 + x1) / 2 + 0.6, y + 1.2, 0.35), ((x0 + x1) / 2 + 0.45, y + 1.55, -0.35), 0.02, "glass", root)
    cbox("RhibEngine", (x0 - 0.15, y + 0.85, 0), (0.4, 0.75, 0.45), "dark", root)
    cbox("RhibEngineLeg", (x0 - 0.2, y + 0.2, 0), (0.15, 0.7, 0.12), "dark", root)
    marker("RhibAxis", ((x0 + x1) / 2, y - 0.25, 0), root)
    # Beşik takozları ve bot vinci (gövdeyle sabit)
    for x in (x0 + 1.0, x1 - 1.5):
        cbox("ShipChock%d" % int(abs(x) * 10), (x, y - 0.25, 0), (0.25, 0.45, 1.4), "steel", root)
    p = Vector((-9.0, deck_y(-9.0), -2.2))
    cylinder("ShipDavitPost", p, p + Vector((0, 2.8, 0)), 0.11, "hull", root, sides=10)
    bar("ShipDavitArm", p + Vector((0, 2.7, 0)), Vector((-11.8, deck_y(-9.0) + 3.3, 0.0)), 0.07, "hull", root)
    bar("ShipDavitWire", Vector((-11.8, deck_y(-9.0) + 3.25, 0.0)), Vector((-11.8, y + 1.0, 0.0)), 0.01, "dark", root)


# --- Dümen suyu --------------------------------------------------------------------------------------------------------

def _foam_band(name, a_in, a_out, b_in, b_out, root):
    """Su yüzeyinde ince köpük parçası: iki uçta iç ve dış kenar (x, z)."""
    pts = []
    for x, z in (a_in, a_out, b_in, b_out):
        pts += [(x, FOAM_Y, z), (x, FOAM_Y + 0.03, z)]
    solid(name, pts, "foam", root)


def _hash(i, salt):
    return (math.sin(i * 12.9898 + salt * 78.233) * 43758.5453) % 1.0


def build_wake(root):
    """Baş dalgası, gövde yanında köpük, kıçta dümen suyu ve Kelvin dalgaları (deniz yüzeyinde, ince)."""
    for sgn in (-1, 1):
        # Baş dalgası: bodoslamadan yana açılan köpük
        xs = [15.4, 14.0, 12.4, 10.6, 8.6, 6.4]
        for k in range(len(xs) - 1):
            a, b = xs[k], xs[k + 1]
            za, zb = half_beam(a) * 0.98, half_beam(b) * 0.98
            wa, wb = 0.15 + k * 0.32, 0.15 + (k + 1) * 0.32
            _foam_band("WakeBow%d_%d" % (k, sgn + 1), (a, sgn * za), (a, sgn * (za + wa)), (b, sgn * zb), (b, sgn * (zb + wb)), root)
        # Gövde yanında ince köpük
        for k in range(6):
            a, b = 6.4 - k * 3.4, 6.4 - (k + 1) * 3.4 + 0.3
            za, zb = half_beam(a) * 0.98, half_beam(max(b, STERN)) * 0.98
            w = 0.35 + 0.3 * _hash(k, sgn + 3)
            _foam_band("WakeSide%d_%d" % (k, sgn + 1), (a, sgn * za), (a, sgn * (za + w)), (b, sgn * zb), (b, sgn * (zb + w * 0.8)), root)
        # Kelvin dalgaları: başta başlayıp ~19° açıyla yana açılan kesik çizgi
        start = Vector((6.0, 0, sgn * 4.4))
        direction = Vector((-math.cos(math.radians(19.5)), 0, sgn * math.sin(math.radians(19.5))))
        for k in range(8):
            a = start + direction * (k * 4.0)
            b = a + direction * (3.6 - 0.2 * k)
            w = 0.5 - 0.035 * k
            n = Vector((0, 0, sgn)) * w
            _foam_band("WakeKelvin%d_%d" % (k, sgn + 1), (a.x, a.z), (a.x + n.x, a.z + n.z), (b.x, b.z), (b.x + n.x, b.z + n.z), root)
    # Kıçta dümen suyu: aynadan geriye açılan, kırık kenarlı köpük; önde kesintisiz, geride ortası açılır
    x = STERN + 0.2
    for k in range(7):
        x1 = x - (2.2 + 0.2 * k)
        w0, w1 = 2.9 + k * 0.45, 2.9 + (k + 1) * 0.45
        gap0 = 0.0 if k < 3 else 0.3 + (k - 3) * 0.35
        gap1 = 0.0 if k < 2 else 0.3 + (k - 2) * 0.35
        for sgn in (-1, 1):
            j0 = 0.15 + 0.6 * _hash(k, sgn + 7)
            j1 = 0.15 + 0.6 * _hash(k + 1, sgn + 7)
            _foam_band("WakeStern%d_%d" % (k, sgn + 1), (x, sgn * gap0), (x, sgn * (w0 - j0)), (x1, sgn * gap1), (x1, sgn * (w1 - j1)), root)
        x = x1
    marker("WakeAxis", (0, 0, 0), root)


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    root = empty("Patrol")
    marker("PatrolOrigin", (0, 0, 0), root)
    build_hull(root)
    build_fittings(root)
    build_super(root)
    build_mast(root)
    build_gun(root)
    build_shorad(root)
    build_rhib(root)
    marker("ShipAxis", (0, 0, 0), root)
    marker("SuperAxis", (0.5, 2.1, 0), root)
    build_wake(root)
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("PATROL parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


main()
