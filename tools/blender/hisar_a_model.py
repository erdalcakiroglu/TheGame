"""ASELSAN HİSAR A alçak irtifa hava savunma füze sistemi görünüm modelini kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/hisar_a_model.py -- assets/models/ground/hisar_a.glb

Kaynak: üretici broşürü (tek araçta radar, E/O sensör grubu, 4 atışa hazır dik atışlı füze, 7,62 mm uzaktan
komutalı silah, paletli araç) ve kullanıcının topladığı fotoğraflar (yalnızca ölçü ve biçim; oyuna resim ya da logo
eklenmez). Broşürde boyut yoktur; ölçüler fotoğraf oranlarından ve KORKUT ile aynı ACV-30 tipi şasiden kestirildi.
Koordinatlar Godot düzenindedir (x sağ, y yukarı, burun -z, metre); palet altı y = 0. Parçaların dönüşümü birimdir.
Malzeme adları oyunda kendi malzemeleriyle değiştirilir (scripts/view3d/target_models.gd).

Araç ("Hisar"): KORKUT'un paletli şasisi (palet, tekerler: korkut_model.py); önü eğik, ön güvertede sürücü ve
komutan kapakları, motor ızgarası ve uzaktan komutalı silah ("Rws*"); arka yarıda yükseltilmiş elektronik bölmesi.
Arka köşelerde dik duran iki fırlatıcı ("LauncherL*", "LauncherR*"): her birinde yan yana iki kanister, dört kuşak,
iç yüzde dayanak ve kaldırma pistonu. Ortada A-çerçeve direk ("Mast*"): kolonun üstünde dönen dikdörtgen arama radarı
("Radar*"), altında öne bakan elektro-optik kutu ("Sensor*": termal ve gündüz kamerası, lazer mesafe ölçer).
Dönme noktaları işaretçidir: "MastFoot", "RadarAxis", "SensorAxis", "RwsAxis", "LauncherAxisL/R", "Spin<teker>".
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402
import korkut_model as kk  # noqa: E402  (şasi: palet, tekerler, yardımcılar)

import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

model_kit.COLORS.update({
    "paint": (0.27, 0.30, 0.19, 1.0),    # zeytin yeşili (lekeler oyunda boyanır)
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

DECK = 1.80               # ön güverte
SHELTER_TOP = 2.30        # elektronik bölmesinin tavanı
SHELTER_FRONT = 0.10      # bölmenin ön yüzü (altta), üstte SHELTER_FRONT + 0.30
HULL_HALF = kk.HULL_HALF
HULL_FRONT = kk.HULL_FRONT
HULL_REAR = kk.HULL_REAR
FENDER = kk.FENDER

LAUNCHER_X = 1.02         # fırlatıcı ortası
LAUNCHER_W = 0.90         # iki kanister yan yana
LAUNCHER_Z = (2.62, 3.22)
LAUNCHER_Y = (1.05, 4.35)
MAST = Vector((0.0, SHELTER_TOP, 2.05))   # direk ayağı
COLUMN_TOP = 4.55
RADAR_TILT = -10.0        # panel üstü geriye yatık (derece)


def build_hull(parent):
    upper = [Vector((HULL_HALF, FENDER, HULL_REAR)), Vector((HULL_HALF, DECK - 0.08, HULL_REAR)),
             Vector((HULL_HALF - 0.07, DECK, HULL_REAR)), Vector((HULL_HALF - 0.07, DECK, -1.0)),
             Vector((HULL_HALF, DECK - 0.08, -1.0)), Vector((HULL_HALF - 0.03, 1.22, HULL_FRONT + 0.10)),
             Vector((HULL_HALF - 0.03, 1.02, HULL_FRONT)), Vector((HULL_HALF, FENDER, HULL_FRONT + 0.20))]
    solid("HullUpper", [P(*p) for p in mirrored(upper)], "paint", parent)
    lower = [Vector((kk.LOWER_HALF, 0.42, -2.30)), Vector((kk.LOWER_HALF, 0.42, 2.55)), Vector((kk.LOWER_HALF, 0.62, 2.85)),
             Vector((kk.LOWER_HALF, FENDER + 0.02, 2.88)), Vector((kk.LOWER_HALF, FENDER + 0.02, -2.75)),
             Vector((kk.LOWER_HALF, 0.62, -2.68))]
    solid("HullLower", [P(*p) for p in mirrored(lower)], "paint", parent)
    # Elektronik bölmesi: ön yüzü eğik, yan üst kenarları pahlı
    shelter = [Vector((HULL_HALF, DECK - 0.05, SHELTER_FRONT)), Vector((HULL_HALF, DECK - 0.05, HULL_REAR)),
               Vector((HULL_HALF, SHELTER_TOP - 0.12, HULL_REAR)), Vector((HULL_HALF - 0.10, SHELTER_TOP, HULL_REAR)),
               Vector((HULL_HALF - 0.10, SHELTER_TOP, SHELTER_FRONT + 0.30)),
               Vector((HULL_HALF, SHELTER_TOP - 0.12, SHELTER_FRONT + 0.26))]
    shelter_obj = solid("HullShelter", [P(*p) for p in mirrored(shelter)], "paint", parent)
    # Ön köşelerde far kutuları (KORKUT ile aynı şasi)
    for side, tag in ((-1, "L"), (1, "R")):
        x0, x1 = side * 0.82, side * 1.42
        pts = []
        for x in (x0, x1):
            pts += [P(x, 1.06, -2.93), P(x, 1.32, -2.97), P(x, 1.66, -2.30), P(x, 1.42, -2.22)]
        solid("HullLampBox" + tag, pts, "paint", parent)
        box("HullLamp" + tag, P(side * 1.12 - 0.13, 1.17, -2.99), P(side * 1.12 + 0.13, 1.30, -2.93), "glass", parent)
        box("HullTow" + tag, P(side * 0.6 - 0.08, 0.78, -2.86), P(side * 0.6 + 0.08, 0.90, -2.72), "dark", parent)
    # Sürücü (sol ön) ve komutan kapakları, gözetleme blokları
    box("HullHatch", P(-1.05, DECK - 0.02, -1.05), P(-0.45, DECK + 0.10, -0.45), "paint", parent)
    for k in range(3):
        box("HullPeriscope%d" % k, P(-1.02 + k * 0.2, DECK + 0.02, -1.10), P(-0.88 + k * 0.2, DECK + 0.08, -1.04), "glass", parent)
    cylinder("HullCupola", P(-0.75, DECK - 0.02, -0.05), P(-0.75, DECK + 0.10, -0.05), 0.30, "paint", parent, sides=20)
    cylinder("HullCupolaLid", P(-0.75, DECK + 0.10, -0.05), P(-0.75, DECK + 0.14, -0.05), 0.24, "paint", parent, sides=20)
    # Motor ızgarası (sağ ön) ve çubukları, ön kapak
    box("HullGrille", P(0.15, DECK - 0.01, -1.98), P(1.25, DECK + 0.03, -1.30), "grille", parent)
    for k in range(8):
        z = -1.94 + k * 0.085
        box("HullSlat%d" % k, P(0.18, DECK + 0.03, z), P(1.22, DECK + 0.06, z + 0.03), "paint", parent)
    box("HullFrontHatch", P(-0.25, 1.25, -2.66), P(0.25, 1.52, -2.40), "paint", parent)
    # Ayna kolları ve aynalar
    for side, tag in ((-1, "L"), (1, "R")):
        foot = P(side * 1.36, DECK - 0.35, -2.05)
        tube("HullMirrorArm" + tag, [(foot, 0.022), (foot + Vector((side * 0.10, 0.45, -0.05)), 0.022),
                                     (foot + Vector((side * 0.08, 0.62, -0.10)), 0.022)], "dark", parent, sides=6)
        c = foot + Vector((side * 0.08, 0.72, -0.12))
        box("HullMirror" + tag, c + Vector((-0.11, -0.15, -0.02)), c + Vector((0.11, 0.15, 0.03)), "dark", parent)
    # Telsiz antenleri: sol önde ve bölmenin sağ önünde
    for tag, foot, height in (("L", P(-1.30, DECK, -1.55), 2.2), ("R", P(1.25, SHELTER_TOP, 0.55), 2.4)):
        cylinder("HullAntennaBase" + tag, foot, foot + Vector((0, 0.14, 0)), 0.05, "dark", parent, sides=10)
        cylinder("HullAntenna" + tag, foot, foot + Vector((0, height, 0)), 0.012, "dark", parent, sides=6)
    # Bölme yanlarında kapak ve ek yerleri (koyu ince şeritler)
    tree = surface_tree(shelter_obj)
    for side, tag in ((-1, "L"), (1, "R")):
        mapping = projector(tree, P(side * 2.2, 0, 0), (0, 0, 1), (0, 1, 0), (-side, 0, 0), lift=0.003)
        tris = []
        for z in (0.95, 1.85):
            tris += rect_tris(z - 0.007, z + 0.007, DECK, SHELTER_TOP - 0.14, 1, 6)
        tris += rect_tris(1.05, 1.75, DECK + 0.08, DECK + 0.094, 8, 1)
        tris += rect_tris(1.05, 1.75, SHELTER_TOP - 0.22, SHELTER_TOP - 0.206, 8, 1)
        decal("HullShelterSeams" + tag, tris, mapping, 0, "seam", parent)


def build_launcher(side, tag, parent):
    """Dik duran fırlatıcı: yan yana iki kanister, dört kuşak, üstte kapaklar, iç yüzde dayanak ve piston."""
    x0, x1 = sorted((side * (LAUNCHER_X - LAUNCHER_W / 2), side * (LAUNCHER_X + LAUNCHER_W / 2)))
    z0, z1 = LAUNCHER_Z
    y0, y1 = LAUNCHER_Y
    name = "Launcher" + tag
    marker("LauncherAxis" + tag, P(side * LAUNCHER_X, SHELTER_TOP, z0), parent)
    box(name + "Pod", P(x0, y0, z0), P(x1, y1, z1), "paint", parent)
    # Kanister ayrımı (ortada) ve kuşaklar: dört yüzde ince çıkıntılar
    mid = side * LAUNCHER_X
    for face, z in (("F", z0 - 0.012), ("B", z1 + 0.012)):
        lo, hi = (z, z0) if face == "F" else (z1, z)
        box(name + "Split" + face, P(mid - 0.012, y0 + 0.02, lo), P(mid + 0.012, y1 - 0.02, hi), "seam", parent)
    for k, y in enumerate((1.85, 2.65, 3.45)):
        box(name + "Band%d" % k, P(x0 - 0.015, y - 0.035, z0 - 0.015), P(x1 + 0.015, y + 0.035, z1 + 0.015), "paint", parent)
    for k, cx in enumerate((mid - side * 0.225, mid + side * 0.225)):
        box(name + "Cap%d" % k, P(cx - 0.19, y1, z0 + 0.05), P(cx + 0.19, y1 + 0.035, z1 - 0.05), "paint", parent)
        box(name + "Latch%d" % k, P(cx - 0.04, y1 + 0.035, (z0 + z1) / 2 - 0.05), P(cx + 0.04, y1 + 0.09, (z0 + z1) / 2 + 0.05),
            "dark", parent)
    # Dayanak: bölme tavanından fırlatıcının ön yüzüne çıkan üçgen levha çifti ve kaldırma pistonu
    inner = side * (LAUNCHER_X - LAUNCHER_W / 2 + 0.12)
    outer = side * (LAUNCHER_X + LAUNCHER_W / 2 - 0.12)
    for k, x in enumerate((inner, outer)):
        solid(name + "Bracket%d" % k, [P(x - 0.04, SHELTER_TOP, z0 - 0.75), P(x + 0.04, SHELTER_TOP, z0 - 0.75),
                                       P(x - 0.04, SHELTER_TOP, z0), P(x + 0.04, SHELTER_TOP, z0),
                                       P(x - 0.04, 3.30, z0), P(x + 0.04, 3.30, z0)], "paint", parent)
    cylinder(name + "Ram", P(mid, SHELTER_TOP + 0.05, z0 - 0.62), P(mid, 3.25, z0 - 0.04), 0.06, "metal", parent, sides=12)
    cylinder(name + "RamSleeve", P(mid, SHELTER_TOP + 0.05, z0 - 0.62), P(mid, 2.85, z0 - 0.30), 0.09, "paint", parent, sides=12)


def build_mast(parent):
    """A-çerçeve direk, kolon, elektro-optik kutu ve dönen arama radarı."""
    marker("MastFoot", MAST, parent)
    for side, tag in ((-1, "L"), (1, "R")):
        solid("MastLeg" + tag, [MAST + Vector((side * x, y, z)) for x, y, z in
                                ((0.40, 0.0, -0.40), (0.52, 0.0, -0.40), (0.40, 0.0, 0.40), (0.52, 0.0, 0.40),
                                 (0.10, 1.25, -0.12), (0.20, 1.25, -0.12), (0.10, 1.25, 0.12), (0.20, 1.25, 0.12))],
              "paint", parent)
        box("MastShoe" + tag, MAST + Vector((side * 0.46 - 0.10, -0.02, -0.48)), MAST + Vector((side * 0.46 + 0.10, 0.08, 0.48)),
            "paint", parent)
    cylinder("MastRam", MAST + Vector((0, 0.05, 0.35)), MAST + Vector((0, 1.15, 0.05)), 0.07, "metal", parent, sides=12)
    box("MastHead", MAST + Vector((-0.24, 1.15, -0.22)), MAST + Vector((0.24, 1.40, 0.22)), "paint", parent)
    cylinder("MastColumn", MAST + Vector((0, 1.30, 0)), P(MAST.x, COLUMN_TOP, MAST.z), 0.15, "paint", parent, sides=16)
    cylinder("MastCollar", P(MAST.x, 3.85, MAST.z), P(MAST.x, 3.95, MAST.z), 0.21, "paint", parent, sides=16)
    # Elektro-optik sensör: kolonun önünde, kendi ekseninde döner (oyunda uçağa bakar)
    axis = P(MAST.x, 4.28, MAST.z)
    marker("SensorAxis", axis, parent)
    box("SensorArm", axis + Vector((-0.10, -0.08, -0.32)), axis + Vector((0.10, 0.08, 0.0)), "paint", parent)
    box("SensorBox", axis + Vector((-0.32, -0.21, -0.66)), axis + Vector((0.30, 0.21, -0.30)), "paint", parent)
    box("SensorHood", axis + Vector((-0.34, 0.21, -0.70)), axis + Vector((0.32, 0.25, -0.30)), "paint", parent)
    for k, (dx, dy, r) in enumerate(((-0.14, 0.02, 0.10), (0.11, 0.06, 0.07), (0.11, -0.11, 0.04))):
        c = axis + Vector((dx, dy, -0.66))
        cylinder("SensorLens%d" % k, c, c + Vector((0, 0, -0.025)), r, "glass", parent, sides=16)
    # Arama radarı: döner tabla, kaide, geriye yatık dikdörtgen panel ve arkasında elektronik kutusu
    axis = P(MAST.x, COLUMN_TOP, MAST.z)
    marker("RadarAxis", axis, parent)
    cylinder("RadarTurntable", axis, axis + Vector((0, 0.16, 0)), 0.26, "metal", parent, sides=20)
    box("RadarPedestal", axis + Vector((-0.22, 0.16, -0.20)), axis + Vector((0.22, 0.48, 0.20)), "paint", parent)
    tilt = Matrix.Rotation(math.radians(RADAR_TILT), 3, "X")
    centre = axis + Vector((0, 0.95, -0.05))

    def panel(name, xs, ys, zs, mat):
        return solid(name, [centre + tilt @ Vector((x, y, z)) for x in xs for y in ys for z in zs], mat, parent)

    panel("RadarPanel", (-0.85, 0.85), (-0.45, 0.45), (-0.14, 0.14), "paint")
    panel("RadarFace", (-0.79, 0.79), (-0.40, 0.40), (-0.155, -0.14), "grille")
    panel("RadarBack", (-0.50, 0.50), (-0.30, 0.30), (0.14, 0.34), "paint")
    # Üst kapak: öne doğru incelen kama (fotoğraftaki pahlı üst)
    solid("RadarTop", [centre + tilt @ Vector((x, y, z)) for x in (-0.80, 0.80)
                       for y, z in ((0.45, -0.12), (0.45, 0.14), (0.58, 0.06))], "paint", parent)


def build_rws(parent):
    """Ön güvertede 7,62 mm uzaktan komutalı silah: döner kaide, gövde, namlu ve nişangâh."""
    axis = P(0.55, DECK, -0.55)
    marker("RwsAxis", axis, parent)
    cylinder("RwsBase", axis, axis + Vector((0, 0.12, 0)), 0.22, "paint", parent, sides=16)
    box("RwsBody", axis + Vector((-0.18, 0.12, -0.20)), axis + Vector((0.18, 0.42, 0.25)), "paint", parent)
    box("RwsSight", axis + Vector((-0.30, 0.20, -0.16)), axis + Vector((-0.18, 0.36, 0.06)), "paint", parent)
    box("RwsSightGlass", axis + Vector((-0.29, 0.23, -0.165)), axis + Vector((-0.19, 0.33, -0.155)), "glass", parent)
    cylinder("RwsBarrel", axis + Vector((0.04, 0.30, -0.20)), axis + Vector((0.04, 0.30, -0.80)), 0.022, "dark", parent, sides=8)
    box("RwsAmmo", axis + Vector((0.18, 0.16, -0.10)), axis + Vector((0.32, 0.34, 0.15)), "paint", parent)


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    kk.OFFSET = Vector()
    root = empty("Hisar")
    marker("HisarOrigin", P(0, 0, 0), root)
    build_hull(root)
    kk.build_running_gear("", root)
    for side, tag in ((-1, "L"), (1, "R")):
        build_launcher(side, tag, root)
    build_mast(root)
    build_rws(root)
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("HISAR parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


if __name__ == "__main__":
    main()
