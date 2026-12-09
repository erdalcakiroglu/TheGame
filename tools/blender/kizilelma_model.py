"""Bayraktar Kızılelma görünüm modelini kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/kizilelma_model.py -- assets/models/aircraft/kizilelma.glb

Ölçüler (üretici teknik sayfası): boy 14,5 m (burun pitotu hariç), kanat açıklığı 10 m, yükseklik 3,5 m, tek
turbofan. Biçim kullanıcının topladığı fotoğraf ve çizimlerden (yalnızca ölçü ve biçim için; oyuna resim eklenmez).
Koordinatlar Godot düzenindedir (x sağ, y yukarı, burun -z); kanat düzlemi y = 0, tekerlek altı y = -GROUND.
Parçaların dönüşümü birimdir, UV metredir. Malzeme adları oyunda kendi malzemeleriyle değiştirilir
(scripts/view3d/aircraft/kizilelma.gd). Mühimmat ve jet izi oyunda koddan eklenir; modelde yerleri işaretlidir.

Uçak: kenar çizgili (keskin yan kenarlı) uzun gövde ve sivri burun, uzun pitot; gövdenin alt yanlarında öne
eğik ağızlı yamuk hava girişleri, hemen arkalarında ön kanatçıklar (kanard); hücum kenarı geriye, firar kenarı
hafif öne çekik kanat; lülenin iki yanında kuyruğa uzanan omuzlar ve üstlerinde dışa ~30° eğik çift dikey kuyruk;
tek yuvarlak lüle; üç tekerlekli takım.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402

from mathutils import Vector  # noqa: E402

GROUND = 1.75   # kanat düzleminden tekerlek altına (dikey kuyruk ucu +1,74: toplam yükseklik 3,5 m)

# Gövde kesitleri: z, kenar çizgisi yarı genişliği, kenar çizgisi y, üst y, alt y, alt yarı genişlik.
# Üst yarı kubbe, alt yarı köşeli kutu; ikisi kenar çizgisinde açılı birleşir (keskin kenar).
FUSELAGE = [   # burun yassı ve geniş (önden "ördek gagası"), alt gövde derin
    (-7.25, 0.03, 0.00, 0.03, -0.03, 0.03),
    (-6.90, 0.24, -0.02, 0.14, -0.14, 0.16),
    (-6.30, 0.50, -0.03, 0.30, -0.28, 0.32),
    (-5.45, 0.75, -0.04, 0.48, -0.44, 0.44),
    (-4.55, 0.94, -0.04, 0.62, -0.58, 0.52),
    (-3.55, 1.07, -0.03, 0.70, -0.70, 0.56),
    (-2.50, 1.17, -0.02, 0.73, -0.78, 0.60),
    (-1.30, 1.27, 0.00, 0.73, -0.83, 0.84),
    (0.00, 1.33, 0.00, 0.71, -0.85, 1.06),
    (1.50, 1.33, 0.00, 0.67, -0.84, 1.08),
    (3.00, 1.26, 0.01, 0.61, -0.78, 1.02),
    (4.30, 1.12, 0.02, 0.54, -0.66, 0.90),
    (5.40, 0.88, 0.03, 0.47, -0.52, 0.70),
    (6.20, 0.64, 0.03, 0.43, -0.45, 0.54),
    (6.70, 0.50, 0.03, 0.40, -0.40, 0.46),
]
UPPER_P = 2.2       # üst kubbenin süperelips üssü
CHINE_ANGLE = 22.0  # kenar çizgisinde üst yüzün eğimi (derece; 0 olsa kenar yuvarlanır)
LOWER_P = 3.6       # alt yarının köşeliliği

# Sırt (orta çıkıntı): z, yarı genişlik, yükseklik.
SPINE = [(-5.60, 0.04, 0.0), (-4.80, 0.20, 0.06), (-2.50, 0.26, 0.08), (2.50, 0.24, 0.07), (5.60, 0.16, 0.03), (6.40, 0.04, 0.0)]

# Hava girişi (her yanda): ağız z'si, ağzın öne eğimi (üst dudak alttan bu kadar önde), arka ucu.
INTAKE = (-3.05, 0.35, -0.55)

# Kanat yarısı: x, hücum kenarı z, veter, veter çizgisi y, kalınlık (veterin payı). Kök gövdenin içindedir.
WING = [
    (0.90, -1.55, 6.60, 0.00, 0.045),
    (1.40, -0.90, 5.95, 0.00, 0.040),
    (2.60, 0.30, 4.48, -0.02, 0.040),
    (3.80, 1.50, 3.00, -0.045, 0.038),
    (5.00, 2.70, 1.40, -0.07, 0.035),
]
# Kumanda yüzeyleri: oyun her yüzeyi "<ad>HingeA" → "<ad>HingeB" ekseninde döndürür (kizilelma.gd).
FLAP_SPAN = (1.60, 3.00)      # iç flaperon (en yakın kesite oturur)
FLAP_CUT = (0.80, 0.82)
AILERON_SPAN = (3.40, 4.60)   # dış kanatçık (flaperonla arada bir kesit)
AILERON_CUT = (0.74, 0.76)

# Ön kanatçık (kanard) yarısı: x, hücum kenarı z, veter, y, kalınlık. Tümü döner (mil veterin %40'ında).
CANARD = [
    (0.85, -2.95, 1.95, 0.02, 0.040),
    (1.30, -2.65, 1.65, 0.05, 0.040),
    (2.60, -1.55, 0.62, 0.17, 0.035),
]
CANARD_PIVOT = 0.40

# Kuyruk omuzları: lülenin iki yanında kuyruğa uzanan kutu biçimli uzantılar (x merkez, kesitler z, yarı genişlik,
# üst, alt).
BOOM_X = 1.05
BOOM = [(3.00, 0.30, 0.14, 0.16), (4.20, 0.42, 0.24, 0.30), (6.40, 0.42, 0.24, 0.28), (7.05, 0.38, 0.18, 0.20),
        (7.25, 0.32, 0.06, 0.08)]

# Dikey kuyruklar: omuzların üstünde, dışa FIN_CANT eğik. Kesitler eğik düzlemde: s (kökten uzaklık), hücum kenarı
# z, veter, kalınlık (m).
FIN_ROOT = (1.14, 0.20)   # kök x, y (omuzun üstü)
FIN_CANT = 30.0
FIN = [(-0.15, 4.30, 2.95, 0.08), (0.00, 4.45, 2.78, 0.075), (0.90, 5.30, 1.95, 0.06), (1.78, 6.10, 1.18, 0.045)]
RUDDER_SPAN = (0.25, 1.55)
RUDDER_CUT = (0.70, 0.72)

# Lüle: z, dış yarıçap; iç koyu disk z'si ve yarıçapı. Oyun jet izini NOZZLE_END noktasına koyar (kizilelma.gd).
NOZZLE = [(6.50, 0.44), (6.85, 0.43), (7.00, 0.41)]
NOZZLE_INNER = (6.88, 0.35)

# Kanat altı istasyonları: x (kanat boyunca). Mühimmat merkezi pilonun STORE_DROP altında ("Station<sıra>").
STATIONS = (2.35, 3.45)
STORE_DROP = 0.34
STORE_TOP = 0.10

# Teker boyu uçuş fotoğrafından (gövde boyuna oranla): ana lastik ~0,6 m, burun ~0,44 m çap. Bacak ve jantlar
# fotoğraflardaki gibi açık renk ("gear").
NOSE_WHEEL = (Vector((0.0, -GROUND + 0.22, -3.75)), 0.22, 0.13)   # merkez, yarıçap, genişlik
MAIN_WHEEL = (Vector((1.30, -GROUND + 0.30, 1.15)), 0.30, 0.18)
# Katlanır takım (fotoğraflar: bacaklar karındaki yuvalara girer). Burun bacağı öne katlanır; ana bacaklar ileri ve
# içe dönerek hava kanallarının altındaki yuvalara girer. Eksen, tekerin tümüyle gövdeye gireceği biçimde sayısal
# aramayla seçildi (sağ bacak; solda y ve z işareti ters). Açılar kizilelma.gd RETRACT ile aynı tutulur.
NOSE_BAY = (-4.90, -3.60)
NOSE_DOOR_X = 0.16             # burun kapakları dış kenarından menteşeli, ortada birleşir
MAIN_ROOT_X = 0.80             # ana bacak kökü (gövde altı yüzeyinde)
MAIN_BAY = (-0.16, 1.21)
MAIN_DOOR = (0.67, 1.06)       # ana kapak: iç kenar (menteşe) ve dış kenar x'i
# Ana bacak ekseni gövde ağına karşı sayısal aramayla bulundu: katlı takım gövdenin alt yarısında, yüzeyin en az
# 0,5 cm içinde kalır; iki teker ortada çakışmaz; teker yuvaya yalnız alttaki ağızdan (MAIN_BAY, MAIN_DOOR) girer.
MAIN_FOLD_AXIS = (0.917, 0.391, -0.080)   # sağ bacak; sol aynalanır (y, z işareti döner); açı kizilelma.gd RETRACT'ta (125°)

# İşaretler (fotoğraflardan; firma yazısı, logosu ve kuyruk amblemi konmaz).
FLAG = (1.25, 0.20, 0.30)              # iki dikey kuyruğun dış yüzü: kökten uzaklık, hücum kenarından geri, yükseklik
WING_ROUNDEL = (-4.00, 2.55, 0.32)     # yalnız sol kanadın üstü: x, z, yarıçap (düşük görünürlüklü beyaz)
NOSE_ROUNDEL = (-5.85, -0.20, 0.17)    # burnun iki yanı: z, y, yarıçap
SEAM = 0.05   # kumanda yüzeyi ek yeri: sabit yüzeyde menteşenin önünde ve iki yanında koyu çizgi genişliği
CHINE_STRIPE = (-5.70, -1.50, 0.07, 0.035)   # kenar çizgisi üstünde ince beyaz şerit: z başı, z sonu, kenardan içe, genişlik

COLORS = {
    "skin": (0.30, 0.31, 0.33, 1.0),
    "skin_dark": (0.22, 0.23, 0.25, 1.0),
    "dark": (0.04, 0.04, 0.05, 1.0),
    "nozzle": (0.10, 0.10, 0.11, 1.0),
    "metal": (0.55, 0.56, 0.58, 1.0),
    "rubber": (0.03, 0.03, 0.035, 1.0),
    "glass": (0.03, 0.06, 0.08, 1.0),
    "red": (0.72, 0.06, 0.07, 1.0),
    "white": (0.93, 0.93, 0.92, 1.0),
    "gear": (0.82, 0.83, 0.82, 1.0),
}
model_kit.COLORS.update(COLORS)
model_kit.AO_DISTANCE = 0.8


def body_rows():
    return smooth_rows(FUSELAGE, 6)


def lower_y(z, x):
    """Gövdenin alt yüzeyinin z kesitinde, |x| genişliğindeki y'si (chine_ring alt yarısıyla aynı eğri)."""
    cw, cy, top, bottom, lw = fuselage_at(z)
    x = min(abs(x), cw)
    lo, hi = 0.0, math.pi / 2   # th büyüdükçe x küçülür
    for _ in range(40):
        th = (lo + hi) / 2
        v = th / (math.pi / 2)
        xs = lw * math.cos(th) ** (2 / LOWER_P) + (cw - lw) * (1 - v) ** 3
        if xs > x:
            lo = th
        else:
            hi = th
    return cy - (cy - bottom) * math.sin((lo + hi) / 2) ** (2 / LOWER_P)


def fuselage_at(z):
    """Gövdenin z'deki (kenar yarı genişliği, kenar y, üst y, alt y, alt yarı genişlik) değeri."""
    rows = body_rows()
    for a, b in zip(rows, rows[1:]):
        if a[0] <= z <= b[0]:
            t = (z - a[0]) / (b[0] - a[0])
            return tuple(a[i] + (b[i] - a[i]) * t for i in range(1, 6))
    return rows[0][1:6] if z < rows[0][0] else rows[-1][1:6]


def chine_ring(z, cw, cy, top, bottom, lw, n=64):
    """Kenar çizgili kesit: üstte kubbe (kenarda CHINE_ANGLE eğimle başlar), altta köşeli kutu; ikisi kenar
    çizgisinde (cw, cy) açılı birleşir. Sıra +x kenarından yukarı, sola, aşağı (superellipse_ring ile aynı yön)."""
    th0 = math.radians(CHINE_ANGLE)
    p = UPPER_P
    c0, s0 = math.cos(th0) ** (2 / p), math.sin(th0) ** (2 / p)
    b = (top - cy) / (1 - s0)
    yc = top - b
    a = cw / c0
    half = n // 2
    ring = []
    for j in range(n):
        if j <= half:   # üst: +x kenarından -x kenarına
            u = j / half                       # 0 sağ kenar, 0,5 tepe, 1 sol kenar
            th = th0 + (math.pi / 2 - th0) * (1 - abs(2 * u - 1))
            x = a * math.cos(th) ** (2 / p) * (1 if u < 0.5 else -1)
            y = yc + b * math.sin(th) ** (2 / p)
        else:           # alt: -x kenarından +x kenarına
            u = (j - half) / half              # 0 sol kenar, 0,5 dip, 1 sağ kenar
            v = 1 - abs(2 * u - 1)             # 0 kenarda, 1 dipte
            th = v * math.pi / 2
            xs = lw * math.cos(th) ** (2 / LOWER_P)
            flare = (cw - lw) * (1 - v) ** 3   # kenar çizgisinin altında yüz hızla içe döner
            x = (xs + flare) * (-1 if u < 0.5 else 1)
            y = cy - (cy - bottom) * math.sin(th) ** (2 / LOWER_P)
        ring.append(Vector((x, y, z)))
    return ring


def wing_at(x, table=None):
    """Kanadın (ya da verilen tablonun) x'teki (hücum kenarı z, veter, veter çizgisi y)."""
    table = table or WING
    for a, b in zip(table, table[1:]):
        if a[0] <= x <= b[0]:
            t = (x - a[0]) / (b[0] - a[0])
            return tuple(a[i] + (b[i] - a[i]) * t for i in (1, 2, 3))
    return table[-1][1:4]


def build_fuselage():
    loft("Fuselage", [chine_ring(*row) for row in body_rows()], "skin", sharp_deg=50.0)
    # Hava girişleri: gövdenin alt yanında yamuk kanal; ağız öne eğik (üst dudak önde), içi koyu.
    z0, rake, z1 = INTAKE
    for side, tag in ((-1, "L"), (1, "R")):
        rings = []
        for k in range(7):
            t = k / 6
            z = z0 + (z1 - z0) * t
            cw, cy, _, bottom, lw = fuselage_at(z)
            fade = smoothstep(0.55, 1.0, t)   # arkada gövdenin geniş alt yarısına gömülür
            inner = 0.52 + 0.30 * fade
            top_y = cy - 0.05
            bot_y = bottom + 0.03 + 0.10 * fade
            outer_top = cw + 0.04 - 0.30 * fade
            outer_bot = outer_top - 0.30
            shift = rake * (1 - t)            # ağız düzlemi: üst kenar alt kenardan rake kadar önde
            pts = [(inner, top_y, z - shift), (outer_top, top_y, z - shift), (outer_bot, bot_y, z), (inner, bot_y, z)]
            rings.append([Vector((side * px, py, pz)) for px, py, pz in pts])
        loft("Intake" + tag, rings, "skin", caps=(False, True), sharp_deg=30.0)
        a, b2, c, d = rings[0]
        inset = 0.10
        mouth = [[p + Vector((0, 0, inset)) + (Vector((side * 0.0, 0, 0))) for p in (a, b2, c, d)],
                 [p + Vector((0, 0, inset + 0.02)) for p in (a, b2, c, d)]]
        loft("IntakeMouth" + tag, mouth, "dark", sharp_deg=30.0)
    # Sırt: burundan kuyruğa uzanan alçak orta sırt (fotoğraflarda gövdenin üstünü ikiye ayırır)
    spine = []
    for z, hw, h in smooth_rows(SPINE, 4):
        top = fuselage_at(z)[2]
        spine.append(superellipse_ring(0.0, top - 0.04, z, hw, h + 0.04, 0.04, 24, 2.0, 2.0))
    loft("Spine", spine, "skin", sharp_deg=40.0)
    # Burun altında elektro-optik pencere, sırtta ve karında antenler, uzun pitot (uçta açı kanatçıkları)
    _, cy, _, bottom, lw = fuselage_at(-5.55)
    loft("SensorWindow", [[Vector((x, bottom + 0.012, z)) for x, z in ((-0.10, -5.85), (0.10, -5.85), (0.12, -5.35), (-0.12, -5.35))],
                          [Vector((x, bottom - 0.004, z)) for x, z in ((-0.09, -5.83), (0.09, -5.83), (0.11, -5.37), (-0.11, -5.37))]],
         "glass", sharp_deg=30.0)
    for z, h in ((-4.40, 0.10), (0.90, 0.14)):
        top = fuselage_at(z)[2]
        loft("Antenna%d" % int(z * 10 + 80), [airfoil(Vector((0, top - 0.02, z)), Vector((0, 0, 0.20)), Vector((1, 0, 0)), 0.08, 0.08, 16),
                                               airfoil(Vector((0, top + h, z + 0.08)), Vector((0, 0, 0.10)), Vector((1, 0, 0)), 0.08, 0.08, 16)],
             "dark")
    bottom = fuselage_at(-1.8)[3]
    loft("BellyAntenna", [airfoil(Vector((0, bottom + 0.02, -1.8)), Vector((0, 0, 0.16)), Vector((1, 0, 0)), 0.08, 0.08, 16),
                          airfoil(Vector((0, bottom - 0.12, -1.74)), Vector((0, 0, 0.08)), Vector((1, 0, 0)), 0.08, 0.08, 16)], "dark")
    tube("Probe", [((0, 0.0, -7.20), 0.030), ((0, 0.0, -7.60), 0.022), ((0, 0.0, -8.75), 0.012), ((0, 0.0, -8.95), 0.004)],
         "metal", sides=10)
    for s in (-1, 1):
        loft("ProbeVane%d" % (s + 1), [airfoil(Vector((s * 0.01, 0, -8.62)), Vector((0, 0, 0.05)), Vector((0, 1, 0)), 0.2, 0.2, 12),
                                        airfoil(Vector((s * 0.06, 0, -8.60)), Vector((0, 0, 0.035)), Vector((0, 1, 0)), 0.2, 0.2, 12)],
             "metal")
    loft("ProbeVaneTop", [airfoil(Vector((0, 0.01, -8.62)), Vector((0, 0, 0.05)), Vector((1, 0, 0)), 0.2, 0.2, 12),
                          airfoil(Vector((0, 0.06, -8.60)), Vector((0, 0, 0.035)), Vector((1, 0, 0)), 0.2, 0.2, 12)], "metal")
    # Kuyruk omuzları ve lüle
    for side, tag in ((-1, "L"), (1, "R")):
        loft("Boom" + tag, [superellipse_ring(side * BOOM_X, 0.0, z, hw, top, bottom, 32, 3.6, 3.6)
                            for z, hw, top, bottom in smooth_rows(BOOM, 4)], "skin", sharp_deg=40.0)
    tube("Nozzle", [((0, 0.0, z), r) for z, r in NOZZLE], "nozzle", sides=40)
    z, r = NOZZLE_INNER
    cylinder("NozzleInner", (0, 0, z), (0, 0, z + 0.02), r, "dark", sides=40)
    marker("NozzleEnd", (0.0, 0.0, NOZZLE[-1][0]))


def lifting_rings(rows, side, x0=0.0, x1=1.0):
    out = []
    for x, le, chord, y, thick in rows:
        out.append(airfoil(Vector((side * x, y, le)), Vector((0, 0, chord)), Vector((0, 1, 0)), thick, thick, 40, x0=x0, x1=x1))
    return out


def build_wings():
    rows = smooth_rows(WING, 3)
    def nearest(x):
        return min(range(len(rows)), key=lambda i: abs(rows[i][0] - x))
    f0, f1, a0, a1 = nearest(FLAP_SPAN[0]), nearest(FLAP_SPAN[1]), nearest(AILERON_SPAN[0]), nearest(AILERON_SPAN[1])
    for side, tag in ((-1, "L"), (1, "R")):
        loft("WingRoot" + tag, lifting_rings(rows[:f0 + 1], side), "skin", sharp_deg=50.0)
        loft("WingInner" + tag, lifting_rings(rows[f0:f1 + 1], side, 0.0, FLAP_CUT[0]), "skin", sharp_deg=50.0)
        loft("Flap" + tag, lifting_rings(rows[f0:f1 + 1], side, FLAP_CUT[1], 1.0), "skin", sharp_deg=50.0)
        loft("WingMid" + tag, lifting_rings(rows[f1:a0 + 1], side), "skin", sharp_deg=50.0)
        loft("WingOuter" + tag, lifting_rings(rows[a0:a1 + 1], side, 0.0, AILERON_CUT[0]), "skin", sharp_deg=50.0)
        loft("Aileron" + tag, lifting_rings(rows[a0:a1 + 1], side, AILERON_CUT[1], 1.0), "skin", sharp_deg=50.0)
        loft("WingTip" + tag, lifting_rings(rows[a1:], side), "skin", sharp_deg=50.0)
        for part, i0, i1, cut in (("Flap", f0, f1, FLAP_CUT[1]), ("Aileron", a0, a1, AILERON_CUT[1])):
            for name, row in (("HingeA", rows[i0]), ("HingeB", rows[i1])):
                x, le, chord, y = row[:4]
                marker(part + tag + name, (side * x, y, le + chord * cut))
        x, le, chord, y = WING[-1][:4]
        marker("Strobe" + tag, (side * (x + 0.02), y, le + chord * 0.55))
    # Ön kanatçıklar: tümü döner; mil, kök veterinin CANARD_PIVOT payında.
    rows = smooth_rows(CANARD, 3)
    for side, tag in ((-1, "L"), (1, "R")):
        loft("Canard" + tag, lifting_rings(rows, side), "skin", sharp_deg=50.0)
        for name, row in (("HingeA", rows[0]), ("HingeB", rows[-1])):
            x, le, chord, y = row[:4]
            root = CANARD[0]
            marker("Canard" + tag + name, (side * x, y, root[1] + root[2] * CANARD_PIVOT + (le - root[1]) * 0.35))


def fin_frame(side):
    """Dikey kuyruğun eğik düzlemi: kök noktası, yukarı (dışa eğik) yön, düzlemin dış normali."""
    c = math.radians(FIN_CANT)
    base = Vector((side * FIN_ROOT[0], FIN_ROOT[1], 0.0))
    up = Vector((side * math.sin(c), math.cos(c), 0.0))
    normal = Vector((up.y, -up.x, 0.0)) * side   # dışa bakar
    return base, up, normal


def build_tail():
    rows = smooth_rows(FIN, 3)
    r0 = min(range(len(rows)), key=lambda i: abs(rows[i][0] - RUDDER_SPAN[0]))
    r1 = min(range(len(rows)), key=lambda i: abs(rows[i][0] - RUDDER_SPAN[1]))
    for side, tag in ((-1, "L"), (1, "R")):
        base, up, normal = fin_frame(side)
        def fin_rings(part, x0=0.0, x1=1.0):
            return [airfoil(Vector((base.x, base.y, 0)) + up * s + Vector((0, 0, le)), Vector((0, 0, chord)), normal,
                            thick / chord / 2, thick / chord / 2, 32, x0=x0, x1=x1) for s, le, chord, thick in part]
        loft("Fin" + tag, fin_rings(rows[:r0 + 1]), "skin", sharp_deg=50.0)
        loft("FinMid" + tag, fin_rings(rows[r0:r1 + 1], 0.0, RUDDER_CUT[0]), "skin", sharp_deg=50.0)
        loft("Rudder" + tag, fin_rings(rows[r0:r1 + 1], RUDDER_CUT[1], 1.0), "skin", sharp_deg=50.0)
        loft("FinTop" + tag, fin_rings(rows[r1:]), "skin", sharp_deg=50.0)
        for name, row in (("HingeA", rows[r0]), ("HingeB", rows[r1])):
            s, le, chord = row[:3]
            p = base + up * s
            marker("Rudder" + tag + name, (p.x, p.y, le + chord * RUDDER_CUT[1]))
    top = fuselage_at(2.0)[2]
    marker("BeaconTop", (0.0, top + 0.03, 2.0))
    bottom = fuselage_at(0.2)[3]
    marker("BeaconBelly", (0.0, bottom - 0.03, 0.2))


def build_pylons():
    """Kanat altı pilonları: mühimmat atılınca da yerinde kalır. "Station<sıra>" mühimmat merkezidir."""
    index = 0
    for side, tag in ((-1, "L"), (1, "R")):
        for x in STATIONS:
            le, chord, y = wing_at(x)
            store_y = y - STORE_DROP
            front = le + chord * 0.18
            length = min(chord * 0.55, 1.3)
            rings = [airfoil(Vector((side * x, h, front)), Vector((0, 0, length)), Vector((1, 0, 0)), 0.09, 0.09, 24)
                     for h in (store_y + STORE_TOP, store_y + STORE_TOP + 0.02, y)]
            loft("Pylon%s%d" % (tag, int(x * 10)), rings, "skin_dark", sharp_deg=60.0)
            marker("Station%d" % index, (side * x, store_y, front + length * 0.45))
            index += 1


def door(name, parent, hinge_a, hinge_b, down, mat="skin"):
    """İnce kapak: menteşe çizgisinden down kadar sarkar (açık takım kapağı)."""
    a, b, d = Vector(hinge_a), Vector(hinge_b), Vector(down)
    side = (b - a).cross(d).normalized() * 0.012
    rings = [[a - side, b - side, b + d - side, a + d - side], [a + side, b + side, b + d + side, a + d + side]]
    return loft(name, rings, mat, parent, sharp_deg=30.0)


def flap_door(name, parent, a, b, closed, hang):
    """Gövde yüzeyine oturan kapak: a→b menteşesi, kapalıyken closed yönünde yatar, açıkken hang yönüne sarkar.
    Kapanma açısı yazdırılır (kizilelma.gd RETRACT)."""
    a, b, closed, hang = Vector(a), Vector(b), Vector(closed), Vector(hang)
    axis = (b - a).normalized()
    c = closed - axis * axis.dot(closed)
    o = (hang - axis * axis.dot(hang)).normalized() * c.length
    door(name, parent, a, b, o)
    hinge(name, a, b, parent)
    print("%s close %.1f deg" % (name, math.degrees(math.atan2(axis.dot(o.cross(c)), o.dot(c)))))


def hinge(name, a, b, parent):
    """Takım menteşesi: oyun "<ad>HingeA" → "<ad>HingeB" ekseninde katlar (kizilelma.gd RETRACT)."""
    marker(name + "HingeA", a, parent)
    marker(name + "HingeB", b, parent)


def build_gear():
    """Model açık (yerdeki) duruştadır; oyun menteşelerde kizilelma.gd RETRACT açılarıyla katlar."""
    gear = empty("Gear")
    # Burun: dik bacak, öne çapraz destek, çatal, tek teker
    c, r, w = NOSE_WHEEL
    bottom = fuselage_at(c.z)[3]
    top = Vector((0, bottom + 0.06, c.z + 0.05))
    knee = Vector((0, c.y + 0.40, c.z + 0.06))
    tube("NoseLeg", [(top, 0.06), (knee, 0.055), (knee + Vector((0, -0.10, 0)), 0.045)], "gear", gear, 14)
    tube("NoseStrut", [(top + Vector((0, -0.02, -0.45)), 0.028), (knee + Vector((0, 0.28, -0.02)), 0.028)], "gear", gear, 10)
    for s in (-1, 1):
        tube("NoseFork%d" % (s + 1), [(knee + Vector((s * 0.085, -0.08, 0)), 0.028), (c + Vector((s * 0.085, 0, 0)), 0.026)],
             "gear", gear, 10)
    tube("NoseAxle", [(c + Vector((-0.095, 0, 0)), 0.02), (c + Vector((0.095, 0, 0)), 0.02)], "gear", gear, 8)
    wheel("Nose", gear, c, r, w, "gear")
    hinge("NoseLeg", top + Vector((-0.1, 0, 0)), top + Vector((0.1, 0, 0)), gear)
    za, zb = NOSE_BAY
    zm = (za + zb) / 2
    for side, tag in ((-1, "L"), (1, "R")):
        a = (side * NOSE_DOOR_X, lower_y(za, NOSE_DOOR_X) - 0.014, za)
        b = (side * NOSE_DOOR_X, lower_y(zb, NOSE_DOOR_X) - 0.014, zb)
        closed = (-side * (NOSE_DOOR_X - 0.005), lower_y(zm, 0.0) - lower_y(zm, NOSE_DOOR_X), 0)
        flap_door("NoseDoor" + tag, gear, a, b, closed, (side * 0.06, -1.0, 0))
    # Ana takım: hava kanalının altından inen dik bacak, öne çapraz destek, tek teker
    c, r, w = MAIN_WHEEL
    for side, tag in ((-1, "L"), (1, "R")):
        hub = Vector((side * c.x, c.y, c.z))
        root = Vector((side * MAIN_ROOT_X, lower_y(c.z - 0.05, MAIN_ROOT_X) + 0.12, c.z - 0.05))   # menteşe yuvanın içinde
        foot = hub - Vector((side * (w * 0.5 + 0.06), -0.05, 0))
        tube("MainLeg" + tag, [(root, 0.075), (root.lerp(foot, 0.5), 0.068), (foot, 0.055)], "gear", gear, 14)
        brace = Vector((side * (MAIN_ROOT_X - 0.05), lower_y(c.z - 0.75, MAIN_ROOT_X - 0.05) + 0.06, c.z - 0.75))
        tube("MainBrace" + tag, [(brace, 0.035), (root.lerp(foot, 0.55), 0.035)], "gear", gear, 10)
        tube("MainAxle" + tag, [(foot, 0.035), (hub, 0.035)], "gear", gear, 10)
        wheel("Main" + tag, gear, hub, r, w, "gear")
        cylinder("Brake" + tag, hub - Vector((side * w * 0.55, 0, 0)), hub - Vector((side * w * 0.42, 0, 0)), r * 0.45, "dark", gear)
        axis = Vector((MAIN_FOLD_AXIS[0], MAIN_FOLD_AXIS[1] * side, MAIN_FOLD_AXIS[2] * side)).normalized()
        hinge("MainLeg" + tag, root, root + axis * 0.2, gear)
        # Kapak: iç kenarından menteşeli, açıkken aşağı sarkar, kapanırken dışa yatıp yuvayı örter.
        za, zb = MAIN_BAY
        zm = (za + zb) / 2
        inner, outer = MAIN_DOOR
        a = (side * inner, lower_y(za, inner) - 0.014, za)
        b = (side * inner, lower_y(zb, inner) - 0.014, zb)
        closed = (side * (outer - inner), lower_y(zm, outer) - lower_y(zm, inner), 0)
        flap_door("MainDoor" + tag, gear, a, b, closed, (side * 0.06, -1.0, 0))


def strip_tris(points, width):
    """Sürekli ince şerit üçgenleri (x, z düzleminde); points şeridin orta çizgisi."""
    tris = []
    for a, b in zip(points, points[1:]):
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        n = Vector((-d.y, d.x)) * (width / 2)
        tris += [((a - n)[:], (b - n)[:], (b + n)[:]), ((a - n)[:], (b + n)[:], (a + n)[:])]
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
    rows = smooth_rows(FIN, 3)
    le = wing_at(s0, [(r[0], r[1], r[2], 0.0, 0.0) for r in FIN])[0]
    for side, tag in ((-1, "L"), (1, "R")):
        base, up, normal = fin_frame(side)
        tree = surface_tree(*[bpy.data.objects[n + tag] for n in ("Fin", "FinMid", "FinTop")])
        origin = base + up * s0 + Vector((0, 0, le + back))
        turkish_flag("Flag" + tag, projector(tree, origin, (0, 0, 1), up, -normal), g)
    x, z, r = WING_ROUNDEL
    wing = surface_tree(bpy.data.objects["WingOuterL"], bpy.data.objects["WingMidL"])
    low_vis_roundel("WingRoundel", projector(wing, (x, 2.0, z), (1, 0, 0), (0, 0, -1), (0, -1, 0)), r)
    body = surface_tree(bpy.data.objects["Fuselage"])
    z, y, r = NOSE_ROUNDEL
    for side, tag in ((-1, "L"), (1, "R")):
        low_vis_roundel("NoseRoundel" + tag, projector(body, (0, y, z), (0, 0, side), (0, 1, 0), (-side, 0, 0)), r)
    za, zb, inset, width = CHINE_STRIPE
    for side, tag in ((-1, "L"), (1, "R")):
        line = [(side * (fuselage_at(z)[0] - inset), z) for z in [za + (zb - za) * k / 24 for k in range(25)]]
        decal("ChineStripe" + tag, strip_tris(line, width), projector(body, (0, 2.0, 0), (1, 0, 0), (0, 0, 1), (0, -1, 0)),
              0, "white")


def build_seams():
    """Kumanda yüzeylerinin ek yerleri (üst ve alt / iki yüz): çizgi sabit parçadadır, yüzey sapınca aralık açılır.
    Çizgi kesik kenarından EDGE kadar öndedir (kenarda ışın yüzeyi ıskalar); ıskalanan nokta sayısı yazdırılır."""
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
    rows = smooth_rows(WING, 3)
    def nearest(x):
        return min(range(len(rows)), key=lambda i: abs(rows[i][0] - x))
    spans = (("Flap", nearest(FLAP_SPAN[0]), nearest(FLAP_SPAN[1]), FLAP_CUT[0]),
             ("Aileron", nearest(AILERON_SPAN[0]), nearest(AILERON_SPAN[1]), AILERON_CUT[0]))
    for side, tag in ((-1, "L"), (1, "R")):
        tree = surface_tree(*[bpy.data.objects[n + tag] for n in ("WingRoot", "WingInner", "WingMid", "WingOuter", "WingTip")])
        for part, i0, i1, cut in spans:
            hinge = [(side * x, le + chord * cut - edge) for x, le, chord in (r[:3] for r in rows[i0:i1 + 1])]
            tris = strip_tris(hinge, SEAM)
            for row, dx in ((rows[i0], -SEAM * 0.6), (rows[i1], SEAM * 0.6)):
                x, le, chord = row[:3]
                tris += strip_tris([(side * (x + dx), le + chord * cut - edge - SEAM / 2), (side * (x + dx), le + chord * 0.98)], SEAM)
            for face, (y, inward) in (("Top", (2.0, (0, -1, 0))), ("Bottom", (-2.0, (0, 1, 0)))):
                decal(part + "Seam" + face + tag, tris, checked(projector(tree, (0, y, 0), (1, 0, 0), (0, 0, 1), inward), inward),
                      0, "dark")
    rows = smooth_rows(FIN, 3)
    r0 = min(range(len(rows)), key=lambda i: abs(rows[i][0] - RUDDER_SPAN[0]))
    r1 = min(range(len(rows)), key=lambda i: abs(rows[i][0] - RUDDER_SPAN[1]))
    for side, tag in ((-1, "L"), (1, "R")):
        base, up, normal = fin_frame(side)
        tree = surface_tree(*[bpy.data.objects[n + tag] for n in ("Fin", "FinMid", "FinTop")])
        hinge = [(le + chord * RUDDER_CUT[0] - edge, s) for s, le, chord in (r[:3] for r in rows[r0:r1 + 1])]
        tris = strip_tris(hinge, SEAM)
        for row, ds in ((rows[r0], -SEAM * 0.6), (rows[r1], SEAM * 0.6)):
            s, le, chord = row[:3]
            tris += strip_tris([(le + chord * RUDDER_CUT[0] - edge - SEAM / 2, s + ds), (le + chord * 0.98, s + ds)], SEAM)
        for face, inward in (("Out", -normal), ("In", normal)):
            decal("RudderSeam" + face + tag, tris, checked(projector(tree, base, (0, 0, 1), up, inward), inward), 0, "dark")
    print("seam misses", misses[0])


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build_fuselage()
    build_wings()
    build_tail()
    build_pylons()
    build_gear()
    build_markings()
    build_seams()
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("KIZILELMA parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


main()
