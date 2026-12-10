"""SİPER uzun menzilli bölge hava ve füze savunma sistemi bataryasının fırlatma aracını ve ateş kontrol radarını kurar,
.glb olarak kaydeder.

Çalıştırma: blender -b --factory-startup -P tools/blender/siper_model.py -- assets/models/ground/siper.glb

Kaynak: üretici broşürü (batarya: ateş kontrol merkezi, ateş kontrol radarı, 8'e kadar füze fırlatma sistemi, 48'e kadar
füze, yani fırlatıcı başına 6; SİPER 1 eğik atış) ve kullanıcının topladığı fotoğraflar (8x8 kamyonda arkadan
menteşeli, iki pistonla eğik kalkan 6 kutu kanisterli blok, arkada ayaklar ve yer levhası; 6x6 kamyonda döner kaide
üstünde geriye yatık uzun radar paneli, arkasında iki kablo kanalı, kabin arkasında cihaz bölmesi, arkada soğutma
dolabı, dört ayak, merdivenler; düz kum rengi). Yalnızca ölçü ve biçim; oyuna resim, yazı ya da logo eklenmez.

Birim metre, Godot koordinatı (burun −z, y yukarı). Model açık (atış) düzenindedir; oyun kapalı ya da yürüyen
savunmada bloğu kasaya yatırır, pistonları indirir, levhayı ve ayakları kaldırır, radar panelini geriye yatırır.

Fırlatıcı ("Siper", x 0): parçalar "Launcher*" (blok, "LauncherAxis"), "RamL/R*" ("RamAxisL/R"), "Ramp*" ("RampAxis"),
"Jack<ad>*" ("Jack<ad>"), gövde "Hull*".
Radar ("SiperRadar", AO pişirmesinde birbirini gölgelemesinler diye x = RADAR_X'te): "Radar*" (döner kaide, "RadarAxis"),
"Antenna*" (panel, "AntennaHinge"), "Leg<ad>*" (ayaklar), gövde "Hull*".
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402
import korkut_model as kk  # noqa: E402  (yardımcılar: solid, box)

import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

model_kit.COLORS.update({
    "paint": (0.70, 0.62, 0.48, 1.0),   # kum
    "dark": (0.06, 0.06, 0.06, 1.0),
    "metal": (0.32, 0.32, 0.30, 1.0),
    "rubber": (0.03, 0.03, 0.03, 1.0),
    "glass": (0.02, 0.05, 0.08, 1.0),
    "grille": (0.10, 0.10, 0.09, 1.0),
    "seam": (0.42, 0.37, 0.28, 1.0),
})

P = kk.P
box = kk.box
solid = kk.solid
mirrored = kk.mirrored

# Fırlatıcı (8x8)
L_WHEEL_R = 0.60
L_TRACK = 1.05
L_AXLES = (-4.30, -2.90, 2.55, 3.95)
L_CAB_FRONT = -5.70
L_BED_Y = 1.55
L_BED_Z = (-1.95, 5.40)
POWER_Z = (-3.55, -2.05)          # kabin arkasındaki güç ünitesi
ELEV = math.radians(55.0)         # blok yükselişi (atış)
PIVOT = Vector((0.0, 2.05, 5.30))  # bloğun arka alt menteşesi
BLOCK_LEN = 7.20
CAN = 0.86                         # kanister kesiti (kare)
RAM_BASE_Z = 1.20
RAM_AT = 3.60                      # pistonun bloğa bağlandığı yer (blok boyunca)
L_JACKS = (("FL", -1, -1.70), ("FR", 1, -1.70), ("RL", -1, 5.05), ("RR", 1, 5.05))

# Radar (6x6)
RADAR_X = 8.0
R_WHEEL_R = 0.58
R_TRACK = 1.02
R_AXLES = (-3.55, 1.30, 2.70)
R_CAB_FRONT = -4.95
R_BED_Y = 1.50
SHELTER_Z = (-2.95, -0.80)
RADAR_AXIS = Vector((0.0, 2.90, 0.60))
HINGE = Vector((0.0, 3.30, 0.70))
PANEL_TILT = math.radians(15.0)    # panel üstü geriye yatık
PANEL = (1.80, 3.90, 0.28)         # genişlik, boy, kalınlık
R_JACKS = (("FL", -1, -2.65), ("FR", 1, -2.65), ("RL", -1, 3.70), ("RR", 1, 3.70))


def xbox(name, side, x_in, x_out, y0, y1, z0, z1, mat, parent):
    """Bir yandaki kutu (side: -1 sol, 1 sağ; x_in < x_out mutlak değerler)."""
    a, b = sorted((side * x_in, side * x_out))
    return box(name, P(a, y0, z0), P(b, y1, z1), mat, parent)


def side_mapping(tree, side):
    """Yan yüze yapışan çıkartma eşlemesi: s = z, w = y (mutlak)."""
    return projector(tree, P(side * 3.0, 0, 0), (0, 0, 1), (0, 1, 0), (-side, 0, 0), lift=0.004)


def build_running_gear(parent, axles, radius, track, rails_z):
    for side, tag in ((-1, "L"), (1, "R")):
        box("HullRail" + tag, P(side * 0.55 - 0.08, 0.84, rails_z[0]), P(side * 0.55 + 0.08, 1.14, rails_z[1]), "dark", parent)
    for i, z in enumerate(axles):
        cylinder("HullAxle%d" % i, P(-track + 0.2, radius, z), P(track - 0.2, radius, z), 0.11, "dark", parent, sides=10)
        box("HullDiff%d" % i, P(-0.25, radius - 0.18, z - 0.22), P(0.25, radius + 0.20, z + 0.22), "dark", parent)
        for side, tag in ((-1, "L"), (1, "R")):
            wheel("Wheel%s%d" % (tag, i), parent, P(side * track, radius, z), radius, 0.46, hub_mat="paint")


def build_cab(parent, z0, axle):
    """Düz önlü yüksek kabin: eğik ön cam, ızgara, tampon, farlar, aynalar, tavan güneşliği; ön teker kemerleri."""
    z1 = z0 + 1.95
    profile = [Vector((1.22, 1.10, z0 + 0.05)), Vector((1.22, 2.25, z0)), Vector((1.16, 3.00, z0 + 0.32)), Vector((1.12, 3.22, z0 + 0.48)),
               Vector((1.12, 3.22, z1)), Vector((1.22, 1.10, z1)), Vector((1.22, 3.10, z1))]
    cab = solid("HullCab", [P(*p) for p in mirrored(profile)], "paint", parent)
    tree = surface_tree(cab)
    front = projector(tree, P(0, 0, z0 - 1.0), (1, 0, 0), (0, 1, 0), (0, 0, 1), lift=0.004)
    decal("HullWindscreen", rect_tris(-1.04, 1.04, 2.32, 2.95, 8, 3), front, 0, "glass", parent)
    decal("HullGrille", rect_tris(-0.78, 0.78, 1.55, 2.05, 6, 2), front, 0, "grille", parent)
    for k in range(4):
        y = 1.62 + k * 0.12
        decal("HullGrilleBar%d" % k, rect_tris(-0.76, 0.76, y, y + 0.03, 6, 1), front, 1, "paint", parent)
    for side, tag in ((-1, "L"), (1, "R")):
        mapping = side_mapping(tree, side)
        decal("HullSideWindow" + tag, rect_tris(z0 + 0.45, z0 + 1.20, 2.30, 2.95, 4, 3), mapping, 0, "glass", parent)
        decal("HullDoorSeam" + tag, rect_tris(z0 + 1.30, z0 + 1.315, 1.20, 3.05, 1, 6), mapping, 0, "seam", parent)
        decal("HullDoorSeamB" + tag, rect_tris(z0 + 0.30, z0 + 0.315, 1.20, 3.05, 1, 6), mapping, 0, "seam", parent)
        box("HullHeadlamp" + tag, P(side * 0.98 - 0.16, 1.22, z0 - 0.02), P(side * 0.98 + 0.16, 1.40, z0 + 0.02), "glass", parent)
        foot = P(side * 1.22, 2.55, z0 + 0.25)
        tube("HullMirrorArm" + tag, [(foot, 0.022), (foot + Vector((side * 0.32, 0.04, -0.06)), 0.022)], "dark", parent, sides=6)
        c = foot + Vector((side * 0.36, -0.05, -0.08))
        box("HullMirror" + tag, c + Vector((-0.06, -0.30, -0.03)), c + Vector((0.06, 0.18, 0.03)), "dark", parent)
        xbox("HullFender" + tag, side, 0.80, 1.30, 1.18, 1.28, axle - 0.85, axle + 0.75, "paint", parent)
        xbox("HullStep" + tag, side, 1.00, 1.22, 0.55, 0.62, z0 + 1.30, z0 + 1.80, "dark", parent)
        xbox("HullStep2" + tag, side, 1.00, 1.22, 0.90, 0.97, z0 + 1.30, z0 + 1.80, "dark", parent)
    box("HullBumper", P(-1.25, 0.72, z0 - 0.18), P(1.25, 1.10, z0 + 0.05), "paint", parent)
    box("HullBumperPlate", P(-0.95, 0.55, z0 - 0.10), P(0.95, 0.72, z0 + 0.20), "dark", parent)
    box("HullVisor", P(-1.14, 3.22, z0 + 0.38), P(1.14, 3.30, z0 + 0.62), "paint", parent)
    box("HullRoofRack", P(-0.90, 3.22, z0 + 0.95), P(0.90, 3.36, z0 + 1.65), "dark", parent)
    cylinder("HullAntenna", P(0.95, 3.22, z1 - 0.25), P(0.95, 4.60, z1 - 0.25), 0.012, "dark", parent, sides=6)
    box("HullCabBack", P(-1.18, 1.05, z1), P(1.18, 1.15, z1 + 0.10), "dark", parent)


def build_jacks(parent, jacks, x, name="Jack"):
    """Dengeleme ayakları (yerde): yuva, vidalı gövde, piston ve taban pabucu. name: işaretçi ve parça öneki (iki araçta
    adlar çakışmasın diye radarda "Leg")."""
    for tag, side, z in jacks:
        top = P(side * x, 1.30, z)
        marker(name + tag, top, parent)
        xbox("HullJackMount" + tag, side, 1.16, x + 0.14, 1.08, 1.40, z - 0.15, z + 0.15, "dark", parent)
        cylinder("HullJackBody" + tag, top, top + Vector((0, -0.50, 0)), 0.11, "paint", parent, sides=12)
        cylinder("%s%sRod" % (name, tag), top + Vector((0, -0.50, 0)), P(side * x, 0.10, z), 0.065, "dark", parent, sides=10)
        cylinder("%s%sPad" % (name, tag), P(side * x, 0.0, z), P(side * x, 0.10, z), 0.24, "dark", parent, sides=14)


def ladder(name, a, b, width, rungs, parent):
    """İki dikmeli merdiven (a alt, b üst; x yönünde width)."""
    for k, dx in enumerate((-width / 2, width / 2)):
        cylinder("%sRail%d" % (name, k), a + Vector((dx, 0, 0)), b + Vector((dx, 0, 0)), 0.022, "paint", parent, sides=6)
    for k in range(rungs):
        t = (k + 0.5) / rungs
        c = a.lerp(b, t)
        cylinder("%sRung%d" % (name, k), c + Vector((-width / 2, 0, 0)), c + Vector((width / 2, 0, 0)), 0.018, "paint", parent, sides=6)


# --- Fırlatıcı ----------------------------------------------------------------------------------

def build_launcher_truck(parent):
    build_running_gear(parent, L_AXLES, L_WHEEL_R, L_TRACK, (-5.40, 5.40))
    build_cab(parent, L_CAB_FRONT, -3.60)
    # Kabin arkasında güç ünitesi: panjurlu büyük kutu, merdiven, egzoz, üstte küçük kutular
    unit = box("HullPowerUnit", P(-1.25, 1.20, POWER_Z[0]), P(1.25, 3.35, POWER_Z[1]), "paint", parent)
    tree = surface_tree(unit)
    for side, tag in ((-1, "L"), (1, "R")):
        mapping = side_mapping(tree, side)
        tris = []
        for k in range(6):
            y = 2.45 + k * 0.12
            tris += rect_tris(POWER_Z[0] + 0.20, POWER_Z[0] + 0.90, y, y + 0.035, 4, 1)
        tris += rect_tris(POWER_Z[0] + 1.05, POWER_Z[0] + 1.065, 1.35, 3.20, 1, 6) + rect_tris(POWER_Z[0] + 0.12, POWER_Z[1] - 0.12, 2.25, 2.265, 6, 1)
        decal("HullPowerLouver" + tag, tris, mapping, 0, "seam", parent)
    box("HullPowerTopA", P(-1.00, 3.35, POWER_Z[0] + 0.15), P(-0.20, 3.60, POWER_Z[0] + 0.75), "paint", parent)
    box("HullPowerTopB", P(0.30, 3.35, POWER_Z[0] + 0.40), P(1.05, 3.52, POWER_Z[1] - 0.15), "paint", parent)
    cylinder("HullExhaust", P(1.05, 3.35, POWER_Z[0] + 0.20), P(1.05, 3.85, POWER_Z[0] + 0.20), 0.07, "dark", parent, sides=10)
    ladder("HullPowerLadder", P(-1.32, 0.55, POWER_Z[1] - 0.25), P(-1.32, 3.30, POWER_Z[1] - 0.25), 0.40, 7, parent)
    # Kasa platformu, altında dolaplar
    box("HullBed", P(-1.25, L_BED_Y - 0.12, L_BED_Z[0]), P(1.25, L_BED_Y, L_BED_Z[1]), "paint", parent)
    for side, tag in ((-1, "L"), (1, "R")):
        lk = surface_tree(xbox("HullLocker" + tag, side, 0.70, 1.24, 0.92, L_BED_Y - 0.12, -2.25, 1.80, "paint", parent))
        tris = []
        for z in (-1.25, -0.25, 0.75):
            tris += rect_tris(z, z + 0.015, 0.98, 1.38, 1, 3)
        decal("HullLockerSeam" + tag, tris, side_mapping(lk, side), 0, "seam", parent)
        xbox("HullBedEdge" + tag, side, 1.20, 1.27, L_BED_Y - 0.20, L_BED_Y + 0.05, L_BED_Z[0], L_BED_Z[1], "paint", parent)
    # Kasanın önünde kapaklı cihaz dolapları ve dikey merdiven
    box("HullCabinetL", P(-1.22, L_BED_Y, -1.90), P(-0.15, 2.40, 0.55), "paint", parent)
    box("HullCabinetR", P(0.05, L_BED_Y, -1.90), P(1.22, 2.25, 0.20), "paint", parent)
    for name, x0, x1, y1 in (("HullCabinetLidL", -1.24, -0.13, 2.40), ("HullCabinetLidR", 0.03, 1.24, 2.25)):
        box(name, P(x0, y1, -1.92), P(x1, y1 + 0.05, -0.80), "paint", parent)
    ladder("HullBedLadder", P(1.32, 0.40, 0.95), P(1.32, L_BED_Y + 0.90, 0.95), 0.40, 6, parent)
    box("HullCradle", P(-0.95, L_BED_Y, 4.55), P(0.95, PIVOT.y - 0.10, 5.40), "dark", parent)
    for side in (-1, 1):
        box("HullHingeBlock%d" % side, P(side * 0.75 - 0.12, PIVOT.y - 0.25, PIVOT.z - 0.18), P(side * 0.75 + 0.12, PIVOT.y + 0.05, PIVOT.z + 0.12),
            "dark", parent)
        box("HullRamFoot%d" % side, P(side * 0.70 - 0.14, L_BED_Y, RAM_BASE_Z - 0.20), P(side * 0.70 + 0.14, L_BED_Y + 0.12, RAM_BASE_Z + 0.20),
            "dark", parent)
        box("HullRearLamp%d" % side, P(side * 1.05 - 0.12, 1.05, L_BED_Z[1]), P(side * 1.05 + 0.12, 1.15, L_BED_Z[1] + 0.03), "glass", parent)
    box("HullBedRear", P(-1.25, 0.95, L_BED_Z[1] - 0.05), P(1.25, L_BED_Y, L_BED_Z[1] + 0.02), "paint", parent)


def W(u, x, n):
    """Blok uzayı: u blok boyunca (öne-yukarı), x yana, n blok kalınlığı (geriye-yukarı); kök menteşe."""
    U = Vector((0.0, math.sin(ELEV), -math.cos(ELEV)))
    N = Vector((0.0, math.cos(ELEV), math.sin(ELEV)))
    return P(*(PIVOT + Vector((x, 0, 0)) + U * u + N * n))


def bpart(name, xs, us, ns, mat, parent):
    return solid(name, [W(u, x, n) for x in xs for u in us for n in ns], mat, parent)


def build_block(parent):
    """Altı kutu kanisterli blok (3 yan yana, 2 kat), kuşaklar, uç kapakları, alt kirişler."""
    marker("LauncherAxis", P(*PIVOT), parent)
    half = 1.5 * CAN
    depth = 2 * CAN
    body = bpart("LauncherBlock", (-half, half), (0.05, BLOCK_LEN), (0.10, 0.10 + depth), "paint", parent)
    for k in range(6):   # kanister kesimlerinin birleşim kuşakları
        u = 0.55 + k * 1.25
        bpart("LauncherBand%d" % k, (-half - 0.02, half + 0.02), (u - 0.05, u + 0.05), (0.08, 0.12 + depth), "paint", parent)
    for i in range(3):
        for j in range(2):
            cx = (i - 1) * CAN
            cn = 0.10 + (j + 0.5) * CAN
            bpart("LauncherCap%d%d" % (i, j), (cx - CAN * 0.42, cx + CAN * 0.42), (BLOCK_LEN, BLOCK_LEN + 0.04),
                  (cn - CAN * 0.42, cn + CAN * 0.42), "paint", parent)
            bpart("LauncherCapLatch%d%d" % (i, j), (cx - 0.05, cx + 0.05), (BLOCK_LEN + 0.04, BLOCK_LEN + 0.08), (cn - 0.06, cn + 0.06), "dark", parent)
    bpart("LauncherBase", (-half - 0.03, half + 0.03), (-0.05, 0.05), (0.06, 0.14 + depth), "dark", parent)
    for side in (-1, 1):
        bpart("LauncherBeam%d" % side, (side * 0.75 - 0.10, side * 0.75 + 0.10), (-0.10, BLOCK_LEN - 0.30), (-0.05, 0.10), "dark", parent)
    # Kanister ayrımı: yan yüzlerde ve üst yüzde ince çizgiler
    tree = surface_tree(body)
    for side, tag in ((-1, "L"), (1, "R")):
        mapping = projector(tree, W(0, side * 3.0, 0), tuple(W(1, 0, 0) - W(0, 0, 0)), tuple(W(0, 0, 1) - W(0, 0, 0)),
                            (-side, 0, 0), lift=0.004)
        decal("LauncherSplit" + tag, rect_tris(0.1, BLOCK_LEN - 0.05, 0.10 + CAN - 0.008, 0.10 + CAN + 0.008, 10, 1), mapping, 0, "seam", parent)
    top = projector(tree, W(0, 0, 3.0), (1, 0, 0), tuple(W(1, 0, 0) - W(0, 0, 0)), tuple(W(0, 0, 0) - W(0, 0, 1)), lift=0.004)
    tris = rect_tris(-CAN / 2 - 0.008, -CAN / 2 + 0.008, 0.1, BLOCK_LEN - 0.05, 1, 10)
    tris += rect_tris(CAN / 2 - 0.008, CAN / 2 + 0.008, 0.1, BLOCK_LEN - 0.05, 1, 10)
    decal("LauncherTopSplit", tris, top, 0, "seam", parent)


def build_rams(parent):
    """İki kaldırma pistonu: kasadan bloğun altına; dip noktaları kendi dönme ekseni."""
    for side, tag in ((-1, "L"), (1, "R")):
        base = P(side * 0.70, L_BED_Y + 0.12, RAM_BASE_Z)
        tip = W(RAM_AT, side * 0.70, 0.0)
        marker("RamAxis" + tag, base, parent)
        mid = base.lerp(tip, 0.55)
        cylinder("Ram%sSleeve" % tag, base, mid, 0.13, "paint", parent, sides=12)
        cylinder("Ram%sRod" % tag, mid, tip, 0.08, "metal", parent, sides=12)


def build_ramp(parent):
    """Arkada yere inen levha (atışta bloğun ucunun altında)."""
    axis = P(0.0, 1.00, L_BED_Z[1] + 0.05)
    marker("RampAxis", axis, parent)
    solid("RampPlate", [axis + Vector((x, y, z)) for x in (-1.20, 1.20) for y, z in ((0.0, 0.0), (-0.06, 0.02), (-0.95, 1.45), (-0.99, 1.41))],
          "dark", parent)
    for side in (-1, 1):
        solid("RampRib%d" % side, [axis + Vector((side * 1.15 + dx, y, z)) for dx in (-0.05, 0.05)
                                   for y, z in ((0.0, 0.0), (0.18, 0.05), (-0.95, 1.45), (-0.80, 1.50))], "paint", parent)


def launcher_vehicle():
    kk.OFFSET = Vector()
    root = empty("Siper")
    marker("SiperOrigin", P(0, 0, 0.40), root)
    build_launcher_truck(root)
    build_block(root)
    build_rams(root)
    build_ramp(root)
    build_jacks(root, L_JACKS, 1.42)


# --- Ateş kontrol radarı --------------------------------------------------------------------------

def build_radar_truck(parent):
    build_running_gear(parent, R_AXLES, R_WHEEL_R, R_TRACK, (-4.70, 3.95))
    build_cab(parent, R_CAB_FRONT, R_AXLES[0])
    # Kabin arkasında cihaz bölmesi, üstünde küçük algılayıcılar
    shelter = box("HullShelter", P(-1.22, 1.30, SHELTER_Z[0]), P(1.22, 3.40, SHELTER_Z[1]), "paint", parent)
    tree = surface_tree(shelter)
    for side, tag in ((-1, "L"), (1, "R")):
        tris = rect_tris(SHELTER_Z[0] + 1.10, SHELTER_Z[0] + 1.115, 1.40, 3.30, 1, 6) + rect_tris(SHELTER_Z[0] + 0.20, SHELTER_Z[0] + 1.00, 2.60, 3.10, 4, 3)
        decal("HullShelterPanel" + tag, tris, side_mapping(tree, side), 0, "seam", parent)
    box("HullShelterSensorA", P(-0.75, 3.40, SHELTER_Z[0] + 0.25), P(-0.25, 3.85, SHELTER_Z[0] + 0.70), "paint", parent)
    box("HullShelterSensorB", P(0.30, 3.40, SHELTER_Z[0] + 0.30), P(0.85, 3.70, SHELTER_Z[0] + 0.85), "paint", parent)
    cylinder("HullShelterMastB", P(0.58, 3.70, SHELTER_Z[0] + 0.58), P(0.58, 3.95, SHELTER_Z[0] + 0.58), 0.05, "dark", parent, sides=8)
    box("HullShelterHead", P(0.42, 3.95, SHELTER_Z[0] + 0.45), P(0.74, 4.15, SHELTER_Z[0] + 0.72), "paint", parent)
    # Kasa platformu, radar kaidesinin kutusu, arkada soğutma dolabı
    box("HullBed", P(-1.25, R_BED_Y - 0.12, SHELTER_Z[1]), P(1.25, R_BED_Y, 3.95), "paint", parent)
    for side, tag in ((-1, "L"), (1, "R")):
        xbox("HullBedEdge" + tag, side, 1.20, 1.27, R_BED_Y - 0.20, R_BED_Y + 0.05, SHELTER_Z[1], 3.95, "paint", parent)
        xbox("HullLocker" + tag, side, 0.70, 1.24, 0.92, R_BED_Y - 0.12, -2.60, 0.40, "paint", parent)
        xbox("HullTank" + tag, side, 0.70, 1.15, 0.70, 1.20, -2.55, -1.50, "dark", parent)
    pedestal = box("HullPedestal", P(-1.00, R_BED_Y, RADAR_AXIS.z - 0.95), P(1.00, RADAR_AXIS.y, RADAR_AXIS.z + 0.95), "paint", parent)
    tree = surface_tree(pedestal)
    for side, tag in ((-1, "L"), (1, "R")):
        decal("HullPedestalDoor" + tag, rect_tris(RADAR_AXIS.z - 0.71, RADAR_AXIS.z - 0.695, 1.65, 2.70, 1, 4) + rect_tris(RADAR_AXIS.z + 0.095, RADAR_AXIS.z + 0.11, 1.65, 2.70, 1, 4),
              side_mapping(tree, side), 0, "seam", parent)
    cooler = box("HullCooler", P(-1.15, R_BED_Y, 2.30), P(1.15, 2.85, 3.85), "paint", parent)
    tree = surface_tree(cooler)
    rear = projector(tree, P(0, 0, 6.0), (1, 0, 0), (0, 1, 0), (0, 0, -1), lift=0.004)
    decal("HullCoolerGrille", rect_tris(-0.85, 0.85, 1.75, 2.65, 6, 3), rear, 0, "grille", parent)
    for side, tag in ((-1, "L"), (1, "R")):
        decal("HullCoolerGrille" + tag, rect_tris(2.50, 3.65, 1.95, 2.65, 4, 3), side_mapping(tree, side), 0, "grille", parent)
        box("HullRearLamp" + tag, P(side * 1.05 - 0.12, 1.05, 3.95), P(side * 1.05 + 0.12, 1.15, 3.98), "glass", parent)
    box("HullBedRear", P(-1.25, 0.95, 3.90), P(1.25, R_BED_Y, 3.97), "paint", parent)
    ladder("HullRearLadder", P(-0.70, 0.10, 4.70), P(-0.70, R_BED_Y + 0.05, 3.98), 0.45, 6, parent)
    ladder("HullShelterLadder", P(1.32, 0.45, SHELTER_Z[1] - 0.30), P(1.32, 3.35, SHELTER_Z[1] - 0.30), 0.40, 8, parent)


def build_radar(parent):
    """Döner kaide ("Radar*") ve geriye yatık uzun panel ("Antenna*"): kalın arka kutu, kenar çerçevesi, modül ek yerleri,
    arkada iki kablo kanalı."""
    axis = P(*RADAR_AXIS)
    marker("RadarAxis", axis, parent)
    cylinder("RadarTurntable", axis, axis + Vector((0, 0.14, 0)), 0.78, "metal", parent, sides=24)
    box("RadarBase", axis + Vector((-0.85, 0.14, -0.45)), axis + Vector((0.85, 0.40, 0.60)), "paint", parent)
    for side in (-1, 1):
        box("RadarYoke%d" % side, P(side * 0.92 - 0.08, RADAR_AXIS.y + 0.14, HINGE.z - 0.25), P(side * 0.92 + 0.08, HINGE.y + 0.12, HINGE.z + 0.25),
            "paint", parent)
    cylinder("RadarHingeBar", P(-1.00, HINGE.y, HINGE.z), P(1.00, HINGE.y, HINGE.z), 0.07, "dark", parent, sides=10)
    hinge = P(*HINGE)
    marker("AntennaHinge", hinge, parent)
    up = Vector((0.0, math.cos(PANEL_TILT), math.sin(PANEL_TILT)))
    back = Vector((0.0, -math.sin(PANEL_TILT), math.cos(PANEL_TILT)))
    w, h, t = PANEL

    def A(x, v, n):
        """Panel uzayı: x yana, v panel boyunca (yukarı), n arkaya (kalınlık)."""
        return hinge + Vector((x, 0, 0)) + up * v + back * n

    def apart(name, xs, vs, ns, mat):
        return solid(name, [A(x, v, n) for x in xs for v in vs for n in ns], mat, parent)

    panel = apart("AntennaPanel", (-w / 2, w / 2), (0.05, h), (-t / 2, t / 2), "paint")
    # Arka cihaz kutusu: altta kalın, üste doğru incelir
    solid("AntennaBack", [A(x, v, n) for x in (-w / 2 + 0.12, w / 2 - 0.12) for v, n in ((0.05, t / 2), (0.05, t / 2 + 0.42), (h - 0.40, t / 2), (h - 0.40, t / 2 + 0.12))],
          "paint", parent)
    apart("AntennaCap", (-w / 2 - 0.03, w / 2 + 0.03), (h, h + 0.08), (-t / 2 - 0.03, t / 2 + 0.03), "paint")
    apart("AntennaFoot", (-w / 2 + 0.20, w / 2 - 0.20), (-0.15, 0.10), (-t / 2 + 0.05, t / 2 + 0.30), "paint")
    for side in (-1, 1):
        apart("AntennaRim%d" % side, (side * w / 2 - 0.04, side * w / 2 + 0.03 * side), (0.05, h), (-t / 2 - 0.02, t / 2 + 0.02), "paint")
        for k in range(4):   # yan yüzde tutamak ve bağlantı çıkıntıları
            v = 0.55 + k * 0.95
            apart("AntennaLug%d%d" % (side, k), (side * w / 2, side * (w / 2 + 0.06)), (v - 0.06, v + 0.06), (-0.05, 0.05), "dark")
    # Arkada iki kablo kanalı: kaideden panelin arka kutusuna
    for side in (-1, 1):
        a = axis + Vector((side * 0.55, 0.40, 0.55))
        b = A(side * 0.55, 1.80, t / 2 + 0.22)
        tube("AntennaCable%d" % side, [(a, 0.09), (a.lerp(b, 0.5) + Vector((0, 0, 0.12)), 0.09), (b, 0.09)], "dark", parent, sides=10)
    # Yüzde modül ek yerleri ve çerçeve
    tree = surface_tree(panel)
    face = projector(tree, A(0, 0, -3.0), (1, 0, 0), tuple(up), tuple(back), lift=0.004)
    tris = []
    for k in range(1, 7):
        v = 0.05 + k * (h - 0.05) / 7
        tris += rect_tris(-w / 2 + 0.10, w / 2 - 0.10, v - 0.008, v + 0.008, 6, 1)
    tris += rect_tris(-0.008, 0.008, 0.15, h - 0.10, 1, 8)
    tris += rect_tris(-w / 2 + 0.08, -w / 2 + 0.10, 0.12, h - 0.08, 1, 8) + rect_tris(w / 2 - 0.10, w / 2 - 0.08, 0.12, h - 0.08, 1, 8)
    decal("AntennaSeams", tris, face, 0, "seam", parent)


def radar_vehicle():
    kk.OFFSET = Vector((RADAR_X, 0, 0))
    root = empty("SiperRadar")
    marker("SiperRadarOrigin", P(0, 0, -0.45), root)
    build_radar_truck(root)
    build_radar(root)
    build_jacks(root, R_JACKS, 1.40, "Leg")
    kk.OFFSET = Vector()


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    launcher_vehicle()
    radar_vehicle()
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("SIPER parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


if __name__ == "__main__":
    main()
