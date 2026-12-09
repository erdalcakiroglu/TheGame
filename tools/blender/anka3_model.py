"""TUSAŞ ANKA-3 görünüm modelini kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/anka3_model.py -- assets/models/aircraft/anka3.glb

Ölçüler (üretici teknik sayfası): boy 8,9 m, kanat açıklığı 13,1 m, yükseklik 2,5 m. Biçim kullanıcının topladığı
fotoğraflardan (yalnızca ölçü ve biçim için; oyuna resim eklenmez). Koordinatlar Godot düzenindedir (x sağ,
y yukarı, burun -z); gövde merkezi y = 0, tekerlek altı y = -GROUND. Parçaların dönüşümü birimdir, UV metredir.
Malzeme adları oyunda kendi malzemeleriyle değiştirilir (scripts/view3d/aircraft/anka3.gd).

Uçak tek parça "karışık gövde-kanat"tır: soldan sağa kanat kesitleri birleştirilir; ortadaki kesitler kalın ve
sivri burunlu (gövde), dışa doğru ince kanat profiline geçer. Sırtta burnun arkasında hava girişi, arkada
yuvarlak lüle, kanat uçlarında dik plakalar, firar kenarında iki parça elevon.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402

from mathutils import Vector  # noqa: E402

GROUND = 1.74
BODY_RING = 64
NOSE_Z = -4.45
SWEEP = math.tan(math.radians(50.0))   # hücum kenarı ok açısı
ANHEDRAL = math.tan(math.radians(3.5))  # gövde omzundan sonra kanat hafif aşağı

# Yarım açıklık kesitleri: x, firar kenarı z, üst kalınlık, alt kalınlık (veterin payı), gövde payı (1: sivri
# burunlu kalın gövde profili, 0: NACA kanat profili). Hücum kenarı NOSE_Z + x·tan(50°).
PLAN = [
    (-0.35, 4.02, 0.042, 0.049, 1.0),   # ayna satırı: ortadaki yumuşatma simetrik olsun diye
    (0.00, 4.05, 0.042, 0.050, 1.0),
    (0.35, 4.02, 0.042, 0.049, 1.0),
    (0.75, 3.93, 0.041, 0.046, 1.0),
    (1.10, 3.80, 0.036, 0.040, 0.8),
    (1.45, 3.79, 0.031, 0.028, 0.4),
    (1.90, 3.79, 0.024, 0.020, 0.1),
    (3.20, 3.81, 0.022, 0.018, 0.0),
    (5.00, 3.86, 0.025, 0.020, 0.0),
    (6.20, 3.90, 0.030, 0.025, 0.0),
    (6.55, 3.92, 0.030, 0.025, 0.0),
]
BODY_PEAK = 0.32   # gövde profilinin en kalın yeri (veterin payı)

# Elevonlar: firar kenarında iki parça (iç ve dış); arada kesik. Oyun "<ad>HingeA" → "<ad>HingeB" ekseninde döndürür.
ELEVONS = (("ElevonIn", 1.95, 3.90), ("ElevonOut", 3.90, 5.75))
ELEVON_CUT = (0.855, 0.87)   # sabit kanadın bittiği / elevonun başladığı veter payı

# Sırt kamburu: önü hava girişi, arkası lüle kaportası; altı gövdeye gömülür. z, yarı genişlik, üst y, alt y
SPINE = [   # ... ve son sütun: aşağı doğru genişleme (yanların eğimi). Fotoğraflarda kambur arkaya dek geniş ve
    (-2.80, 0.46, 0.76, 0.0, 0.45),   # yüksek kalır, yanları dik düz yüzlüdür; lüle kamburun arka yüzüne gömülüdür.
    (-2.40, 0.66, 0.81, 0.0, 0.75),
    (-1.40, 0.88, 0.84, 0.0, 0.95),
    (0.00, 0.94, 0.81, 0.0, 0.95),
    (1.50, 0.88, 0.76, 0.0, 0.85),
    (2.70, 0.76, 0.70, 0.0, 0.7),
    (3.50, 0.62, 0.66, 0.02, 0.5),
    (4.02, 0.52, 0.63, 0.06, 0.35),
]
# Ön gövde sırtı: burundan hava girişinin alt dudağına yükselen kırımlı sırt. z, yarı genişlik, üst y, genişleme
FOREBODY = [
    (-4.36, 0.03, 0.03, 0.4),
    (-3.90, 0.20, 0.17, 0.8),
    (-3.30, 0.36, 0.28, 1.0),
    (-2.84, 0.44, 0.31, 1.0),
]
SPINE_SLOPE = 1.3   # yan yüzün biçimi: 1 düz eğik yüz (fotoğraftaki köşeli kambur), 2 içe kavisli
SPINE_ROUND = (4.6, 8.0)   # süperelips üsleri: üst düz güverte, yanlarda belirgin kırım; alt düz
INTAKE_LIP = (0.07, 0.07)   # dudak payı: yandan, üstten (m)
NOZZLE = (Vector((0.0, 0.31, 3.80)), Vector((0.0, 0.31, 4.34)), 0.31)   # lüle başı, ucu, yarıçap (koyu, kısa)

AFT_FAIRING = (2.10, 2.95, 0.30, 0.14)   # sırt arkasındaki koyu kaporta: z başı, z sonu, yarı genişlik, yükseklik

NOSE_GEAR = (Vector((0.0, -GROUND + 0.20, -2.62)), 0.20, 0.12)   # iki teker: merkez, yarıçap, genişlik
MAIN_GEAR = (Vector((1.85, -GROUND + 0.34, 0.62)), 0.34, 0.20)

COLORS = {
    "skin": (0.30, 0.33, 0.37, 1.0),
    "skin_light": (0.40, 0.43, 0.47, 1.0),
    "skin_dark": (0.24, 0.25, 0.27, 1.0),
    "stripe": (0.62, 0.64, 0.66, 1.0),
    "dark": (0.04, 0.04, 0.05, 1.0),
    "nozzle": (0.08, 0.08, 0.09, 1.0),
    "metal": (0.40, 0.41, 0.43, 1.0),
    "rubber": (0.03, 0.03, 0.035, 1.0),
    "glass": (0.02, 0.05, 0.09, 1.0),
    "red": (0.72, 0.06, 0.07, 1.0),
    "white": (0.93, 0.93, 0.92, 1.0),
}
model_kit.COLORS.update(COLORS)
model_kit.AO_DISTANCE = 1.2


def leading(x):
    return NOSE_Z + abs(x) * SWEEP


def chord_y(x):
    """Veter çizgisinin yüksekliği: gövde omzundan (x 1,1) sonra hafif aşağı açı."""
    return -max(abs(x) - 1.1, 0.0) * ANHEDRAL


def body_shape(x):
    """Kalın gövde profili: önde sivri (parabol), en kalın yerden sonra firar kenarına yumuşak iniş."""
    x = min(max(x, 0.0), 1.0)
    if x < BODY_PEAK:
        u = 1 - x / BODY_PEAK
        return 1 - u * u
    return 1 - 0.97 * smoothstep(BODY_PEAK, 1.0, x)


def thickness(x, body):
    return body * body_shape(x) + (1 - body) * naca(x)


def section(row, side, n=BODY_RING, x0=0.0, x1=1.0):
    """Bir açıklık kesiti: üst ve alt yüz ayrı kalınlıkta; x0, x1 yalnız bu veter aralığı (elevon kesimi)."""
    x, te, upper, lower, body = row
    le = leading(x)
    chord = te - le
    y = chord_y(x)
    half = n // 2
    ring = []
    for j in range(n):
        top = j <= half
        u = (1 - math.cos(math.pi * (j / half if top else (n - j) / half))) / 2
        u = x0 + (x1 - x0) * u
        t = thickness(u, body) * chord * (upper if top else -lower)
        ring.append(Vector((side * x, y + t, le + chord * u)))
    return ring


def surface_y(x, z, top=True):
    """Gövde-kanat yüzeyinin (x, z) noktasındaki yüksekliği (kesitlerle aynı biçim)."""
    rows = [r for r in smooth_rows(PLAN, 6) if r[0] >= 0.0]
    x = abs(x)
    for a, b in zip(rows, rows[1:]):
        if a[0] <= x <= b[0]:
            t = (x - a[0]) / (b[0] - a[0])
            row = tuple(a[i] + (b[i] - a[i]) * t for i in range(5))
            break
    else:
        row = rows[-1]
    le = leading(x)
    chord = row[1] - le
    u = (z - le) / chord
    if u < 0.0 or u > 1.0:
        return chord_y(x)
    return chord_y(x) + thickness(u, row[4]) * chord * (row[2] if top else -row[3])


def build_body():
    rows = [r for r in smooth_rows(PLAN, 6) if r[0] >= -1e-6]
    cuts = [min(range(len(rows)), key=lambda i, x=x: abs(rows[i][0] - x)) for x in (ELEVONS[0][1], ELEVONS[0][2], ELEVONS[1][2])]
    first, middle, last = cuts
    # Orta parça: sol elevon başlangıcından sağınkine tam veter (gövde dahil)
    centre = [(-r[0],) + tuple(r[1:]) for r in reversed(rows[1:first + 1])] + rows[:first + 1]
    loft("Body", [section(r, 1.0) for r in centre], "skin", sharp_deg=50.0)
    for side, tag in ((-1, "L"), (1, "R")):
        def rings(part, x0=0.0, x1=1.0, side=side):
            return [section(r, side, x0=x0, x1=x1) for r in part]
        loft("WingMid" + tag, rings(rows[first:last + 1], 0.0, ELEVON_CUT[0]), "skin", sharp_deg=50.0)
        loft("WingTip" + tag, rings(rows[last:]), "skin", sharp_deg=50.0)
        for (name, _, _), (a, b) in zip(ELEVONS, ((first, middle), (middle, last))):
            loft(name + tag, rings(rows[a:b + 1], ELEVON_CUT[1], 1.0), "skin", sharp_deg=50.0)
            for hinge, i in (("HingeA", a), ("HingeB", b)):
                x = rows[i][0]
                le = leading(x)
                marker(name + tag + hinge, (side * x, chord_y(x), le + (rows[i][1] - le) * ELEVON_CUT[1]))
        # Kanat ucunda dik plaka
        x = 6.43
        base = surface_y(x, 3.66) - 0.01
        loft("TipFin" + tag, [airfoil(Vector((side * x, base, 3.44)), Vector((0, 0, 0.44)), Vector((1, 0, 0)), 0.035, 0.035, 20),
                              airfoil(Vector((side * x, base + 0.40, 3.52)), Vector((0, 0, 0.34)), Vector((1, 0, 0)), 0.035, 0.035, 20)],
             "skin", sharp_deg=60.0)
        marker("Strobe" + tag, (side * x, base + 0.43, 3.66))   # dik plakanın tepesinde beyaz çakar


def spine_ring(z, hw, top, bottom, flare, n=56, rounding=SPINE_ROUND):
    """Süperelips kesit; aşağı doğru flare oranında genişler (kamburun yanları eğimle kanada iner)."""
    cy = (top + bottom) / 2
    ring = superellipse_ring(0.0, cy, z, hw, top - cy, cy - bottom, n, *rounding)
    for p in ring:
        low = 1 - min(max((p.y - bottom) / (top - bottom), 0.0), 1.0)
        p.x *= 1 + flare * low ** SPINE_SLOPE
    return ring


def build_spine():
    """Sırt kamburu: ön yüzü hava girişi (dudak + koyu kanal), arkası lüle kaportası."""
    z, hw, top, bottom, flare = SPINE[0]
    side, over = INTAKE_LIP
    lip = spine_ring(z, hw - side, top - over, bottom, flare)
    loft("Spine", [lip] + [spine_ring(*row) for row in smooth_rows(SPINE, 5)], "skin", caps=(False, True), sharp_deg=32.0)
    duct = [lip] + [spine_ring(z + 0.3 * k, hw - side - 0.05 * k, top - over - 0.06 * k, bottom, flare) for k in (1, 2)]
    inside = loft("IntakeDuct", duct, "dark", caps=(False, True))
    inside.data.flip_normals()   # kanal içeriden görünür: yüzler içe bakar
    # Ön gövde sırtı: kesitin üstü köşeli (burundan girişe uzanan kırım), altı gövdeye gömülü
    loft("Forebody", [spine_ring(z, hw, top, -0.1, flare, 40, (1.6, 8.0)) for z, hw, top, flare in smooth_rows(FOREBODY, 4)],
         "skin", sharp_deg=40.0)


def spine_top(z):
    """Kamburun z'deki üst yüksekliği (kesit tablosuyla aynı yumuşatma)."""
    rows = smooth_rows(SPINE, 5)
    for a, b in zip(rows, rows[1:]):
        if a[0] <= z <= b[0]:
            return a[2] + (b[2] - a[2]) * (z - a[0]) / (b[0] - a[0])
    return rows[0][2] if z < rows[0][0] else rows[-1][2]


def build_exhaust():
    """Kısa koyu lüle: kamburun arka yüzünden biraz taşar, ağzında kalın dudak ve derin koyu iç."""
    a, b, r = NOZZLE
    loft("Nozzle", tube_rings([(a, r), (b - Vector((0, 0, 0.06)), r), (b, r * 0.97)], 32), "nozzle", sharp_deg=50.0)
    cylinder("NozzleLiner", b - Vector((0, 0, 0.22)), b + Vector((0, 0, 0.002)), r * 0.80, "dark", sides=32)


def build_details():
    # Burun pitot borusu
    cylinder("Probe", (0.0, 0.0, NOSE_Z + 0.08), (0.0, 0.0, NOSE_Z - 0.62), 0.012, "metal", sides=8)
    # Burun altında elektro-optik hedefleme penceresi
    sphere("SensorWindow", (0.0, surface_y(0.0, -3.35, False) + 0.02, -3.35), 1.0, "glass", scale=(0.16, 0.07, 0.24))
    # Sırt antenleri: girişin üstünde öne yatık açık renkli bıçak, arkada koyu kaporta üstünde ince dik anten
    y = spine_top(-2.15) - 0.02
    loft("AntennaFront", [airfoil(Vector((0, y, -2.15)), Vector((0, 0, 0.30)), Vector((1, 0, 0)), 0.07, 0.07, 16),
                          airfoil(Vector((0, y + 0.30, -2.30)), Vector((0, 0, 0.14)), Vector((1, 0, 0)), 0.07, 0.07, 16)],
         "skin_light")
    za, zb, hw, h = AFT_FAIRING
    y = spine_top((za + zb) / 2) - 0.03
    loft("AftFairing", [superellipse_ring(0.0, y + h / 2, z, w, h / 2, h / 2, 28, 6.0, 6.0)
                        for z, w in ((za, hw * 0.4), (za + 0.08, hw), (zb - 0.08, hw), (zb, hw * 0.4))], "dark", sharp_deg=40.0)
    cylinder("AntennaAft", (0.0, y + h - 0.01, zb - 0.22), (0.0, y + h + 0.30, zb - 0.25), 0.018, "dark", sides=8)
    sphere("AntennaAftTip", (0.0, y + h + 0.30, zb - 0.25), 0.03, "dark")
    # Kırmızı döner ışıklar: sırtta lülenin önünde, karında iki takım arasında
    marker("BeaconTop", (0.0, spine_top(3.3) + 0.02, 3.3))
    marker("BeaconBelly", (0.0, surface_y(0.0, -0.4, False) - 0.03, -0.4))
    for z in (-1.2, 1.6):
        y = surface_y(0.0, z, False) + 0.02
        loft("BellyAntenna%d" % int(z * 10 + 20), [airfoil(Vector((0, y, z)), Vector((0, 0, 0.16)), Vector((1, 0, 0)), 0.07, 0.07, 16),
                                                   airfoil(Vector((0, y - 0.12, z + 0.06)), Vector((0, 0, 0.08)), Vector((1, 0, 0)), 0.07, 0.07, 16)],
             "dark")


def door(name, parent, hinge_a, hinge_b, down, mat="skin"):
    """İnce kapak: menteşe çizgisinden down kadar sarkar (açık takım kapağı)."""
    a, b, d = Vector(hinge_a), Vector(hinge_b), Vector(down)
    side = (b - a).cross(d).normalized() * 0.012
    rings = [[a - side, b - side, b + d - side, a + d - side], [a + side, b + side, b + d + side, a + d + side]]
    return loft(name, rings, mat, parent, sharp_deg=30.0)


def hinge(name, a, b, parent):
    """Takım menteşesi: oyun "<ad>HingeA" → "<ad>HingeB" ekseninde katlar."""
    marker(name + "HingeA", a, parent)
    marker(name + "HingeB", b, parent)


def build_gear():
    gear = empty("Gear")
    # Burun takımı: dik bacak, iki küçük teker, iki yanda açık kapak
    c, r, w = NOSE_GEAR
    top = Vector((0.0, surface_y(0.0, c.z, False) + 0.05, c.z - 0.10))
    knee = Vector((0.0, c.y + 0.32, c.z - 0.02))
    hinge("NoseLeg", top + Vector((-0.1, 0, 0)), top + Vector((0.1, 0, 0)), gear)
    tube("NoseLeg", [(top, 0.06), (knee, 0.055), (knee + Vector((0, -0.08, 0.0)), 0.045)], "metal", gear, 14)
    tube("NoseStrut", [(top + Vector((0, -0.05, 0.55)), 0.03), (knee + Vector((0, 0.35, 0.04)), 0.03)], "metal", gear, 10)
    tube("NoseAxle", [(c + Vector((-0.20, 0, 0)), 0.025), (c + Vector((0.20, 0, 0)), 0.025)], "metal", gear, 10)
    tube("NoseFork", [(knee + Vector((0, -0.05, 0)), 0.04), (c + Vector((0, 0.06, 0)), 0.035)], "metal", gear, 10)
    for side, tag in ((-1, "L"), (1, "R")):
        wheel("Nose" + tag, gear, c + Vector((side * 0.13, 0, 0)), r, w)
        y = surface_y(0.0, c.z, False)
        a, b = (side * 0.24, y + 0.02, c.z - 0.55), (side * 0.24, y + 0.02, c.z + 0.35)
        door("NoseDoor" + tag, gear, a, b, (side * 0.10, -0.42, 0))
        hinge("NoseDoor" + tag, a, b, gear)
    # Ana takım: kanat altından inen bacak, tek büyük teker, dışta büyük kapak
    c, r, w = MAIN_GEAR
    for side, tag in ((-1, "L"), (1, "R")):
        hub = Vector((side * c.x, c.y, c.z))
        x_leg = side * (c.x - w * 0.5 - 0.06)
        root = Vector((x_leg, surface_y(c.x, c.z - 0.15, False) + 0.05, c.z - 0.15))
        foot = Vector((x_leg, hub.y + 0.05, hub.z))
        hinge("MainLeg" + tag, root + Vector((0, 0, -0.1)), root + Vector((0, 0, 0.1)), gear)
        tube("MainLeg" + tag, [(root, 0.075), (root.lerp(foot, 0.6), 0.065), (foot, 0.05)], "metal", gear, 14)
        tube("MainBrace" + tag, [(root + Vector((side * 0.02, -0.02, 0.55)), 0.035), (root.lerp(foot, 0.55), 0.035)], "metal", gear, 10)
        tube("MainAxle" + tag, [(foot, 0.035), (hub, 0.035)], "metal", gear, 10)
        wheel("Main" + tag, gear, hub, r, w)
        cylinder("Brake" + tag, hub - Vector((side * w * 0.55, 0, 0)), hub - Vector((side * w * 0.42, 0, 0)), r * 0.45, "dark", gear)
        y = surface_y(c.x + 0.45, c.z, False)
        a, b = (side * (c.x + 0.45), y + 0.02, c.z - 0.55), (side * (c.x + 0.45), y + 0.02, c.z + 0.45)
        door("MainDoor" + tag, gear, a, b, (side * 0.12, -0.62, 0))
        hinge("MainDoor" + tag, a, b, gear)


# İşaretler: kamburun arka yanlarında bayrak (direk tarafı öne), kanat üstünde kokart, dış kanatta hücum
# kenarına paralel açık şerit, kamburun üstünde koyu panel. Hepsi yüzeye ışınla oturtulan ince ağlardır.
FLAG = (2.18, 0.40, 0.24)         # bayrağın direk tarafı z, merkez y, yükseklik (m)
ROUNDEL = (4.55, 2.80, 0.20)      # x, z, dış yarıçap
LE_STRIPE = (2.6, 6.05, 0.42, 0.05)   # x başı, x sonu, hücum kenarından geriye (z), genişlik
SPINE_PANEL = (-1.85, 0.75, 0.68)     # z başı, z sonu, yarı genişlik


def build_markings():
    import bpy
    names = ["Body", "Spine", "Forebody"] + ["%s%s" % (n, t) for n in ("WingMid", "WingTip", "ElevonIn", "ElevonOut") for t in "LR"]
    tree = surface_tree(*[bpy.data.objects[n] for n in names])
    z0, yc, g = FLAG
    for side, tag in ((-1, "L"), (1, "R")):
        turkish_flag("Flag" + tag, projector(tree, (0, yc, z0), (0, 0, 1), (0, 1, 0), (-side, 0, 0)), g)
    x, z, r = ROUNDEL
    for side, tag in ((-1, "L"), (1, "R")):
        on_wing = projector(tree, (side * x, 2.0, z), (1, 0, 0), (0, 0, -1), (0, -1, 0))
        decal("Roundel%sOuter" % tag, disc_tris(0.0, 0.0, r), on_wing, 0, "red")
        decal("Roundel%sRing" % tag, disc_tris(0.0, 0.0, r * 0.7), on_wing, 1, "white")
        decal("Roundel%sCore" % tag, disc_tris(0.0, 0.0, r * 0.36), on_wing, 2, "red")
    x0, x1, back, width = LE_STRIPE
    along = Vector((1.0, 0.0, SWEEP)).normalized()
    length = (x1 - x0) / along.x
    for side, tag in ((-1, "L"), (1, "R")):
        start = (side * x0, 2.0, leading(x0) + back)
        line = projector(tree, start, Vector((side * along.x, 0, along.z)), (0, 0, 1), (0, -1, 0))
        decal("Stripe" + tag, rect_tris(0.0, length, -width / 2, width / 2, 32, 1), line, 0, "stripe")
    za, zb, hw = SPINE_PANEL
    top = projector(tree, (0, 2.0, za), (1, 0, 0), (0, 0, 1), (0, -1, 0), lift=0.006)
    decal("SpinePanel", rect_tris(-hw, hw, 0.0, zb - za, 32, 48), top, 0, "skin_dark")


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build_body()
    build_spine()
    build_exhaust()
    build_details()
    build_gear()
    build_markings()
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("ANKA3 parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


main()
