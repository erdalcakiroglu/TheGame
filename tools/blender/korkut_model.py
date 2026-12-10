"""ASELSAN KORKUT 35 hava savunma sistemi görünüm modelini kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/korkut_model.py -- assets/models/ground/korkut.glb

Kaynak: üretici broşürü (takım: 1 Komuta Kontrol Aracı + 2–3 Silah Sistemi Aracı) ve kullanıcının topladığı
fotoğraflar (yalnızca ölçü ve biçim; oyuna resim ya da logo eklenmez). Broşürde boyut yoktur; ölçüler fotoğraf
oranlarından ve ACV-30 tipi paletli şasiden kestirildi (boy ~5,8 m, genişlik ~3,0 m, tavan ~1,9 m).
Koordinatlar Godot düzenindedir (x sağ, y yukarı, burun -z, metre); palet altı y = 0. Parçaların dönüşümü
birimdir. Malzeme adları oyunda kendi malzemeleriyle değiştirilir (scripts/view3d/target_models.gd).

İki araç tek dosyadadır: "Weapon" (Silah Sistemi Aracı) ve "Command" (Komuta Kontrol Aracı). AO pişirmesinde
birbirini gölgelemesinler diye komuta aracı x = COMMAND_X'te kurulur; her aracın merkezinde "<ad>Origin" noktası
vardır. Dönen parçalar ad önekiyle ayrılır ("Turret*", "Gun*", "Tracker*", "Radar*"); dönme noktaları
işaretçidir ("TurretRing", "GunTrunnion", "TrackerAxis", "RadarAxis", "Spin<teker>").

Silah aracı: paletli şasi (her yanda 6 yol tekeri, önde zincir dişlisi, arkada avare teker); önü eğik kaput gibi,
ön köşelerde far kutuları, arkada iki dolap ve kapı. Gövdenin ortasında iki yanı çok yüzlü kule; ortadaki
kanaldan öne uzanan, uca doğru sivrilen silah kolu; kolun ucunda yan yana iki 35 mm namlu ve iri köşeli namlu
ağızları. Kulenin arka sağ üstünde takip platformu: yuvarlak atış kontrol radarı ve yanında elektro-optik kutu.
Komuta aracı: aynı şasi; ortada kolon, kolonun üstünde dönen dikdörtgen arama radarı, arkada iki uzun anten.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402

import bmesh  # noqa: E402
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

model_kit.COLORS.update({
    "paint": (0.62, 0.48, 0.25, 1.0),    # kum sarısı (kamuflaj KORKUT-2'de oyunda boyanır)
    "dark": (0.06, 0.06, 0.06, 1.0),
    "metal": (0.30, 0.30, 0.28, 1.0),
    "rubber": (0.03, 0.03, 0.03, 1.0),
    "glass": (0.02, 0.05, 0.08, 1.0),
    "grille": (0.10, 0.10, 0.09, 1.0),
    "seam": (0.22, 0.20, 0.15, 1.0),
})

COMMAND_X = 6.0

# Şasi
HULL_HALF = 1.45          # üst gövde yarı genişliği
LOWER_HALF = 0.95         # paletler arası alt gövde
ROOF = 1.90
FENDER = 0.95             # üst gövdenin altı (paletin üstü)
HULL_FRONT = -2.95
HULL_REAR = 2.90
TRACK_X = 1.18            # palet ortası
TRACK_W = 0.42
TRACK_T = 0.07
ROAD_WHEELS = [-1.95, -1.17, -0.39, 0.39, 1.17, 1.95]
ROAD_R = 0.32
SPROCKET = (-2.62, 0.56, 0.27)   # z, y, yarıçap
IDLER = (2.62, 0.52, 0.26)

# Kule (halka merkezi)
TURRET = Vector((0.0, ROOF, 0.15))
TRUNNION = Vector((0.0, 0.45, -0.35))   # kuleye göre
ARM_LENGTH = 2.55
BARREL = 1.15

OFFSET = Vector()


def P(x, y, z):
    """Aracın kendi koordinatından sahne koordinatına (komuta aracı yana kaydırılır)."""
    return Vector((x, y, z)) + OFFSET


def T(x, y, z):
    """Kule halkasına göre nokta."""
    return P(TURRET.x + x, TURRET.y + y, TURRET.z + z)


def solid(name, points, mat, parent, sharp_deg=25.0):
    """Noktaların dışbükey zarfı: çok yüzlü zırh parçaları için."""
    bm = bmesh.new()
    verts = [bm.verts.new(to_blender(p)) for p in points]
    result = bmesh.ops.convex_hull(bm, input=verts)
    loose = [v for v in result["geom_interior"] + result["geom_unused"] if isinstance(v, bmesh.types.BMVert)]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(0.5), verts=bm.verts[:], edges=bm.edges[:])
    return finish(name, bm, mat, parent, sharp_deg)


def box(name, lo, hi, mat, parent, sharp_deg=25.0):
    pts = [Vector((x, y, z)) for x in (lo.x, hi.x) for y in (lo.y, hi.y) for z in (lo.z, hi.z)]
    return solid(name, pts, mat, parent, sharp_deg)


def mirrored(points):
    return [Vector((s * p.x, p.y, p.z)) for p in points for s in (-1, 1)]


# --- Şasi ---------------------------------------------------------------------------------------

def build_hull(prefix, parent):
    upper = []
    for x in (HULL_HALF,):
        upper += [Vector((x, FENDER, HULL_REAR)), Vector((x, ROOF - 0.08, HULL_REAR)), Vector((x - 0.07, ROOF, HULL_REAR)),
                  Vector((x - 0.07, ROOF, -1.0)), Vector((x, ROOF - 0.08, -1.0)),
                  Vector((x - 0.03, 1.22, HULL_FRONT + 0.10)), Vector((x - 0.03, 1.02, HULL_FRONT)),
                  Vector((x, FENDER, HULL_FRONT + 0.20))]
    upper_obj = solid(prefix + "HullUpper", [p + OFFSET for p in mirrored(upper)], "paint", parent)
    lower = [Vector((LOWER_HALF, 0.42, -2.30)), Vector((LOWER_HALF, 0.42, 2.55)), Vector((LOWER_HALF, 0.62, 2.85)),
             Vector((LOWER_HALF, FENDER + 0.02, 2.88)), Vector((LOWER_HALF, FENDER + 0.02, -2.75)),
             Vector((LOWER_HALF, 0.62, -2.68))]
    solid(prefix + "HullLower", [p + OFFSET for p in mirrored(lower)], "paint", parent)
    # Ön köşelerde far kutuları (eğik kaputun üstünde, kaputla aynı eğimde)
    for side in (-1, 1):
        x0, x1 = side * 0.82, side * 1.42
        pts = []
        for x in (x0, x1):
            pts += [P(x, 1.06, -2.93), P(x, 1.32, -2.97), P(x, 1.70, -2.30), P(x, 1.46, -2.22)]
        solid(prefix + "HullLampBox" + ("L" if side < 0 else "R"), pts, "paint", parent)
        box(prefix + "HullLamp" + ("L" if side < 0 else "R"), P(side * 1.12 - 0.13, 1.17, -2.99), P(side * 1.12 + 0.13, 1.30, -2.93),
            "glass", parent)
    # Sürücü kapağı (sol ön) ve gözetleme blokları
    box(prefix + "HullHatch", P(-1.05, ROOF - 0.02, -1.05), P(-0.45, ROOF + 0.10, -0.45), "paint", parent)
    for k in range(3):
        box(prefix + "HullPeriscope%d" % k, P(-1.02 + k * 0.2, ROOF + 0.02, -1.10), P(-0.88 + k * 0.2, ROOF + 0.08, -1.04), "glass", parent)
    # Motor ızgaraları (sağ ön tavan) ve ön kapak
    box(prefix + "HullGrille", P(0.15, ROOF - 0.01, -0.98), P(1.25, ROOF + 0.03, -0.30), "grille", parent)
    box(prefix + "HullFrontHatch", P(-0.25, 1.25, -2.66), P(0.25, 1.52, -2.40), "paint", parent)
    # Arka: iki dolap ve kapı
    for side in (-1, 1):
        box(prefix + "HullRearBox" + ("L" if side < 0 else "R"), P(side * 0.98 if side > 0 else -1.45, 1.30, 2.55),
            P(1.45 if side > 0 else -0.98, 2.22, 3.06), "paint", parent)
    box(prefix + "HullRearDoor", P(-0.72, 0.62, 2.88), P(0.72, 1.82, 2.97), "paint", parent)
    # Çeki kancaları
    for side in (-1, 1):
        box(prefix + "HullTow" + ("L" if side < 0 else "R"), P(side * 0.6 - 0.08, 0.78, -2.86), P(side * 0.6 + 0.08, 0.90, -2.72),
            "dark", parent)
    # KORKUT-2: ızgara çubukları, yuvarlak tavan kapağı, ayna kolları ve aynalar
    for k in range(8):
        z = -0.94 + k * 0.085
        box(prefix + "HullSlat%d" % k, P(0.18, ROOF + 0.03, z), P(1.22, ROOF + 0.06, z + 0.03), "paint", parent)
    cylinder(prefix + "HullCupola", P(0.80, ROOF - 0.02, 1.90), P(0.80, ROOF + 0.09, 1.90), 0.32, "paint", parent, sides=20)
    cylinder(prefix + "HullCupolaLid", P(0.80, ROOF + 0.09, 1.90), P(0.80, ROOF + 0.13, 1.90), 0.26, "paint", parent, sides=20)
    for side, tag in ((-1, "L"), (1, "R")):
        foot = P(side * 1.36, ROOF - 0.35, -2.05)
        tube(prefix + "HullMirrorArm" + tag, [(foot, 0.022), (foot + Vector((side * 0.10, 0.45, -0.05)), 0.022),
                                              (foot + Vector((side * 0.08, 0.62, -0.10)), 0.022)], "dark", parent, sides=6)
        c = foot + Vector((side * 0.08, 0.72, -0.12))
        box(prefix + "HullMirror" + tag, c + Vector((-0.11, -0.15, -0.02)), c + Vector((0.11, 0.15, 0.03)), "dark", parent)
    # Gövde yanında panel ek yerleri (koyu ince şeritler)
    tree = surface_tree(upper_obj)
    for side, tag in ((-1, "L"), (1, "R")):
        mapping = projector(tree, P(side * 2.2, 0, 0), (0, 0, 1), (0, 1, 0), (-side, 0, 0), lift=0.003)
        tris = []
        for z in (-1.65, -0.35, 0.95, 2.15):
            tris += rect_tris(z - 0.007, z + 0.007, FENDER + 0.06, ROOF - 0.10, 1, 6)
        tris += rect_tris(-2.30, 2.70, 1.435, 1.449, 20, 1)
        decal(prefix + "HullSeams" + tag, tris, mapping, 0, "seam", parent)


def _hull2d(points):
    """2B dışbükey zarf (monotone chain), saat yönünün tersine."""
    pts = sorted(set(points))
    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lower, upper = [], []
    for p in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def track_path():
    """Paletin orta çizgisi (z, y): tekerlerin çevresinde gergin kayış."""
    circles = [SPROCKET, IDLER] + [(z, ROAD_R + TRACK_T, ROAD_R) for z in ROAD_WHEELS]
    samples = []
    for z, y, r in circles:
        for k in range(64):
            a = 2 * math.pi * k / 64
            samples.append((round(z + math.cos(a) * (r + TRACK_T / 2), 5), round(y + math.sin(a) * (r + TRACK_T / 2), 5)))
    loop = _hull2d(samples)
    # Uzun düz kenarları böl (pabuçlar düzgün dağılsın)
    out = []
    for i, a in enumerate(loop):
        b = loop[(i + 1) % len(loop)]
        n = max(1, int(math.dist(a, b) / 0.12))
        for k in range(n):
            out.append((a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n))
    return out


def build_track(name, x, parent):
    path = track_path()
    n = len(path)
    bm = bmesh.new()
    rings = []
    normals = []
    for i in range(n):
        a, b = path[i - 1], path[(i + 1) % n]
        tz, ty = b[0] - a[0], b[1] - a[1]
        length = math.hypot(tz, ty)
        nz, ny = ty / length, -tz / length   # saat yönünün tersine yolda dışa bakan normal
        normals.append((nz, ny, tz / length, ty / length))
        z, y = path[i]
        ring = []
        for dx, dn in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            ring.append(bm.verts.new(to_blender(P(x + dx * TRACK_W / 2, y + ny * dn * TRACK_T / 2, z + nz * dn * TRACK_T / 2))))
        rings.append(ring)
    for i in range(n):
        r0, r1 = rings[i], rings[(i + 1) % n]
        for j in range(4):
            bm.faces.new((r0[j], r0[(j + 1) % 4], r1[(j + 1) % 4], r1[j]))
    # Pabuç çıkıntıları: her 0,16 m'de bir
    walked = 0.0
    nxt = 0.0
    for i in range(n):
        a, b = path[i], path[(i + 1) % n]
        seg = math.dist(a, b)
        while nxt <= walked + seg:
            t = (nxt - walked) / seg
            z, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
            nz, ny, tz, ty = normals[i]
            base = [z + nz * TRACK_T / 2, y + ny * TRACK_T / 2]
            corners = []
            for dt, dn in ((-1, 0), (1, 0), (1, 1), (-1, 1)):
                corners.append((base[0] + tz * dt * 0.03 + nz * dn * 0.035, base[1] + ty * dt * 0.03 + ny * dn * 0.035))
            vs = [[bm.verts.new(to_blender(P(x + dx * TRACK_W / 2, cy, cz))) for cz, cy in corners] for dx in (-1, 1)]
            for j in range(4):
                bm.faces.new((vs[0][j], vs[0][(j + 1) % 4], vs[1][(j + 1) % 4], vs[1][j]))
            bm.faces.new(vs[0])
            bm.faces.new(list(reversed(vs[1])))
            nxt += 0.16
        walked += seg
    finish(name, bm, "rubber", parent, 30.0)


def build_running_gear(prefix, parent):
    for side, tag in ((-1, "L"), (1, "R")):
        x = side * TRACK_X
        build_track(prefix + "Track" + tag, x, parent)
        inner, outer = x - side * 0.17, x + side * 0.17
        for i, z in enumerate(ROAD_WHEELS):
            c = P(x, ROAD_R + TRACK_T, z)
            name = "%sWheel%s%d" % (prefix, tag, i)
            cylinder(name + "Tire", P(inner, c.y - OFFSET.y, z), P(outer, c.y - OFFSET.y, z), ROAD_R, "rubber", parent, sides=20)
            cylinder(name + "Hub", P(x + side * 0.12, c.y, z), P(x + side * 0.185, c.y, z), ROAD_R * 0.74, "paint", parent, sides=20)
            cylinder(name + "Cap", P(x + side * 0.18, c.y, z), P(x + side * 0.22, c.y, z), 0.08, "dark", parent, sides=10)
            marker("Spin" + name[len(prefix):], c, parent)
        for label, (z, y, r) in (("Sprocket", SPROCKET), ("Idler", IDLER)):
            name = "%s%s%s" % (prefix, label, tag)
            cylinder(name + "Tire", P(inner, y, z), P(outer, y, z), r, "metal", parent, sides=16 if label == "Sprocket" else 20)
            cylinder(name + "Cap", P(x + side * 0.17, y, z), P(x + side * 0.21, y, z), 0.09, "dark", parent, sides=10)
            marker("Spin" + name[len(prefix):], P(x, y, z), parent)


# --- Silah aracı ---------------------------------------------------------------------------------

def build_turret(parent):
    marker("TurretRing", T(0, 0, 0), parent)
    # Taban plakası ve halka
    cylinder("TurretRingBase", T(0, -0.02, 0), T(0, 0.10, 0), 1.05, "paint", parent, sides=28)
    box("TurretFloor", T(-0.40, 0.05, -0.95), T(0.40, 0.30, 1.30), "paint", parent)
    # İki yan gövde: çok yüzlü, önü kama gibi
    for side, tag in ((-1, "L"), (1, "R")):
        pod = [(0.36, 0.05, -0.85), (1.13, 0.05, -0.72), (1.13, 0.05, 1.32), (0.36, 0.05, 1.32),
               (1.20, 0.52, -0.55), (1.20, 0.52, 1.26),
               (0.98, 0.90, -0.32), (0.98, 0.90, 1.14), (0.36, 0.90, -0.32), (0.36, 0.90, 1.14),
               (0.36, 0.42, -1.05), (0.88, 0.40, -0.95)]
        solid("TurretPod" + tag, [T(side * x, y, z) for x, y, z in pod], "paint", parent)
        # Yan kapak çıkıntısı (cıvatalı kapak paneli)
        box("TurretPanel" + tag, T(side * 1.17 if side > 0 else -1.22, 0.30, 0.0), T(1.22 if side > 0 else -1.17, 0.70, 0.95),
            "paint", parent)
    # KORKUT-2: sis bombası atıcıları (yan gövdelerin önünde, dörder tüp, öne-dışa-yukarı)
    for side, tag in ((-1, "L"), (1, "R")):
        aim = Vector((side * 0.45, 0.55, -0.70)).normalized()
        for k in range(4):
            base = T(side * 1.02, 0.36 + (k % 2) * 0.13, -0.70 + (k // 2) * 0.16)
            cylinder("TurretSmoke%s%d" % (tag, k), base - aim * 0.05, base + aim * 0.22, 0.05, "dark", parent, sides=10)
    # Cıvatalı kapaklar: yan gövdelerin dış ve üst yüzünde koyu cıvata başları
    tree = surface_tree(bpy.data.objects["TurretPodL"], bpy.data.objects["TurretPodR"])
    for side, tag in ((-1, "L"), (1, "R")):
        mapping = projector(tree, T(side * 2.0, 0, 0), (0, 0, 1), (0, 1, 0), (-side, 0, 0), lift=0.004)
        tris = []
        for z in (-0.35, -0.05, 0.25, 0.55, 0.85, 1.12):
            for y in (0.22, 0.66):
                tris += disc_tris(z, y, 0.028, 8)
        tris += rect_tris(-0.45, 1.20, 0.43, 0.445, 10, 1)
        decal("TurretBolts" + tag, tris, mapping, 0, "dark", parent)
        top = projector(tree, T(0, 2.0, 0), (1, 0, 0), (0, 0, 1), (0, -1, 0), lift=0.004)
        dots = []
        for z in (-0.15, 0.30, 0.75, 1.05):
            for x in (0.50, 0.85):
                dots += disc_tris(side * x, z, 0.026, 8)
        decal("TurretTopBolts" + tag, dots, top, 0, "dark", parent)
    # Arkada kuleyi kapatan orta blok (silah kanalının arkası)
    box("TurretBack", T(-0.38, 0.05, 0.45), T(0.38, 0.84, 1.32), "paint", parent)
    # Takip platformu: arka sağ üstte kaide, çatal, yuvarlak radar ve elektro-optik kutu
    box("TurretTrackerBase", T(0.30, 0.88, 0.70), T(0.92, 1.06, 1.22), "paint", parent)
    axis = T(0.62, 1.42, 0.95)
    marker("TrackerAxis", axis, parent)
    box("TurretTrackerYoke", axis + Vector((-0.30, -0.38, -0.08)), axis + Vector((0.20, -0.18, 0.20)), "paint", parent)
    cylinder("TrackerDrum", axis + Vector((0.0, 0.0, -0.16)), axis + Vector((0.0, 0.0, 0.14)), 0.33, "paint", parent, sides=28)
    cylinder("TrackerFace", axis + Vector((0.0, 0.0, -0.175)), axis + Vector((0.0, 0.0, -0.155)), 0.29, "paint", parent, sides=28)
    box("TrackerOptic", axis + Vector((-0.60, -0.26, -0.18)), axis + Vector((-0.34, 0.30, 0.18)), "paint", parent)
    for k, (dy, r) in enumerate(((0.14, 0.065), (-0.02, 0.05), (-0.15, 0.04))):
        c = axis + Vector((-0.47, dy, -0.18))
        cylinder("TrackerLens%d" % k, c, c + Vector((0, 0, -0.02)), r, "glass", parent, sides=16)
    # Silah kolu: muylu noktasından öne uzanan, uca doğru incelen kama
    g = T(TRUNNION.x, TRUNNION.y, TRUNNION.z)
    marker("GunTrunnion", g, parent)
    arm = [Vector((x, y, z)) for x in (-0.36, 0.36) for y, z in ((-0.36, 0.40), (0.36, 0.40), (0.40, -0.25))]
    arm += [Vector((x, y, -ARM_LENGTH)) for x in (-0.23, 0.23) for y in (0.02, 0.26)]
    arm += [Vector((x, -0.22, -0.9)) for x in (-0.30, 0.30)]
    arm_obj = solid("GunArm", [g + p for p in arm], "paint", parent)
    # KORKUT-2: kolun yanlarında kafes boşlukları (koyu üçgenler, dönüşümlü)
    tree = surface_tree(arm_obj)
    def top(z):
        return 0.40 + (0.26 - 0.40) * (-0.25 - z) / (ARM_LENGTH - 0.25)
    def low(z):
        return -0.22 + (0.02 + 0.22) * (-0.9 - z) / (ARM_LENGTH - 0.9) if z < -0.9 else -0.36
    for side, tag in ((-1, "L"), (1, "R")):
        mapping = projector(tree, g + Vector((side * 1.0, 0, 0)), (0, 0, 1), (0, 1, 0), (-side, 0, 0), lift=0.003)
        tris = []
        cells = 7
        z_from, z_to = -0.95, -2.35
        for k in range(cells):
            z0 = z_from + (z_to - z_from) * k / cells
            z1 = z_from + (z_to - z_from) * (k + 1) / cells
            zm = (z0 + z1) / 2
            d = 0.035
            lo0, lo1, hi0, hi1 = low(z0) + 0.06, low(z1) + 0.06, top(z0) - 0.06, top(z1) - 0.06
            if k % 2 == 0:
                tris.append(((z0 - d, lo0 + d), (z1 + d, lo1 + d), (zm, (hi0 + hi1) / 2 - d)))
            else:
                tris.append(((z0 - d, hi0 - d), (z1 + d, hi1 - d), (zm, (lo0 + lo1) / 2 + d)))
        decal("GunTruss" + tag, tris, mapping, 0, "dark", parent)
    # Muylu yanakları (kolun kuleye bağlandığı yuvarlak göbekler)
    for side in (-1, 1):
        cylinder("GunCheek" + ("L" if side < 0 else "R"), g + Vector((side * 0.36, 0, 0)), g + Vector((side * 0.42, 0, 0)), 0.30,
                 "paint", parent, sides=20)
    # Namlular: kol ucunda yan yana, beşik bileziği, namlu ve iri köşeli namlu ağzı
    tip = g + Vector((0, 0.14, -ARM_LENGTH))
    for side, tag in ((-1, "L"), (1, "R")):
        b = tip + Vector((side * 0.15, 0, 0))
        cylinder("GunCollar" + tag, b + Vector((0, 0, 0.25)), b + Vector((0, 0, -0.12)), 0.085, "dark", parent, sides=12)
        cylinder("GunBarrel" + tag, b + Vector((0, 0, -0.10)), b + Vector((0, 0, -BARREL)), 0.048, "dark", parent, sides=12)
        cylinder("GunJacket" + tag, b + Vector((0, 0, -0.35)), b + Vector((0, 0, -0.62)), 0.068, "dark", parent, sides=8)
        cylinder("GunMuzzle" + tag, b + Vector((0, 0, -BARREL + 0.02)), b + Vector((0, 0, -BARREL - 0.36)), 0.098, "dark", parent,
                 sides=8, sharp_deg=30.0)


# --- Komuta aracı --------------------------------------------------------------------------------

def build_command(parent):
    base = P(0, ROOF, 0.35)
    solid("MastBase", [base + Vector((x, y, z)) for x, y, z in mirrored([Vector((0.58, 0.0, -0.45)), Vector((0.58, 0.0, 0.50)),
                                                                          Vector((0.46, 0.62, -0.35)), Vector((0.46, 0.62, 0.42))])],
          "paint", parent)
    box("MastHead", base + Vector((-0.36, 0.62, -0.30)), base + Vector((0.36, 1.00, 0.34)), "paint", parent)
    box("MastWindow", base + Vector((-0.20, 0.70, -0.315)), base + Vector((0.20, 0.90, -0.30)), "glass", parent)
    axis = base + Vector((0, 1.02, 0.02))
    marker("RadarAxis", axis, parent)
    cylinder("RadarJoint", axis, axis + Vector((0, 0.14, 0)), 0.16, "metal", parent, sides=16)
    tilt = Matrix.Rotation(math.radians(-12.0), 3, "X")   # panel üstü geriye yatık
    centre = axis + Vector((0, 0.56, -0.04))
    panel = [Vector((x, y, z)) for x in (-0.86, 0.86) for y in (-0.38, 0.38) for z in (-0.11, 0.11)]
    solid("RadarPanel", [centre + tilt @ p for p in panel], "paint", parent)
    back = [Vector((x, y, z)) for x in (-0.45, 0.45) for y in (-0.22, 0.22) for z in (0.11, 0.33)]
    solid("RadarBack", [centre + tilt @ p for p in back], "paint", parent)
    face = [Vector((x, y, -0.115)) for x in (-0.80, 0.80) for y in (-0.33, 0.33)] + [Vector((x, y, -0.125)) for x in (-0.80, 0.80) for y in (-0.33, 0.33)]
    solid("RadarFace", [centre + tilt @ p for p in face], "grille", parent)
    # Arkada iki uzun telsiz anteni
    for side in (-1, 1):
        foot = P(side * 1.22, ROOF, 2.35)
        cylinder("HullAntennaBase" + ("L" if side < 0 else "R"), foot, foot + Vector((0, 0.16, 0)), 0.05, "dark", parent, sides=10)
        cylinder("HullAntenna" + ("L" if side < 0 else "R"), foot, foot + Vector((0, 2.7, 0)), 0.012, "dark", parent, sides=6)


def vehicle(name, x):
    global OFFSET
    OFFSET = Vector((x, 0, 0))
    root = empty(name)
    marker(name + "Origin", P(0, 0, 0), root)
    build_hull("", root)
    build_running_gear("", root)
    return root


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    weapon = vehicle("Weapon", 0.0)
    build_turret(weapon)
    command = vehicle("Command", COMMAND_X)
    build_command(command)
    # Aynı adlı parçalar Blender'da .001 alır; oyun parçaları öneklerle ayırır, araç kökü ayrı tutulur.
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("KORKUT parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


if __name__ == "__main__":   # HİSAR A betiği şasi parçaları için içe aktarır
    main()
