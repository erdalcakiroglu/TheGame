"""Valkyrie görünüm modelini kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/valkyrie_model.py -- assets/models/aircraft/valkyrie.glb

Ölçüler (docs/TEKNIK_BILGILER.md › Valkyrie): boy 9,1 m, kanat açıklığı 8,2 m, tek turbofan; yükseklik kaynaklarda
yok (model ~1,7 m). Biçim yayımlanmış fotoğraflardan (yalnız ölçü ve biçim için; oyuna resim eklenmez).
Koordinatlar Godot düzenindedir (x sağ, y yukarı, burun -z); karın altı y = -GROUND. Parçaların dönüşümü birimdir,
UV metredir. Malzeme adları oyunda kendi malzemeleriyle değiştirilir (scripts/view3d/aircraft/valkyrie.gd). Jet izi
oyunda koddan eklenir; modelde yeri işaretlidir.

Uçak: gizlilik için düz yüzlü gövde; yan duvarlar keskin bir kenar çizgisinden (chine) yukarı ve içe yatar, karın
düz. Sivri, aşağı bakan burun. Sırtta, kanadın önünde tek yamuk hava girişi; arkasında kambur kuyruğa doğru gövdeye
karışır. Kenar çizgisi hizasında ok açılı orta kanat (hücum kenarı ~30°), dışa yatık geniş V kuyruk (dümenli).
Lüle gövde sonunda; altında karından uzanan düz bir raf onu aşağıdan gizler. İniş takımı yoktur (rampadan kalkar,
paraşütle iner: KURALLAR §70); mühimmat iç yuvadadır (kanat altı istasyon yok). Karında yuva kapağı, sırtta
paraşüt kapağı çizgisi.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402

from mathutils import Vector  # noqa: E402

GROUND = 0.44   # gövde merkezinden düz karın altına (takım yok; valkyrie.gd MODEL_GROUND ile aynı)

# Gövde kesitleri: z, kenar çizgisi yarı genişliği, kenar y, sırt omzu yarı genişliği, omuz y, karın y, karın yarı
# genişliği. Kesit yedi köşeli: kenar → omuz (yan duvar) → sırt tepesi → karşı omuz → kenar → karın köşeleri.
FUSELAGE = [
    (-4.55, 0.015, -0.10, 0.005, -0.090, -0.110, 0.008),
    (-4.20, 0.17, -0.13, 0.06, -0.01, -0.18, 0.10),
    (-3.60, 0.35, -0.18, 0.13, 0.10, -0.27, 0.24),
    (-2.80, 0.49, -0.23, 0.20, 0.19, -0.35, 0.35),
    (-1.80, 0.58, -0.26, 0.25, 0.25, -0.41, 0.42),
    (-0.60, 0.63, -0.27, 0.28, 0.28, -0.44, 0.46),
    (0.80, 0.64, -0.27, 0.28, 0.28, -0.44, 0.47),
    (2.20, 0.59, -0.25, 0.26, 0.26, -0.42, 0.44),
    (3.30, 0.51, -0.22, 0.21, 0.21, -0.38, 0.38),
    (4.00, 0.44, -0.20, 0.16, 0.15, -0.33, 0.33),
    (4.22, 0.42, -0.19, 0.15, 0.13, -0.31, 0.31),
]
CROWN = 0.03     # sırt tepesinin omuz hizasından yüksekliği
EDGE_POINTS = 6  # kesit kenarı başına nokta

# Sırt hava girişi kamburu: z, taban yarı genişliği, üst yarı genişlik, gövde sırtından yükseklik. Ağız ilk kesitte,
# üst dudak MOUTH_RAKE kadar öne çıkar.
INTAKE = [(-1.50, 0.25, 0.15, 0.17), (-1.00, 0.27, 0.15, 0.17), (0.00, 0.28, 0.14, 0.14), (1.00, 0.27, 0.11, 0.09),
          (1.80, 0.24, 0.06, 0.03), (2.30, 0.20, 0.02, 0.0)]
MOUTH_RAKE = 0.15

# Kanat yarısı: x, hücum kenarı z, veter, veter çizgisi y, kalınlık (veterin payı). Kök gövdenin içindedir.
WING = [
    (0.40, -0.10, 2.40, -0.20, 0.055),
    (0.64, 0.05, 2.25, -0.20, 0.055),
    (2.20, 0.95, 1.30, -0.21, 0.050),
    (4.10, 2.05, 0.55, -0.22, 0.045),
]
AILERON_SPAN = (2.50, 3.80)
AILERON_CUT = (0.74, 0.76)

# V kuyruk: kök x, y; dikeyden dışa yatma (derece). Kesitler eğik düzlemde: s (kökten uzaklık), hücum kenarı z,
# veter, kalınlık (m). Dümen (ruddervator) dış kısımda.
FIN_ROOT = (0.20, 0.12)
FIN_CANT = 40.0
FIN = [(-0.10, 2.45, 1.90, 0.075), (0.00, 2.55, 1.80, 0.07), (0.80, 3.40, 1.10, 0.05), (1.50, 4.10, 0.50, 0.035)]
RUDDERVATOR_SPAN = (0.10, 1.25)
RUDDERVATOR_CUT = (0.68, 0.70)

# Lüle: merkez y; z, dış yarıçap. İç koyu disk z'si ve yarıçapı. Oyun jet izini NozzleEnd noktasına koyar.
NOZZLE_Y = -0.07
NOZZLE = [(4.10, 0.19), (4.24, 0.175), (4.30, 0.17)]
NOZZLE_INNER = (4.26, 0.14)
# Lülenin altındaki raf: z, üst y, yarı genişlik (kalınlık SHELF_THICK).
SHELF = [(3.80, -0.30, 0.36), (4.22, -0.275, 0.31), (4.45, -0.262, 0.27), (4.58, -0.256, 0.22)]
SHELF_THICK = 0.035

# İşaretler (firma yazısı ve logosu konmaz).
FLAG = (0.88, 0.10, 0.17)              # iki V kuyruğun dış yüzü: kökten uzaklık, hücum kenarından geri, yükseklik
WING_ROUNDEL = (-2.95, 1.72, 0.24)     # yalnız sol kanadın üstü: x, z, yarıçap (düşük görünürlüklü beyaz)
NOSE_ROUNDEL = (-3.05, -0.02, 0.12)    # burnun iki yanı: z, y, yarıçap
BAY = (-0.90, 1.30, 0.30)              # karında iç yuva kapağı çizgisi: z başı, z sonu, yarı genişlik
CHUTE = (2.40, 3.25, 0.11)             # sırtta paraşüt kapağı çizgisi: z başı, z sonu, yarı genişlik
LINE = 0.016                           # kapak çizgisi genişliği
SEAM = 0.022                           # kumanda yüzeyi ek yeri genişliği

COLORS = {
    "skin": (0.46, 0.49, 0.52, 1.0),
    "skin_dark": (0.36, 0.38, 0.41, 1.0),
    "dark": (0.04, 0.04, 0.05, 1.0),
    "nozzle": (0.10, 0.10, 0.11, 1.0),
    "metal": (0.55, 0.56, 0.58, 1.0),
    "glass": (0.03, 0.06, 0.08, 1.0),
    "red": (0.72, 0.06, 0.07, 1.0),
    "white": (0.93, 0.93, 0.92, 1.0),
}
model_kit.COLORS.update(COLORS)
model_kit.AO_DISTANCE = 0.6


def body_rows():
    return smooth_rows(FUSELAGE, 6)


def fuselage_at(z):
    """Gövdenin z'deki (kenar yarı genişliği, kenar y, omuz yarı genişliği, omuz y, karın y, karın yarı genişliği)."""
    rows = body_rows()
    for a, b in zip(rows, rows[1:]):
        if a[0] <= z <= b[0]:
            t = (z - a[0]) / (b[0] - a[0])
            return tuple(a[i] + (b[i] - a[i]) * t for i in range(1, 7))
    return rows[0][1:7] if z < rows[0][0] else rows[-1][1:7]


def crown(tw):
    return min(CROWN, tw * 0.2)


def hull_ring(z, cw, cy, tw, top, bottom, bw):
    """Düz yüzlü kesit; sıra +x kenarından yukarı, sola, aşağı (superellipse_ring ile aynı yön)."""
    corners = [(cw, cy), (tw, top), (0.0, top + crown(tw)), (-tw, top), (-cw, cy), (-bw, bottom), (bw, bottom)]
    ring = []
    for i, a in enumerate(corners):
        b = corners[(i + 1) % len(corners)]
        for k in range(EDGE_POINTS):
            t = k / EDGE_POINTS
            ring.append(Vector((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, z)))
    return ring


def top_y(z):
    """Sırt tepesinin (hava girişi kamburu dahil) z'deki yüksekliği."""
    tw, top = fuselage_at(z)[2:4]
    y = top + crown(tw)
    for a, b in zip(INTAKE, INTAKE[1:]):
        if a[0] <= z <= b[0]:
            t = (z - a[0]) / (b[0] - a[0])
            y = top + a[3] + (b[3] - a[3]) * t
    return y


def build_fuselage():
    loft("Fuselage", [hull_ring(*row) for row in body_rows()], "skin", sharp_deg=30.0)
    # Sırt hava girişi: yamuk kambur, ağzı öne eğik (üst dudak önde), içi koyu.
    rings = []
    for k, (z, base, upper, height) in enumerate(smooth_rows(INTAKE, 4)):
        tw, top = fuselage_at(z)[2:4]
        base = min(base, tw)
        shift = MOUTH_RAKE if k == 0 else 0.0
        rings.append([Vector((base, top - 0.02, z)), Vector((upper, top + height, z - shift)),
                      Vector((-upper, top + height, z - shift)), Vector((-base, top - 0.02, z))])
    loft("Intake", rings, "skin", caps=(False, True), sharp_deg=30.0)
    mouth = [[p + Vector((0, 0, d)) for p in rings[0]] for d in (0.08, 0.10)]
    loft("IntakeMouth", mouth, "dark", sharp_deg=30.0)
    # Burun altında elektro-optik pencere, karında anten
    bottom = fuselage_at(-3.40)[4]
    loft("SensorWindow", [[Vector((x, bottom + 0.012, z)) for x, z in ((-0.08, -3.62), (0.08, -3.62), (0.10, -3.22), (-0.10, -3.22))],
                          [Vector((x, bottom - 0.004, z)) for x, z in ((-0.07, -3.60), (0.07, -3.60), (0.09, -3.24), (-0.09, -3.24))]],
         "glass", sharp_deg=30.0)
    bottom = fuselage_at(-2.0)[4]
    loft("BellyAntenna", [airfoil(Vector((0, bottom + 0.02, -2.0)), Vector((0, 0, 0.16)), Vector((1, 0, 0)), 0.08, 0.08, 16),
                          airfoil(Vector((0, bottom - 0.11, -1.94)), Vector((0, 0, 0.08)), Vector((1, 0, 0)), 0.08, 0.08, 16)],
         "dark")
    # Lüle ve altındaki raf
    tube("Nozzle", [((0, NOZZLE_Y, z), r) for z, r in NOZZLE], "nozzle", sides=40)
    z, r = NOZZLE_INNER
    cylinder("NozzleInner", (0, NOZZLE_Y, z), (0, NOZZLE_Y, z + 0.02), r, "dark", sides=40)
    marker("NozzleEnd", (0.0, NOZZLE_Y, NOZZLE[-1][0]))
    shelf = []
    for z, y, hw in smooth_rows(SHELF, 3):
        shelf.append([Vector((hw, y, z)), Vector((-hw, y, z)), Vector((-hw + 0.02, y - SHELF_THICK, z)),
                      Vector((hw - 0.02, y - SHELF_THICK, z))])
    loft("Shelf", shelf, "skin", sharp_deg=30.0)


def lifting_rings(rows, side, x0=0.0, x1=1.0):
    return [airfoil(Vector((side * x, y, le)), Vector((0, 0, chord)), Vector((0, 1, 0)), thick, thick, 40, x0=x0, x1=x1)
            for x, le, chord, y, thick in rows]


def nearest(rows, value):
    return min(range(len(rows)), key=lambda i: abs(rows[i][0] - value))


def wing_at(x):
    """Kanadın x'teki (hücum kenarı z, veter, veter çizgisi y)."""
    for a, b in zip(WING, WING[1:]):
        if a[0] <= x <= b[0]:
            t = (x - a[0]) / (b[0] - a[0])
            return tuple(a[i] + (b[i] - a[i]) * t for i in (1, 2, 3))
    return WING[-1][1:4]


def build_wings():
    rows = smooth_rows(WING, 4)
    a0, a1 = nearest(rows, AILERON_SPAN[0]), nearest(rows, AILERON_SPAN[1])
    for side, tag in ((-1, "L"), (1, "R")):
        loft("WingRoot" + tag, lifting_rings(rows[:a0 + 1], side), "skin", sharp_deg=50.0)
        loft("WingOuter" + tag, lifting_rings(rows[a0:a1 + 1], side, 0.0, AILERON_CUT[0]), "skin", sharp_deg=50.0)
        loft("Aileron" + tag, lifting_rings(rows[a0:a1 + 1], side, AILERON_CUT[1], 1.0), "skin", sharp_deg=50.0)
        loft("WingTip" + tag, lifting_rings(rows[a1:], side), "skin", sharp_deg=50.0)
        for name, row in (("HingeA", rows[a0]), ("HingeB", rows[a1])):
            x, le, chord, y = row[:4]
            marker("Aileron" + tag + name, (side * x, y, le + chord * AILERON_CUT[1]))
        x, le, chord, y = WING[-1][:4]
        marker("Strobe" + tag, (side * (x + 0.02), y, le + chord * 0.55))


def fin_frame(side):
    """V kuyruk düzlemi: kök noktası, açıklık yönü (dışa yatık), düzlemin dış normali."""
    c = math.radians(FIN_CANT)
    base = Vector((side * FIN_ROOT[0], FIN_ROOT[1], 0.0))
    up = Vector((side * math.sin(c), math.cos(c), 0.0))
    normal = Vector((up.y, -up.x, 0.0)) * side
    return base, up, normal


def fin_rings(frame, part, x0=0.0, x1=1.0, n=32):
    base, up, normal = frame
    return [airfoil(base + up * s + Vector((0, 0, le)), Vector((0, 0, chord)), normal,
                    thick / chord / 2, thick / chord / 2, n, x0=x0, x1=x1) for s, le, chord, thick in part]


def build_tail():
    rows = smooth_rows(FIN, 4)
    r0, r1 = nearest(rows, RUDDERVATOR_SPAN[0]), nearest(rows, RUDDERVATOR_SPAN[1])
    for side, tag in ((-1, "L"), (1, "R")):
        frame = fin_frame(side)
        base, up, _ = frame
        loft("Fin" + tag, fin_rings(frame, rows[:r0 + 1]), "skin", sharp_deg=50.0)
        loft("FinMid" + tag, fin_rings(frame, rows[r0:r1 + 1], 0.0, RUDDERVATOR_CUT[0]), "skin", sharp_deg=50.0)
        loft("Ruddervator" + tag, fin_rings(frame, rows[r0:r1 + 1], RUDDERVATOR_CUT[1], 1.0), "skin", sharp_deg=50.0)
        loft("FinTop" + tag, fin_rings(frame, rows[r1:]), "skin", sharp_deg=50.0)
        for name, row in (("HingeA", rows[r0]), ("HingeB", rows[r1])):
            s, le, chord = row[:3]
            p = base + up * s
            marker("Ruddervator" + tag + name, (p.x, p.y, le + chord * RUDDERVATOR_CUT[1]))
    marker("BeaconTop", (0.0, top_y(1.95) + 0.03, 1.95))
    marker("BeaconBelly", (0.0, fuselage_at(0.2)[4] - 0.03, 0.2))


def strip_tris(points, width):
    """Sürekli ince şerit üçgenleri; points şeridin orta çizgisi."""
    tris = []
    for a, b in zip(points, points[1:]):
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        n = Vector((-d.y, d.x)) * (width / 2)
        tris += [((a - n)[:], (b - n)[:], (b + n)[:]), ((a - n)[:], (b + n)[:], (a + n)[:])]
    return tris


def outline_tris(s0, s1, w0, w1, width, steps=12):
    """Dikdörtgen çerçeve çizgisi (kapak kenarı)."""
    tris = []
    for a, b in (((s0, w0), (s1, w0)), ((s1, w0), (s1, w1)), ((s1, w1), (s0, w1)), ((s0, w1), (s0, w0))):
        d = (Vector(b) - Vector(a)).normalized() * (width / 2)
        pts = [Vector(a) - d + (Vector(b) - Vector(a) + 2 * d) * k / steps for k in range(steps + 1)]
        tris += strip_tris(pts, width)
    return tris


def low_vis_roundel(prefix, mapping, r):
    """Düşük görünürlüklü kokart: beyaz çerçeve, içinde beyaz ay-yıldız (gövde rengi zemin)."""
    decal(prefix + "Ring", disc_tris(0.0, 0.0, r), mapping, 0, "white")
    decal(prefix + "Field", disc_tris(0.0, 0.0, r * 0.84), mapping, 1, "skin")
    decal(prefix + "Moon", disc_tris(-0.12 * r, 0.0, r * 0.46), mapping, 2, "white")
    decal(prefix + "MoonCut", disc_tris(-0.01 * r, 0.0, r * 0.37), mapping, 3, "skin")
    decal(prefix + "Star", star_tris(0.40 * r, 0.0, r * 0.16), mapping, 3, "white")


def build_markings():
    import bpy
    s0, back, g = FLAG
    rows = smooth_rows(FIN, 4)
    le = rows[nearest(rows, s0)][1]
    for side, tag in ((-1, "L"), (1, "R")):
        base, up, normal = fin_frame(side)
        tree = surface_tree(*[bpy.data.objects[n + tag] for n in ("Fin", "FinMid", "FinTop")])
        origin = base + up * s0 + Vector((0, 0, le + back))
        turkish_flag("Flag" + tag, projector(tree, origin, (0, 0, 1), up, -normal), g)
    x, z, r = WING_ROUNDEL
    wing = surface_tree(bpy.data.objects["WingOuterL"], bpy.data.objects["WingRootL"])
    low_vis_roundel("WingRoundel", projector(wing, (x, 2.0, z), (1, 0, 0), (0, 0, -1), (0, -1, 0)), r)
    body = surface_tree(bpy.data.objects["Fuselage"])
    z, y, r = NOSE_ROUNDEL
    for side, tag in ((-1, "L"), (1, "R")):
        low_vis_roundel("NoseRoundel" + tag, projector(body, (0, y, z), (0, 0, side), (0, 1, 0), (-side, 0, 0)), r)
    # Kapak çizgileri: karında iç yuva, sırtta paraşüt bölmesi (düz yüzler, yukarıdan ve aşağıdan izdüşüm)
    z0, z1, hw = BAY
    decal("BayDoorLine", outline_tris(z0, z1, -hw, hw, LINE),
          projector(body, (0, -2.0, 0), (0, 0, 1), (1, 0, 0), (0, 1, 0)), 0, "dark")
    decal("BayDoorSplit", strip_tris([(z0, 0.0), (z1, 0.0)], LINE),
          projector(body, (0, -2.0, 0), (0, 0, 1), (1, 0, 0), (0, 1, 0)), 0, "dark")
    z0, z1, hw = CHUTE
    decal("ChuteHatchLine", outline_tris(z0, z1, -hw, hw, LINE),
          projector(body, (0, 2.0, 0), (0, 0, 1), (-1, 0, 0), (0, -1, 0)), 0, "dark")


def build_seams():
    """Kumanda yüzeylerinin ek yerleri: çizgi sabit parçadadır, yüzey sapınca aralık açılır. Iskalanan nokta
    sayısı yazdırılır (0 olmalı)."""
    import bpy
    edge = SEAM * 0.6
    misses = [0]

    def checked(mapping, inward):
        def wrapped(s, w, layer):
            p, n = mapping(s, w, layer)
            if (n + Vector(inward)).length < 1e-6:
                misses[0] += 1
            return p, n
        return wrapped
    rows = smooth_rows(WING, 4)
    a0, a1 = nearest(rows, AILERON_SPAN[0]), nearest(rows, AILERON_SPAN[1])
    cut = AILERON_CUT[0]
    for side, tag in ((-1, "L"), (1, "R")):
        tree = surface_tree(*[bpy.data.objects[n + tag] for n in ("WingRoot", "WingOuter", "WingTip")])
        line = [(side * x, le + chord * cut - edge) for x, le, chord in (r[:3] for r in rows[a0:a1 + 1])]
        tris = strip_tris(line, SEAM)
        for row, dx in ((rows[a0], -SEAM * 0.6), (rows[a1], SEAM * 0.6)):
            x, le, chord = row[:3]
            tris += strip_tris([(side * (x + dx), le + chord * cut - edge - SEAM / 2), (side * (x + dx), le + chord * 0.95)], SEAM)
        for face, (y, inward) in (("Top", (2.0, (0, -1, 0))), ("Bottom", (-2.0, (0, 1, 0)))):
            decal("AileronSeam" + face + tag, tris, checked(projector(tree, (0, y, 0), (1, 0, 0), (0, 0, 1), inward), inward),
                  0, "dark")
    rows = smooth_rows(FIN, 4)
    r0, r1 = nearest(rows, RUDDERVATOR_SPAN[0]), nearest(rows, RUDDERVATOR_SPAN[1])
    cut = RUDDERVATOR_CUT[0]
    for side, tag in ((-1, "L"), (1, "R")):
        base, up, normal = fin_frame(side)
        tree = surface_tree(*[bpy.data.objects[n + tag] for n in ("Fin", "FinMid", "FinTop")])
        line = [(le + chord * cut - edge, s) for s, le, chord in (r[:3] for r in rows[r0:r1 + 1])]
        tris = strip_tris(line, SEAM)
        for row, ds in ((rows[r0], -SEAM * 0.6), (rows[r1], SEAM * 0.6)):
            s, le, chord = row[:3]
            tris += strip_tris([(le + chord * cut - edge - SEAM / 2, s + ds), (le + chord * 0.98, s + ds)], SEAM)
        for face, inward in (("Out", -normal), ("In", normal)):
            decal("RuddervatorSeam" + face + tag, tris, checked(projector(tree, base, (0, 0, 1), up, inward), inward), 0, "dark")
    print("seam misses", misses[0])


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build_fuselage()
    build_wings()
    build_tail()
    build_markings()
    build_seams()
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("Valkyrie parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


main()
