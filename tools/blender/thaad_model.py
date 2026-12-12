"""THAAD bataryasının fırlatma aracını, AN/TPY-2 radarını ve güç ünitesini kurar, .glb olarak kaydeder.

Çalıştırma: blender -b --factory-startup -P tools/blender/thaad_model.py -- assets/models/ground/thaad.glb

Kaynak: kullanıcının topladığı görüntüler (Desktop/SavunmaSistemleri/THAAD) ve TEKNIK_BILGILER §7. Fırlatıcı: HEMTT
tipi 8x8 kamyon (düz önlü kutu kabin, büyük ızgara), kabin arkasında cihaz kutusu; arkadan menteşeli, iki pistonla
dikeyi geçip hafif arkaya yatan sekiz yuvarlak kanisterli paket (yan yana dört, iki sıra), arka ayaklar; çöl kumu
rengi. Radar: römorkta geriye yatık büyük anten (ön yüzde yuvarlak açıklık), arkasında cihaz kabini; orman kamuflajı.
Güç ünitesi: iki dingilli römorkta jeneratör kutusu. Yalnızca ölçü ve biçim; oyuna resim, yazı ya da logo eklenmez.

Birim metre, Godot koordinatı (burun −z, y yukarı). THAAD oyunda ateş etmeyen kara hedefidir: model atış düzenindedir
ve açılıp kapanmaz.

Fırlatıcı ("Thaad", x 0): "Pack*" (paket, "PackAxis"), "RamL/R*" (piston kovanı, "RamAxisL/R"), gövde "Hull*". Radar ("ThaadRadar", x 8): "Antenna*" (anten,
"AntennaHinge"), gövde "Hull*". Güç ("ThaadPower", x 16): gövde "Hull*".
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
    "paint": (0.66, 0.57, 0.40, 1.0),      # çöl kumu (radarda oyun orman kamuflajı verir)
    "canister": (0.70, 0.62, 0.45, 1.0),
    "aperture": (0.72, 0.68, 0.58, 1.0),   # anten açıklığı (açık bej)
    "dark": (0.06, 0.06, 0.06, 1.0),
    "metal": (0.32, 0.32, 0.30, 1.0),
    "rubber": (0.03, 0.03, 0.03, 1.0),
    "glass": (0.02, 0.05, 0.08, 1.0),
    "grille": (0.10, 0.10, 0.09, 1.0),
    "seam": (0.45, 0.39, 0.27, 1.0),
})

P = kk.P
box = kk.box
solid = kk.solid
xbox = sm.xbox

# Fırlatıcı (HEMTT 8x8)
WHEEL_R = 0.62
TRACK = 1.05
AXLES = (-3.70, -2.20, 2.05, 3.55)
CAB_FRONT = -5.40
BED_Y = 1.45
BED_Z = (-2.95, 4.75)
ELEV = math.radians(110.0)         # paket yürüyüş düzeninden bu kadar döner: dikeyi geçip arkaya yatar
PIVOT = Vector((0.0, 1.80, 4.55))  # paketin arka alt menteşesi
PACK_LEN = 6.40
CAN_R = 0.27
CAN_X = (-0.87, -0.29, 0.29, 0.87)
CAN_N = (0.36, 0.94)
PACK_W = 1.22                       # yarı genişlik
PACK_D = 1.30                       # kalınlık
RAM_X = 0.95
RAM_BASE = Vector((0.0, BED_Y + 0.12, 0.90))
RAM_AT = 3.10
L_JACKS = (("FL", -1, -0.60), ("FR", 1, -0.60), ("RL", -1, 4.95), ("RR", 1, 4.95))

# Radar römorku (AN/TPY-2)
RADAR_X = 8.0
TR_Y = 1.30
TR_Z = (-4.60, 5.20)
TR_AXLES = (3.30, 4.45)
TR_WHEEL_R = 0.52
HINGE = Vector((0.0, 1.55, -3.70))
ARRAY_TILT = math.radians(18.0)    # anten üstü geriye yatık
ARRAY = (4.40, 3.70, 0.95)         # genişlik, boy, kalınlık
R_JACKS = (("FL", -1, -4.10), ("FR", 1, -4.10), ("RL", -1, 5.00), ("RR", 1, 5.00))

# Güç ünitesi römorku
POWER_X = 16.0


# --- Fırlatıcı ----------------------------------------------------------------------------------

def build_truck(parent):
    sm.build_running_gear(parent, AXLES, WHEEL_R, TRACK, (-5.10, 5.00))
    sm.build_cab(parent, CAB_FRONT, AXLES[0] + 0.15)
    # Kabin arkasında cihaz kutusu, sağda yakıt ve hava tankları, egzoz
    unit = box("HullControl", P(-1.22, BED_Y, -3.40), P(0.35, 3.05, -2.45), "paint", parent)
    tree = surface_tree(unit)
    decal("HullControlDoor", rect_tris(-3.25, -2.60, 1.65, 2.85, 3, 4), sm.side_mapping(tree, -1), 0, "seam", parent)
    for k, y in enumerate((1.85, 2.45)):
        cylinder("HullTank%d" % k, P(0.55, y, -3.35), P(0.55, y, -2.55), 0.26, "paint", parent, sides=14)
    cylinder("HullExhaust", P(1.05, 1.60, -3.40), P(1.05, 3.55, -3.40), 0.08, "dark", parent, sides=10)
    box("HullBed", P(-1.25, BED_Y - 0.14, BED_Z[0]), P(1.25, BED_Y, BED_Z[1]), "paint", parent)
    for side, tag in ((-1, "L"), (1, "R")):
        xbox("HullBedEdge" + tag, side, 1.18, 1.27, BED_Y - 0.25, BED_Y + 0.04, BED_Z[0], BED_Z[1], "paint", parent)
        lk = surface_tree(xbox("HullLocker" + tag, side, 0.70, 1.24, 0.85, BED_Y - 0.14, -1.30, 1.30, "paint", parent))
        decal("HullLockerSeam" + tag, rect_tris(-0.05, -0.035, 0.92, 1.25, 1, 3) + rect_tris(0.65, 0.665, 0.92, 1.25, 1, 3),
              sm.side_mapping(lk, side), 0, "seam", parent)
        cylinder("HullFuel" + tag, P(side * 0.95, 1.05, -1.95), P(side * 0.95, 1.05, -1.35), 0.32, "paint", parent, sides=14)
        box("HullRearLamp" + tag, P(side * 1.05 - 0.12, 1.00, BED_Z[1]), P(side * 1.05 + 0.12, 1.10, BED_Z[1] + 0.03), "glass", parent)
    # Yürüyüşte paketi taşıyan dikmeler, menteşe takozları, piston ayakları
    for side in (-1, 1):
        box("HullRest%d" % side, P(side * 0.95 - 0.10, BED_Y, -1.20), P(side * 0.95 + 0.10, PIVOT.y, -1.00), "dark", parent)
        box("HullHinge%d" % side, P(side * 1.05 - 0.15, PIVOT.y - 0.40, PIVOT.z - 0.25), P(side * 1.05 + 0.15, PIVOT.y + 0.08, PIVOT.z + 0.20),
            "dark", parent)
        box("HullRamFoot%d" % side, P(side * RAM_X - 0.15, BED_Y, RAM_BASE.z - 0.25), P(side * RAM_X + 0.15, BED_Y + 0.12, RAM_BASE.z + 0.25),
            "dark", parent)
    box("HullBedRear", P(-1.25, 0.90, BED_Z[1] - 0.05), P(1.25, BED_Y, BED_Z[1] + 0.02), "paint", parent)


def W(u, x, n):
    """Paket uzayı: u paket boyunca (kanister ağızlarına doğru), x yana, n kalınlık; kök menteşe."""
    U = Vector((0.0, math.sin(ELEV), -math.cos(ELEV)))
    N = Vector((0.0, math.cos(ELEV), math.sin(ELEV)))
    return P(*(PIVOT + Vector((x, 0, 0)) + U * u + N * n))


def ppart(name, xs, us, ns, mat, parent):
    return solid(name, [W(u, x, n) for x in xs for u in us for n in ns], mat, parent)


def build_pack(parent):
    """Sekiz yuvarlak kanister (yan yana dört, iki sıra), açık kafes çerçeve, ağızlarda kapaklar, dipte taban levhası."""
    marker("PackAxis", P(*PIVOT), parent)
    for i, cx in enumerate(CAN_X):
        for j, cn in enumerate(CAN_N):
            cylinder("PackCan%d%d" % (i, j), W(0.20, cx, cn), W(PACK_LEN - 0.05, cx, cn), CAN_R, "canister", parent, sides=16)
            cylinder("PackCover%d%d" % (i, j), W(PACK_LEN - 0.05, cx, cn), W(PACK_LEN + 0.02, cx, cn), CAN_R - 0.03, "dark", parent, sides=16)
    # Çerçeve: dört köşe kirişi, kuşaklar, uç çerçeveleri
    for x in (-PACK_W, PACK_W):
        for n in (0.0, PACK_D):
            ppart("PackRail%d%d" % (int(x > 0), int(n > 0)), (x - 0.06 * (1 if x > 0 else -1), x), (0.0, PACK_LEN), (n - 0.06, n + 0.06),
                  "canister", parent)
    for k in range(5):
        u = 0.25 + k * (PACK_LEN - 0.50) / 4
        for n in (0.0, PACK_D):
            ppart("PackBand%d%d" % (k, int(n > 0)), (-PACK_W, PACK_W), (u - 0.07, u + 0.07), (n - 0.05, n + 0.05), "canister", parent)
        for x in (-PACK_W, PACK_W):
            ppart("PackBandSide%d%d" % (k, int(x > 0)), (x - 0.05, x + 0.05), (u - 0.07, u + 0.07), (0.0, PACK_D), "canister", parent)
    ppart("PackFrameTop", (-PACK_W - 0.05, PACK_W + 0.05), (PACK_LEN - 0.20, PACK_LEN), (-0.05, 0.05), "canister", parent)
    ppart("PackFrameTopB", (-PACK_W - 0.05, PACK_W + 0.05), (PACK_LEN - 0.20, PACK_LEN), (PACK_D - 0.05, PACK_D + 0.05), "canister", parent)
    ppart("PackBase", (-PACK_W - 0.05, PACK_W + 0.05), (0.0, 0.20), (-0.05, PACK_D + 0.05), "canister", parent)
    ppart("PackBox", (-PACK_W - 0.25, -PACK_W), (0.6, 1.6), (0.25, 1.05), "canister", parent)
    for side in (-1, 1):
        ppart("PackLug%d" % side, (side * RAM_X - 0.12, side * RAM_X + 0.12), (RAM_AT - 0.20, RAM_AT + 0.20), (-0.18, 0.0), "dark", parent)


def build_rams(parent):
    """İki kaldırma pistonu: kasadan paketin ön yüzüne. Kovan ("RamL/R", ekseni "RamAxisL/R" dipte) ayrı parçadır;
    mil paketin parçasıdır ("PackRamRod"): paket devrilince mil onunla kopar, kovan kasaya yatar."""
    for side, tag in ((-1, "L"), (1, "R")):
        base = P(side * RAM_X, RAM_BASE.y, RAM_BASE.z)
        tip = W(RAM_AT, side * RAM_X, -0.10)
        mid = base.lerp(tip, 0.70)
        marker("RamAxis" + tag, base, parent)
        cylinder("Ram%sSleeve" % tag, base, mid, 0.12, "paint", parent, sides=12)
        cylinder("PackRamRod" + tag, mid, tip, 0.075, "metal", parent, sides=12)


def launcher_vehicle():
    kk.OFFSET = Vector()
    root = empty("Thaad")
    marker("ThaadOrigin", P(0, 0, 0.0), root)
    build_truck(root)
    build_pack(root)
    build_rams(root)
    sm.build_jacks(root, L_JACKS, 1.45)


# --- AN/TPY-2 radarı ------------------------------------------------------------------------------

def build_trailer(parent, z0, z1, deck, axles, wheel_r, front_legs=True):
    box("HullDeck", P(-1.25, deck - 0.18, z0), P(1.25, deck, z1), "paint", parent)
    for side, tag in ((-1, "L"), (1, "R")):
        xbox("HullDeckEdge" + tag, side, 1.15, 1.27, deck - 0.40, deck, z0, z1, "paint", parent)
        box("HullTrLamp" + tag, P(side * 1.05 - 0.12, deck - 0.35, z1), P(side * 1.05 + 0.12, deck - 0.25, z1 + 0.03), "glass", parent)
    for i, z in enumerate(axles):
        cylinder("HullTrAxle%d" % i, P(-1.0, wheel_r, z), P(1.0, wheel_r, z), 0.09, "dark", parent, sides=10)
        for side, tag in ((-1, "L"), (1, "R")):
            wheel("Wheel%s%d" % (tag, i), parent, P(side * 1.02, wheel_r, z), wheel_r, 0.40, hub_mat="paint")
            xbox("HullMudguard%s%d" % (tag, i), side, 0.80, 1.28, wheel_r * 2 + 0.05, wheel_r * 2 + 0.12, z - 0.65, z + 0.65, "paint", parent)
    # Çeki demiri
    solid("HullDrawbar", [P(x, y, z) for x in (-0.08, 0.08) for y in (deck - 0.55, deck - 0.40) for z in (z0 - 1.40, z0)], "dark", parent)
    for side in (-1, 1):
        cylinder("HullDrawArm%d" % side, P(0, deck - 0.48, z0 - 1.30), P(side * 1.0, deck - 0.48, z0 + 0.05), 0.05, "dark", parent, sides=8)
    if front_legs:
        for side in (-1, 1):
            cylinder("HullLandingLeg%d" % side, P(side * 0.85, deck - 0.20, z0 + 0.40), P(side * 0.85, 0.08, z0 + 0.40), 0.07, "dark", parent, sides=8)
            box("HullLandingPad%d" % side, P(side * 0.85 - 0.18, 0.0, z0 + 0.22), P(side * 0.85 + 0.18, 0.08, z0 + 0.58), "dark", parent)


def build_radar(parent):
    build_trailer(parent, TR_Z[0], TR_Z[1], TR_Y, TR_AXLES, TR_WHEEL_R, front_legs=False)
    # Cihaz kabini (antenin arkasında), soğutma panjurları, kapılar
    shelter = box("HullShelter", P(-1.22, TR_Y, -2.75), P(1.22, 3.55, 4.95), "paint", parent)
    tree = surface_tree(shelter)
    for side, tag in ((-1, "L"), (1, "R")):
        mapping = sm.side_mapping(tree, side)
        tris = []
        for z in (-1.0, 0.9, 2.8):
            tris += rect_tris(z, z + 0.015, TR_Y + 0.15, 3.40, 1, 6)
        decal("HullShelterSeam" + tag, tris, mapping, 0, "seam", parent)
        tris = []
        for k in range(7):
            y = 2.10 + k * 0.15
            tris += rect_tris(3.20, 4.70, y, y + 0.05, 4, 1)
        decal("HullShelterLouver" + tag, tris, mapping, 0, "grille", parent)
    sm.ladder("HullShelterLadder", P(1.32, 0.20, 4.40), P(1.32, 3.50, 4.40), 0.40, 8, parent)
    # Anten taşıyıcısı
    box("HullArrayMount", P(-1.40, TR_Y, -4.45), P(1.40, HINGE.y + 0.05, -2.70), "paint", parent)
    hinge = P(*HINGE)
    marker("AntennaHinge", hinge, parent)
    up = Vector((0.0, math.cos(ARRAY_TILT), math.sin(ARRAY_TILT)))
    back = Vector((0.0, -math.sin(ARRAY_TILT), math.cos(ARRAY_TILT)))
    w, h, t = ARRAY

    def A(x, v, n):
        return hinge + Vector((x, 0, 0)) + up * v + back * n

    def apart(name, xs, vs, ns, mat):
        return solid(name, [A(x, v, n) for x in xs for v in vs for n in ns], mat, parent)

    face = apart("AntennaFace", (-w / 2, w / 2), (0.0, h), (-t / 2, t / 2), "paint")
    apart("AntennaRimTop", (-w / 2 - 0.05, w / 2 + 0.05), (h, h + 0.12), (-t / 2 - 0.05, t / 2 + 0.05), "paint")
    apart("AntennaBack", (-w / 2 + 0.25, w / 2 - 0.25), (0.20, h - 0.30), (t / 2, t / 2 + 0.55), "paint")
    # Ön yüzde büyük yuvarlak açıklık ve küçük yardımcı açıklıklar
    center = A(0.0, h * 0.58, -t / 2)
    cylinder("AntennaAperture", center, center - back * 0.05, 1.45, "aperture", parent, sides=32)
    small = A(0.95, h * 0.17, -t / 2)
    cylinder("AntennaApertureB", small, small - back * 0.05, 0.38, "aperture", parent, sides=16)
    for k in range(3):
        c = A(-1.35 + k * 0.42, h * 0.15, -t / 2)
        cylinder("AntennaIff%d" % k, c, c - back * 0.04, 0.15, "aperture", parent, sides=8)
    tree = surface_tree(face)
    front = projector(tree, A(0, 0, -3.0), (1, 0, 0), tuple(up), tuple(back), lift=0.004)
    decal("AntennaSeam", rect_tris(-w / 2 + 0.10, w / 2 - 0.10, h * 0.30, h * 0.30 + 0.02, 6, 1), front, 0, "seam", parent)
    sm.build_jacks(parent, R_JACKS, 1.42, "Leg")


def radar_vehicle():
    kk.OFFSET = Vector((RADAR_X, 0, 0))
    root = empty("ThaadRadar")
    marker("ThaadRadarOrigin", P(0, 0, 0.30), root)
    build_radar(root)
    kk.OFFSET = Vector()


# --- Güç ünitesi ----------------------------------------------------------------------------------

def power_vehicle():
    kk.OFFSET = Vector((POWER_X, 0, 0))
    root = empty("ThaadPower")
    marker("ThaadPowerOrigin", P(0, 0, 0.0), root)
    build_trailer(root, -2.40, 2.40, 1.10, (0.45, 1.45), 0.48)
    gen = box("HullGenerator", P(-1.15, 1.10, -2.25), P(1.15, 3.00, 2.25), "paint", root)
    tree = surface_tree(gen)
    for side, tag in ((-1, "L"), (1, "R")):
        mapping = sm.side_mapping(tree, side)
        decal("HullGenGrille" + tag, rect_tris(-1.90, -0.40, 1.50, 2.70, 6, 4), mapping, 0, "grille", root)
        decal("HullGenDoor" + tag, rect_tris(0.20, 0.215, 1.30, 2.85, 1, 4)
              + rect_tris(1.90, 1.915, 1.30, 2.85, 1, 4), mapping, 0, "seam", root)
    cylinder("HullGenExhaust", P(0.70, 3.00, 1.50), P(0.70, 3.45, 1.50), 0.09, "dark", root, sides=10)
    box("HullGenHatch", P(-0.80, 3.00, -1.80), P(0.20, 3.12, -0.60), "paint", root)
    kk.OFFSET = Vector()


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    launcher_vehicle()
    radar_vehicle()
    power_vehicle()
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("THAAD parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


if __name__ == "__main__":
    main()
