"""HİSAR O+ orta irtifa hava savunma füze sistemi bataryasının fırlatma aracını ve radarını kurar, .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/hisar_o_model.py -- assets/models/ground/hisar_o.glb

Kaynak: üretici broşürü (batarya: atış kontrol merkezi, E/O sistem, orta irtifa radarı, 6'ya kadar fırlatma sistemi,
taşıma-yükleme aracı; fırlatıcı başına 6 füze) ve kullanıcının topladığı fotoğraflar (6x6 kamyon üstünde dikilen
kanister bloğu, teleskopik direk, dengeleme ayakları; römorkta dönen radar; yalnızca ölçü ve biçim; oyuna resim, yazı
ya da logo eklenmez). Boyutlar 6x6 arazi kamyonu sınıfından
kestirildi (boy ~8,5 m, genişlik ~2,5 m, kabin ~3,0 m, teker çapı ~1,25 m).
Koordinatlar Godot düzenindedir (x sağ, y yukarı, burun -z, metre); teker altı y = 0. Parçaların dönüşümü birimdir.
Malzeme adları oyunda kendi malzemeleriyle değiştirilir (scripts/view3d/target_models.gd).

Araç ("HisarO"): burunlu kabin (kaput, büyük çamurluklar, ön tampon, geniş camlar, tavanda kubbe ve anten), kabin
arkasında ekipman bölmesi ve üstünde elektro-optik kafa ("Sensor*"), katlanmış yükleme vinci, şasi ve kasa, üç dingil
(önde bir, arkada iki). Model atış düzenindedir: kanister bloğu ("Launcher*", yan yana üç, arka arkaya iki kanister)
kasanın arka ucunda dik durur; arkasında yere inen taban levhası ("Ramp*"); teleskopik direk ("Mast*", üç kademe,
tepede anten kümesi) açık; dört dengeleme ayağı ("Jack*") yerde. Oyun kapalı savunmada bloğu kasaya yatırır, direği
indirir, ayakları kaldırır. Dönme ve kayma noktaları işaretçidir: "LauncherAxis", "RampAxis", "MastStage1/2",
"SensorAxis", "Jack<ad>", "Spin<teker>".

Radar ("HisarORadar", AO pişirmesinde birbirini gölgelemesinler diye x = RADAR_X'te): kısa burunlu 4x4 çekici kamyon
(kasada jeneratör, dolaplar ve brandalı yük) ve tek dingilli römork; römorkta dolaplar, korkuluklu üst güverte,
merdiven, arka dolap, ışık direği, dört ayak; güvertede dönen radar ("Radar*", "RadarAxis"): geriye yatık büyük
dikdörtgen panel, panelin üstünde küçük pencereli kutu ve kubbe, arkasında cihaz kutuları.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402
import korkut_model as kk  # noqa: E402  (yardımcılar: solid, box)

import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

model_kit.COLORS.update({
    "paint": (0.62, 0.48, 0.25, 1.0),    # kum (kamuflaj lekeleri oyunda boyanır)
    "canister": (0.25, 0.28, 0.18, 1.0),  # kanisterler yeşil
    "tarp": (0.36, 0.36, 0.28, 1.0),
    "dark": (0.06, 0.06, 0.06, 1.0),
    "metal": (0.30, 0.30, 0.28, 1.0),
    "rubber": (0.03, 0.03, 0.03, 1.0),
    "glass": (0.02, 0.05, 0.08, 1.0),
    "grille": (0.10, 0.10, 0.09, 1.0),
    "seam": (0.14, 0.15, 0.10, 1.0),
})

P = kk.P
box = kk.box
solid = kk.solid
mirrored = kk.mirrored

WHEEL_R = 0.62
WHEEL_W = 0.46
TRACK = 1.02              # teker ortası (x)
AXLES = (-2.75, 1.85, 3.30)
FRAME_Y = (0.86, 1.16)
BED_Y = 1.60              # kasa üstü
BED_Z = (0.40, 4.25)
CAB_Z = (-2.35, -0.78)
CAB_ROOF = 3.05
HOOD_FRONT = -4.05
SHELTER_Z = (-0.70, 0.38)
SHELTER_TOP = 2.75

LAUNCHER_PIVOT = Vector((0.0, BED_Y + 0.05, 4.10))
CANISTER = (0.68, 0.58)   # bir kanisterin kesiti (x, z)
LAUNCHER_LEN = 3.7
MAST_FOOT = Vector((1.00, 1.30, 0.05))
MAST_STAGES = ((0.13, 1.30, 3.90), (0.10, 3.70, 6.30), (0.075, 6.10, 8.70))   # yarıçap, alt, üst (açık)
JACKS = (("FL", -1, -1.55), ("FR", 1, -1.55), ("RL", -1, 4.05), ("RR", 1, 4.05))

RADAR_X = 8.0             # radar aracı (AO için yana)
TOW_AXLES = (-4.85, -1.65)
TOW_R = 0.55
TRAILER_AXLE = 2.30
TRAILER_R = 0.58
DECK_Y = 2.72             # römork üst güvertesi
RADAR_AXIS = Vector((0.0, DECK_Y, 1.55))
RADAR_TILT = -18.0        # panel üstü geriye yatık (derece)


def build_chassis(parent):
    for side in (-1, 1):
        box("HullRail" + ("L" if side < 0 else "R"), P(side * 0.55 - 0.08, FRAME_Y[0], -3.95), P(side * 0.55 + 0.08, FRAME_Y[1], 4.20),
            "dark", parent)
    for i, z in enumerate(AXLES):
        cylinder("HullAxle%d" % i, P(-TRACK + 0.2, WHEEL_R, z), P(TRACK - 0.2, WHEEL_R, z), 0.11, "dark", parent, sides=10)
        box("HullDiff%d" % i, P(-0.25, WHEEL_R - 0.18, z - 0.22), P(0.25, WHEEL_R + 0.20, z + 0.22), "dark", parent)
        for side, tag in ((-1, "L"), (1, "R")):
            wheel("Wheel%s%d" % (tag, i), parent, P(side * TRACK, WHEEL_R, z), WHEEL_R, WHEEL_W, hub_mat="paint")
    # Arka dingiller arasında ve kabin arkasında dolaplar, yakıt deposu, basamaklar
    for side, tag in ((-1, "L"), (1, "R")):
        box("HullLocker" + tag, P(min(side * 1.24, side * 0.70), 0.92, 2.32), P(max(side * 1.24, side * 0.70), BED_Y - 0.08, 2.84),
            "paint", parent)
        box("HullBox" + tag, P(min(side * 1.22, side * 0.70), 0.80, -0.65), P(max(side * 1.22, side * 0.70), 1.40, 0.95), "paint", parent)
        box("HullStep" + tag, P(min(side * 1.22, side * 1.02), 0.55, -1.95), P(max(side * 1.22, side * 1.02), 0.62, -1.45), "dark", parent)
        box("HullStep2" + tag, P(min(side * 1.22, side * 1.02), 0.88, -1.95), P(max(side * 1.22, side * 1.02), 0.95, -1.45), "dark", parent)
        # Arka çamurluklar (iki dingilin üstünde tek parça)
        box("HullRearFender" + tag, P(min(side * 1.27, side * 0.74), BED_Y - 0.14, 1.05), P(max(side * 1.27, side * 0.74), BED_Y - 0.06, 4.10),
            "paint", parent)
    # Kasa: taban ve alçak yan kapaklar, kapaklarda dikmeler
    box("HullBed", P(-1.25, BED_Y - 0.10, BED_Z[0]), P(1.25, BED_Y, BED_Z[1]), "paint", parent)
    for side, tag in ((-1, "L"), (1, "R")):
        box("HullBedSide" + tag, P(min(side * 1.25, side * 1.21), BED_Y - 0.10, BED_Z[0]), P(max(side * 1.25, side * 1.21), BED_Y + 0.38, BED_Z[1]),
            "paint", parent)
        for k in range(6):
            z = BED_Z[0] + 0.25 + k * 0.68
            box("HullBedPost%s%d" % (tag, k), P(min(side * 1.27, side * 1.24), BED_Y - 0.10, z - 0.04),
                P(max(side * 1.27, side * 1.24), BED_Y + 0.38, z + 0.04), "paint", parent)
    box("HullBedRear", P(-1.25, 0.95, BED_Z[1] - 0.05), P(1.25, BED_Y, BED_Z[1] + 0.05), "paint", parent)
    for side, tag in ((-1, "L"), (1, "R")):
        box("HullRearLamp" + tag, P(side * 1.05 - 0.12, 1.05, BED_Z[1] + 0.05), P(side * 1.05 + 0.12, 1.15, BED_Z[1] + 0.08), "glass", parent)


def build_cab(parent):
    # Kaput: önü dik ızgaralı, üstü kabine doğru hafif yükselen
    hood = [Vector((0.90, 1.20, HOOD_FRONT)), Vector((0.88, 1.92, HOOD_FRONT + 0.05)), Vector((0.80, 2.00, HOOD_FRONT + 0.25)),
            Vector((0.92, 1.20, CAB_Z[0])), Vector((0.92, 2.08, CAB_Z[0])), Vector((0.84, 2.14, CAB_Z[0]))]
    solid("HullHood", [P(*p) for p in mirrored(hood)], "paint", parent)
    box("HullGrille", P(-0.72, 1.32, HOOD_FRONT - 0.02), P(0.72, 1.86, HOOD_FRONT), "grille", parent)
    for k in range(6):
        y = 1.38 + k * 0.08
        box("HullGrilleSlat%d" % k, P(-0.70, y, HOOD_FRONT - 0.035), P(0.70, y + 0.025, HOOD_FRONT - 0.015), "paint", parent)
    # Ön çamurluklar: tekerin üstünde kalın kemer
    for side, tag in ((-1, "L"), (1, "R")):
        x0, x1 = sorted((side * 0.82, side * 1.28))
        arch = []
        for x in (x0, x1):
            arch += [P(x, 1.05, -3.70), P(x, 1.42, -3.52), P(x, 1.52, -2.75), P(x, 1.42, -2.02), P(x, 1.05, -1.85),
                     P(x, 1.30, -3.70), P(x, 1.30, -1.85)]
        solid("HullFender" + tag, arch, "paint", parent)
        box("HullHeadlamp" + tag, P(side * 1.02 - 0.13, 1.20, -3.73), P(side * 1.02 + 0.13, 1.32, -3.68), "glass", parent)
        box("HullIndicator" + tag, P(side * 1.02 - 0.08, 1.34, -3.66), P(side * 1.02 + 0.08, 1.40, -3.61), "glass", parent)
    box("HullBumper", P(-1.22, 0.78, HOOD_FRONT - 0.22), P(1.22, 1.08, HOOD_FRONT - 0.02), "paint", parent)
    for side, tag in ((-1, "L"), (1, "R")):
        box("HullTow" + tag, P(side * 0.75 - 0.08, 0.86, HOOD_FRONT - 0.34), P(side * 0.75 + 0.08, 1.00, HOOD_FRONT - 0.22), "dark", parent)
    # Kabin: önü hafif eğik ön cam, yan camlar, tavan
    z0, z1 = CAB_Z
    cab = [Vector((1.22, 1.15, z0)), Vector((1.22, 2.10, z0)), Vector((1.18, CAB_ROOF - 0.08, z0 + 0.18)),
           Vector((1.12, CAB_ROOF, z0 + 0.24)), Vector((1.12, CAB_ROOF, z1)), Vector((1.22, 1.15, z1)), Vector((1.22, CAB_ROOF - 0.06, z1))]
    cab_obj = solid("HullCab", [P(*p) for p in mirrored(cab)], "paint", parent)
    tree = surface_tree(cab_obj)
    front = projector(tree, P(0, 0, z0 - 1.0), (1, 0, 0), (0, 1, 0), (0, 0, 1), lift=0.004)
    decal("HullWindscreen", rect_tris(-1.02, 1.02, 2.20, 2.88, 8, 3), front, 0, "glass", parent)
    decal("HullWindscreenBar", rect_tris(-0.015, 0.015, 2.20, 2.88, 1, 3), front, 1, "dark", parent)
    for side, tag in ((-1, "L"), (1, "R")):
        mapping = projector(tree, P(side * 2.0, 0, 0), (0, 0, 1), (0, 1, 0), (-side, 0, 0), lift=0.004)
        decal("HullSideWindow" + tag, rect_tris(z0 + 0.32, z0 + 1.02, 2.20, 2.85, 4, 3), mapping, 0, "glass", parent)
        decal("HullDoorSeam" + tag, rect_tris(z0 + 1.10, z0 + 1.115, 1.25, 2.95, 1, 6), mapping, 0, "seam", parent)
        decal("HullDoorSeamB" + tag, rect_tris(z0 + 0.06, z0 + 0.075, 1.25, 2.95, 1, 6), mapping, 0, "seam", parent)
        foot = P(side * 1.22, 2.30, z0 + 0.10)
        tube("HullMirrorArm" + tag, [(foot, 0.022), (foot + Vector((side * 0.30, 0.05, -0.05)), 0.022)], "dark", parent, sides=6)
        c = foot + Vector((side * 0.34, 0.0, -0.06))
        box("HullMirror" + tag, c + Vector((-0.06, -0.26, -0.03)), c + Vector((0.06, 0.20, 0.03)), "dark", parent)
    # Sağ ön dikmede motor hava emme borusu (şnorkel), başlığı tavanın üstünde
    snorkel = P(1.30, 1.60, z0 + 0.10)
    tube("HullSnorkel", [(snorkel, 0.075), (P(1.30, CAB_ROOF + 0.18, z0 + 0.10), 0.075)], "dark", parent, sides=10)
    cylinder("HullSnorkelCap", P(1.30, CAB_ROOF + 0.18, z0 + 0.10), P(1.30, CAB_ROOF + 0.34, z0 + 0.10), 0.14, "dark", parent, sides=14)
    box("HullSnorkelFoot", P(1.22, 1.50, z0 + 0.02), P(1.36, 1.66, z0 + 0.20), "dark", parent)
    # Tamponda vinç ve sis farları
    box("HullWinch", P(-0.28, 0.82, HOOD_FRONT - 0.30), P(0.28, 1.04, HOOD_FRONT - 0.20), "dark", parent)
    for side, tag in ((-1, "L"), (1, "R")):
        for k, dx in enumerate((0.0, 0.16)):
            x = side * (0.98 + dx)
            cylinder("HullFogLamp%s%d" % (tag, k), P(x, 0.93, HOOD_FRONT - 0.22), P(x, 0.93, HOOD_FRONT - 0.24), 0.05, "glass", parent, sides=10)
    # Tavan: uydu kubbesi, ikaz kutusu ve anten
    cylinder("HullDome", P(-0.70, CAB_ROOF, z0 + 0.65), P(-0.70, CAB_ROOF + 0.14, z0 + 0.65), 0.20, "paint", parent, sides=18)
    cylinder("HullDomeTop", P(-0.70, CAB_ROOF + 0.14, z0 + 0.65), P(-0.70, CAB_ROOF + 0.20, z0 + 0.65), 0.16, "dark", parent, sides=18)
    box("HullRoofBox", P(-0.20, CAB_ROOF, z0 + 0.55), P(0.25, CAB_ROOF + 0.22, z0 + 0.90), "dark", parent)
    cylinder("HullAntenna", P(0.85, CAB_ROOF, z1 - 0.20), P(0.85, CAB_ROOF + 1.60, z1 - 0.20), 0.012, "dark", parent, sides=6)
    cylinder("HullAntennaBase", P(0.85, CAB_ROOF, z1 - 0.20), P(0.85, CAB_ROOF + 0.12, z1 - 0.20), 0.05, "dark", parent, sides=10)


def build_shelter(parent):
    """Kabin arkasında ekipman bölmesi, üstünde E/O kafa; yanında katlanmış yükleme vinci."""
    z0, z1 = SHELTER_Z
    shelter = box("HullShelter", P(-1.20, BED_Y - 0.30, z0), P(0.70, SHELTER_TOP, z1), "paint", parent)
    tree = surface_tree(shelter)
    side = projector(tree, P(-2.0, 0, 0), (0, 0, 1), (0, 1, 0), (1, 0, 0), lift=0.003)
    tris = []
    for z in (z0 + 0.36, z0 + 0.72):
        tris += rect_tris(z - 0.006, z + 0.006, BED_Y - 0.25, SHELTER_TOP - 0.06, 1, 6)
    decal("HullShelterSeams", tris, side, 0, "seam", parent)
    decal("HullShelterVent", rect_tris(z0 + 0.10, z0 + 0.30, BED_Y + 0.30, BED_Y + 0.75, 2, 3), side, 0, "grille", parent)
    # Yükleme vinci: kolon ve kabinin arkasına dik katlanmış koyu kol
    box("HullCraneBase", P(0.72, BED_Y - 0.10, z0 + 0.05), P(1.22, BED_Y + 0.35, z1 - 0.05), "dark", parent)
    box("HullCraneColumn", P(0.80, BED_Y + 0.35, z0 + 0.25), P(1.14, SHELTER_TOP + 0.40, z0 + 0.70), "dark", parent)
    solid("HullCraneBoom", [P(x, y, z) for x in (0.82, 1.12) for y, z in ((SHELTER_TOP + 0.30, z0 + 0.20), (SHELTER_TOP + 0.95, z0 + 0.05),
                                                                         (SHELTER_TOP + 0.95, z0 + 0.45), (SHELTER_TOP + 0.30, z0 + 0.75))],
          "dark", parent)
    # Elektro-optik kafa: bölme üstünde döner kaide, öne bakan kamera kutusu
    axis = P(-0.45, SHELTER_TOP, -0.15)
    marker("SensorAxis", axis, parent)
    cylinder("SensorBase", axis, axis + Vector((0, 0.18, 0)), 0.22, "paint", parent, sides=16)
    box("SensorYoke", axis + Vector((-0.24, 0.18, -0.12)), axis + Vector((0.24, 0.30, 0.16)), "paint", parent)
    box("SensorBox", axis + Vector((-0.26, 0.30, -0.30)), axis + Vector((0.26, 0.66, 0.18)), "paint", parent)
    for k, (dx, dy, r) in enumerate(((-0.11, 0.50, 0.09), (0.11, 0.52, 0.065), (0.11, 0.38, 0.035))):
        c = axis + Vector((dx, dy, -0.30))
        cylinder("SensorLens%d" % k, c, c + Vector((0, 0, -0.02)), r, "glass", parent, sides=16)


def build_mast(parent):
    """Teleskopik direk (açık): sabit alt boru, iki kayan kademe, tepede anten kümesi."""
    foot = P(MAST_FOOT.x, MAST_FOOT.y, MAST_FOOT.z)
    box("HullMastBracket", foot + Vector((-0.22, 0.0, -0.20)), foot + Vector((0.20, 0.30, 0.20)), "dark", parent)
    for i, (r, lo, hi) in enumerate(MAST_STAGES):
        name = "MastTube%d" % i if i > 0 else "HullMastTube"
        cylinder(name, P(MAST_FOOT.x, lo, MAST_FOOT.z), P(MAST_FOOT.x, hi, MAST_FOOT.z), r, "paint" if i == 0 else "metal", parent, sides=12)
        cylinder(name + "Collar", P(MAST_FOOT.x, hi - 0.10, MAST_FOOT.z), P(MAST_FOOT.x, hi, MAST_FOOT.z), r + 0.03, "dark", parent, sides=12)
        if i > 0:
            marker("MastStage%d" % i, P(MAST_FOOT.x, lo, MAST_FOOT.z), parent)
    top = P(MAST_FOOT.x, MAST_STAGES[-1][2], MAST_FOOT.z)
    # Anten kümesi: yatay halka üstünde dört kısa çubuk ve ortada kubbe (fotoğraftaki yuvarlak tepe)
    cylinder("MastTube2Hub", top, top + Vector((0, 0.18, 0)), 0.16, "dark", parent, sides=14)
    for k in range(4):
        a = math.pi / 2 * k + math.pi / 4
        d = Vector((math.cos(a), 0, math.sin(a)))
        cylinder("MastTube2Arm%d" % k, top + Vector((0, 0.09, 0)), top + Vector((0, 0.09, 0)) + d * 0.34, 0.03, "dark", parent, sides=6)
        cylinder("MastTube2Rod%d" % k, top + d * 0.34 + Vector((0, -0.10, 0)), top + d * 0.34 + Vector((0, 0.40, 0)), 0.035, "dark", parent, sides=8)
    sphere("MastTube2Dome", top + Vector((0, 0.28, 0)), 0.14, "dark", parent, stacks=8, sides=14)
    # Kademelerin çevresinde sarmal kablo (alt boru üstünde)
    pts = []
    for k in range(40):
        t = k / 39
        a = t * math.pi * 2 * 4.5
        pts.append((P(MAST_FOOT.x + math.cos(a) * 0.20, 2.0 + t * 1.7, MAST_FOOT.z + math.sin(a) * 0.20), 0.025))
    tube("HullMastCable", pts, "dark", parent, sides=6)


def build_launcher(parent):
    """Kanister bloğu (atış düzeninde dik): yan yana üç, arka arkaya iki kanister; yan kirişler, kuşaklar, kapaklar."""
    piv = P(*LAUNCHER_PIVOT)
    marker("LauncherAxis", piv, parent)
    cw, cd = CANISTER
    half = cw * 1.5
    y0, y1 = piv.y + 0.05, piv.y + 0.05 + LAUNCHER_LEN
    z0, z1 = piv.z + 0.02, piv.z + 0.02 + cd * 2
    box("LauncherPod", Vector((-half, y0, z0)), Vector((half, y1, z1)), "canister", parent)
    # Kanister ayrımları (önde ve arkada dikey, yanlarda ortada)
    for k in (-1, 1):
        x = k * cw / 2
        for face, z, z2 in (("F", z0 - 0.012, z0), ("B", z1, z1 + 0.012)):
            box("LauncherSplit%s%d" % (face, k), Vector((x - 0.01, y0 + 0.02, z)), Vector((x + 0.01, y1 - 0.02, z2)), "seam", parent)
    for side in (-1, 1):
        box("LauncherSplitS%d" % side, Vector((side * half - 0.006, y0 + 0.02, (z0 + z1) / 2 - 0.01)),
            Vector((side * half + 0.006, y1 - 0.02, (z0 + z1) / 2 + 0.01)), "seam", parent)
    for k, f in enumerate((0.25, 0.5, 0.75)):
        y = y0 + LAUNCHER_LEN * f
        box("LauncherBand%d" % k, Vector((-half - 0.015, y - 0.035, z0 - 0.015)), Vector((half + 0.015, y + 0.035, z1 + 0.015)), "canister", parent)
    for i in range(3):
        for j in range(2):
            cx = (i - 1) * cw
            cz = z0 + cd * (j + 0.5)
            box("LauncherCap%d%d" % (i, j), Vector((cx - cw * 0.42, y1, cz - cd * 0.40)), Vector((cx + cw * 0.42, y1 + 0.03, cz + cd * 0.40)),
                "canister", parent)
            box("LauncherRing%d%d" % (i, j), Vector((cx - 0.05, y1 + 0.03, cz - 0.03)), Vector((cx + 0.05, y1 + 0.10, cz + 0.03)), "dark", parent)
    # Yan kirişler ve kaldırma pistonları (bloğun önünde, kasaya iner)
    for side, tag in ((-1, "L"), (1, "R")):
        x = side * (half + 0.06)
        box("LauncherBeam" + tag, Vector((x - 0.06, y0 - 0.05, z0 - 0.04)), Vector((x + 0.06, y1 - 0.30, z0 + 0.18)), "dark", parent)
        cylinder("LauncherRam" + tag, Vector((x, piv.y + 0.10, piv.z - 1.25)), Vector((x, piv.y + 1.70, z0 - 0.06)), 0.07, "metal", parent, sides=12)
        cylinder("LauncherRamSleeve" + tag, Vector((x, piv.y + 0.10, piv.z - 1.25)), Vector((x, piv.y + 0.95, piv.z - 0.55)), 0.10, "dark", parent, sides=12)


def build_ramp(parent):
    """Arkada yere inen taban levhası (atışta bloğun altında), kenar kirişleri."""
    axis = P(0.0, 1.00, BED_Z[1] + 0.10)
    marker("RampAxis", axis, parent)
    solid("RampPlate", [axis + Vector((x, y, z)) for x in (-1.15, 1.15) for y, z in ((0.0, 0.0), (-0.06, 0.02), (-0.95, 1.30), (-0.99, 1.26))],
          "paint", parent)
    for side in (-1, 1):
        solid("RampRib%d" % side, [axis + Vector((side * 1.10 + dx, y, z)) for dx in (-0.05, 0.05)
                                   for y, z in ((0.0, 0.0), (0.18, 0.05), (-0.95, 1.30), (-0.80, 1.35))], "paint", parent)


def build_jacks(parent):
    """Dört dengeleme ayağı (yerde): gövde, piston ve taban pabucu."""
    for tag, side, z in JACKS:
        x = side * 1.36
        top = P(x, 1.30, z)
        marker("Jack" + tag, top, parent)
        box("Hull" + "JackMount" + tag, P(min(x, side * 1.18) - 0.04, 1.10, z - 0.14), P(max(x, side * 1.18) + 0.04, 1.40, z + 0.14), "dark", parent)
        cylinder("HullJackBody" + tag, top, top + Vector((0, -0.55, 0)), 0.10, "paint", parent, sides=12)
        cylinder("Jack%sRod" % tag, top + Vector((0, -0.55, 0)), P(x, 0.10, z), 0.06, "metal", parent, sides=10)
        cylinder("Jack%sPad" % tag, P(x, 0.0, z), P(x, 0.10, z), 0.22, "dark", parent, sides=14)


def _xbox(name, side, x_in, x_out, y0, y1, z0, z1, mat, parent):
    """Bir yandaki kutu (side: -1 sol, 1 sağ; x_in < x_out mutlak değerler)."""
    a, b = sorted((side * x_in, side * x_out))
    return box(name, P(a, y0, z0), P(b, y1, z1), mat, parent)


def build_tow_truck(parent):
    """Kısa burunlu 4x4 çekici: kabin, kasa, kasada jeneratör, dolaplar ve brandalı yük."""
    for side, tag in ((-1, "L"), (1, "R")):
        box("HullTowRail" + tag, P(side * 0.50 - 0.07, 0.78, -6.05), P(side * 0.50 + 0.07, 1.02, -0.35), "dark", parent)
        for i, z in enumerate(TOW_AXLES):
            wheel("TowWheel%s%d" % (tag, i), parent, P(side * 0.98, TOW_R, z), TOW_R, 0.42, hub_mat="paint")
        _xbox("HullTowFender" + tag, side, 0.74, 1.22, 1.08, 1.20, -5.55, -4.15, "paint", parent)
        _xbox("HullTowRearFender" + tag, side, 0.74, 1.22, 1.22, 1.30, -2.30, -1.00, "paint", parent)
    for i, z in enumerate(TOW_AXLES):
        cylinder("HullTowAxle%d" % i, P(-0.8, TOW_R, z), P(0.8, TOW_R, z), 0.10, "dark", parent, sides=10)
    # Kısa kaput ve kabin
    solid("HullTowHood", [P(x, y, z) for x in (-1.02, 1.02) for y, z in ((0.95, -6.20), (1.62, -6.15), (1.70, -5.55), (0.95, -5.50))],
          "paint", parent)
    box("HullTowGrille", P(-0.70, 1.05, -6.22), P(0.70, 1.55, -6.19), "grille", parent)
    box("HullTowBumper", P(-1.15, 0.72, -6.38), P(1.15, 0.98, -6.18), "paint", parent)
    for side, tag in ((-1, "L"), (1, "R")):
        box("HullTowLamp" + tag, P(side * 0.88 - 0.10, 1.20, -6.24), P(side * 0.88 + 0.10, 1.32, -6.20), "glass", parent)
    cab = box("HullTowCab", P(-1.15, 1.05, -5.55), P(1.15, 2.72, -4.05), "paint", parent)
    tree = surface_tree(cab)
    front = projector(tree, P(0, 0, -7.0), (1, 0, 0), (0, 1, 0), (0, 0, 1), lift=0.004)
    decal("HullTowWindscreen", rect_tris(-1.00, 1.00, 1.80, 2.55, 8, 3), front, 0, "glass", parent)
    for side, tag in ((-1, "L"), (1, "R")):
        mapping = projector(tree, P(side * 2.0, 0, 0), (0, 0, 1), (0, 1, 0), (-side, 0, 0), lift=0.004)
        decal("HullTowWindow" + tag, rect_tris(-5.40, -4.75, 1.85, 2.55, 4, 3), mapping, 0, "glass", parent)
        decal("HullTowDoor" + tag, rect_tris(-4.66, -4.65, 1.15, 2.62, 1, 6), mapping, 0, "seam", parent)
        foot = P(side * 1.15, 2.10, -5.40)
        tube("HullTowMirrorArm" + tag, [(foot, 0.02), (foot + Vector((side * 0.26, 0.04, -0.04)), 0.02)], "dark", parent, sides=6)
        c = foot + Vector((side * 0.30, 0.0, -0.05))
        box("HullTowMirror" + tag, c + Vector((-0.05, -0.22, -0.03)), c + Vector((0.05, 0.18, 0.03)), "dark", parent)
    cylinder("HullTowAntenna", P(0.95, 2.72, -4.30), P(0.95, 4.10, -4.30), 0.012, "dark", parent, sides=6)
    # Kasa ve yük
    box("HullTowBed", P(-1.18, 1.20, -3.95), P(1.18, 1.30, -0.40), "paint", parent)
    for side, tag in ((-1, "L"), (1, "R")):
        _xbox("HullTowBedSide" + tag, side, 1.14, 1.18, 1.30, 1.72, -3.95, -0.40, "paint", parent)
    box("HullTowGenerator", P(-1.05, 1.30, -3.90), P(0.15, 2.55, -2.85), "dark", parent)
    box("HullTowCabinet", P(0.25, 1.30, -3.90), P(1.10, 2.30, -2.70), "paint", parent)
    solid("HullTowCargo", [P(x, y, z) for x in (-1.08, 1.08) for y, z in ((1.30, -2.60), (2.30, -2.55), (2.38, -1.30), (1.30, -0.55), (2.25, -0.60))],
          "tarp", parent)
    box("HullTowHitch", P(-0.12, 0.82, -0.45), P(0.12, 0.98, -0.15), "dark", parent)


def build_trailer(parent):
    """Tek dingilli radar römorku: çeki oku, şasi, dolaplar, üst güverte ve korkuluk, merdiven, ayaklar, ışık direği."""
    solid("HullDrawbar", [P(x, y, z) for x, z in ((-0.08, -0.20), (0.08, -0.20), (-0.75, 0.15), (0.75, 0.15)) for y in (0.84, 0.96)],
          "dark", parent)
    for side, tag in ((-1, "L"), (1, "R")):
        box("HullTrailerRail" + tag, P(side * 0.85 - 0.08, 0.92, 0.10), P(side * 0.85 + 0.08, 1.14, 4.25), "dark", parent)
        wheel("TrailerWheel" + tag, parent, P(side * 1.02, TRAILER_R, TRAILER_AXLE), TRAILER_R, 0.44, hub_mat="dark")
        _xbox("HullTrailerFender" + tag, side, 0.76, 1.28, 1.24, 1.34, TRAILER_AXLE - 0.75, TRAILER_AXLE + 0.75, "paint", parent)
    cylinder("HullTrailerAxle", P(-0.85, TRAILER_R, TRAILER_AXLE), P(0.85, TRAILER_R, TRAILER_AXLE), 0.10, "dark", parent, sides=10)
    box("HullTrailerFloor", P(-1.20, 1.14, 0.30), P(1.20, 1.24, 4.20), "paint", parent)
    # Ön dolaplar (güvertenin altı), arka uzun dolap
    box("HullTrailerCabinetF", P(-1.15, 1.24, 0.40), P(1.15, 2.20, 1.05), "paint", parent)
    box("HullTrailerCabinetM", P(-0.95, 1.24, 1.05), P(0.95, 2.55, 3.05), "paint", parent)
    rear = box("HullTrailerCabinetR", P(-1.20, 1.24, 3.05), P(1.20, 3.05, 4.20), "paint", parent)
    tree = surface_tree(rear)
    for side, tag in ((-1, "L"), (1, "R")):
        mapping = projector(tree, P(side * 2.0, 0, 0), (0, 0, 1), (0, 1, 0), (-side, 0, 0), lift=0.003)
        tris = rect_tris(3.62, 3.635, 1.30, 3.00, 1, 6) + rect_tris(3.15, 3.55, 2.30, 2.75, 3, 3)
        decal("HullTrailerCabinetSeam" + tag, tris, mapping, 0, "seam", parent)
    # Üst güverte (dikmeler üstünde) ve korkuluk
    box("HullTrailerDeck", P(-1.20, DECK_Y - 0.10, 0.35), P(1.20, DECK_Y, 3.05), "paint", parent)
    for k, (x, z) in enumerate(((-1.12, 0.42), (1.12, 0.42), (-1.12, 2.98), (1.12, 2.98), (-1.12, 1.70), (1.12, 1.70))):
        box("HullTrailerPost%d" % k, P(x - 0.05, 1.24, z - 0.05), P(x + 0.05, DECK_Y - 0.10, z + 0.05), "paint", parent)
    for side, tag in ((-1, "L"), (1, "R")):
        x = side * 1.15
        for k, z in enumerate((0.40, 1.20, 2.10, 3.00)):
            cylinder("HullRailPost%s%d" % (tag, k), P(x, DECK_Y, z), P(x, DECK_Y + 0.85, z), 0.025, "paint", parent, sides=6)
        for y in (DECK_Y + 0.45, DECK_Y + 0.85):
            cylinder("HullRailBar%s%.0f" % (tag, y * 100), P(x, y, 0.40), P(x, y, 3.00), 0.022, "paint", parent, sides=6)
    cylinder("HullRailFront", P(-1.15, DECK_Y + 0.85, 0.40), P(1.15, DECK_Y + 0.85, 0.40), 0.022, "paint", parent, sides=6)
    # Merdiven (sol önde)
    for k in range(2):
        x = -1.30 - k * 0.0
        z = 0.15 + k * 0.42
        cylinder("HullLadderSide%d" % k, P(-1.28, 0.30, z), P(-1.28, DECK_Y, z), 0.025, "dark", parent, sides=6)
    for k in range(6):
        y = 0.55 + k * 0.38
        cylinder("HullLadderStep%d" % k, P(-1.28, y, 0.15), P(-1.28, y, 0.57), 0.02, "dark", parent, sides=6)
    # Dört ayak (yerde) ve ışık direği (arka sağ)
    for k, (x, z) in enumerate(((-1.25, 0.45), (1.25, 0.45), (-1.25, 4.05), (1.25, 4.05))):
        cylinder("HullTrailerJack%d" % k, P(x, 1.15, z), P(x, 0.08, z), 0.07, "metal", parent, sides=10)
        cylinder("HullTrailerJackPad%d" % k, P(x, 0.0, z), P(x, 0.08, z), 0.18, "dark", parent, sides=12)
    cylinder("HullLightPole", P(1.05, 3.05, 4.05), P(1.05, 5.30, 4.05), 0.035, "dark", parent, sides=8)
    sphere("HullLightPoleLamp", P(1.05, 5.36, 4.05), 0.08, "glass", parent, stacks=6, sides=10)


def build_radar(parent):
    """Dönen arama radarı: döner tabla, çatal, geriye yatık panel, üstte küçük pencereli kutu ve kubbe, arkada cihaz kutuları."""
    axis = P(*RADAR_AXIS)
    marker("RadarAxis", axis, parent)
    cylinder("RadarTurntable", axis, axis + Vector((0, 0.22, 0)), 0.52, "metal", parent, sides=24)
    box("RadarYoke", axis + Vector((-0.55, 0.22, -0.28)), axis + Vector((0.55, 0.55, 0.30)), "paint", parent)
    tilt = Matrix.Rotation(math.radians(RADAR_TILT), 3, "X")
    centre = axis + Vector((0, 1.45, -0.10))

    def part(name, xs, ys, zs, mat):
        return solid(name, [centre + tilt @ Vector((x, y, z)) for x in xs for y in ys for z in zs], mat, parent)

    panel = part("RadarPanel", (-1.15, 1.15), (-0.85, 0.75), (-0.18, 0.18), "paint")
    part("RadarHousing", (-1.15, 1.15), (0.75, 1.15), (-0.22, 0.32), "paint")
    for k, x in enumerate((-0.60, 0.0, 0.60)):
        part("RadarWindow%d" % k, (x - 0.18, x + 0.18), (0.82, 1.08), (-0.25, -0.22), "paint")
    part("RadarBackA", (-0.85, -0.05), (-0.60, 0.45), (0.18, 0.42), "paint")
    part("RadarBackB", (0.10, 0.85), (-0.45, 0.30), (0.18, 0.36), "paint")
    dome = centre + tilt @ Vector((0.85, 1.15, 0.05))
    cylinder("RadarDomeBase", dome, dome + Vector((0, 0.06, 0)), 0.12, "dark", parent, sides=12)
    sphere("RadarDome", dome + Vector((0, 0.08, 0)), 0.11, "metal", parent, stacks=6, sides=12)
    # Panel yüzünde çerçeve ve ek yerleri
    tree = surface_tree(panel)
    normal = tilt @ Vector((0, 0, -1))
    up = tilt @ Vector((0, 1, 0))
    origin = centre + normal * 1.5
    mapping = projector(tree, origin, (1, 0, 0), tuple(up), tuple(-normal), lift=0.004)
    tris = rect_tris(-1.10, 1.10, 0.68, 0.70, 10, 1) + rect_tris(-1.10, 1.10, -0.80, -0.78, 10, 1)
    tris += rect_tris(-1.10, -1.08, -0.80, 0.70, 1, 6) + rect_tris(1.08, 1.10, -0.80, 0.70, 1, 6)
    tris += rect_tris(-0.008, 0.008, -0.78, 0.68, 1, 6)
    decal("RadarFrame", tris, mapping, 0, "seam", parent)


def radar_vehicle():
    kk.OFFSET = Vector((RADAR_X, 0, 0))
    root = empty("HisarORadar")
    marker("HisarORadarOrigin", P(0, 0, -1.0), root)
    build_tow_truck(root)
    build_trailer(root)
    build_radar(root)
    kk.OFFSET = Vector()


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    kk.OFFSET = Vector()
    root = empty("HisarO")
    marker("HisarOOrigin", P(0, 0, 0.75), root)   # aracın ve dik bloğun ortası
    build_chassis(root)
    build_cab(root)
    build_shelter(root)
    build_mast(root)
    build_launcher(root)
    build_ramp(root)
    build_jacks(root)
    radar_vehicle()
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("HISAR_O parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


if __name__ == "__main__":
    main()
