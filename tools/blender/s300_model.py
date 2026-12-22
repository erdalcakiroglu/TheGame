"""S-300 PMU1 bataryasının birimlerini kurar, .glb olarak kaydeder.

Çalıştırma: blender -b --factory-startup -P tools/blender/s300_model.py -- assets/models/ground/s300.glb

Kaynak: kullanıcının topladığı görüntüler ve notlar (Desktop/SavunmaSistemleri/S-300). Batarya birkaç araçtan oluşur:
- Fırlatma aracı (5P85SE): dört dingilli MAZ-543M; önde motorun iki yanında iki ayrı kabin, arkada cihaz kutuları.
  Atış düzeninde dört kanister aracın arkasında dik durur (2x2), tabanları yere dayanır; kaldırma kolu ve iki piston.
- Angajman radarı (30N6E1): aynı şasi, cihaz kabini ve arkada dönen anten kabini; üstünde geriye yatık düz faz dizisi.
- Arama radarı (64N6E): yarı römorkta dönen anten kabini ve iki yüzlü büyük dizi (sürekli döner).
- Komuta aracı (54K6E): aynı şaside uzun kapalı kabin, kamçı antenler.
- Alçak irtifa radarı (76N6): yarı römork tabanlı 24 m kafes direğin (40V6M) tepesinde kabin ve üst üste iki düz anten.
Yalnızca ölçü ve biçim; oyuna resim, yazı ya da logo eklenmez.

Birim metre, Godot koordinatı (araç önü −z, y yukarı). Model atış düzenindedir, açılıp kapanmaz.

Fırlatıcı ("S300", x 0): "Tube*" (kanisterler ve kaldırma kolu, "TubeAxis" arka menteşe), gövde "Hull*";
kanister kapakları "Cap00*", "Cap01*", "Cap10*", "Cap11*" (atışta fırlar).
Angajman radarı ("S300Radar", x 8): "Antenna*" ("AntennaAxis"), gövde "Hull*". Arama radarı ("S300Search", x 16):
"Search*" ("SearchAxis"), gövde "Hull*". Komuta ("S300Command", x 24): gövde "Hull*". Alçak irtifa radarı
("S300Low", x 32): "Mast*" (kafes direk ve tepesi, "MastFoot"), gövde "Hull*".
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402
import korkut_model as kk  # noqa: E402
import siper_model as sm  # noqa: E402  (yürüyen aksam, ayak, merdiven yardımcıları)
import thaad_model as th  # noqa: E402  (römork)

import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

model_kit.COLORS.update({
    "paint": (0.20, 0.25, 0.15, 1.0),      # Rus yeşili
    "canister": (0.27, 0.32, 0.20, 1.0),   # kanisterler (bir ton açık)
    "aperture": (0.42, 0.45, 0.36, 1.0),   # anten yüzleri (gri yeşil)
    "dark": (0.06, 0.06, 0.06, 1.0),
    "metal": (0.32, 0.32, 0.30, 1.0),
    "rubber": (0.03, 0.03, 0.03, 1.0),
    "glass": (0.02, 0.05, 0.08, 1.0),
    "grille": (0.10, 0.10, 0.09, 1.0),
    "seam": (0.11, 0.14, 0.08, 1.0),
})

P = kk.P
box = kk.box
solid = kk.solid
xbox = sm.xbox

# MAZ-543M şasi (11,6 m; 8x8)
WHEEL_R = 0.75
TRACK = 1.16
AXLES = (-3.95, -1.75, 1.55, 3.75)
FRONT = -5.85
REAR = 5.75
DECK_Y = 1.62
CAB_Z = (FRONT, -3.75)

# Kanisterler (5P85SE)
HINGE = Vector((0.0, 1.45, 5.55))    # kaldırma kolunun arka menteşesi
TUBE_R = 0.50
TUBE_LEN = 7.80
TUBE_BASE = 0.22
TUBE_X = (-0.56, 0.56)
TUBE_Z = (6.20, 7.28)

LAUNCHER_X, RADAR_X, SEARCH_X, COMMAND_X, LOW_X = 0.0, 8.0, 16.0, 24.0, 32.0


def build_maz(parent):
    """MAZ-543M: dört dingil, motor kaputunun iki yanında ayrı kabinler, tabla, yakıt tankları, çamurluklar."""
    sm.build_running_gear(parent, AXLES, WHEEL_R, TRACK, (FRONT + 0.35, REAR - 0.15))
    box("HullFrame", P(-1.05, 1.20, FRONT + 0.30), P(1.05, DECK_Y, REAR), "paint", parent)
    z0, z1 = CAB_Z
    for side, tag in ((-1, "L"), (1, "R")):
        # Kabin: eğik ön cam, düz tavan, arkaya doğru alçalan arka duvar
        prof = [(0.46, 1.25, z0), (1.48, 1.25, z0), (0.46, 2.05, z0 - 0.02), (1.48, 2.05, z0 - 0.02),
                (0.50, 2.78, z0 + 0.42), (1.44, 2.78, z0 + 0.42), (0.50, 2.80, z1 - 0.20), (1.44, 2.80, z1 - 0.20),
                (0.46, 1.25, z1), (1.48, 1.25, z1), (0.46, 2.55, z1), (1.48, 2.55, z1)]
        solid("HullCab" + tag, [P(side * x, y, z) for x, y, z in prof], "paint", parent)
        # Ön cam (eğik yüzün hemen önünde ince levha) ve yan cam
        solid("HullWindscreen" + tag, [P(side * x, y, z) for x, y, z in (
            (0.56, 2.12, z0 + 0.005), (1.38, 2.12, z0 + 0.005), (0.58, 2.70, z0 + 0.345), (1.36, 2.70, z0 + 0.345),
            (0.56, 2.12, z0 + 0.06), (1.38, 2.12, z0 + 0.06), (0.58, 2.70, z0 + 0.40), (1.36, 2.70, z0 + 0.40))], "glass", parent)
        xbox("HullSideWindow" + tag, side, 1.455, 1.475, 2.12, 2.66, z0 + 0.62, z0 + 1.30, "glass", parent)
        xbox("HullDoorSeam" + tag, side, 1.47, 1.485, 1.32, 2.70, z0 + 1.42, z0 + 1.44, "seam", parent)
        xbox("HullCabHatch" + tag, side, 0.62, 1.30, 2.80, 2.86, z0 + 0.80, z0 + 1.50, "seam", parent)
        box("HullHeadlamp" + tag, P(side * 1.20 - 0.14, 1.36, z0 - 0.03), P(side * 1.20 + 0.14, 1.58, z0 + 0.02), "glass", parent)
        box("HullHeadlampIn" + tag, P(side * 0.82 - 0.10, 1.38, z0 - 0.03), P(side * 0.82 + 0.10, 1.56, z0 + 0.02), "glass", parent)
        xbox("HullStep" + tag, side, 1.20, 1.50, 0.80, 0.87, z0 + 1.50, z0 + 2.00, "dark", parent)
        foot = P(side * 1.48, 2.45, z0 + 0.30)
        tube("HullMirrorArm" + tag, [(foot, 0.022), (foot + Vector((side * 0.30, 0.05, -0.05)), 0.022)], "dark", parent, sides=6)
        c = foot + Vector((side * 0.33, -0.05, -0.06))
        box("HullMirror" + tag, c + Vector((-0.06, -0.26, -0.03)), c + Vector((0.06, 0.16, 0.03)), "dark", parent)
        # Çamurluklar (dingil çiftlerinin üstünde) ve yakıt tankı
        for k, (a, b) in enumerate(((AXLES[0], AXLES[1]), (AXLES[2], AXLES[3]))):
            xbox("HullFender%s%d" % (tag, k), side, 0.90, 1.50, 1.56, 1.66, a - 0.95, b + 0.95, "paint", parent)
        cylinder("HullFuel" + tag, P(side * 1.18, 1.10, -0.55), P(side * 1.18, 1.10, 0.45), 0.34, "paint", parent, sides=14)
        box("HullRearLamp" + tag, P(side * 1.20 - 0.12, 1.25, REAR), P(side * 1.20 + 0.12, 1.37, REAR + 0.03), "glass", parent)
    # Motor kaputu (kabinlerin arasında) ve ön ızgara
    box("HullHood", P(-0.46, 1.25, z0 + 0.02), P(0.46, 2.30, z1), "paint", parent)
    box("HullGrille", P(-0.40, 1.42, z0 - 0.01), P(0.40, 2.16, z0 + 0.02), "grille", parent)
    for k in range(5):
        y = 1.50 + k * 0.14
        box("HullGrilleBar%d" % k, P(-0.40, y, z0 - 0.025), P(0.40, y + 0.04, z0 - 0.01), "paint", parent)
    box("HullHoodVent", P(-0.34, 2.30, z0 + 0.50), P(0.34, 2.36, z0 + 1.60), "grille", parent)
    box("HullBumper", P(-1.50, 0.95, z0 - 0.16), P(1.50, 1.25, z0 + 0.06), "paint", parent)
    for side in (-1, 1):
        box("HullTowHook%d" % side, P(side * 0.55 - 0.06, 1.00, z0 - 0.26), P(side * 0.55 + 0.06, 1.14, z0 - 0.16), "dark", parent)
    cylinder("HullExhaust", P(0.0, 2.30, z1 - 0.35), P(0.0, 2.95, z1 - 0.35), 0.09, "dark", parent, sides=10)


# --- Fırlatma aracı (5P85SE) -----------------------------------------------------------------------

def build_tubes(parent):
    marker("TubeAxis", P(*HINGE), parent)
    for i, x in enumerate(TUBE_X):
        for j, z in enumerate(TUBE_Z):
            tag = "%d%d" % (i, j)
            y0, y1 = TUBE_BASE, TUBE_BASE + TUBE_LEN
            cylinder("TubeCan" + tag, P(x, y0, z), P(x, y1, z), TUBE_R, "canister", parent, sides=20)
            # Kuşaklar: üç kalın çember, aralarında ince halkalar
            for k in range(9):
                y = y0 + 0.35 + k * 0.88
                thick = k in (0, 4, 8)
                cylinder("TubeRib%s%d" % (tag, k), P(x, y, z), P(x, y + (0.14 if thick else 0.06), z), TUBE_R + (0.06 if thick else 0.035),
                         "seam" if thick else "canister", parent, sides=20)
            # Tepe: bombeli kapak (iki kademe) ve kilit halkası
            cylinder("TubeLidRing" + tag, P(x, y1, z), P(x, y1 + 0.08, z), TUBE_R + 0.04, "seam", parent, sides=20)
            # Kapak ayrı gruptur ("Cap<sıra>"): atışta fırlar, altında kanisterin karanlık ağzı ("TubeBore") kalır.
            cylinder("TubeBore" + tag, P(x, y1 + 0.07, z), P(x, y1 + 0.085, z), TUBE_R - 0.07, "dark", parent, sides=20)
            cylinder("Cap%sLid" % tag, P(x, y1 + 0.08, z), P(x, y1 + 0.20, z), TUBE_R - 0.06, "canister", parent, sides=20)
            cylinder("Cap%sTop" % tag, P(x, y1 + 0.20, z), P(x, y1 + 0.27, z), TUBE_R - 0.22, "canister", parent, sides=16)
            # Taban: gaz jeneratörü kutusu ve yer pabucu
            cylinder("TubeFoot" + tag, P(x, 0.0, z), P(x, y0, z), TUBE_R - 0.08, "dark", parent, sides=16)
    # Kaldırma kolu: kanisterlerin önünde dik kafes kiriş, kanister kelepçeleri, menteşe kulakları
    for side in (-1, 1):
        box("TubeBoom%d" % side, P(side * 0.34 - 0.10, HINGE.y - 0.10, 5.45), P(side * 0.34 + 0.10, 6.90, 5.70), "paint", parent)
        box("TubeHingeLug%d" % side, P(side * 0.34 - 0.16, HINGE.y - 0.22, 5.38), P(side * 0.34 + 0.16, HINGE.y + 0.22, 5.76), "dark", parent)
        for k in range(6):   # çapraz kafes
            y = 1.95 + k * 0.85
            cylinder("TubeLattice%d%d" % (side, k), P(side * 0.34, y, 5.58), P(-side * 0.34, y + 0.75, 5.58), 0.035, "paint", parent, sides=6)
    for k, y in enumerate((1.60, 3.90, 6.20)):
        box("TubeClamp%d" % k, P(-1.12, y, 5.62), P(1.12, y + 0.18, 7.85), "paint", parent)
        box("TubeClampTie%d" % k, P(-0.10, y + 0.02, 5.70), P(0.10, y + 0.16, 7.80), "seam", parent)
    box("TubeBoomHead", P(-0.44, 6.90, 5.42), P(0.44, 7.10, 5.74), "paint", parent)
    # Kablo kanalı ve bağlantı kutusu (kolun ön yüzünde)
    box("TubeJunction", P(-0.26, 4.30, 5.33), P(0.26, 4.95, 5.45), "dark", parent)
    cylinder("TubeCable", P(0.0, 2.00, 5.40), P(0.0, 4.30, 5.40), 0.04, "dark", parent, sides=6)
    # İki hidrolik piston: tabladan kolun ortasına (kanisterlerle birlikte devrilir)
    for side in (-1, 1):
        base = P(side * 0.72, DECK_Y + 0.12, 3.05)
        tip = P(side * 0.72, 4.05, 5.52)
        cylinder("TubeRamSleeve%d" % side, base, base.lerp(tip, 0.55), 0.13, "paint", parent, sides=10)
        cylinder("TubeRam%d" % side, base, tip, 0.075, "metal", parent, sides=10)
        box("TubeRamEye%d" % side, P(side * 0.72 - 0.10, 3.95, 5.42), P(side * 0.72 + 0.10, 4.15, 5.60), "dark", parent)


def launcher_vehicle():
    kk.OFFSET = Vector((LAUNCHER_X, 0, 0))
    root = empty("S300")
    marker("S300Origin", P(0, 0, 0.0), root)
    build_maz(root)
    # Kabin arkasında cihaz kabı (F3): panjur, kapı; yanında gaz türbinli güç ünitesi
    box("HullEquipment", P(-1.42, DECK_Y, -3.55), P(1.42, 2.95, -1.45), "paint", parent=root)
    for side in (-1, 1):
        for k in range(6):
            y = 2.00 + k * 0.14
            xbox("HullEquipLouver%d%d" % (side, k), side, 1.42, 1.44, y, y + 0.06, -3.30, -2.45, "grille", root)
        xbox("HullEquipDoor%d" % side, side, 1.42, 1.435, DECK_Y + 0.12, 2.80, -2.30, -1.65, "seam", root)
    box("HullEquipRoof", P(-0.80, 2.95, -3.20), P(0.80, 3.08, -1.90), "paint", root)
    box("HullPower", P(-1.38, DECK_Y, -1.30), P(-0.25, 2.55, 0.30), "paint", root)
    for k in range(5):
        y = 1.90 + k * 0.12
        xbox("HullPowerLouver%d" % k, -1, 1.38, 1.40, y, y + 0.05, -1.10, 0.10, "grille", root)
    cylinder("HullPowerExhaust", P(-0.80, 2.55, -0.20), P(-0.80, 2.95, -0.20), 0.08, "dark", root, sides=10)
    box("HullLocker", P(0.30, DECK_Y, -1.30), P(1.38, 2.30, 0.30), "paint", root)
    xbox("HullLockerDoor", 1, 1.38, 1.395, DECK_Y + 0.10, 2.20, -1.15, 0.15, "seam", root)
    # Kanister beşiği (yürüyüşte kanisterlerin oturduğu yataklar) ve tabla üstü kafes
    for side in (-1, 1):
        box("HullCradle%d" % side, P(side * 0.95 - 0.10, DECK_Y, 0.60), P(side * 0.95 + 0.10, DECK_Y + 0.28, 5.40), "paint", root)
    for k, z in enumerate((0.75, 2.20, 3.65, 5.10)):
        box("HullSaddle%d" % k, P(-1.25, DECK_Y + 0.28, z - 0.10), P(1.25, DECK_Y + 0.46, z + 0.10), "dark", root)
    for side in (-1, 1):   # kabin üstüne uzanan boru kafes (yürüyüşte kanister burunlarını korur)
        a = P(side * 1.30, 2.95, -3.40)
        b = P(side * 1.30, 3.75, -3.40)
        c = P(side * 1.30, 3.75, -1.60)
        d = P(side * 1.30, 2.95, -1.60)
        tube("HullCage%d" % side, [(a, 0.035), (b, 0.035), (c, 0.035), (d, 0.035)], "paint", root, sides=6)
        cylinder("HullCageBrace%d" % side, a, c, 0.028, "paint", root, sides=6)
    for k, z in enumerate((-3.40, -1.60)):
        cylinder("HullCageTie%d" % k, P(-1.30, 3.75, z), P(1.30, 3.75, z), 0.035, "paint", root, sides=6)
    build_tubes(root)
    sm.build_jacks(root, (("FL", -1, -0.95), ("FR", 1, -0.95), ("RL", -1, 5.35), ("RR", 1, 5.35)), 1.62)
    kk.OFFSET = Vector()


# --- 30N6E1 angajman radarı -------------------------------------------------------------------------

def build_engagement_antenna(parent):
    axis = P(0.0, DECK_Y + 0.22, 3.55)
    marker("AntennaAxis", axis, parent)
    # Dönen anten kabini (F1)
    box("AntennaCabin", P(-1.38, DECK_Y + 0.22, 2.25), P(1.38, 3.95, 4.85), "paint", parent)
    for side in (-1, 1):
        xbox("AntennaCabinDoor%d" % side, side, 1.38, 1.395, DECK_Y + 0.40, 3.70, 3.10, 3.90, "seam", parent)
        for k in range(5):
            y = 2.60 + k * 0.15
            xbox("AntennaCabinLouver%d%d" % (side, k), side, 1.38, 1.40, y, y + 0.06, 4.05, 4.70, "grille", parent)
    box("AntennaCabinRoof", P(-1.10, 3.95, 2.60), P(1.10, 4.08, 4.60), "paint", parent)
    # Düz faz dizisi: kabinin ön üst kenarından yukarı, üstü geriye yatık (~28°)
    hinge = Vector((0.0, 3.95, 2.45))
    tilt = math.radians(28.0)
    up = Vector((0.0, math.cos(tilt), math.sin(tilt)))
    back = Vector((0.0, -math.sin(tilt), math.cos(tilt)))
    w, h, t = 2.80, 2.80, 0.34

    def A(x, v, n):
        return P(*(hinge + Vector((x, 0, 0)) + up * v + back * n))

    def apart(name, xs, vs, ns, mat):
        return solid(name, [A(x, v, n) for x in xs for v in vs for n in ns], mat, parent)

    apart("AntennaBody", (-w / 2, w / 2), (0.10, h + 0.10), (0.0, t), "paint")
    apart("AntennaFace", (-w / 2 + 0.12, w / 2 - 0.12), (0.22, h - 0.02), (-0.04, 0.0), "aperture")
    apart("AntennaRim", (-w / 2 - 0.05, w / 2 + 0.05), (0.06, h + 0.14), (0.05, 0.16), "seam")
    apart("AntennaBack", (-w / 2 + 0.35, w / 2 - 0.35), (0.40, h - 0.30), (t, t + 0.40), "paint")
    for k in range(4):
        v = 0.65 + k * 0.50
        apart("AntennaFin%d" % k, (-w / 2 + 0.45, w / 2 - 0.45), (v, v + 0.07), (t + 0.40, t + 0.48), "grille")
    # Üstte küçük yardımcı diziler (yan lob bastırma) ve altta besleme boynuzu
    for side in (-1, 1):
        apart("AntennaAux%d" % side, (side * 0.95 - 0.28, side * 0.95 + 0.28), (h + 0.14, h + 0.50), (0.0, 0.14), "aperture")
        cylinder("AntennaBrace%d" % side, A(side * 1.05, 1.90, t + 0.20), P(side * 1.05, 3.98, 4.10), 0.06, "metal", parent, sides=8)
    feed = A(0.0, -0.05, -0.75)
    solid("AntennaFeed", [feed + Vector((x, y, z)) for x in (-0.22, 0.22) for y in (-0.14, 0.14) for z in (-0.18, 0.18)], "dark", parent)
    cylinder("AntennaFeedArm", A(0.0, 0.10, 0.0), feed, 0.05, "metal", parent, sides=8)


def radar_vehicle():
    kk.OFFSET = Vector((RADAR_X, 0, 0))
    root = empty("S300Radar")
    marker("S300RadarOrigin", P(0, 0, 0.0), root)
    build_maz(root)
    # Sabit cihaz kabini (F2): kapılar, panjur, tepe havalandırması, merdiven
    box("HullShelter", P(-1.42, DECK_Y, -3.55), P(1.42, 3.55, 1.95), "paint", root)
    for side in (-1, 1):
        for k, z in enumerate((-3.10, -1.30)):
            xbox("HullDoor%d%d" % (side, k), side, 1.42, 1.435, DECK_Y + 0.15, 3.35, z, z + 0.90, "seam", root)
        for k in range(7):
            y = 2.20 + k * 0.15
            xbox("HullLouver%d%d" % (side, k), side, 1.42, 1.44, y, y + 0.06, 0.40, 1.70, "grille", root)
    box("HullRoofUnit", P(-0.90, 3.55, -2.60), P(0.90, 3.80, -0.90), "paint", root)
    sm.ladder("HullShelterLadder", P(1.52, 0.30, -0.10), P(1.52, 3.50, -0.10), 0.40, 8, root)
    # Döner tabla
    cylinder("HullTurntable", P(0, DECK_Y, 3.55), P(0, DECK_Y + 0.14, 3.55), 1.30, "dark", root, sides=28)
    cylinder("HullBearing", P(0, DECK_Y + 0.12, 3.55), P(0, DECK_Y + 0.22, 3.55), 1.38, "metal", root, sides=32)
    build_engagement_antenna(root)
    sm.build_jacks(root, (("FL", -1, -0.95), ("FR", 1, -0.95), ("RL", -1, 5.35), ("RR", 1, 5.35)), 1.62, "Leg")
    kk.OFFSET = Vector()


# --- 64N6E arama radarı -----------------------------------------------------------------------------

S_DECK = 1.40
S_Z = (-6.20, 6.40)


def build_search_antenna(parent):
    axis = P(0.0, S_DECK + 0.28, 0.30)
    marker("SearchAxis", axis, parent)
    # Dönen anten kabini (F6) ve iki yanında verici kutuları
    box("SearchCabin", P(-1.40, S_DECK + 0.28, -1.90), P(1.40, 3.60, 2.50), "paint", parent)
    for side in (-1, 1):
        xbox("SearchCabinDoor%d" % side, side, 1.40, 1.415, S_DECK + 0.45, 3.35, 1.30, 2.10, "seam", parent)
        for k in range(6):
            y = 2.30 + k * 0.15
            xbox("SearchCabinLouver%d%d" % (side, k), side, 1.40, 1.42, y, y + 0.06, -1.60, -0.30, "grille", parent)
    box("SearchPedestal", P(-0.85, 3.60, -0.55), P(0.85, 4.30, 1.15), "paint", parent)
    # İki yüzlü dizi: geniş yüzler ±z'ye bakar, üstleri birbirine doğru hafif yatık (kalın gövde ortada)
    w, h = 6.60, 6.20
    y0 = 4.30
    for face, sign in (("F", -1), ("B", 1)):
        pts = []
        for x in (-w / 2, w / 2):
            for v, n in ((0.0, 0.62), (h, 0.34)):
                pts.append(P(x, y0 + v, 0.30 + sign * n))
                pts.append(P(x, y0 + v, 0.30 + sign * 0.02))
        solid("SearchPanel" + face, pts, "paint", parent)
        face_pts = []
        for x in (-w / 2 + 0.22, w / 2 - 0.22):
            for v in (0.25, h - 0.25):
                n = 0.62 + (0.34 - 0.62) * v / h
                face_pts.append(P(x, y0 + v, 0.30 + sign * n))
                face_pts.append(P(x, y0 + v, 0.30 + sign * (n + 0.04)))
        solid("SearchFace" + face, face_pts, "aperture", parent)
        # Yüzü bölen yatay ve dikey profil çizgileri
        for k in range(1, 4):
            v = h * k / 4.0
            n = 0.62 + (0.34 - 0.62) * v / h + 0.04
            box("SearchRib%s%d" % (face, k), P(-w / 2 + 0.22, y0 + v - 0.03, 0.30 + sign * n - 0.01),
                P(w / 2 - 0.22, y0 + v + 0.03, 0.30 + sign * n + 0.03), "seam", parent)
    for side in (-1, 1):
        box("SearchEdge%d" % side, P(side * w / 2 - 0.08, y0, -0.36), P(side * w / 2 + 0.08, y0 + h, 0.96), "seam", parent)
        cylinder("SearchStay%d" % side, P(side * 2.60, y0 + 2.60, 0.30), P(side * 1.20, 3.62, 0.30), 0.08, "metal", parent, sides=8)
    box("SearchTop", P(-w / 2, y0 + h, -0.06), P(w / 2, y0 + h + 0.10, 0.66), "seam", parent)
    # Tepede IFF çubuğu
    box("SearchIff", P(-1.80, y0 + h + 0.10, 0.18), P(1.80, y0 + h + 0.34, 0.42), "aperture", parent)


def search_vehicle():
    kk.OFFSET = Vector((SEARCH_X, 0, 0))
    root = empty("S300Search")
    marker("S300SearchOrigin", P(0, 0, 0.0), root)
    th.build_trailer(root, S_Z[0], S_Z[1], S_DECK, (3.60, 4.95), 0.60, front_legs=False)
    # Önde jeneratör kabı, arkada cihaz kutusu
    box("HullGenerator", P(-1.25, S_DECK, -6.00), P(1.25, 3.05, -3.40), "paint", root)
    for side in (-1, 1):
        for k in range(7):
            y = 1.90 + k * 0.14
            xbox("HullGenLouver%d%d" % (side, k), side, 1.25, 1.27, y, y + 0.06, -5.70, -3.90, "grille", root)
    cylinder("HullGenExhaust", P(0.70, 3.05, -4.00), P(0.70, 3.55, -4.00), 0.09, "dark", root, sides=10)
    box("HullRearBox", P(-1.25, S_DECK, 3.90), P(1.25, 2.60, 6.20), "paint", root)
    for side in (-1, 1):
        xbox("HullRearBoxDoor%d" % side, side, 1.25, 1.265, S_DECK + 0.12, 2.45, 4.30, 5.80, "seam", root)
    cylinder("HullTurntable", P(0, S_DECK, 0.30), P(0, S_DECK + 0.16, 0.30), 1.45, "dark", root, sides=28)
    cylinder("HullBearing", P(0, S_DECK + 0.14, 0.30), P(0, S_DECK + 0.28, 0.30), 1.55, "metal", root, sides=32)
    # Geniş açılan dengeleme kolları
    for side in (-1, 1):
        for tag, z in (("F", -2.60), ("R", 2.90)):
            xbox("HullOutrigger%s%d" % (tag, side), side, 1.20, 2.05, S_DECK - 0.34, S_DECK - 0.14, z - 0.12, z + 0.12, "paint", root)
    build_search_antenna(root)
    sm.build_jacks(root, (("FL", -1, -2.60), ("FR", 1, -2.60), ("RL", -1, 2.90), ("RR", 1, 2.90)), 2.05, "Leg")
    sm.build_jacks(root, (("NL", -1, -5.60), ("NR", 1, -5.60)), 1.40, "Nose")
    kk.OFFSET = Vector()


# --- 54K6E komuta aracı -----------------------------------------------------------------------------

def command_vehicle():
    kk.OFFSET = Vector((COMMAND_X, 0, 0))
    root = empty("S300Command")
    marker("S300CommandOrigin", P(0, 0, 0.0), root)
    build_maz(root)
    z0, z1, top = -3.55, 5.60, 3.75
    box("HullShelter", P(-1.42, DECK_Y, z0), P(1.42, top, z1), "paint", root)
    box("HullShelterSkid", P(-1.46, DECK_Y, z0 - 0.03), P(1.46, DECK_Y + 0.14, z1 + 0.03), "dark", root)
    box("HullRearDoor", P(-0.45, DECK_Y + 0.20, z1), P(0.45, top - 0.25, z1 + 0.02), "seam", root)
    sm.ladder("HullRearLadder", P(0, 0.35, z1 + 0.45), P(0, DECK_Y + 0.15, z1 + 0.08), 0.80, 4, root)
    for side in (-1, 1):
        for k, z in enumerate((-2.90, 0.60, 3.60)):
            xbox("HullSideDoor%d%d" % (side, k), side, 1.42, 1.435, DECK_Y + 0.20, top - 0.30, z, z + 0.90, "seam", root)
        for k in range(6):
            y = 2.40 + k * 0.15
            xbox("HullLouver%d%d" % (side, k), side, 1.42, 1.44, y, y + 0.06, -1.60, 0.20, "grille", root)
        for k, z in enumerate((z0 + 0.02, z1 - 0.08)):
            xbox("HullCorner%d%d" % (side, k), side, 1.40, 1.45, DECK_Y, top, z, z + 0.06, "paint", root)
        # Kamçı antenler
        cylinder("HullWhipBase%d" % side, P(side * 1.20, top, z1 - 0.45), P(side * 1.20, top + 0.30, z1 - 0.45), 0.06, "dark", root, sides=8)
        cylinder("HullWhip%d" % side, P(side * 1.20, top + 0.30, z1 - 0.45), P(side * 1.20, top + 3.60, z1 - 0.45), 0.018, "dark", root, sides=6)
    for k, z in enumerate((-2.60, 1.20)):   # klima kutuları
        box("HullAircon%d" % k, P(-0.85, top, z), P(0.85, top + 0.38, z + 1.50), "paint", root)
        box("HullAirconGrille%d" % k, P(-0.70, top + 0.38, z + 0.15), P(0.70, top + 0.40, z + 1.35), "grille", root)
    # Kısa veri bağı direği ve davul anteni
    cylinder("HullLinkMast", P(0.0, top, 4.20), P(0.0, top + 2.60, 4.20), 0.09, "paint", root, sides=10)
    cylinder("HullLinkDrum", P(0.0, top + 2.95, 3.85), P(0.0, top + 2.95, 4.55), 0.42, "aperture", root, sides=18)
    xbox("HullCablePanel", -1, 1.42, 1.46, DECK_Y + 0.25, DECK_Y + 1.05, 4.60, 5.40, "dark", root)
    sm.build_jacks(root, (("FL", -1, -0.95), ("FR", 1, -0.95), ("RL", -1, 5.35), ("RR", 1, 5.35)), 1.62, "Leg")
    kk.OFFSET = Vector()


# --- 76N6 alçak irtifa radarı, 40V6M direğinde -------------------------------------------------------

MAST_H = 24.0
MAST_BASE = 1.75


def low_vehicle():
    kk.OFFSET = Vector((LOW_X, 0, 0))
    root = empty("S300Low")
    marker("S300LowOrigin", P(0, 0, 0.0), root)
    th.build_trailer(root, -4.60, 4.80, 1.30, (2.90, 4.10), 0.55, front_legs=False)
    box("HullMastBase", P(-1.20, 1.30, -1.40), P(1.20, MAST_BASE, 1.40), "paint", root)
    box("HullWinch", P(-0.90, 1.30, 2.00), P(0.90, 2.20, 3.60), "paint", root)
    cylinder("HullWinchDrum", P(-0.70, 2.45, 2.80), P(0.70, 2.45, 2.80), 0.32, "dark", root, sides=14)
    box("HullCableBox", P(-1.00, 1.30, -4.20), P(1.00, 2.30, -2.60), "paint", root)
    for side in (-1, 1):
        for tag, z in (("F", -1.10), ("R", 1.10)):
            xbox("HullOutrigger%s%d" % (tag, side), side, 1.20, 3.20, 0.98, 1.16, z - 0.12, z + 0.12, "paint", root)
    marker("MastFoot", P(0.0, MAST_BASE, 0.0), root)
    # Kare kesitli kafes direk: dört ayak, her bölmede yatay çerçeve ve çaprazlar; yukarı doğru hafif daralır
    def leg(k, y):
        half = 0.80 - 0.30 * (y - MAST_BASE) / MAST_H
        sx, sz = ((-1, -1), (1, -1), (1, 1), (-1, 1))[k]
        return P(sx * half, y, sz * half)
    top = MAST_BASE + MAST_H
    for k in range(4):
        cylinder("MastLeg%d" % k, leg(k, MAST_BASE), leg(k, top), 0.07, "paint", root, sides=8)
    bays = 12
    for b in range(bays):
        y0 = MAST_BASE + MAST_H * b / bays
        y1 = MAST_BASE + MAST_H * (b + 1) / bays
        for k in range(4):
            n = (k + 1) % 4
            cylinder("MastRing%d_%d" % (b, k), leg(k, y1), leg(n, y1), 0.035, "paint", root, sides=6)
            a, c = (leg(k, y0), leg(n, y1)) if b % 2 == 0 else (leg(n, y0), leg(k, y1))
            cylinder("MastBrace%d_%d" % (b, k), a, c, 0.03, "paint", root, sides=6)
    # Tırmanma merdiveni ve kablo demeti (bir yüzde)
    sm.ladder("MastLadder", P(0.0, MAST_BASE + 0.2, -0.84), P(0.0, top - 0.2, -0.54), 0.36, 40, root)
    cylinder("MastCable", P(0.55, MAST_BASE, 0.80), P(0.38, top, 0.50), 0.045, "dark", root, sides=6)
    # Tepe platformu, korkuluk ve verici kabini
    box("MastPlatform", P(-1.45, top, -1.45), P(1.45, top + 0.12, 1.45), "paint", root)
    for k in range(4):
        sx, sz = ((-1, -1), (1, -1), (1, 1), (-1, 1))[k]
        nx, nz = ((-1, -1), (1, -1), (1, 1), (-1, 1))[(k + 1) % 4]
        cylinder("MastRailPost%d" % k, P(sx * 1.40, top + 0.12, sz * 1.40), P(sx * 1.40, top + 1.10, sz * 1.40), 0.03, "paint", root, sides=6)
        cylinder("MastRail%d" % k, P(sx * 1.40, top + 1.10, sz * 1.40), P(nx * 1.40, top + 1.10, nz * 1.40), 0.03, "paint", root, sides=6)
    box("MastCabin", P(-1.00, top + 0.12, -0.70), P(1.00, top + 1.90, 1.10), "paint", root)
    for k in range(4):
        y = top + 0.70 + k * 0.16
        xbox("MastCabinLouver%d" % k, 1, 1.00, 1.02, y, y + 0.06, -0.30, 0.80, "grille", root)
    # İki düz anten üst üste (verici altta, alıcı üstte), aralarında perde; yüzleri −z'ye bakar
    for k, (y0, y1) in enumerate(((top + 2.05, top + 3.55), (top + 3.85, top + 5.35))):
        box("MastPanel%d" % k, P(-1.90, y0, -0.55), P(1.90, y1, -0.25), "paint", root)
        box("MastPanelFace%d" % k, P(-1.78, y0 + 0.10, -0.59), P(1.78, y1 - 0.10, -0.55), "aperture", root)
        for side in (-1, 1):
            cylinder("MastPanelStay%d%d" % (k, side), P(side * 1.30, (y0 + y1) / 2, -0.25), P(side * 0.70, top + 1.90, 0.60), 0.05, "metal", root, sides=6)
    box("MastScreen", P(-2.10, top + 3.62, -0.95), P(2.10, top + 3.78, 0.15), "seam", root)
    cylinder("MastPanelPost", P(0.0, top + 1.90, -0.10), P(0.0, top + 5.35, -0.10), 0.10, "paint", root, sides=8)
    # Gergi halatları: direğin iki kademesinden dört yöne, açılmış kolların ucuna
    for k in range(4):
        sx, sz = ((-1, 0), (1, 0), (0, -1), (0, 1))[k]
        anchor = P(sx * 3.10, 1.05, sz * 1.10) if sx != 0 else P(0.0, 1.30, sz * 4.30)
        for j, y in enumerate((MAST_BASE + MAST_H * 0.5, MAST_BASE + MAST_H * 0.92)):
            half = 0.80 - 0.30 * (y - MAST_BASE) / MAST_H
            cylinder("MastGuy%d%d" % (k, j), anchor, P(sx * half, y, sz * half), 0.018, "dark", root, sides=5)
    sm.build_jacks(root, (("FL", -1, -1.10), ("FR", 1, -1.10), ("RL", -1, 1.10), ("RR", 1, 1.10)), 3.20, "Leg")
    kk.OFFSET = Vector()


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    launcher_vehicle()
    radar_vehicle()
    search_vehicle()
    command_vehicle()
    low_vehicle()
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("S300 parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


if __name__ == "__main__":
    main()
