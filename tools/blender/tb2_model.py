"""Bayraktar TB2 görünüm modelini kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/tb2_model.py -- assets/models/aircraft/tb2.glb

Ölçüler metre; koordinatlar Godot düzenindedir (x sağ, y yukarı, burun -z) ve Blender'a çevrilerek kurulur.
Gövde merkezi y = 0, tekerlek altı y = -GROUND. Parçaların dönüşümü birimdir: köşe noktaları doğrudan gövde
koordinatındadır (oyundaki boya ve isabet izi gölgelendiricisi buna güvenir). Doku koordinatı (UV) metredir.
Malzeme adları oyunda kendi malzemeleriyle değiştirilir (scripts/view3d/aircraft/tb2.gd).
Referans: kullanıcının topladığı fotoğraflar (yalnızca ölçü ve biçim için; oyuna resim eklenmez).
"""
import math
import sys

import bmesh
import bpy
from mathutils import Vector

GROUND = 0.95   # gövde merkezinden tekerlek altına
RING = 40

# Gövde kesitleri: z, yarı genişlik, üst y, alt y. Burun -z.
FUSELAGE = [
    (-2.76, 0.012, -0.180, -0.200),
    (-2.70, 0.120, -0.085, -0.265),
    (-2.55, 0.205, 0.000, -0.295),
    (-2.25, 0.275, 0.090, -0.310),
    (-1.85, 0.320, 0.165, -0.315),
    (-1.25, 0.355, 0.235, -0.315),
    (-0.65, 0.370, 0.285, -0.312),
    (-0.15, 0.372, 0.325, -0.300),
    (0.35, 0.350, 0.350, -0.262),
    (0.75, 0.320, 0.350, -0.175),
    (1.02, 0.290, 0.335, -0.075),
    (1.17, 0.270, 0.320, -0.020),
    (1.19, 0.215, 0.300, 0.020),
]

# Kanat yarısı: x, hücum kenarı z, veter, veter çizgisi y, üst kalınlık, alt kalınlık (veterin payı), alt sarkma (m).
# Kökte hücum kenarı öne ve aşağı kıvrılır (gövdeye S geçiş); "alt sarkma" kanadın alt yüzünü veterin
# ortasından firar kenarına doğru aşağı indirir: gövde ile kiriş arasında alttan "V" kaporta oluşur ve
# arkadan bakınca gövdenin altına kadar inen eğimli yüz görünür. Kirişten sonra 3° yukarı açı.
WING = [
    (0.00, -0.520, 1.520, 0.215, 0.100, 0.200, 0.48),
    (0.30, -0.430, 1.410, 0.235, 0.085, 0.160, 0.42),
    (0.52, -0.315, 1.275, 0.255, 0.075, 0.110, 0.27),
    (0.78, -0.262, 1.200, 0.270, 0.068, 0.075, 0.12),
    (1.05, -0.225, 1.170, 0.280, 0.065, 0.060, 0.0),
    (2.50, -0.180, 0.920, 0.356, 0.062, 0.050, 0.0),
    (4.40, -0.125, 0.640, 0.455, 0.058, 0.045, 0.0),
    (5.55, -0.085, 0.480, 0.515, 0.055, 0.042, 0.0),
    (5.90, -0.060, 0.380, 0.533, 0.050, 0.040, 0.0),
    (6.00, -0.020, 0.200, 0.538, 0.045, 0.035, 0.0),
]
STATIONS = (1.55, 2.2)   # kanat altı pilonları; scripts/view3d/aircraft/tb2.gd STATIONS ile aynı
STATION_Y = -0.15        # mühimmat merkezi (tb2.gd ile aynı)
STATION_Z = 0.22

BOOM_X = 1.05
BOOM_Y = 0.165
BOOM = [(-0.50, 0.012), (-0.44, 0.060), (-0.30, 0.082), (0.40, 0.084), (2.00, 0.072), (3.30, 0.062),
        (3.74, 0.055), (3.80, 0.012)]
# Ters V kuyruk: kirişin ucundan yukarıda ortada birleşir. [hücum kenarı noktası, veter, kalınlık]
FIN_ROOT = (Vector((BOOM_X, BOOM_Y + 0.02, 2.82)), 0.96, 0.075)
FIN_APEX = (Vector((0.0, 1.215, 3.06)), 0.60, 0.065)
# Kumanda yüzeyleri: kanatçık (kanat ucuna yakın firar kenarı) ve ters V kuyruğun dümenleri.
# Oyun her yüzeyi "<ad>HingeA" → "<ad>HingeB" menteşe ekseninde döndürür (tb2.gd, aircraft_view.gd).
AILERON_SPAN = (3.25, 5.35)   # yaklaşık; en yakın kanat kesitine oturur
AILERON_CUT = (0.74, 0.76)    # sabit kanadın bittiği ve kanatçığın başladığı veter payı (arada yarık)
RUDDER_SPAN = (0.10, 0.92)    # kuyruk yüzeyi boyunca pay
RUDDER_CUT = (0.68, 0.70)

NOSE_WHEEL = (Vector((0.0, -GROUND + 0.12, -1.90)), 0.12, 0.075)
MAIN_WHEEL = (Vector((0.76, -GROUND + 0.17, 0.12)), 0.17, 0.095)
CAMERA = (Vector((0.0, -0.53, -1.22)), 0.19)

COLORS = {
    "skin": (0.62, 0.65, 0.68, 1.0),
    "skin_light": (0.70, 0.72, 0.74, 1.0),
    "camera": (0.72, 0.73, 0.74, 1.0),
    "dark": (0.05, 0.05, 0.06, 1.0),
    "metal": (0.55, 0.57, 0.60, 1.0),
    "rubber": (0.03, 0.03, 0.035, 1.0),
    "glass": (0.02, 0.05, 0.09, 1.0),
    "red": (0.72, 0.06, 0.07, 1.0),
    "white": (0.93, 0.93, 0.92, 1.0),
}
AO_SAMPLES = 64
BURIED_AO = 0.7


def to_blender(p):
    return (p[0], -p[2], p[1])


def catmull(p0, p1, p2, p3, t):
    return 0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3)


def smooth_rows(rows, per):
    """Tablo satırları arasını Catmull-Rom ile sıklaştırır; ilk sütun doğrusal."""
    out = []
    n = len(rows)
    for i in range(n - 1):
        for k in range(per):
            t = k / per
            row = []
            for c in range(len(rows[0])):
                p0, p1 = rows[max(i - 1, 0)][c], rows[i][c]
                p2, p3 = rows[i + 1][c], rows[min(i + 2, n - 1)][c]
                row.append(p1 + (p2 - p1) * t if c == 0 else catmull(p0, p1, p2, p3, t))
            out.append(tuple(row))
    out.append(tuple(rows[-1]))
    return out


# --- Malzeme ve nesne ---------------------------------------------------------------------------

_materials = {}


def material(name):
    if name not in _materials:
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf is not None:
            bsdf.inputs["Base Color"].default_value = COLORS[name]
        mat.diffuse_color = COLORS[name]
        _materials[name] = mat
    return _materials[name]


def finish(name, bm, mat, parent=None, sharp_deg=48.0, recalc=True):
    if recalc:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = True
    if hasattr(mesh, "set_sharp_from_angle"):
        mesh.set_sharp_from_angle(angle=math.radians(sharp_deg))
    mesh.materials.append(material(mat))
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
    return obj


def marker(name, at, parent=None):
    """Oyunun okuduğu nokta (menteşe ucu, teker merkezi): boş nesne, yalnızca konumu vardır."""
    obj = empty(name, parent)
    obj.location = to_blender(at)
    return obj


def empty(name, parent=None):
    obj = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
    return obj


def loft(name, rings, mat, parent=None, caps=(True, True), sharp_deg=48.0):
    """Kesit halkalarını birleştirir. UV: x = boy boyunca, y = çevre boyunca biriken uzunluk (metre)."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    n = len(rings[0])
    verts = [[bm.verts.new(to_blender(p)) for p in ring] for ring in rings]
    centres = [sum(ring, Vector()) / n for ring in rings]
    along = [0.0]
    for r in range(1, len(rings)):
        along.append(along[-1] + (centres[r] - centres[r - 1]).length)
    around = []
    for ring in rings:
        acc = [0.0]
        for j in range(n):
            acc.append(acc[-1] + (ring[(j + 1) % n] - ring[j]).length)
        around.append(acc)
    for r in range(len(rings) - 1):
        for j in range(n):
            j2 = (j + 1) % n
            face = bm.faces.new((verts[r][j], verts[r][j2], verts[r + 1][j2], verts[r + 1][j]))
            coords = [(along[r], around[r][j]), (along[r], around[r][j + 1]),
                      (along[r + 1], around[r + 1][j + 1]), (along[r + 1], around[r + 1][j])]
            for loop, c in zip(face.loops, coords):
                loop[uv].uv = c
    if caps[0]:
        bm.faces.new(verts[0])
    if caps[1]:
        bm.faces.new(list(reversed(verts[-1])))
    return finish(name, bm, mat, parent, sharp_deg)


def frame(axis):
    axis = axis.normalized()
    first = axis.cross(Vector((0, 1, 0)) if abs(axis.y) < 0.9 else Vector((1, 0, 0))).normalized()
    return first, axis.cross(first)


def tube_rings(points, sides=16, squash=1.0):
    """[[merkez, yarıçap], ...] boyunca yuvarlak kesitler; squash < 1 kesiti ikinci yönde basar."""
    rings = []
    for i, (centre, radius) in enumerate(points):
        a = points[max(i - 1, 0)][0]
        b = points[min(i + 1, len(points) - 1)][0]
        first, second = frame(b - a)
        ring = []
        for j in range(sides):
            ang = 2 * math.pi * j / sides
            ring.append(centre + (first * math.cos(ang) + second * math.sin(ang) * squash) * radius)
        rings.append(ring)
    return rings


def tube(name, points, mat, parent=None, sides=16, squash=1.0):
    return loft(name, tube_rings([(Vector(c), r) for c, r in points], sides, squash), mat, parent)


def cylinder(name, a, b, radius, mat, parent=None, sides=24, sharp_deg=40.0):
    a, b = Vector(a), Vector(b)
    return loft(name, tube_rings([(a, radius), (b, radius)], sides), mat, parent, sharp_deg=sharp_deg)


def sphere(name, centre, radius, mat, parent=None, scale=(1.0, 1.0, 1.0), stacks=18, sides=32):
    centre = Vector(centre)
    rings = []
    for i in range(1, stacks):
        polar = math.pi * i / stacks
        ring = []
        for j in range(sides):
            ang = 2 * math.pi * j / sides
            ring.append(centre + Vector((math.sin(polar) * math.cos(ang) * scale[0],
                                         math.sin(polar) * math.sin(ang) * scale[1],
                                         -math.cos(polar) * scale[2])) * radius)
        rings.append(ring)
    return loft(name, rings, mat, parent, sharp_deg=80.0)


def torus(name, centre, axis, major, minor, mat, parent=None, sides=28, tube_sides=12, flat=1.0):
    """axis çevresinde lastik. flat > 1: yanak yönünde basık kesit."""
    centre = Vector(centre)
    first, second = frame(Vector(axis))
    axis = Vector(axis).normalized()
    bm = bmesh.new()
    grid = []
    for i in range(sides):
        ang = 2 * math.pi * i / sides
        out = first * math.cos(ang) + second * math.sin(ang)
        row = []
        for j in range(tube_sides):
            b = 2 * math.pi * j / tube_sides
            p = centre + out * (major + minor * math.cos(b)) + axis * (minor * flat * math.sin(b))
            row.append(bm.verts.new(to_blender(p)))
        grid.append(row)
    for i in range(sides):
        for j in range(tube_sides):
            i2, j2 = (i + 1) % sides, (j + 1) % tube_sides
            bm.faces.new((grid[i][j], grid[i2][j], grid[i2][j2], grid[i][j2]))
    return finish(name, bm, mat, parent, 80.0)


def smoothstep(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def naca(x):
    """NACA kalınlık biçimi; en kalın yerde (veterin %30'u) 1."""
    x = min(max(x, 0.0), 1.0)
    return 10 * (0.2969 * math.sqrt(x) - 0.126 * x - 0.3516 * x * x + 0.2843 * x ** 3 - 0.1015 * x ** 4)


def airfoil(leading, chord, up, upper, lower, n=RING, drop=0.0, x0=0.0, x1=1.0):
    """Simetrik NACA biçimi; üst ve alt kalınlık ayrı (veterin payı olarak en kalın yer).
    drop: alt yüz veterin ortasından firar kenarına doğru bu kadar (m) aşağı iner (kaporta).
    x0, x1: profilin yalnızca bu veter aralığı (kumanda yüzeyi kesimi); uçlar düz yüzle kapanır."""
    half = n // 2
    ring = []
    for j in range(n):
        top = j <= half
        x = (1 - math.cos(math.pi * (j / half if top else (n - j) / half))) / 2
        x = x0 + (x1 - x0) * x
        thick = (upper if top else -lower) * naca(x) * chord.length
        if not top:
            thick -= drop * smoothstep(0.08, 0.7, x)
        ring.append(leading + chord * x + up * thick)
    return ring


# --- Parçalar -----------------------------------------------------------------------------------

def superellipse_ring(cx, cy, z, hw, top, bottom, n=RING, p_top=2.3, p_bottom=2.9):
    ring = []
    for j in range(n):
        ang = 2 * math.pi * j / n
        c, s = math.cos(ang), math.sin(ang)
        px = math.copysign(abs(c) ** (2 / (p_top if s >= 0 else p_bottom)), c) * hw
        py = math.copysign(abs(s) ** (2 / (p_top if s >= 0 else p_bottom)), s) * (top if s >= 0 else bottom)
        ring.append(Vector((cx + px, cy + py, z)))
    return ring


def build_fuselage():
    rings = []
    for z, hw, top, bottom in smooth_rows(FUSELAGE, 6):
        cy = (top + bottom) / 2
        rings.append(superellipse_ring(0.0, cy, z, hw, top - cy, cy - bottom))
    loft("Fuselage", rings, "skin", sharp_deg=60.0)
    # Motor bölmesi arka açıklığı (koyu oval) ve yan soğutma ağızları
    z, hw, top, bottom = FUSELAGE[-2]
    cy = (top + bottom) / 2
    loft("EngineBay", [superellipse_ring(0, cy, z + 0.012, hw * 0.84, (top - cy) * 0.8, (cy - bottom) * 0.76),
                        superellipse_ring(0, cy, z + 0.03, hw * 0.8, (top - cy) * 0.76, (cy - bottom) * 0.72)], "dark")
    for side in (-1, 1):
        sphere("Intake" + ("L" if side < 0 else "R"), (side * 0.262, -0.035, 1.04), 1.0, "dark",
               scale=(0.03, 0.045, 0.09))
    # Burun altı uzun ve basık anten kaportası
    pod = []
    for z, hw, depth in smooth_rows([(-2.58, 0.02, 0.02), (-2.52, 0.10, 0.09), (-2.35, 0.125, 0.105),
                                     (-1.85, 0.125, 0.105), (-1.74, 0.10, 0.07), (-1.70, 0.02, 0.02)], 4):
        pod.append(superellipse_ring(0, -0.30, z, hw, 0.04, depth, 24, 3.0, 3.6))
    loft("ChinPod", pod, "skin")
    # Pitot borusu ve uçtaki küçük yönlendirici kanatçıklar
    probe = cylinder("Probe", (0.0, -0.205, -2.70), (0.0, -0.205, -3.08), 0.009, "metal", sides=8)
    for turn in (0.0, math.pi / 2):
        d = Vector((math.cos(turn), math.sin(turn), 0))
        loft("ProbeVane%d" % int(turn * 10), [airfoil(Vector((0, -0.205, -3.0)) - d * 0.05, Vector((0, 0, 0.05)),
             d.cross(Vector((0, 0, 1))), 0.06, 0.06, 8),
             airfoil(Vector((0, -0.205, -3.0)) + d * 0.05, Vector((0, 0, 0.05)), d.cross(Vector((0, 0, 1))), 0.06, 0.06, 8)],
             "metal", probe)
    # Sırt antenleri ve uydu konum anteni
    for z, h in ((-1.05, 0.13), (0.62, 0.10)):
        loft("Antenna%d" % int(z * 10 + 20), [airfoil(Vector((0, 0.28, z)), Vector((0, 0, 0.12)), Vector((1, 0, 0)), 0.08, 0.08, 16),
                                               airfoil(Vector((0, 0.28 + h, z + 0.05)), Vector((0, 0, 0.07)), Vector((1, 0, 0)), 0.08, 0.08, 16)],
             "dark")
    loft("GpsPatch", [superellipse_ring(0, 0.352, z, 0.07, 0.012, 0.03, 20, 4, 4) for z in (0.12, 0.13, 0.27, 0.28)], "dark")
    # Alt antenler
    for z in (-0.55, 0.45):
        loft("BellyAntenna%d" % int(z * 10 + 20), [airfoil(Vector((0, -0.25, z)), Vector((0, 0, 0.1)), Vector((1, 0, 0)), 0.08, 0.08, 16),
                                                   airfoil(Vector((0, -0.37, z + 0.05)), Vector((0, 0, 0.06)), Vector((1, 0, 0)), 0.08, 0.08, 16)],
             "dark")


def build_wings():
    rows = smooth_rows(WING, 5)
    first = min(range(len(rows)), key=lambda i: abs(rows[i][0] - AILERON_SPAN[0]))
    last = min(range(len(rows)), key=lambda i: abs(rows[i][0] - AILERON_SPAN[1]))
    for side, tag in ((-1, "L"), (1, "R")):
        def rings(part, x0=0.0, x1=1.0):
            return [airfoil(Vector((side * x, y, le)), Vector((0, 0, chord)), Vector((0, 1, 0)), upper, lower,
                            drop=max(drop, 0.0), x0=x0, x1=x1) for x, le, chord, y, upper, lower, drop in part]
        # Kanat üç parça: kök (tam veter), kanatçık önündeki kısım (kesik veter), uç (tam veter).
        loft("Wing" + tag, rings(rows[:first + 1]), "skin", sharp_deg=55.0)
        loft("WingMid" + tag, rings(rows[first:last + 1], 0.0, AILERON_CUT[0]), "skin", sharp_deg=55.0)
        loft("WingTip" + tag, rings(rows[last:]), "skin", sharp_deg=55.0)
        loft("Aileron" + tag, rings(rows[first:last + 1], AILERON_CUT[1], 1.0), "skin", sharp_deg=55.0)
        for name, row in (("HingeA", rows[first]), ("HingeB", rows[last])):
            x, le, chord, y = row[0], row[1], row[2], row[3]
            marker("Aileron" + tag + name, (side * x, y, le + chord * AILERON_CUT[1]))
        # Firar kenarı altındaki menteşe kaportaları
        for x in (1.9, 3.3, 4.7):
            le, chord, y = wing_at(x)
            tube("Hinge%s%d" % (tag, int(x * 10)), [((side * x, y - 0.035, le + chord * 0.55), 0.004),
                                                    ((side * x, y - 0.05, le + chord * 0.75), 0.022),
                                                    ((side * x, y - 0.03, le + chord * 1.02), 0.004)], "skin", sides=10, squash=0.5)


def wing_at(x):
    for a, b in zip(WING, WING[1:]):
        if a[0] <= x <= b[0]:
            t = (x - a[0]) / (b[0] - a[0])
            return tuple(a[i] + (b[i] - a[i]) * t for i in (1, 2, 3))
    return WING[-1][1:4]


def build_tail():
    for side, tag in ((-1, "L"), (1, "R")):
        tube("Boom" + tag, [((side * BOOM_X, BOOM_Y, z), r) for z, r in BOOM], "skin", sides=20)
        foot, apex = FIN_ROOT[0].copy(), FIN_APEX[0].copy()
        foot.x *= side
        span = apex - foot
        across = span.cross(Vector((0, 0, 1))).normalized()
        def fin_rings(ts, x0=0.0, x1=1.0):
            out = []
            for t in ts:
                chord = FIN_ROOT[1] + (FIN_APEX[1] - FIN_ROOT[1]) * t
                thick = FIN_ROOT[2] + (FIN_APEX[2] - FIN_ROOT[2]) * t
                out.append(airfoil(foot.lerp(apex, t), Vector((0, 0, chord)), across, thick / 2, thick / 2, 28, x0=x0, x1=x1))
            return out
        a, b = RUDDER_SPAN
        middle = [a + (b - a) * i / 6 for i in range(7)]
        loft("Fin" + tag, fin_rings([0.0, a]), "skin")
        loft("FinMid" + tag, fin_rings(middle, 0.0, RUDDER_CUT[0]), "skin")
        loft("FinTop" + tag, fin_rings([b, 1.0]), "skin")
        loft("Ruddervator" + tag, fin_rings(middle, RUDDER_CUT[1], 1.0), "skin")
        for name, t in (("HingeA", a), ("HingeB", b)):
            chord = FIN_ROOT[1] + (FIN_APEX[1] - FIN_ROOT[1]) * t
            marker("Ruddervator" + tag + name, foot.lerp(apex, t) + Vector((0, 0, chord * RUDDER_CUT[1])))
        # Dümen eyleyici kaportası
        mid = foot.lerp(apex, 0.42)
        tube("FinActuator" + tag, [(mid + Vector((0, 0, 0.30)) - across * 0.02, 0.004),
                                   (mid + Vector((0, 0, 0.42)) - across * 0.05, 0.025),
                                   (mid + Vector((0, 0, 0.62)) - across * 0.035, 0.004)], "dark", sides=10)
    sphere("FinCap", FIN_APEX[0] + Vector((0, 0.03, FIN_APEX[1] * 0.45)), 1.0, "skin", scale=(0.06, 0.04, 0.32))
    tube("TailMast", [((0, 1.24, 3.30), 0.012), ((0, 1.34, 3.31), 0.012), ((0, 1.35, 3.31), 0.002)], "dark", sides=8)


def wheel(name, parent, centre, radius, width):
    """Lastik, jant ve jant yüzünde koyu cıvatalar (dönüş görünsün diye). "Spin<ad>" dönme merkezidir."""
    centre = Vector(centre)
    torus(name + "Tire", centre, (1, 0, 0), radius - width * 0.42, width * 0.5, "rubber", parent, flat=1.0)
    cylinder(name + "Hub", centre - Vector((width * 0.46, 0, 0)), centre + Vector((width * 0.46, 0, 0)),
             radius * 0.58, "metal", parent)
    for face in (-1, 1):
        def on_hub(s, w, layer, face=face):
            return centre + Vector((face * (width * 0.46 + 0.002), w, s)), Vector((face, 0, 0))
        tris = []
        for k in range(5):
            ang = 2 * math.pi * k / 5
            tris += disc_tris(math.cos(ang) * radius * 0.33, math.sin(ang) * radius * 0.33, radius * 0.07, 10)
        decal(name + "Bolts" + ("A" if face < 0 else "B"), tris, on_hub, 0, "dark", parent)
    marker("Spin" + name, centre, parent)


def build_gear():
    gear = empty("Gear")
    # Burun: dik bacak, arkaya uzanan çatal
    c, r, w = NOSE_WHEEL
    top = Vector((0, -0.30, -1.99))
    knee = Vector((0, -GROUND + 0.27, -1.99))
    tube("NoseLeg", [(top, 0.026), (knee, 0.024), (knee + Vector((0, -0.03, 0)), 0.02)], "metal", gear, 12)
    for side in (-1, 1):
        tube("NoseFork%d" % side, [(knee + Vector((side * 0.055, 0, 0)), 0.014),
                                   (c + Vector((side * 0.055, 0, 0)), 0.014)], "metal", gear, 8)
    tube("NoseAxle", [(c + Vector((-0.06, 0, 0)), 0.012), (c + Vector((0.06, 0, 0)), 0.012)], "metal", gear, 8)
    wheel("Nose", gear, c, r, w)
    # Ana takım: gövde altından dışa açılan yassı yaylı bacak
    c, r, w = MAIN_WHEEL
    for side, tag in ((-1, "L"), (1, "R")):
        hub = Vector((side * c.x, c.y, c.z))
        root = Vector((side * 0.20, -0.27, 0.10))
        foot = hub - Vector((side * (w * 0.5 + 0.035), 0, 0))
        tube("MainLeg" + tag, [(root, 0.045), (root.lerp(foot, 0.5), 0.038), (foot + Vector((0, 0.03, 0)), 0.03),
                               (foot, 0.02)], "metal", gear, 12, 0.42)
        tube("MainAxle" + tag, [(foot, 0.018), (hub, 0.018)], "metal", gear, 8)
        wheel("Main" + tag, gear, hub, r, w)
        # Fren diski kapağı
        cylinder("Brake" + tag, hub - Vector((side * w * 0.55, 0, 0)), hub - Vector((side * w * 0.42, 0, 0)), r * 0.45, "dark", gear)


def build_pylons():
    """Kanat altı pilonları: mühimmat atılınca da yerinde kalır (oyundaki istasyonun kendi askısı gizlenir)."""
    for side, tag in ((-1, "L"), (1, "R")):
        for x in STATIONS:
            le, chord, y = wing_at(x)
            top = y - 0.01
            bottom = STATION_Y + 0.085
            front = STATION_Z - 0.16
            rings = [airfoil(Vector((side * x, h, front)), Vector((0, 0, 0.40)), Vector((1, 0, 0)), 0.11, 0.11, 24)
                     for h in (bottom, bottom + 0.02, top)]
            loft("Pylon%s%d" % (tag, int(x * 10)), rings, "skin_light", sharp_deg=60.0)


# --- Boya ve işaretler (çıkartma: yüzeye oturan ince ağ) ------------------------------------------

def rect_tris(s0, s1, w0, w1, ns=8, nw=4):
    tris = []
    for i in range(ns):
        for j in range(nw):
            a = (s0 + (s1 - s0) * i / ns, w0 + (w1 - w0) * j / nw)
            b = (s0 + (s1 - s0) * (i + 1) / ns, w0 + (w1 - w0) * j / nw)
            c = (s0 + (s1 - s0) * (i + 1) / ns, w0 + (w1 - w0) * (j + 1) / nw)
            d = (s0 + (s1 - s0) * i / ns, w0 + (w1 - w0) * (j + 1) / nw)
            tris += [(a, b, c), (a, c, d)]
    return tris


def disc_tris(cs, cw, r, sides=28):
    pts = [(cs + r * math.cos(2 * math.pi * k / sides), cw + r * math.sin(2 * math.pi * k / sides)) for k in range(sides)]
    return [((cs, cw), pts[k], pts[(k + 1) % sides]) for k in range(sides)]


def star_tris(cs, cw, r, first=math.pi):
    """Beş köşeli yıldız; first: ilk ucun açısı (pi: -s yönü, bayrakta direğe doğru)."""
    pts = []
    for k in range(10):
        radius = r if k % 2 == 0 else r * 0.382
        ang = first + math.pi * k / 5
        pts.append((cs + radius * math.cos(ang), cw + radius * math.sin(ang)))
    return [((cs, cw), pts[k], pts[(k + 1) % 10]) for k in range(10)]


def decal(name, tris, mapping, layer, mat, parent=None):
    """2B üçgenleri mapping(s, w, katman) -> (nokta, dış normal) ile yüzeye oturtur; yüzler dışa bakar."""
    bm = bmesh.new()
    cache = {}
    for tri in tris:
        corners = []
        for s, w in tri:
            key = (round(s, 6), round(w, 6))
            if key not in cache:
                p, n = mapping(s, w, layer)
                cache[key] = (bm.verts.new(to_blender(p)), p, n)
            corners.append(cache[key])
        a, b, c = corners
        if (b[1] - a[1]).cross(c[1] - a[1]).dot(a[2]) < 0:
            b, c = c, b
        bm.faces.new((a[0], b[0], c[0]))
    return finish(name, bm, mat, parent, 180.0, recalc=False)


def turkish_flag(prefix, mapping, height):
    """Türk bayrağı (oranlar bayrak kanunundaki gibi, G = yükseklik); s = 0 direk tarafı."""
    g = height
    decal(prefix + "Field", rect_tris(0.0, 1.5 * g, -g / 2, g / 2), mapping, 0, "red")
    decal(prefix + "Moon", disc_tris(0.5 * g, 0.0, 0.25 * g), mapping, 1, "white")
    decal(prefix + "MoonCut", disc_tris(0.5625 * g, 0.0, 0.2 * g), mapping, 2, "red")
    decal(prefix + "Star", star_tris(1.021 * g, 0.0, 0.125 * g), mapping, 2, "white")


def fin_frame(side):
    foot, apex = FIN_ROOT[0].copy(), FIN_APEX[0].copy()
    foot.x *= side
    across = (apex - foot).cross(Vector((0, 0, 1))).normalized()
    if across.x * side < 0:
        across = -across   # kuyruğun dış yüzü
    return foot, apex, across


def build_markings():
    # Kuyruk yüzlerinin dışında bayrak: direk tarafı öne (hücum kenarına) bakar.
    height = 0.20
    for side, tag in ((-1, "L"), (1, "R")):
        foot, apex, out = fin_frame(side)
        span = (apex - foot).length

        def on_fin(s, w, layer, foot=foot, apex=apex, out=out, span=span):
            t = 0.64 + w / span
            chord = FIN_ROOT[1] + (FIN_APEX[1] - FIN_ROOT[1]) * t
            thick = FIN_ROOT[2] + (FIN_APEX[2] - FIN_ROOT[2]) * t
            xc = 0.16 + s / chord
            p = foot.lerp(apex, t) + Vector((0, 0, chord * xc)) + out * (thick / 2 * naca(xc) * chord + 0.003 + 0.0015 * layer)
            return p, out

        turkish_flag("Flag" + tag, on_fin, height)

    # Motor bölmesi yanlarında (kanat kökü kaportasının arkasında) kokart: kırmızı-beyaz-kırmızı
    for side, tag in ((-1, "L"), (1, "R")):
        def on_side(s, w, layer, side=side):
            z, y = 1.075 + s, 0.15 + w
            return Vector((side * (fuselage_x(y, z) + 0.003 + 0.0015 * layer), y, z)), Vector((side, 0, 0))

        decal("Roundel%sOuter" % tag, disc_tris(0.0, 0.0, 0.075), on_side, 0, "red")
        decal("Roundel%sRing" % tag, disc_tris(0.0, 0.0, 0.052), on_side, 1, "white")
        decal("Roundel%sCore" % tag, disc_tris(0.0, 0.0, 0.027), on_side, 2, "red")

    # Kirişlerde pervane düzlemini çevreleyen kırmızı uyarı şeritleri
    for side, tag in ((-1, "L"), (1, "R")):
        for z in (0.98, 1.66):
            r = boom_radius(z) + 0.003
            cylinder("Band%s%d" % (tag, int(z * 100)), (side * BOOM_X, BOOM_Y, z - 0.03), (side * BOOM_X, BOOM_Y, z + 0.03),
                     r, "red", sides=20)


def fuselage_x(y, z):
    """Gövde yüzeyinin y, z noktasındaki yarı genişliği (kesitlerle aynı süperelips)."""
    rows = smooth_rows(FUSELAGE, 6)
    for a, b in zip(rows, rows[1:]):
        if a[0] <= z <= b[0]:
            t = (z - a[0]) / (b[0] - a[0])
            hw, top, bottom = (a[i] + (b[i] - a[i]) * t for i in (1, 2, 3))
            break
    else:
        return 0.0
    cy = (top + bottom) / 2
    h = top - cy if y >= cy else cy - bottom
    p = 2.3 if y >= cy else 2.9
    d = min(abs(y - cy) / h, 0.999)
    return hw * (1 - d ** p) ** (1 / p)


def boom_radius(z):
    for a, b in zip(BOOM, BOOM[1:]):
        if a[0] <= z <= b[0]:
            return a[1] + (b[1] - a[1]) * (z - a[0]) / (b[0] - a[0])
    return BOOM[-1][1]


def bake_ao():
    """Ortam kapanması (AO) köşe rengine pişirilir: kanat kökü, takım ve kirişlerin dibi koyulaşır.
    Oyunda yalnızca gövde boyası (skin.gdshader › ao_strength) kullanır."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = AO_SAMPLES
    world = bpy.data.worlds.new("World")
    world.light_settings.distance = 0.9
    scene.world = world
    meshes = [o for o in scene.objects if o.type == "MESH"]
    for obj in meshes:
        attr = obj.data.color_attributes.new("AO", "BYTE_COLOR", "POINT")
        obj.data.color_attributes.active_color = attr
        obj.data.color_attributes.render_color_index = obj.data.color_attributes.active_color_index
        obj.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.bake(type="AO", target="VERTEX_COLORS")
    # Başka parçanın içinde kalan noktalar tam karanlık çıkar ve görünen yüze leke olarak taşar: bunlar
    # orta tona çekilir. Sonra gölge yumuşatılır (en koyu %35).
    for obj in meshes:
        for item in obj.data.color_attributes["AO"].data:
            v = item.color[0]
            v = BURIED_AO if v < 0.12 else v
            v = 0.35 + 0.65 * v
            item.color = (v, v, v, 1.0)


def build_camera():
    c, r = CAMERA
    cylinder("CameraMount", (0, -0.30, c.z), (0, c.y + r * 0.55, c.z), r * 0.72, "camera", sharp_deg=30)
    sphere("CameraBall", c, r, "camera")
    # Ön yüzde koyu mercekler (biri büyük)
    for dx, dy, size in ((-0.25, -0.12, 0.40), (0.33, 0.18, 0.22), (0.36, -0.30, 0.20), (-0.05, 0.36, 0.13)):
        d = Vector((dx, dy, -1.0)).normalized()
        centre = c + d * (r - 0.004)
        cylinder("CameraLens%d" % int((dx + 1) * 100), centre - d * 0.002, centre + d * 0.012, size * r, "glass", sides=20)


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build_fuselage()
    build_wings()
    build_tail()
    build_gear()
    build_camera()
    build_pylons()
    build_markings()
    bake_ao()
    tris = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    print("TB2 parts:", len([o for o in bpy.data.objects if o.type == "MESH"]), "faces:", tris)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


main()
