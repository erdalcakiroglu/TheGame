"""Komuta tesisi (sabit yer hedefi "command", 2.0 YER-3) görünüm modelini kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/command_model.py -- assets/models/ground/command.glb

Ölçüler metredir ve oyundaki beton zemine sığar (görsel boyut 40 → zemin ~32 x 27,2 m; zeminin üstü y = PAD).
Koordinatlar Godot düzenindedir (x sağ, y yukarı, +z ön). Gerçek sahra/garnizon komuta yerlerindeki gibi:
- arka ve yan yüzü toprak setle örtülü, kalın döşemeli betonarme sığınak (zırh kapaklı mazgal pencereler, korunaklı
  giriş, önünde beton T-duvarlar, çatıda hava alma ve egzoz bacaları, dış çelik merdiven, korkuluk);
- sığınağın üstünde harekât katı (sıvalı duvar, güneşlikli pencereler, çatıda klima, kamçı antenler, yagi anten);
- üçgen kesitli kafes haberleşme kulesi (panel antenler, mikrodalga çanakları, paratoner, ikaz ışığı);
- kaide üstünde uydu haberleşme çanağı; kızaklı haberleşme kabini ve teleskopik anten direği; jeneratör ve yakıt tankı;
- arka ve doğu kenarda toprak doldurulmuş tel kafes (HESCO) duvar.

Gruplar (oyunda hasar sırası, target_models.gd › COMMAND_PARTS): Tower (1), Roof, Satcom (2), Upper, Shelter, Gen,
HescoE (3), Bunker, Blast (4). Grup dışındaki parçalar (toprak set, kaideler, kuzey HESCO) sabittir.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402
from structure_kit import solid, box, cbox, slab, prism_x, prism_z, bar, dish  # noqa: E402

from mathutils import Vector  # noqa: E402

PAD = 0.32   # beton zeminin üstü (oyunda 0,8 birim)

# Sığınak: x0..x1, z0..z1; duvar ve döşeme üstü (zeminden).
BUNKER = (-9.0, 5.0, -6.0, 3.0)
WALL_TOP = 3.6
SLAB_TOP = 4.1
ENTRANCE_X = -6.5
# Harekât katı (sığınak döşemesinin üstünde).
UPPER = (-7.0, 1.0, -5.0, 2.0)
UPPER_H = 3.2
# Set: sırt yüksekliği (zeminden) ve eteğin uzaklığı.
BERM_TOP = 3.4
BERM_RUN = 5.2
# Kafes kule: ayak merkezi, taban ve tepe çevre yarıçapı, boy, bölme sayısı.
TOWER = (12.0, -9.2)
TOWER_R = (1.4, 0.5)
TOWER_H = 17.0
TOWER_BAYS = 8

COLORS = {
    "concrete": (0.56, 0.55, 0.52, 1.0),
    "plaster": (0.6, 0.57, 0.5, 1.0),
    "steel": (0.32, 0.34, 0.33, 1.0),
    "door": (0.27, 0.31, 0.2, 1.0),
    "glass": (0.1, 0.13, 0.15, 1.0),
    "white": (0.8, 0.8, 0.78, 1.0),
    "olive": (0.29, 0.33, 0.21, 1.0),
    "hesco": (0.6, 0.54, 0.4, 1.0),
    "earth": (0.36, 0.38, 0.24, 1.0),
    "dark": (0.06, 0.06, 0.06, 1.0),
    "lamp": (0.85, 0.85, 0.8, 1.0),
    "red": (0.6, 0.1, 0.08, 1.0),
}
model_kit.COLORS.update(COLORS)
model_kit.AO_DISTANCE = 2.5


def build_bunker(root):
    x0, x1, z0, z1 = BUNKER
    wall, top = PAD + WALL_TOP, PAD + SLAB_TOP
    box("BunkerWalls", (x0, PAD - 0.2, z0), (x1, wall, z1), "concrete", root)
    box("BunkerSlab", (x0 - 0.25, wall, z0 - 0.25), (x1 + 0.25, top, z1 + 0.25), "concrete", root)
    # Korunaklı giriş: çelik kapı, kasa, beton saçak, lamba
    ex = ENTRANCE_X
    cbox("BunkerDoor", (ex, PAD + 1.15, z1 + 0.03), (1.4, 2.3, 0.06), "door", root)
    cbox("BunkerDoorFrame", (ex, PAD + 1.2, z1 + 0.01), (1.7, 2.5, 0.04), "steel", root)
    cbox("BunkerCanopy", (ex, PAD + 2.75, z1 + 0.6), (2.4, 0.2, 1.2), "concrete", root)
    cbox("BunkerLamp", (ex, PAD + 2.55, z1 + 0.25), (0.4, 0.14, 0.2), "lamp", root)
    # Mazgal pencereler ve üstlerinde zırh kapakları
    for i, x in enumerate((-3.0, -0.5, 2.0)):
        cbox("BunkerSlitS%d" % i, (x, PAD + 2.5, z1 + 0.02), (1.2, 0.35, 0.06), "glass", root)
        cbox("BunkerShutterS%d" % i, (x, PAD + 2.86, z1 + 0.12), (1.4, 0.08, 0.26), "steel", root)
    for i, z in enumerate((-4.0, -0.8)):
        cbox("BunkerSlitE%d" % i, (x1 + 0.02, PAD + 2.5, z), (0.06, 0.35, 1.2), "glass", root)
        cbox("BunkerShutterE%d" % i, (x1 + 0.12, PAD + 2.86, z), (0.26, 0.08, 1.4), "steel", root)
    # Çatı: hava alma kuleleri (panjurlu), egzoz bacası
    for i, z in enumerate((-4.6, 1.4)):
        cbox("BunkerVent%d" % i, (3.3, top + 0.5, z), (1.2, 1.0, 1.2), "concrete", root)
        cbox("BunkerVentLouvre%d" % i, (3.92, top + 0.55, z), (0.04, 0.6, 0.9), "dark", root)
        cbox("BunkerVentCap%d" % i, (3.3, top + 1.06, z), (1.5, 0.12, 1.5), "concrete", root)
    cylinder("BunkerStack", (4.4, top, -5.3), (4.4, top + 2.4, -5.3), 0.14, "steel", root, sides=12)
    cylinder("BunkerStackCap", (4.4, top + 2.4, -5.3), (4.4, top + 2.5, -5.3), 0.24, "steel", root, sides=12)
    # Korkuluk (döşeme kenarında; doğuda merdiven ağzı açık)
    edge = [((x0 - 0.1, z0 - 0.1), (x1 + 0.1, z0 - 0.1)), ((x1 + 0.1, z0 - 0.1), (x1 + 0.1, -3.0)),
            ((x1 + 0.1, -1.8), (x1 + 0.1, z1 + 0.1)), ((x1 + 0.1, z1 + 0.1), (x0 - 0.1, z1 + 0.1)),
            ((x0 - 0.1, z1 + 0.1), (x0 - 0.1, z0 - 0.1))]
    for k, ((ax, az), (bx, bz)) in enumerate(edge):
        a, b = Vector((ax, top, az)), Vector((bx, top, bz))
        n = max(1, int((b - a).length / 1.6))
        for i in range(n + 1):
            p = a + (b - a) * (i / n)
            bar("BunkerRailPost%d_%d" % (k, i), p, p + Vector((0, 1.0, 0)), 0.025, "steel", root)
        for h in (0.5, 1.0):
            bar("BunkerRail%d_%d" % (k, int(h * 10)), a + Vector((0, h, 0)), b + Vector((0, h, 0)), 0.025, "steel", root)
    # Dış çelik merdiven (doğu yüzü, güneyden kuzeye çıkar) ve sahanlık
    sx0, sx1, sz_low, sz_top = x1 + 0.35, x1 + 1.45, z1 - 0.1, -1.8
    for k, x in enumerate((sx0, sx1)):
        bar("BunkerStairStringer%d" % k, (x, PAD, sz_low), (x, top, sz_top), 0.07, "steel", root)
        bar("BunkerStairHand%d" % k, (x, PAD + 0.95, sz_low), (x, top + 0.95, sz_top), 0.025, "steel", root)
        bar("BunkerStairPost%d" % k, (x, PAD, sz_low), (x, PAD + 0.95, sz_low), 0.025, "steel", root)
    steps = 14
    for i in range(1, steps + 1):
        t = i / (steps + 1)
        cbox("BunkerStairTread%d" % i, ((sx0 + sx1) / 2, PAD + (top - PAD) * t, sz_low + (sz_top - sz_low) * t),
             (sx1 - sx0, 0.05, 0.28), "steel", root)
    box("BunkerStairLanding", (x1 + 0.25, top - 0.08, -3.0), (sx1 + 0.05, top, sz_top), "steel", root)
    bar("BunkerStairLeg", (sx1, PAD, -2.9), (sx1, top - 0.08, -2.9), 0.06, "steel", root)
    marker("BunkerAxis", ((x0 + x1) / 2, PAD, (z0 + z1) / 2), root)


def build_berm(root):
    """Sığınağın kuzey ve batı yüzüne yaslanan toprak set; uçlarda eğimle zemine iner."""
    x0, x1, z0, z1 = BUNKER
    base, crest = PAD - 0.05, PAD + BERM_TOP
    prism_x("BermN", x0, x1, [(z0, base), (z0, crest), (z0 - 0.6, crest), (z0 - BERM_RUN, base)], "earth", root)
    prism_z("BermW", z0, z1, [(x0, base), (x0, crest), (x0 - 0.6, crest), (x0 - BERM_RUN, base)], "earth", root)
    solid("BermNW", [(x0, base, z0), (x0, crest, z0), (x0 - 0.6, crest, z0), (x0, crest, z0 - 0.6), (x0 - 0.6, crest, z0 - 0.6),
                     (x0 - BERM_RUN, base, z0), (x0, base, z0 - BERM_RUN), (x0 - BERM_RUN * 0.72, base, z0 - BERM_RUN * 0.72)],
          "earth", root)
    solid("BermNE", [(x1, base, z0), (x1, crest, z0), (x1, crest, z0 - 0.6), (x1, base, z0 - BERM_RUN),
                     (x1 + BERM_RUN * 0.75, base, z0 - 0.3)], "earth", root)
    solid("BermSW", [(x0, base, z1), (x0, crest, z1), (x0 - 0.6, crest, z1), (x0 - BERM_RUN, base, z1),
                     (x0 - 0.3, base, z1 + BERM_RUN * 0.75)], "earth", root)


def build_blast(root):
    """Girişin önünde üç beton T-duvar."""
    z = BUNKER[3] + 2.2
    for i, x in enumerate((ENTRANCE_X - 1.4, ENTRANCE_X, ENTRANCE_X + 1.4)):
        cbox("BlastBase%d" % i, (x, PAD + 0.17, z), (1.36, 0.34, 1.2), "concrete", root)
        prism_z("BlastStem%d" % i, z - 0.16, z + 0.16, [(x - 0.68, PAD + 0.3), (x + 0.68, PAD + 0.3), (x + 0.68, PAD + 3.2),
                                                        (x - 0.68, PAD + 3.2)], "concrete", root)
        cbox("BlastLug%d" % i, (x, PAD + 3.25, z), (0.3, 0.1, 0.12), "steel", root)
    marker("BlastAxis", (ENTRANCE_X, PAD, z), root)


def build_upper(root):
    x0, x1, z0, z1 = UPPER
    floor = PAD + SLAB_TOP
    top = floor + UPPER_H
    box("UpperWalls", (x0, floor, z0), (x1, top, z1), "plaster", root)
    box("UpperSkirt", (x0 - 0.04, floor, z0 - 0.04), (x1 + 0.04, floor + 0.3, z1 + 0.04), "concrete", root)
    for i, x in enumerate((-5.5, -3.0, -0.5)):
        cbox("UpperWindowS%d" % i, (x, floor + 1.8, z1 + 0.02), (1.4, 1.0, 0.06), "glass", root)
        cbox("UpperHoodS%d" % i, (x, floor + 2.42, z1 + 0.3), (1.7, 0.08, 0.6), "concrete", root)
    for i, x in enumerate((-5.0, -1.5)):
        cbox("UpperWindowN%d" % i, (x, floor + 1.9, z0 - 0.02), (1.0, 0.8, 0.06), "glass", root)
    cbox("UpperWindowW", (x0 - 0.02, floor + 1.9, -1.5), (0.06, 0.8, 1.2), "glass", root)
    cbox("UpperDoor", (x1 + 0.03, floor + 1.05, -1.0), (0.06, 2.1, 1.0), "door", root)
    cbox("UpperWindowE", (x1 + 0.02, floor + 1.8, 1.0), (0.06, 1.0, 1.0), "glass", root)
    marker("UpperAxis", ((x0 + x1) / 2, floor, (z0 + z1) / 2), root)


def build_roof(root):
    x0, x1, z0, z1 = UPPER
    top = PAD + SLAB_TOP + UPPER_H
    box("RoofSlab", (x0 - 0.15, top, z0 - 0.15), (x1 + 0.15, top + 0.25, z1 + 0.15), "concrete", root)
    t, h = 0.18, 0.45
    for name, lo, hi in (("N", (x0 - 0.15, z0 - 0.15), (x1 + 0.15, z0 - 0.15 + t)), ("S", (x0 - 0.15, z1 + 0.15 - t), (x1 + 0.15, z1 + 0.15)),
                         ("W", (x0 - 0.15, z0 - 0.15), (x0 - 0.15 + t, z1 + 0.15)), ("E", (x1 + 0.15 - t, z0 - 0.15), (x1 + 0.15, z1 + 0.15))):
        box("RoofParapet" + name, (lo[0], top + 0.25, lo[1]), (hi[0], top + 0.25 + h, hi[1]), "concrete", root)
    y = top + 0.25
    for i, x in enumerate((-5.0, -2.6)):   # klima dış üniteleri
        cbox("RoofAC%d" % i, (x, y + 0.4, -3.4), (1.1, 0.8, 0.7), "white", root)
        cylinder("RoofACFan%d" % i, (x, y + 0.4, -3.06), (x, y + 0.4, -3.03), 0.3, "dark", root, sides=16)
    for i, (x, z) in enumerate(((-6.6, -4.6), (0.6, -4.6), (0.6, 1.6))):   # kamçı antenler
        cylinder("RoofWhipBase%d" % i, (x, y, z), (x, y + 0.35, z), 0.08, "steel", root, sides=8)
        tube("RoofWhip%d" % i, [((x, y + 0.35, z), 0.025), ((x, y + 5.0, z), 0.008)], "dark", root, sides=6)
    # Yagi anten: kısa direk, bom ve elemanlar
    foot = Vector((-6.6, y, 1.6))
    cylinder("RoofYagiPole", foot, foot + Vector((0, 3.0, 0)), 0.04, "steel", root, sides=8)
    bar("RoofYagiBoom", foot + Vector((-0.2, 3.0, 0)), foot + Vector((-2.0, 3.0, 0)), 0.02, "steel", root)
    for k in range(6):
        x = -0.35 - k * 0.32
        half = 0.42 - k * 0.025
        bar("RoofYagiEl%d" % k, foot + Vector((x, 3.0, -half)), foot + Vector((x, 3.0, half)), 0.008, "steel", root)
    marker("RoofAxis", ((x0 + x1) / 2, top, (z0 + z1) / 2), root)


def _tower_leg(k, y):
    r = TOWER_R[0] + (TOWER_R[1] - TOWER_R[0]) * y / TOWER_H
    a = math.radians(90 + 120 * k)
    return Vector((TOWER[0] + math.cos(a) * r, PAD + y, TOWER[1] + math.sin(a) * r))


def build_tower(root):
    for k in range(3):   # ayak temelleri (sabit)
        p = _tower_leg(k, 0)
        cbox("Footing%d" % k, (p.x, PAD + 0.15, p.z), (0.7, 0.4, 0.7), "concrete", root)
    for k in range(3):
        bar("TowerLeg%d" % k, _tower_leg(k, 0) + Vector((0, 0.3, 0)), _tower_leg(k, TOWER_H), 0.065, "steel", root)
    bay = TOWER_H / TOWER_BAYS
    for i in range(TOWER_BAYS):
        y0, y1 = i * bay + (0.3 if i == 0 else 0.0), (i + 1) * bay
        for k in range(3):
            n = (k + 1) % 3
            bar("TowerRung%d_%d" % (i, k), _tower_leg(k, y1), _tower_leg(n, y1), 0.03, "steel", root)
            a, b = (k, n) if i % 2 == 0 else (n, k)
            bar("TowerBrace%d_%d" % (i, k), _tower_leg(a, y0), _tower_leg(b, y1), 0.025, "steel", root)
    top = PAD + TOWER_H
    c = Vector((TOWER[0], top, TOWER[1]))
    solid("TowerDeck", [_tower_leg(k, TOWER_H) + Vector((0, dy, 0)) + (_tower_leg(k, TOWER_H) - c) * 0.35
                        for k in range(3) for dy in (0.0, 0.06)], "steel", root)
    for k in range(3):   # tepe korkuluğu
        a = _tower_leg(k, TOWER_H) + (_tower_leg(k, TOWER_H) - c) * 0.35
        b = _tower_leg((k + 1) % 3, TOWER_H) + (_tower_leg((k + 1) % 3, TOWER_H) - c) * 0.35
        bar("TowerDeckPost%d" % k, a, a + Vector((0, 1.0, 0)), 0.025, "steel", root)
        bar("TowerDeckRail%d" % k, a + Vector((0, 1.0, 0)), b + Vector((0, 1.0, 0)), 0.025, "steel", root)
    # Panel antenler: her yüzün dışında, tepeye yakın
    for k in range(3):
        a = math.radians(90 + 120 * k + 60)   # yüz ortasının yönü
        out = Vector((math.cos(a), 0, math.sin(a)))
        y = TOWER_H - 1.6
        r = TOWER_R[0] + (TOWER_R[1] - TOWER_R[0]) * y / TOWER_H
        p = Vector((TOWER[0], PAD + y, TOWER[1])) + out * (r * 0.5 + 0.28)
        cbox("TowerPanel%d" % k, p, (0.32, 1.5, 0.12), "white", root, math.atan2(out.x, out.z))
        bar("TowerPanelArm%d" % k, p - out * 0.28 + Vector((0, 0.5, 0)), p - out * 0.06 + Vector((0, 0.5, 0)), 0.02, "steel", root)
    # Mikrodalga çanakları (radomlu tambur)
    for k, a in enumerate((math.radians(-10), math.radians(160))):
        out = Vector((math.cos(a), 0, math.sin(a)))
        y = TOWER_H - 5.5 - k * 1.6
        r = TOWER_R[0] + (TOWER_R[1] - TOWER_R[0]) * y / TOWER_H
        p = Vector((TOWER[0], PAD + y, TOWER[1])) + out * (r * 0.5 + 0.3)
        cylinder("TowerDrum%d" % k, p, p + out * 0.35, 0.42, "white", root, sides=20)
        bar("TowerDrumArm%d" % k, p - out * 0.45, p, 0.03, "steel", root)
    # Paratoner, kamçı ve ikaz ışığı
    cylinder("TowerRod", c, c + Vector((0, 2.4, 0)), 0.03, "steel", root, sides=6)
    cylinder("TowerBeacon", c + Vector((0, 2.4, 0)), c + Vector((0, 2.65, 0)), 0.09, "red", root, sides=10)
    for k in range(2):
        p = _tower_leg(k, TOWER_H)
        tube("TowerWhip%d" % k, [(p + Vector((0, 0.05, 0)), 0.02), (p + Vector((0, 3.2, 0)), 0.007)], "dark", root, sides=6)
    marker("TowerAxis", (TOWER[0], PAD, TOWER[1]), root)


def build_satcom(root):
    """Uydu haberleşme çanağı: beton kaide ve direk sabit, yansıtıcı ve besleyici (grup) yükseliş açısıyla güneydoğuya bakar."""
    foot = Vector((12.2, PAD, 1.8))
    cbox("PedestalBase", foot + Vector((0, 0.2, 0)), (1.4, 0.4, 1.4), "concrete", root)
    cylinder("PedestalPost", foot + Vector((0, 0.4, 0)), foot + Vector((0, 1.7, 0)), 0.16, "steel", root, sides=14)
    hub = foot + Vector((0, 1.9, 0))
    el, az = math.radians(38), math.radians(20)
    axis = Vector((math.sin(az) * math.cos(el), math.sin(el), math.cos(az) * math.cos(el)))
    radius, depth = 1.2, 0.3
    rim = hub + axis * 0.55
    cbox("SatcomMount", hub, (0.5, 0.4, 0.5), "steel", root)
    bar("SatcomBack", hub, rim - axis * (depth + 0.05), 0.06, "steel", root)
    dish("SatcomReflector", rim, axis, radius, depth, "white", root)
    first, second = frame(axis)
    feed = rim + axis * (radius ** 2 / (4 * depth) - depth)
    for k, d in enumerate((second, -second * 0.5 + first * 0.87, -second * 0.5 - first * 0.87)):   # üç besleyici kolu
        bar("SatcomStrut%d" % k, rim + d * radius * 0.95, feed, 0.015, "steel", root)
    cylinder("SatcomFeed", feed - axis * 0.12, feed + axis * 0.05, 0.08, "steel", root, sides=12)
    marker("SatcomAxis", hub, root)


def build_shelter(root):
    """Kızaklı haberleşme kabini, klima, kapı, kamçı antenler ve teleskopik direk."""
    c = Vector((9.6, PAD, 9.2))
    L, H, W = 4.2, 2.2, 2.3
    for s in (-1, 1):
        cbox("ShelterSkid%d" % (s + 1), c + Vector((0, 0.08, s * (W / 2 - 0.25))), (L + 0.2, 0.16, 0.2), "steel", root)
    cbox("ShelterBox", c + Vector((0, 0.16 + H / 2, 0)), (L, H, W), "olive", root)
    cbox("ShelterDoor", c + Vector((-0.9, 0.16 + 1.0, W / 2 + 0.03)), (0.9, 1.9, 0.06), "olive", root)
    cbox("ShelterStep", c + Vector((-0.9, 0.2, W / 2 + 0.45)), (1.0, 0.06, 0.6), "steel", root)
    cbox("ShelterAC", c + Vector((L / 2 + 0.3, 0.16 + 1.3, 0)), (0.6, 0.9, 1.2), "olive", root)
    cbox("ShelterACGrille", c + Vector((L / 2 + 0.61, 0.16 + 1.3, 0)), (0.02, 0.6, 0.9), "dark", root)
    cbox("ShelterPanel", c + Vector((1.0, 0.16 + 1.0, W / 2 + 0.02)), (0.6, 0.4, 0.05), "dark", root)
    for i, x in enumerate((-L / 2 + 0.3, L / 2 - 0.3)):
        p = c + Vector((x, 0.16 + H, -W / 2 + 0.3))
        cylinder("ShelterWhipBase%d" % i, p, p + Vector((0, 0.25, 0)), 0.07, "steel", root, sides=8)
        tube("ShelterWhip%d" % i, [(p + Vector((0, 0.25, 0)), 0.02), (p + Vector((0, 3.4, 0)), 0.007)], "dark", root, sides=6)
    # Teleskopik direk (kabinin arkasında, üç kademe) ve tepede çok bantlı anten
    m = c + Vector((-1.0, 0, -W / 2 - 0.5))
    cbox("ShelterMastFoot", m + Vector((0, 0.1, 0)), (0.6, 0.2, 0.6), "steel", root)
    for k, (h0, h1, r) in enumerate(((0.2, 3.4, 0.09), (3.3, 6.2, 0.07), (6.1, 8.6, 0.05))):
        cylinder("ShelterMast%d" % k, m + Vector((0, h0, 0)), m + Vector((0, h1, 0)), r, "olive", root, sides=10)
    cylinder("ShelterMastHead", m + Vector((0, 8.6, 0)), m + Vector((0, 9.3, 0)), 0.12, "white", root, sides=12)
    marker("ShelterAxis", c, root)


def build_gen(root):
    """Ses yalıtımlı jeneratör kabini (kızaklı), egzoz, yanında yatık yakıt tankı."""
    c = Vector((-11.8, PAD, 9.4))
    L, H, W = 3.6, 1.9, 1.5
    cbox("GenSkid", c + Vector((0, 0.08, 0)), (L + 0.2, 0.16, W + 0.1), "steel", root)
    cbox("GenBox", c + Vector((0, 0.16 + H / 2, 0)), (L, H, W), "olive", root)
    for s in (-1, 1):
        cbox("GenLouvre%d" % (s + 1), c + Vector((s * (L / 2 + 0.02), 0.16 + 1.0, 0)), (0.04, 1.1, 1.0), "dark", root)
    for i, x in enumerate((-0.8, 0.6)):
        cbox("GenPanel%d" % i, c + Vector((x, 0.16 + 1.0, W / 2 + 0.02)), (1.1, 1.4, 0.04), "olive", root)
    p = c + Vector((1.1, 0.16 + H, -0.3))
    cylinder("GenExhaust", p, p + Vector((0, 0.9, 0)), 0.08, "steel", root, sides=10)
    cbox("GenExhaustCap", p + Vector((0, 0.95, 0.05)), (0.22, 0.04, 0.26), "steel", root)
    t = c + Vector((0, 0, 2.2))
    for x in (-0.8, 0.8):
        cbox("GenSaddle%d" % int(x > 0), t + Vector((x, 0.25, 0)), (0.2, 0.5, 1.0), "steel", root)
    cylinder("GenTank", t + Vector((-1.3, 0.85, 0)), t + Vector((1.3, 0.85, 0)), 0.55, "olive", root, sides=24)
    tube("GenLine", [(t + Vector((0, 0.5, -0.4)), 0.03), (c + Vector((0, 0.3, W / 2 + 0.1)), 0.03)], "dark", root, sides=6)
    marker("GenAxis", c, root)


def hesco(name, a, b, root):
    """Toprak dolu tel kafes duvar: a → b boyunca 1,06 m kalın, 1,37 m yüksek; her metrede tel kafes dikmesi."""
    a, b = Vector(a), Vector(b)
    run = b - a
    yaw = math.atan2(run.x, run.z) - math.pi / 2
    mid = (a + b) / 2
    side = Vector((-run.z, 0, run.x)).normalized()
    length = run.length
    cbox(name + "Body", mid + Vector((0, PAD + 0.685, 0)), (length, 1.37, 1.06), "hesco", root, yaw)
    cbox(name + "Fill", mid + Vector((0, PAD + 1.39, 0)), (length - 0.04, 0.06, 0.98), "earth", root, yaw)
    n = int(round(length / 1.06))
    for i in range(n + 1):
        p = a + run * (i / n)
        for s in (-1, 1):
            q = p + side * s * 0.535
            bar("%sWire%d_%d" % (name, i, s + 1), q + Vector((0, PAD, 0)), q + Vector((0, PAD + 1.37, 0)), 0.012, "steel", root)


def build_hesco(root):
    hesco("HescoN", (-15.2, 0, -12.9), (15.2, 0, -12.9), root)
    hesco("HescoE", (15.2, 0, -12.1), (15.2, 0, 5.0), root)
    marker("HescoEAxis", (15.2, PAD, -3.55), root)


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    root = empty("Command")
    marker("CommandOrigin", (0, 0, 0), root)
    build_bunker(root)
    build_berm(root)
    build_blast(root)
    build_upper(root)
    build_roof(root)
    build_tower(root)
    build_satcom(root)
    build_shelter(root)
    build_gen(root)
    build_hesco(root)
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("COMMAND parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


main()
