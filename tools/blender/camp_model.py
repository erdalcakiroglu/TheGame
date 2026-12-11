"""Yer hedeflerinin çevresindeki kamp binalarını (kışla, yatakhane; 2.0 YER-5) kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/camp_model.py -- assets/models/ground/camp.glb

Ölçüler metredir, koordinatlar Godot düzenindedir; zemin y = 0, kapı +z yüzündedir. Taban ölçüleri yerleşim
kuralıyla aynıdır (camp_layout.gd › FOOTPRINT): kışla 16 x 5,6 m, yatakhane 13 x 6 m. İki bina AO pişirmesinde
birbirini gölgelemesin diye ayrı yerlerde kurulur; her birinin "<Ad>Origin" işaretçisi kendi ortasıdır.

- Kışla ("Barracks"): tek katlı briket bina, sıvalı duvar, koyu kaide, saçaklı beşik çatı (oluklu sac, mahya
  başlığı), alınlıkta havalandırma panjuru, iki yüzde pencereler (çerçeve, denizlik, demir parmaklık), ortada
  kapı (saçak, basamaklar, lamba), yağmur oluğu ve inişleri, duvar tipi klimalar, sayaç kutusu, havalandırma bacası.
- Yatakhane ("Dormitory"): iki katlı betonarme bina, kat hizasında beton kuşak, sıvalı duvar, pencereler, giriş
  kapısı ve saçağı, düz çatıda parapet, su deposu, klima üniteleri, çatı kapağı, anten; yağmur inişleri; yan
  duvarda dış merdiven yok (iç merdiven), arka yüzde ikinci kapı.
Binalar yıkılmaz (yalnız görüntü); bütün parçalar sabittir.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402
from structure_kit import solid, box, cbox, slab, prism_z, bar  # noqa: E402

from mathutils import Vector  # noqa: E402

COLORS = {
    "plaster": (0.6, 0.57, 0.5, 1.0),
    "stucco": (0.66, 0.62, 0.53, 1.0),
    "concrete": (0.56, 0.55, 0.52, 1.0),
    "roof": (0.42, 0.45, 0.43, 1.0),
    "steel": (0.32, 0.34, 0.33, 1.0),
    "door": (0.27, 0.31, 0.2, 1.0),
    "glass": (0.1, 0.13, 0.15, 1.0),
    "frame": (0.2, 0.21, 0.22, 1.0),
    "white": (0.8, 0.8, 0.78, 1.0),
    "tank": (0.7, 0.71, 0.66, 1.0),
    "dark": (0.06, 0.06, 0.06, 1.0),
    "lamp": (0.85, 0.85, 0.8, 1.0),
}
model_kit.COLORS.update(COLORS)
model_kit.AO_DISTANCE = 1.5

DORM_X = 40.0   # yatakhane AO için yana


def window(name, cx, cy, z, w, h, sgn, root, bars=False):
    """Duvara gömülü pencere: koyu cam, çerçeve, orta kayıt, beton denizlik; isteğe bağlı demir parmaklık.
    z: duvar yüzü, sgn: yüzün baktığı yön (+1 / -1)."""
    cbox(name + "Glass", (cx, cy, z + sgn * 0.005), (w, h, 0.04), "glass", root)
    for k, dx in enumerate((-w / 2, w / 2)):
        cbox("%sJamb%d" % (name, k), (cx + dx, cy, z + sgn * 0.03), (0.08, h + 0.08, 0.06), "frame", root)
    for k, dy in enumerate((-h / 2, h / 2)):
        cbox("%sHead%d" % (name, k), (cx, cy + dy, z + sgn * 0.03), (w + 0.08, 0.08, 0.06), "frame", root)
    cbox(name + "Mullion", (cx, cy, z + sgn * 0.03), (0.05, h, 0.05), "frame", root)
    cbox(name + "Sill", (cx, cy - h / 2 - 0.08, z + sgn * 0.09), (w + 0.25, 0.07, 0.2), "concrete", root)
    if bars:
        for k in range(4):
            x = cx - w / 2 + w * (k + 0.5) / 4
            bar("%sBar%d" % (name, k), (x, cy - h / 2, z + sgn * 0.07), (x, cy + h / 2, z + sgn * 0.07), 0.012, "steel", root)


def door(name, cx, z, w, h, sgn, root):
    cbox(name + "Leaf", (cx, h / 2 + 0.25, z + sgn * 0.01), (w, h, 0.05), "door", root)
    for k, dx in enumerate((-w / 2, w / 2)):
        cbox("%sJamb%d" % (name, k), (cx + dx, h / 2 + 0.25, z + sgn * 0.035), (0.09, h + 0.09, 0.07), "frame", root)
    cbox(name + "Head", (cx, h + 0.29, z + sgn * 0.035), (w + 0.18, 0.09, 0.07), "frame", root)
    cbox(name + "Handle", (cx + w * 0.35, 1.25, z + sgn * 0.06), (0.12, 0.04, 0.04), "steel", root)


def downpipe(name, x, z, top, root):
    tube(name, [((x, top, z), 0.05), ((x, 0.35, z), 0.05), ((x, 0.12, z + math.copysign(0.25, z)), 0.05)], "steel", root, sides=8)


def ac_unit(name, centre, sgn, root):
    """Duvar tipi klima dış ünitesi ve askısı (sgn: duvarın baktığı yön, z)."""
    c = Vector(centre)
    cbox(name + "Box", c + Vector((0, 0, sgn * 0.17)), (0.8, 0.55, 0.3), "white", root)
    cylinder(name + "Fan", c + Vector((-0.1, 0, sgn * 0.32)), c + Vector((-0.1, 0, sgn * 0.33)), 0.2, "dark", root, sides=14)
    for dx in (-0.3, 0.3):
        bar("%sBracket%d" % (name, int(dx * 10)), c + Vector((dx, -0.3, 0)), c + Vector((dx, -0.3, sgn * 0.35)), 0.02, "steel", root)


# --- Kışla -------------------------------------------------------------------------------------------------------------

B_LEN, B_DEP = 16.0, 5.6
B_EAVE, B_RIDGE = 3.0, 4.6
B_OVER = 0.45


def build_barracks(root):
    hx, hz = B_LEN / 2, B_DEP / 2
    box("BarracksPlinth", (-hx - 0.05, 0.0, -hz - 0.05), (hx + 0.05, 0.45, hz + 0.05), "concrete", root)
    box("BarracksWall", (-hx, 0.45, -hz), (hx, B_EAVE, hz), "plaster", root)
    solid("BarracksGable", [(x, B_EAVE - 0.01, s * hz) for x in (-hx, hx) for s in (-1, 1)] + [(x, B_RIDGE - 0.15, 0) for x in (-hx, hx)], "plaster", root)
    # Çatı: iki eğik oluklu sac yüz, saçak payı, mahya başlığı, alın tahtaları
    slope = math.atan2(B_RIDGE - B_EAVE, hz)
    drop = math.tan(slope) * B_OVER
    for sgn in (-1, 1):
        a = (-hx - B_OVER, B_EAVE - drop, sgn * (hz + B_OVER))
        b = (hx + B_OVER, B_EAVE - drop, sgn * (hz + B_OVER))
        c = (-hx - B_OVER, B_RIDGE, 0.0)
        slab("BarracksRoof%d" % (sgn + 1), a, b, c, 0.06, "roof", root)
        # Yağmur oluğu ve inişleri
        cylinder("BarracksGutter%d" % (sgn + 1), (-hx - B_OVER, B_EAVE - drop - 0.06, sgn * (hz + B_OVER + 0.05)),
                 (hx + B_OVER, B_EAVE - drop - 0.06, sgn * (hz + B_OVER + 0.05)), 0.07, "steel", root, sides=8)
        for x in (-hx + 0.3, hx - 0.3):
            downpipe("BarracksDownpipe%d_%d" % (int(x), sgn + 1), x, sgn * (hz + 0.08), B_EAVE - drop - 0.1, root)
    cylinder("BarracksRidge", (-hx - B_OVER, B_RIDGE + 0.04, 0), (hx + B_OVER, B_RIDGE + 0.04, 0), 0.12, "roof", root, sides=8)
    for x in (-hx - 0.02, hx + 0.02):   # alınlıkta havalandırma panjuru
        cbox("BarracksVent%d" % int(x), (x, B_EAVE + 0.55, 0), (0.05, 0.5, 0.9), "frame", root)
        for k in range(4):
            cbox("BarracksLouvre%d_%d" % (int(x), k), (x + math.copysign(0.03, x), B_EAVE + 0.35 + k * 0.13, 0), (0.04, 0.03, 0.85), "steel", root)
    # Pencereler: ön yüzde kapının iki yanında üçer, arka yüzde altı
    for k, x in enumerate((-6.4, -4.2, -2.0, 2.0, 4.2, 6.4)):
        window("BarracksWinF%d" % k, x, 1.85, hz, 1.1, 1.0, 1, root, bars=True)
        window("BarracksWinB%d" % k, x, 1.85, -hz, 1.1, 1.0, -1, root, bars=True)
    for x in (-hx, hx):   # yan duvarlarda birer küçük pencere
        sgn = 1 if x > 0 else -1
        cbox("BarracksWinS%dGlass" % int(x), (x + sgn * 0.005, 1.9, -0.8), (0.04, 0.8, 0.8), "glass", root)
        cbox("BarracksWinS%dSill" % int(x), (x + sgn * 0.09, 1.45, -0.8), (0.2, 0.07, 1.0), "concrete", root)
    # Kapı: saçak, basamaklar, lamba; yanında sayaç kutusu ve klimalar
    door("BarracksDoor", 0.0, hz, 1.2, 2.1, 1, root)
    box("BarracksStep", (-1.1, 0.0, hz), (1.1, 0.3, hz + 1.0), "concrete", root)
    box("BarracksStep2", (-0.9, 0.0, hz + 1.0), (0.9, 0.15, hz + 1.35), "concrete", root)
    slab("BarracksCanopy", (-1.2, 2.75, hz), (1.2, 2.75, hz), (-1.2, 2.6, hz + 1.2), 0.08, "concrete", root)
    for sgn in (-1, 1):
        bar("BarracksCanopyStay%d" % (sgn + 1), (sgn * 1.1, 2.3, hz), (sgn * 1.1, 2.62, hz + 1.1), 0.02, "steel", root)
    cbox("BarracksLamp", (0.0, 2.45, hz + 0.08), (0.25, 0.15, 0.15), "lamp", root)
    cbox("BarracksMeter", (1.5, 1.5, hz + 0.08), (0.45, 0.6, 0.15), "steel", root)
    for k, x in enumerate((-5.3, 5.3)):
        ac_unit("BarracksAc%d" % k, (x, 2.55, -hz), -1, root)
    # Çatıda havalandırma bacaları
    for k, x in enumerate((-4.5, 3.5)):
        z = -1.4
        y = B_EAVE + (B_RIDGE - B_EAVE) * (1 - abs(z) / hz)
        cylinder("BarracksStack%d" % k, (x, y - 0.3, z), (x, y + 0.7, z), 0.12, "steel", root, sides=10)
        cylinder("BarracksStackCap%d" % k, (x, y + 0.75, z), (x, y + 0.82, z), 0.2, "steel", root, sides=10)
    marker("BarracksOrigin", (0, 0, 0), root)


# --- Yatakhane ---------------------------------------------------------------------------------------------------------

D_LEN, D_DEP = 13.0, 6.0
D_FLOOR, D_TOP = 3.0, 6.0


def build_dormitory(root):
    X = DORM_X
    hx, hz = D_LEN / 2, D_DEP / 2
    box("DormitoryPlinth", (X - hx - 0.05, 0.0, -hz - 0.05), (X + hx + 0.05, 0.4, hz + 0.05), "concrete", root)
    box("DormitoryWall", (X - hx, 0.4, -hz), (X + hx, D_TOP, hz), "stucco", root)
    box("DormitoryBand", (X - hx - 0.05, D_FLOOR - 0.15, -hz - 0.05), (X + hx + 0.05, D_FLOOR + 0.15, hz + 0.05), "concrete", root)
    # Çatı: parapet, kapak, su deposu, klimalar, anten
    box("DormitoryParapet", (X - hx - 0.05, D_TOP, -hz - 0.05), (X + hx + 0.05, D_TOP + 0.6, hz + 0.05), "concrete", root)
    box("DormitoryRoof", (X - hx + 0.2, D_TOP + 0.05, -hz + 0.2), (X + hx - 0.2, D_TOP + 0.1, hz - 0.2), "dark", root)
    box("DormitoryHatch", (X + 3.0, D_TOP + 0.1, -1.2), (X + 4.2, D_TOP + 0.8, 0.0), "concrete", root)
    tank = Vector((X - 4.0, D_TOP + 0.1, -1.2))
    for dx in (-0.5, 0.5):
        for dz in (-0.5, 0.5):
            bar("DormitoryTankLeg%d%d" % (int(dx * 10), int(dz * 10)), tank + Vector((dx, 0, dz)), tank + Vector((dx, 0.6, dz)), 0.04, "steel", root)
    cylinder("DormitoryTank", tank + Vector((0, 0.6, 0)), tank + Vector((0, 1.9, 0)), 0.7, "tank", root, sides=18)
    cylinder("DormitoryTankLid", tank + Vector((0, 1.9, 0)), tank + Vector((0, 2.0, 0)), 0.3, "tank", root, sides=12)
    for k, x in enumerate((X + 0.5, X + 2.0)):
        cbox("DormitoryRoofAc%d" % k, (x, D_TOP + 0.45, 1.3), (1.0, 0.7, 0.8), "white", root)
        cylinder("DormitoryRoofFan%d" % k, (x, D_TOP + 0.81, 1.3), (x, D_TOP + 0.82, 1.3), 0.3, "dark", root, sides=14)
    bar("DormitoryMast", (X - 5.5, D_TOP + 0.6, 2.4), (X - 5.5, D_TOP + 3.6, 2.4), 0.03, "steel", root)
    bar("DormitoryYagi", (X - 5.5, D_TOP + 3.2, 2.0), (X - 5.5, D_TOP + 3.2, 2.9), 0.02, "steel", root)
    # Pencereler: iki katta beşer (ön yüzde altta ortası kapı), arkada beşer; yanlarda birer
    for row, y in enumerate((1.75, 4.6)):
        for i in range(5):
            x = X - 5.0 + i * 2.5
            if not (row == 0 and i == 2):
                window("DormitoryWinF%d%d" % (row, i), x, y, hz, 1.2, 1.1, 1, root, bars=row == 0)
            if not (row == 0 and i == 4):
                window("DormitoryWinB%d%d" % (row, i), x, y, -hz, 1.2, 1.1, -1, root, bars=row == 0)
        for sgn in (-1, 1):
            x = X + sgn * hx
            cbox("DormitoryWinS%d%dGlass" % (row, sgn + 1), (x + sgn * 0.005, y, 0.0), (0.04, 1.1, 1.0), "glass", root)
            cbox("DormitoryWinS%d%dSill" % (row, sgn + 1), (x + sgn * 0.09, y - 0.63, 0.0), (0.2, 0.07, 1.2), "concrete", root)
    door("DormitoryDoor", X, hz, 1.4, 2.2, 1, root)
    door("DormitoryDoorB", X + 5.0, -hz, 1.0, 2.1, -1, root)
    box("DormitoryStep", (X - 1.3, 0.0, hz), (X + 1.3, 0.35, hz + 1.1), "concrete", root)
    box("DormitoryCanopy", (X - 1.5, 2.75, hz), (X + 1.5, 2.88, hz + 1.3), "concrete", root)
    cbox("DormitoryLamp", (X, 2.6, hz + 0.08), (0.25, 0.15, 0.15), "lamp", root)
    for k, (x, sgn) in enumerate(((X - 3.75, 1), (X + 3.75, 1), (X - 1.25, -1), (X + 1.25, -1))):
        ac_unit("DormitoryAc%d" % k, (x, D_FLOOR + 1.0, sgn * hz), sgn, root)
    for sgn in (-1, 1):
        for x in (X - hx + 0.25, X + hx - 0.25):
            downpipe("DormitoryDownpipe%d_%d" % (int(x), sgn + 1), x, sgn * (hz + 0.08), D_TOP + 0.3, root)
    marker("DormitoryOrigin", (X, 0, 0), root)


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    barracks = empty("Barracks")
    build_barracks(barracks)
    dormitory = empty("Dormitory")
    build_dormitory(dormitory)
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("CAMP parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


main()
