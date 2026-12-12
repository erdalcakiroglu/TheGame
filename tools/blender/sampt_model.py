"""SAMP/T (Aster 30) bataryasının fırlatma aracını ve Arabel radarını kurar, .glb olarak kaydeder.

Çalıştırma: blender -b --factory-startup -P tools/blender/sampt_model.py -- assets/models/ground/sampt.glb

Kaynak: kullanıcının topladığı üretici tanıtım görüntüleri (Desktop/SavunmaSistemleri/SAMPT) ve TEKNIK_BILGILER §7.
Fırlatıcı: 8x8 kamyon, düz önlü kabin, kabin arkasında üç ayaklı direk ve uzun telsiz antenleri, kasada cihaz dolapları;
arkadan menteşeli, iki pistonla dik kalkan sekiz kanisterli blok (yan yana dört, iki sıra), arkada A-çerçeveli ayaklar.
Yürüyüşte blok kasaya yatar, kanister dipleri arkaya bakar. Radar: 8x8 kamyonda kasayı dolduran büyük cihaz kabini (yanda
dört soğutma fanı, kapılar), tavanda döner kaide üstünde geriye yatık koyu kutu anten. Boya Fransız üç tonlu kamuflaj
(zeytin, kahverengi, kara); kanister bloğu düz zeytin. Yalnızca ölçü ve biçim; oyuna resim, yazı ya da logo eklenmez.

Birim metre, Godot koordinatı (burun −z, y yukarı). Model açık (atış) düzenindedir: blok dik.

Fırlatıcı ("Sampt", x 0): "Launcher*" (blok, "LauncherAxis"), "RamL/R*" ("RamAxisL/R"), "Jack<ad>*" ("Jack<ad>"),
gövde "Hull*". Radar ("SamptRadar", x = RADAR_X): "Radar*" (döner kaide ve anten, "RadarAxis"), "Leg<ad>*" (ayaklar),
gövde "Hull*".
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402
import korkut_model as kk  # noqa: E402
import siper_model as sm  # noqa: E402  (kamyon, kabin, ayak, merdiven yardımcıları)

import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

model_kit.COLORS.update({
    "paint": (0.27, 0.30, 0.19, 1.0),      # zeytin (kamuflaj lekeleri oyunda gölgelendiricide)
    "canister": (0.26, 0.29, 0.19, 1.0),   # düz zeytin
    "antenna": (0.10, 0.11, 0.11, 1.0),    # koyu anten kutusu
    "dark": (0.06, 0.06, 0.06, 1.0),
    "metal": (0.32, 0.32, 0.30, 1.0),
    "rubber": (0.03, 0.03, 0.03, 1.0),
    "glass": (0.02, 0.05, 0.08, 1.0),
    "grille": (0.10, 0.10, 0.09, 1.0),
    "seam": (0.15, 0.16, 0.11, 1.0),
})

P = kk.P
box = kk.box
solid = kk.solid
xbox = sm.xbox

# Fırlatıcı (8x8)
L_WHEEL_R = 0.60
L_TRACK = 1.05
L_AXLES = (-4.45, -3.00, 1.05, 2.50)
L_CAB_FRONT = -5.85
L_BED_Y = 1.55
L_BED_Z = (-3.70, 4.70)
ELEV = math.radians(90.0)          # blok atışta dik
PIVOT = Vector((0.0, 2.35, 4.45))  # bloğun arka alt menteşesi
BLOCK_LEN = 5.90
CAN = 0.62                          # kanister kesiti (kare)
COLS = 4
ROWS = 2
RAM_BASE_Z = 0.40
RAM_AT = 2.40                       # pistonun bloğa bağlandığı yer (blok boyunca)
RAM_X = 0.80
MAST_Z = -3.25
L_JACKS = (("FL", -1, -1.40), ("FR", 1, -1.40), ("RL", -1, 5.15), ("RR", 1, 5.15))

# Radar (8x8)
RADAR_X = 8.0
R_WHEEL_R = 0.58
R_TRACK = 1.02
R_AXLES = (-4.05, -2.65, 1.45, 2.85)
R_CAB_FRONT = -5.40
R_BED_Y = 1.45
SHELTER = (-3.45, 3.55, 3.85)       # kabin z başı, z sonu, tavan yüksekliği
RADAR_AXIS = Vector((0.0, 3.85, 0.25))
HINGE = Vector((0.0, 4.35, 0.25))
PANEL_TILT = math.radians(12.0)     # anten üstü geriye yatık
PANEL = (2.30, 2.60, 0.55)          # genişlik, boy, kalınlık
R_JACKS = (("FL", -1, -3.20), ("FR", 1, -3.20), ("RL", -1, 3.30), ("RR", 1, 3.30))


# --- Fırlatıcı ----------------------------------------------------------------------------------

def build_mast(parent):
    """Kabin arkasında üç ayaklı direk: uzun telsiz anteni, yanında ikinci kısa anten, tepede küçük kutu."""
    foot = P(0.55, L_BED_Y, MAST_Z)
    top = P(0.55, 5.20, MAST_Z)
    box("HullMastBase", foot + Vector((-0.22, 0, -0.22)), foot + Vector((0.22, 0.30, 0.22)), "dark", parent)
    cylinder("HullMast", foot, top, 0.07, "paint", parent, sides=10)
    for k in range(3):   # üç ayak
        a = math.radians(30 + k * 120)
        tube("HullMastLeg%d" % k, [(foot + Vector((math.cos(a) * 0.65, 0.0, math.sin(a) * 0.55)), 0.03),
                                   (foot + Vector((0, 1.50, 0)), 0.03)], "dark", parent, sides=6)
    box("HullMastHead", top + Vector((-0.10, 0, -0.10)), top + Vector((0.10, 0.25, 0.10)), "dark", parent)
    cylinder("HullWhipA", top + Vector((0, 0.25, 0)), top + Vector((0, 3.40, 0)), 0.018, "dark", parent, sides=6)
    cylinder("HullWhipB", P(-0.70, 3.30, MAST_Z + 0.35), P(-0.70, 6.60, MAST_Z + 0.35), 0.016, "dark", parent, sides=6)
    box("HullWhipBFoot", P(-0.80, 3.20, MAST_Z + 0.25), P(-0.60, 3.30, MAST_Z + 0.45), "dark", parent)
    box("HullBeacon", P(1.00, 3.35, MAST_Z - 0.55), P(1.10, 3.48, MAST_Z - 0.45), "glass", parent)


def build_launcher_truck(parent):
    sm.build_running_gear(parent, L_AXLES, L_WHEEL_R, L_TRACK, (-5.50, 5.20))
    sm.build_cab(parent, L_CAB_FRONT, -3.70)
    # Kabin arkası: alçak cihaz kutusu ve direk
    box("HullBehindCab", P(-1.20, L_BED_Y, -3.80), P(1.20, 2.75, -2.75), "paint", parent)
    build_mast(parent)
    # Kasa platformu, altında yakıt deposu ve dolaplar
    box("HullBed", P(-1.25, L_BED_Y - 0.12, L_BED_Z[0]), P(1.25, L_BED_Y, L_BED_Z[1]), "paint", parent)
    for side, tag in ((-1, "L"), (1, "R")):
        xbox("HullBedEdge" + tag, side, 1.20, 1.27, L_BED_Y - 0.20, L_BED_Y + 0.05, L_BED_Z[0], L_BED_Z[1], "paint", parent)
        lk = surface_tree(xbox("HullLocker" + tag, side, 0.70, 1.24, 0.92, L_BED_Y - 0.12, -2.20, 0.30, "paint", parent))
        tris = []
        for z in (-1.40, -0.55):
            tris += rect_tris(z, z + 0.015, 0.98, 1.38, 1, 3)
        decal("HullLockerSeam" + tag, tris, sm.side_mapping(lk, side), 0, "seam", parent)
        xbox("HullTank" + tag, side, 0.75, 1.18, 0.62, 1.20, 3.25, 4.25, "dark", parent)
    # Kasada blok altında kalan cihaz dolapları (kapaklı), biri çapraz destekli
    cab = box("HullCabinet", P(-1.15, L_BED_Y, -2.55), P(1.15, 2.22, 0.95), "paint", parent)
    tree = surface_tree(cab)
    for side, tag in ((-1, "L"), (1, "R")):
        tris = []
        for z in (-1.70, -0.85, 0.05):
            tris += rect_tris(z, z + 0.015, 1.62, 2.15, 1, 3)
        tris += rect_tris(-2.45, 0.85, 2.05, 2.065, 8, 1)
        decal("HullCabinetSeam" + tag, tris, sm.side_mapping(tree, side), 0, "seam", parent)
    box("HullBoxX", P(-1.15, L_BED_Y, 1.15), P(-0.20, 2.20, 2.05), "paint", parent)
    for k, (a, b) in enumerate(((P(-1.17, L_BED_Y + 0.05, 1.20), P(-1.17, 2.15, 2.00)), (P(-1.17, 2.15, 1.20), P(-1.17, L_BED_Y + 0.05, 2.00)))):
        cylinder("HullBoxBrace%d" % k, a, b, 0.025, "dark", parent, sides=6)
    box("HullBoxB", P(0.20, L_BED_Y, 1.15), P(1.15, 2.05, 2.30), "paint", parent)
    # Blok beşiği ve menteşe takozları
    box("HullCradle", P(-1.05, L_BED_Y, 3.55), P(1.05, PIVOT.y - 0.12, 4.65), "dark", parent)
    for side in (-1, 1):
        box("HullHingeBlock%d" % side, P(side * 1.00 - 0.14, PIVOT.y - 0.30, PIVOT.z - 0.20), P(side * 1.00 + 0.14, PIVOT.y + 0.06, PIVOT.z + 0.16),
            "dark", parent)
        box("HullRamFoot%d" % side, P(side * RAM_X - 0.15, L_BED_Y, RAM_BASE_Z - 0.22), P(side * RAM_X + 0.15, L_BED_Y + 0.12, RAM_BASE_Z + 0.22),
            "dark", parent)
        box("HullRearLamp%d" % side, P(side * 1.05 - 0.12, 1.05, L_BED_Z[1]), P(side * 1.05 + 0.12, 1.15, L_BED_Z[1] + 0.03), "glass", parent)
    box("HullBedRear", P(-1.25, 0.95, L_BED_Z[1] - 0.05), P(1.25, L_BED_Y, L_BED_Z[1] + 0.02), "paint", parent)
    # Arkada A-çerçeveli ayak kolları
    for side in (-1, 1):
        root = P(side * 1.10, 1.25, 4.60)
        foot = P(side * 1.62, 1.30, 5.15)
        cylinder("HullOutrigger%d" % side, root, foot, 0.07, "paint", parent, sides=8)
        cylinder("HullOutriggerB%d" % side, P(side * 1.10, 1.25, 5.45), foot, 0.06, "paint", parent, sides=8)
        cylinder("HullOutriggerC%d" % side, P(side * 1.10, 2.05, 4.90), foot + Vector((0, 0.10, 0)), 0.05, "dark", parent, sides=8)
    sm.ladder("HullBedLadder", P(-1.32, 0.40, -2.60), P(-1.32, L_BED_Y + 0.60, -2.60), 0.40, 6, parent)


def W(u, x, n):
    """Blok uzayı: u blok boyunca (yukarı), x yana, n blok kalınlığı (arkaya); kök menteşe."""
    U = Vector((0.0, math.sin(ELEV), -math.cos(ELEV)))
    N = Vector((0.0, math.cos(ELEV), math.sin(ELEV)))
    return P(*(PIVOT + Vector((x, 0, 0)) + U * u + N * n))


def bpart(name, xs, us, ns, mat, parent):
    return solid(name, [W(u, x, n) for x in xs for u in us for n in ns], mat, parent)


def build_block(parent):
    """Sekiz kare kanister (yan yana dört, iki sıra), kuşaklar, üst kapaklar, dipte yuvarlak kapaklar, taban çerçevesi."""
    marker("LauncherAxis", P(*PIVOT), parent)
    half = COLS * CAN / 2.0
    depth = ROWS * CAN
    n0 = 0.12
    for i in range(COLS):
        for j in range(ROWS):
            cx = -half + (i + 0.5) * CAN
            cn = n0 + (j + 0.5) * CAN
            r = CAN / 2.0 - 0.015
            bpart("LauncherCan%d%d" % (i, j), (cx - r, cx + r), (0.10, BLOCK_LEN), (cn - r, cn + r), "canister", parent)
            bpart("LauncherCap%d%d" % (i, j), (cx - r + 0.03, cx + r - 0.03), (BLOCK_LEN, BLOCK_LEN + 0.05), (cn - r + 0.03, cn + r - 0.03),
                  "canister", parent)
            # Dipte yuvarlak kapak (yürüyüşte arkadan görünür)
            cylinder("LauncherPlug%d%d" % (i, j), W(0.10, cx, cn), W(0.04, cx, cn), CAN * 0.36, "metal", parent, sides=16)
    for k in range(5):   # kanisterleri saran kuşaklar
        u = 0.45 + k * (BLOCK_LEN - 0.75) / 4
        bpart("LauncherBand%d" % k, (-half - 0.025, half + 0.025), (u - 0.06, u + 0.06), (n0 - 0.025, n0 + depth + 0.025), "canister", parent)
    bpart("LauncherBase", (-half - 0.04, half + 0.04), (-0.02, 0.10), (n0 - 0.04, n0 + depth + 0.04), "dark", parent)
    for side in (-1, 1):   # öndeki iki kiriş (pistonlar buraya bağlanır)
        bpart("LauncherBeam%d" % side, (side * RAM_X - 0.10, side * RAM_X + 0.10), (0.0, BLOCK_LEN - 0.40), (0.0, n0), "dark", parent)
    bpart("LauncherBox", (half + 0.02, half + 0.22), (BLOCK_LEN - 1.05, BLOCK_LEN - 0.35), (n0 + 0.15, n0 + 0.55), "dark", parent)


def build_rams(parent):
    """İki kaldırma pistonu: kasadan bloğun önündeki kirişlere; dip noktaları kendi dönme ekseni."""
    for side, tag in ((-1, "L"), (1, "R")):
        base = P(side * RAM_X, L_BED_Y + 0.12, RAM_BASE_Z)
        tip = W(RAM_AT, side * RAM_X, 0.0)
        marker("RamAxis" + tag, base, parent)
        mid = base.lerp(tip, 0.55)
        cylinder("Ram%sSleeve" % tag, base, mid, 0.12, "paint", parent, sides=12)
        cylinder("Ram%sRod" % tag, mid, tip, 0.075, "metal", parent, sides=12)


def launcher_vehicle():
    kk.OFFSET = Vector()
    root = empty("Sampt")
    marker("SamptOrigin", P(0, 0, 0.0), root)
    build_launcher_truck(root)
    build_block(root)
    build_rams(root)
    sm.build_jacks(root, L_JACKS, 1.62)


# --- Arabel radarı --------------------------------------------------------------------------------

def build_radar_truck(parent):
    sm.build_running_gear(parent, R_AXLES, R_WHEEL_R, R_TRACK, (-5.10, 4.00))
    sm.build_cab(parent, R_CAB_FRONT, R_AXLES[0] + 0.70)
    z0, z1, top = SHELTER
    box("HullBed", P(-1.25, R_BED_Y - 0.12, z0), P(1.25, R_BED_Y, z1), "paint", parent)
    shelter = box("HullShelter", P(-1.25, R_BED_Y, z0), P(1.25, top, z1), "paint", parent)
    tree = surface_tree(shelter)
    for side, tag in ((-1, "L"), (1, "R")):
        mapping = sm.side_mapping(tree, side)
        tris = []
        for z in (z0 + 1.30, z0 + 2.70, z0 + 4.60):   # kapı ve panel ek yerleri
            tris += rect_tris(z, z + 0.015, R_BED_Y + 0.15, top - 0.15, 1, 6)
        tris += rect_tris(z0 + 0.10, z1 - 0.10, top - 0.55, top - 0.535, 10, 1)
        decal("HullShelterSeam" + tag, tris, mapping, 0, "seam", parent)
        # Dört soğutma fanı (2x2) ve panjur
        fz = z0 + 3.05
        decal("HullFanPanel" + tag, rect_tris(fz, fz + 1.35, 1.80, 3.15, 4, 4), mapping, 0, "grille", parent)
        for a in range(2):
            for b in range(2):
                c = P(side * 1.27, 2.15 + b * 0.66, fz + 0.34 + a * 0.67)
                cylinder("HullFan%s%d%d" % (tag, a, b), c, c + Vector((side * 0.04, 0, 0)), 0.27, "dark", parent, sides=14)
        tris = []
        for k in range(6):
            y = 2.10 + k * 0.14
            tris += rect_tris(z0 + 0.35, z0 + 1.10, y, y + 0.04, 3, 1)
        decal("HullLouver" + tag, tris, mapping, 0, "grille", parent)
        xbox("HullLocker" + tag, side, 0.70, 1.24, 0.92, R_BED_Y - 0.12, -1.90, 0.90, "paint", parent)
        xbox("HullTank" + tag, side, 0.70, 1.15, 0.62, 1.15, 3.10, 3.95, "dark", parent)
        box("HullRearLamp" + tag, P(side * 1.05 - 0.12, 1.05, z1), P(side * 1.05 + 0.12, 1.15, z1 + 0.03), "glass", parent)
    # Tavanda kenar korkuluğu, ön köşede kamera direği, kabin kapısına merdiven
    for side in (-1, 1):
        cylinder("HullRail%d" % side, P(side * 1.18, top + 0.35, z0 + 0.20), P(side * 1.18, top + 0.35, z1 - 0.20), 0.025, "dark", parent, sides=6)
        for z in (z0 + 0.20, z1 - 0.20):
            cylinder("HullPost%d_%d" % (side, int(z * 10)), P(side * 1.18, top, z), P(side * 1.18, top + 0.35, z), 0.025, "dark", parent, sides=6)
    cylinder("HullCamMast", P(1.10, R_BED_Y, z0 + 0.10), P(1.10, top + 0.70, z0 + 0.10), 0.06, "paint", parent, sides=8)
    box("HullCam", P(0.98, top + 0.70, z0 - 0.05), P(1.22, top + 0.92, z0 + 0.25), "dark", parent)
    sm.ladder("HullShelterLadder", P(0.0, 0.10, z1 + 0.65), P(0.0, R_BED_Y + 0.10, z1 + 0.05), 0.45, 5, parent)


def build_radar(parent):
    """Döner kaide ve geriye yatık koyu kutu anten ("Radar*"): ön yüz çerçeveli, arkası incelen cihaz kutusu."""
    axis = P(*RADAR_AXIS)
    marker("RadarAxis", axis, parent)
    cylinder("RadarTurntable", axis, axis + Vector((0, 0.22, 0)), 0.75, "metal", parent, sides=24)
    box("RadarBase", axis + Vector((-0.65, 0.22, -0.45)), axis + Vector((0.65, 0.50, 0.45)), "antenna", parent)
    hinge = P(*HINGE)
    up = Vector((0.0, math.cos(PANEL_TILT), math.sin(PANEL_TILT)))
    back = Vector((0.0, -math.sin(PANEL_TILT), math.cos(PANEL_TILT)))
    w, h, t = PANEL

    def A(x, v, n):
        return hinge + Vector((x, 0, 0)) + up * v + back * n

    def apart(name, xs, vs, ns, mat):
        return solid(name, [A(x, v, n) for x in xs for v in vs for n in ns], mat, parent)

    panel = apart("RadarPanel", (-w / 2, w / 2), (0.0, h), (-t / 2, t / 2), "antenna")
    solid("RadarBack", [A(x, v, n) for x in (-w / 2 + 0.15, w / 2 - 0.15) for v, n in ((0.10, t / 2), (0.10, t / 2 + 0.35), (h - 0.30, t / 2), (h - 0.30, t / 2 + 0.10))],
          "antenna", parent)
    apart("RadarCap", (-w / 2 - 0.04, w / 2 + 0.04), (h, h + 0.10), (-t / 2 - 0.04, t / 2 + 0.04), "antenna")
    apart("RadarFoot", (-0.60, 0.60), (-0.40, 0.05), (-0.25, 0.30), "antenna")
    tree = surface_tree(panel)
    face = projector(tree, A(0, 0, -3.0), (1, 0, 0), tuple(up), tuple(back), lift=0.004)
    tris = rect_tris(-w / 2 + 0.08, w / 2 - 0.08, 0.08, 0.10, 6, 1) + rect_tris(-w / 2 + 0.08, w / 2 - 0.08, h - 0.10, h - 0.08, 6, 1)
    tris += rect_tris(-w / 2 + 0.08, -w / 2 + 0.10, 0.08, h - 0.08, 1, 6) + rect_tris(w / 2 - 0.10, w / 2 - 0.08, 0.08, h - 0.08, 1, 6)
    decal("RadarFrame", tris, face, 0, "dark", parent)


def radar_vehicle():
    kk.OFFSET = Vector((RADAR_X, 0, 0))
    root = empty("SamptRadar")
    marker("SamptRadarOrigin", P(0, 0, -0.45), root)
    build_radar_truck(root)
    build_radar(root)
    sm.build_jacks(root, R_JACKS, 1.42, "Leg")
    kk.OFFSET = Vector()


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    launcher_vehicle()
    radar_vehicle()
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("SAMPT parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


if __name__ == "__main__":
    main()
