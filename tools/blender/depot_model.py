"""Askeri lojistik deposu (sabit yer hedefi "depot", 2.0 YER-3) görünüm modelini kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/depot_model.py -- assets/models/ground/depot.glb

Ölçüler metredir ve oyundaki beton zemine sığar (görsel boyut 36 → zemin ~28,8 x 24,5 m; zeminin üstü y = PAD).
Koordinatlar Godot düzenindedir (x sağ, y yukarı). Gerçek depolardaki gibi:
- çelik çerçeveli, oluklu sac kaplı, beşik çatılı ambar (beton subasman, sarmal kepenk, personel kapısı, pencere
  bandı, çatı mahyasında havalandırmalar, oluk ve iniş boruları, yükleme rampası);
- üstü toprakla örtülü mühimmat sığınağı ("iglo": beton ön duvar ve kanat duvarları, çift kanatlı çelik kapı,
  tümsekte havalandırma bacası);
- set duvarıyla çevrili iki dikey yakıt tankı (konik çatı, merdiven, korkuluk, boru hattı) ve pompa odası;
- 20 ft konteynerler (biri üstte), paletli mühimmat sandıkları ve brandalı yığınlar, aydınlatma direği.

Gruplar (oyunda hasar sırası, target_models.gd › _depot): Crate (1), TankA, Roof, IglooDoor (2), TankB, Cont,
ContTop, Mast (3), Hall, Headwall, Pump (4). Grup dışındaki parçalar (toprak tümsek, set duvarı) sabittir.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402
from structure_kit import solid, box, cbox, slab, prism_x, prism_z, mound_x, ladder  # noqa: E402

from mathutils import Vector  # noqa: E402

PAD = 0.32   # beton zeminin üstü (oyunda 0,8 birim)

# Ambar: x0..x1 boyunca mahya, z0..z1 genişlik; saçak ve mahya yüksekliği (zeminden).
HALL = (-13.6, 2.4, -11.2, -3.2)
PLINTH = 0.45
EAVE = 4.8
RIDGE = 6.2
SHUTTER_X = -5.0       # sarmal kepenk (güney yüzü, z1)
SHUTTER = (4.2, 4.0)   # genişlik, yükseklik

# İglo: arka uç x, ön duvar x, eksen z; tümsek kesitleri (x, yarı genişlik, yükseklik).
IGLOO_Z = 6.6
HEADWALL_X = -3.0
MOUND = [(-14.25, 3.0, 0.35), (-13.5, 4.3, 3.3), (-12.7, 4.9, 4.4), (-4.0, 4.9, 4.4), (-3.2, 4.7, 4.1)]

# Yakıt sahası: set duvarı (x0, x1, z0, z1), tank merkezleri, yarıçap, gövde boyu.
BUND = (3.6, 13.9, -11.6, -3.6)
TANKS = [("TankA", (6.3, -7.6)), ("TankB", (11.2, -7.6))]
TANK_R = 2.0
TANK_H = 4.8

CONTAINER = (6.06, 2.59, 2.44)   # ISO 20 ft: boy, yükseklik, en

COLORS = {
    "concrete": (0.56, 0.55, 0.52, 1.0),
    "sheet_x": (0.58, 0.6, 0.56, 1.0),     # duvar sacı (oluklar dik, x boyunca sıralı)
    "sheet_z": (0.58, 0.6, 0.56, 1.0),
    "roof": (0.42, 0.45, 0.43, 1.0),       # çatı sacı (oluklar eğim boyunca)
    "shutter": (0.62, 0.63, 0.6, 1.0),     # sarmal kepenk (oluklar yatay)
    "steel": (0.32, 0.34, 0.33, 1.0),
    "door": (0.27, 0.31, 0.2, 1.0),        # zeytin yeşili boyalı çelik kapı
    "glass": (0.1, 0.13, 0.15, 1.0),
    "tank": (0.7, 0.71, 0.66, 1.0),
    "cont_olive": (0.29, 0.33, 0.21, 1.0),
    "cont_sand": (0.6, 0.52, 0.36, 1.0),
    "crate": (0.3, 0.34, 0.2, 1.0),
    "wood": (0.5, 0.4, 0.27, 1.0),
    "tarp": (0.36, 0.37, 0.27, 1.0),
    "earth": (0.36, 0.38, 0.24, 1.0),
    "dark": (0.06, 0.06, 0.06, 1.0),
    "lamp": (0.85, 0.85, 0.8, 1.0),
    "red": (0.6, 0.1, 0.08, 1.0),
}
model_kit.COLORS.update(COLORS)
model_kit.AO_DISTANCE = 2.5


def build_hall(root):
    x0, x1, z0, z1 = HALL
    zm = (z0 + z1) / 2
    base, eave, ridge = PAD + PLINTH, PAD + EAVE, PAD + RIDGE
    box("HallPlinth", (x0 - 0.05, PAD - 0.2, z0 - 0.05), (x1 + 0.05, base, z1 + 0.05), "concrete", root)
    t = 0.15
    box("HallWallN", (x0, base, z0), (x1, eave, z0 + t), "sheet_x", root)
    box("HallWallS", (x0, base, z1 - t), (x1, eave, z1), "sheet_x", root)
    for name, x, d in (("HallGableW", x0, t), ("HallGableE", x1 - t, t)):
        prism_x(name, x, x + d, [(z0, base), (z1, base), (z1, eave), (zm, ridge), (z0, eave)], "sheet_z", root)
    # Köşe ve kapı dikmeleri (çelik çerçeve dışarıdan görünür)
    for x in (x0, x1):
        for z in (z0, z1):
            cbox("HallCorner%d%d" % (int(x), int(z)), (x, (base + eave) / 2, z), (0.22, eave - base, 0.22), "steel", root)
    # Sarmal kepenk, kasası ve üstündeki rulo kutusu
    w, h = SHUTTER
    box("HallShutter", (SHUTTER_X - w / 2, base - PLINTH + 0.02, z1), (SHUTTER_X + w / 2, PAD + h, z1 + 0.06), "shutter", root)
    for s in (-1, 1):
        cbox("HallShutterJamb%d" % (s + 1), (SHUTTER_X + s * (w / 2 + 0.1), PAD + h / 2, z1 + 0.06), (0.2, h, 0.16), "steel", root)
    cbox("HallShutterBox", (SHUTTER_X, PAD + h + 0.3, z1 + 0.18), (w + 0.4, 0.6, 0.4), "steel", root)
    # Personel kapısı, saçak altında pencere bandı
    cbox("HallDoor", (0.6, PAD + 1.05, z1 + 0.03), (1.0, 2.1, 0.06), "door", root)
    cbox("HallDoorHood", (0.6, PAD + 2.35, z1 + 0.35), (1.5, 0.08, 0.7), "steel", root)
    for z, sign, name in ((z0, -1, "N"), (z1, 1, "S")):
        for i, x in enumerate((-11.6, -8.6, -1.6) if name == "S" else (-11.6, -8.6, -5.6, -2.6, 0.4)):
            cbox("HallWindow%s%d" % (name, i), (x, eave - 1.0, z + sign * 0.02), (1.8, 0.7, 0.06), "glass", root)
    cbox("HallWindowE", (x1 + 0.02, eave - 1.0, zm), (0.06, 0.7, 2.4), "glass", root)
    # Yükleme rampası (sabit)
    box("RampApron", (SHUTTER_X - 2.6, PAD - 0.1, z1), (SHUTTER_X + 2.6, PAD + 0.12, z1 + 2.2), "concrete", root)
    for s in (-1, 1):
        cbox("HallBollard%d" % (s + 1), (SHUTTER_X + s * 2.4, PAD + 0.55, z1 + 0.45), (0.25, 1.1, 0.25), "red", root)
    marker("HallAxis", ((x0 + x1) / 2, PAD, zm), root)


def build_roof(root):
    x0, x1, z0, z1 = HALL
    zm = (z0 + z1) / 2
    eave, ridge = PAD + EAVE, PAD + RIDGE
    over, gable = 0.35, 0.3
    drop = over * (ridge - eave) / (zm - z0)
    for name, z in (("RoofN", z0 - over), ("RoofS", z1 + over)):
        slab(name, (x0 - gable, eave - drop, z), (x1 + gable, eave - drop, z), (x0 - gable, ridge, zm), 0.12, "roof", root)
    cbox("RoofRidge", ((x0 + x1) / 2, ridge + 0.1, zm), (x1 - x0 + 2 * gable, 0.14, 0.5), "steel", root)
    for i, x in enumerate((-10.6, -5.6, -0.6)):   # mahya havalandırmaları
        cbox("RoofVent%d" % i, (x, ridge + 0.45, zm), (1.4, 0.55, 1.0), "steel", root)
        cbox("RoofVentCap%d" % i, (x, ridge + 0.78, zm), (1.7, 0.1, 1.3), "steel", root)
    for name, z, s in (("N", z0 - over, -1), ("S", z1 + over, 1)):
        cbox("RoofGutter" + name, ((x0 + x1) / 2, eave - drop - 0.08, z + s * 0.06), (x1 - x0 + 2 * gable, 0.16, 0.16), "steel", root)
        for x in (x0 + 0.3, x1 - 0.3):
            # İniş borusu duvarla birlikte durur (çatı grubunda olsa çatının kırılma çizgisini yere indirirdi)
            cbox("HallDownpipe%s%d" % (name, int(x)), (x, (PAD + eave) / 2, z - s * 0.2), (0.1, eave - PAD, 0.1), "steel", root)
    marker("RoofAxis", ((x0 + x1) / 2, eave, zm), root)


def build_igloo(root):
    mound_x("MoundEarth", MOUND, IGLOO_Z, PAD - 0.05, "earth", root)
    cylinder("MoundVent", (-9.0, PAD + 4.3, IGLOO_Z), (-9.0, PAD + 5.4, IGLOO_Z), 0.18, "steel", root, sides=12)
    cylinder("MoundVentCap", (-9.0, PAD + 5.4, IGLOO_Z), (-9.0, PAD + 5.55, IGLOO_Z), 0.32, "steel", root, sides=12)
    # Ön duvar: tümseğin önünde kalın beton, iki yanda öne açılan ve alçalan kanat duvarları
    x = HEADWALL_X
    box("HeadwallFace", (x, PAD - 0.2, IGLOO_Z - 4.2), (x + 0.5, PAD + 4.8, IGLOO_Z + 4.2), "concrete", root)
    cbox("HeadwallCap", (x + 0.25, PAD + 4.85, IGLOO_Z), (0.8, 0.12, 8.6), "concrete", root)
    for s in (-1, 1):
        z = IGLOO_Z + s * 4.2
        solid("HeadwallWing%d" % (s + 1), [(x, PAD - 0.2, z), (x + 0.4, PAD - 0.2, z), (x, PAD + 4.8, z), (x + 0.4, PAD + 4.8, z),
                                           (x + 1.9, PAD - 0.2, z + s * 1.2), (x + 2.3, PAD - 0.2, z + s * 1.2),
                                           (x + 1.9, PAD + 0.9, z + s * 1.2), (x + 2.3, PAD + 0.9, z + s * 1.2)], "concrete", root)
    # Kapı kasası (ön duvarın parçası) ve çift kanatlı çelik kapı
    cbox("HeadwallFrame", (x + 0.53, PAD + 1.65, IGLOO_Z), (0.08, 3.3, 3.7), "steel", root)
    for s in (-1, 1):
        cbox("IglooDoor%d" % (s + 1), (x + 0.6, PAD + 1.5, IGLOO_Z + s * 0.79), (0.1, 3.0, 1.56), "door", root)
        cbox("IglooDoorBar%d" % (s + 1), (x + 0.67, PAD + 1.5, IGLOO_Z + s * 0.15), (0.06, 2.6, 0.08), "steel", root)
    cbox("HeadwallLamp", (x + 0.7, PAD + 3.6, IGLOO_Z), (0.25, 0.18, 0.45), "lamp", root)
    marker("HeadwallAxis", (x + 0.25, PAD, IGLOO_Z), root)
    marker("IglooDoorAxis", (x + 0.6, PAD, IGLOO_Z), root)


def build_fuel(root):
    bx0, bx1, bz0, bz1 = BUND
    t, h = 0.25, 1.0
    box("BundFloor", (bx0, PAD - 0.1, bz0), (bx1, PAD + 0.05, bz1), "concrete", root)
    box("BundN", (bx0, PAD - 0.2, bz0), (bx1, PAD + h, bz0 + t), "concrete", root)
    box("BundS", (bx0, PAD - 0.2, bz1 - t), (bx1, PAD + h, bz1), "concrete", root)
    box("BundW", (bx0, PAD - 0.2, bz0), (bx0 + t, PAD + h, bz1), "concrete", root)
    box("BundE", (bx1 - t, PAD - 0.2, bz0), (bx1, PAD + h, bz1), "concrete", root)
    for prefix, (cx, cz) in TANKS:
        c = Vector((cx, 0, cz))
        cylinder("BundPlinth" + prefix, c + Vector((0, PAD, 0)), c + Vector((0, PAD + 0.25, 0)), TANK_R + 0.2, "concrete", root, sides=32)
        top = PAD + 0.25 + TANK_H
        cylinder(prefix + "Shell", c + Vector((0, PAD + 0.25, 0)), c + Vector((0, top, 0)), TANK_R, "tank", root, sides=40)
        tube(prefix + "Roof", [(c + Vector((0, top - 0.02, 0)), TANK_R + 0.04), (c + Vector((0, top + 0.55, 0)), 0.3)], "tank", root, sides=40)
        cylinder(prefix + "Hatch", c + Vector((0, top + 0.5, 0)), c + Vector((0, top + 0.72, 0)), 0.32, "steel", root, sides=16)
        for k in range(2):   # gövde kuşakları (kaynak dikişi)
            y = PAD + 0.25 + TANK_H * (k + 1) / 3
            torus(prefix + "Seam%d" % k, c + Vector((0, y, 0)), (0, 1, 0), TANK_R + 0.005, 0.02, "steel", root, sides=40, tube_sides=6)
        torus(prefix + "Rail", c + Vector((0, top + 1.0, 0)), (0, 1, 0), TANK_R - 0.1, 0.03, "steel", root, sides=40, tube_sides=6)
        for k in range(8):
            a = 2 * math.pi * k / 8
            p = c + Vector((math.cos(a) * (TANK_R - 0.1), 0, math.sin(a) * (TANK_R - 0.1)))
            cylinder(prefix + "Post%d" % k, p + Vector((0, top + 0.05, 0)), p + Vector((0, top + 1.0, 0)), 0.025, "steel", root, sides=6)
        ladder(prefix + "Ladder", c + Vector((0, PAD + 0.3, TANK_R + 0.25)), c + Vector((0, top + 1.0, TANK_R + 0.25)), 0.5, 0.35,
               "steel", root, normal=(0, 0, 1))
        for k in range(5):   # kafes
            y = PAD + 2.4 + k * (top - PAD - 1.6) / 5
            torus(prefix + "Cage%d" % k, c + Vector((0, y, TANK_R + 0.45)), (0, 1, 0), 0.38, 0.02, "steel", root, sides=16, tube_sides=4)
        # Boru: tank dibinden (merdivenin yanından) pompa odasına; vana set duvarının içinde
        dx = 0.8 if cx < 8.8 else -0.8
        out = math.sqrt(TANK_R ** 2 - dx ** 2) - 0.05
        tube(prefix + "Pipe", [(c + Vector((dx, PAD + 0.6, out)), 0.09), (Vector((cx + dx, PAD + 0.6, -3.2)), 0.09),
                               (Vector((8.8 - dx * 0.4, PAD + 0.6, -3.2)), 0.09)], "steel", root, sides=10)
        cylinder(prefix + "Valve", Vector((cx + dx - 0.18, PAD + 0.6, -4.6)), Vector((cx + dx + 0.18, PAD + 0.6, -4.6)), 0.15,
                 "red", root, sides=12)
        marker(prefix + "Axis", (cx, PAD, cz), root)
    # Pompa odası: set duvarının dışında küçük beton blok, sac çatı
    box("PumpBlock", (7.6, PAD - 0.2, -3.3), (10.0, PAD + 2.5, -1.0), "concrete", root)
    slab("PumpRoof", (7.4, PAD + 2.55, -3.5), (10.2, PAD + 2.55, -3.5), (7.4, PAD + 2.85, -0.8), 0.08, "roof", root)
    cbox("PumpDoor", (8.8, PAD + 1.0, -0.98), (0.9, 2.0, 0.06), "door", root)
    marker("PumpAxis", (8.8, PAD, -2.15), root)


def container(name, centre, colour, root, yaw=0.0):
    L, H, W = CONTAINER
    c = Vector(centre)
    cbox(name, c + Vector((0, H / 2, 0)), (L, H, W), colour, root, yaw)
    # Kapı ucunda dört kilit kolu ve köşe dökümleri
    cs, sn = math.cos(yaw), math.sin(yaw)
    for k, dz in enumerate((-0.85, -0.3, 0.3, 0.85)):
        p = c + Vector(((L / 2 + 0.02) * cs + dz * sn, H / 2, -(L / 2 + 0.02) * sn + dz * cs))
        cbox("%sBar%d" % (name, k), p, (0.04, H - 0.3, 0.04), "steel", root, yaw)
    for dx in (-L / 2, L / 2):
        for dy in (0.08, H - 0.08):
            for dz in (-W / 2, W / 2):
                p = c + Vector((dx * cs + dz * sn, dy, -dx * sn + dz * cs))
                cbox("%sCorner%d%d%d" % (name, int(dx > 0), int(dy > 1), int(dz > 0)), p, (0.18, 0.14, 0.18), "steel", root, yaw)


def build_containers(root):
    container("Cont1", (7.4, PAD, 3.6), "cont_olive", root)
    container("Cont2", (7.6, PAD, 6.6), "cont_sand", root, 0.03)
    container("ContTop", (7.2, PAD + CONTAINER[1], 3.7), "cont_sand", root, -0.05)
    marker("ContAxis", (7.5, PAD, 5.1), root)
    marker("ContTopAxis", (7.2, PAD + CONTAINER[1], 3.7), root)


def pallet_stack(name, centre, layers, covered, root, yaw=0.0):
    c = Vector(centre)
    cbox(name + "Pallet", c + Vector((0, 0.07, 0)), (1.2, 0.14, 1.0), "wood", root, yaw)
    if covered:
        cbox(name + "Tarp", c + Vector((0, 0.14 + layers * 0.45 / 2 + 0.03, 0)), (1.26, layers * 0.45 + 0.06, 1.06), "tarp", root, yaw)
        return
    cs, sn = math.cos(yaw), math.sin(yaw)
    for k in range(layers):
        for j, dz in enumerate((-0.25, 0.25)):
            p = c + Vector((dz * sn, 0.14 + 0.225 + k * 0.45, dz * cs))
            cbox("%sBox%d%d" % (name, k, j), p, (1.15, 0.42, 0.46), "crate", root, yaw)


def build_crates(root):
    spots = [((3.4, 9.4), 3, False, 0.0), ((4.9, 9.5), 2, False, 0.05), ((3.5, 10.9), 3, True, 0.0), ((5.0, 10.9), 2, False, -0.04),
             ((10.6, 9.3), 3, True, 0.02), ((12.1, 9.3), 2, False, 0.0), ((10.6, 10.8), 2, False, 0.0), ((12.2, 10.8), 3, True, 0.03),
             ((-8.6, -1.6), 2, False, 0.0), ((-7.1, -1.6), 1, True, 0.1)]
    for i, ((x, z), layers, covered, yaw) in enumerate(spots):
        pallet_stack("Crate%d" % i, (x, PAD, z), layers, covered, root, yaw)
    marker("CrateAxis", (6.0, PAD, 8.0), root)


def build_mast(root):
    foot = Vector((13.6, PAD, -1.4))
    cylinder("MastBase", foot - Vector((0, 0.2, 0)), foot + Vector((0, 0.3, 0)), 0.35, "concrete", root, sides=12)
    tube("MastPole", [(foot, 0.14), (foot + Vector((0, 9.0, 0)), 0.08)], "steel", root, sides=10)
    cbox("MastArm", foot + Vector((0, 9.0, 0)), (1.6, 0.1, 0.12), "steel", root)
    for s in (-1, 1):
        cbox("MastLamp%d" % (s + 1), foot + Vector((s * 0.6, 8.85, -0.12)), (0.5, 0.3, 0.2), "lamp", root)
    marker("MastAxis", foot, root)


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    root = empty("Depot")
    marker("DepotOrigin", (0, 0, 0), root)
    build_hall(root)
    build_roof(root)
    build_igloo(root)
    build_fuel(root)
    build_containers(root)
    build_crates(root)
    build_mast(root)
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("DEPOT parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


main()
