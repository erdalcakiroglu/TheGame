"""Bayraktar Akıncı görünüm modelini kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/akinci_model.py -- assets/models/aircraft/akinci.glb

Ölçüler (üretici teknik sayfası): kanat açıklığı 20 m, boy 12,2 m, yükseklik 4,1 m, iki turboprop. Biçim
kullanıcının topladığı fotoğraf ve çizimlerden (yalnızca ölçü ve biçim için; oyuna resim eklenmez). Koordinatlar
Godot düzenindedir (x sağ, y yukarı, burun -z); gövde merkezi y = 0, tekerlek altı y = -GROUND. Parçaların
dönüşümü birimdir, UV metredir. Malzeme adları oyunda kendi malzemeleriyle değiştirilir
(scripts/view3d/aircraft/akinci.gd). Pervaneler ve mühimmat oyunda koddan eklenir; modelde yerleri işaretlidir.

Uçak: uzun gövde, gövdenin orta-üstünden çıkan martı kanat (iç kanat motora doğru yükselir, dış kanat hafif
iner, uçta yukarı kıvrık kanatçık), kanat altına asılı iki motor yuvası (pervanenin altında hava ağzı, yanlarda
egzoz), tek dikey kuyruk ve aşağı eğik yatay kuyruk, kanat başına dört pilon, kamera topu, üç tekerlekli takım.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402

from mathutils import Vector  # noqa: E402

GROUND = 1.55   # gövde merkezinden tekerlek altına (dikey kuyruk tepesi +2,55: toplam yükseklik 4,1 m)

# Gövde kesitleri: z, yarı genişlik, üst y, alt y. Burun -z (z -6,1), kuyruk ucu z 6,1.
FUSELAGE = [   # burun uzun konik: üst çizgi buruna doğru iner, alt çizgi düz
    (-6.10, 0.03, -0.12, -0.18),
    (-6.00, 0.16, -0.02, -0.30),
    (-5.75, 0.28, 0.10, -0.42),
    (-5.30, 0.42, 0.29, -0.57),
    (-4.65, 0.53, 0.48, -0.67),
    (-3.90, 0.59, 0.63, -0.72),
    (-3.00, 0.61, 0.71, -0.74),
    (-1.60, 0.61, 0.73, -0.74),
    (-0.20, 0.59, 0.71, -0.72),
    (1.00, 0.53, 0.64, -0.62),
    (2.00, 0.46, 0.57, -0.45),
    (3.00, 0.38, 0.50, -0.26),
    (4.00, 0.30, 0.43, -0.09),
    (5.00, 0.22, 0.37, 0.03),
    (5.70, 0.15, 0.33, 0.10),
    (6.10, 0.04, 0.28, 0.20),
]
FUSELAGE_ROUND = (2.1, 2.7)   # süperelips üsleri: üst yuvarlak, alt biraz köşeli (önden "çan")

# Kanat yarısı: x, hücum kenarı z, veter, veter çizgisi y, üst kalınlık, alt kalınlık (veterin payı), eğim (°).
# Kök gövdenin içinden başlar; kökte hücum ve firar kenarı genişleyip gövdeye yumuşak geçer. İç kanat motora
# doğru yükselir, dış kanat hafif iner; uçta kanatçık yukarı ve geriye kıvrılır (eğim: kesitin yana yatışı).
WING = [
    (0.30, -3.10, 2.85, 0.02, 0.10, 0.070, 0.0),
    (0.62, -2.95, 2.55, 0.06, 0.10, 0.070, 0.0),
    (0.95, -2.70, 2.05, 0.15, 0.10, 0.065, 0.0),
    (1.35, -2.50, 1.55, 0.27, 0.10, 0.060, 0.0),
    (1.85, -2.42, 1.28, 0.37, 0.10, 0.060, 0.0),
    (2.31, -2.40, 1.24, 0.42, 0.10, 0.060, 0.0),
    (3.20, -2.36, 1.19, 0.44, 0.095, 0.055, 0.0),
    (6.00, -2.18, 1.06, 0.41, 0.090, 0.050, 0.0),
    (9.20, -1.98, 0.90, 0.36, 0.085, 0.045, 0.0),
    (9.70, -1.92, 0.84, 0.38, 0.085, 0.045, 15.0),
    (10.00, -1.75, 0.70, 0.50, 0.080, 0.045, 45.0),
    (10.15, -1.45, 0.52, 0.72, 0.080, 0.045, 68.0),
    (10.22, -1.05, 0.32, 0.98, 0.080, 0.045, 78.0),
]
# Kumanda yüzeyleri: oyun her yüzeyi "<ad>HingeA" → "<ad>HingeB" ekseninde döndürür (akinci.gd, aircraft_view.gd).
AILERON_SPAN = (6.00, 9.20)   # en yakın kanat kesitine oturur
AILERON_CUT = (0.74, 0.76)    # sabit kanadın bittiği ve kanatçığın başladığı veter payı (arada yarık)
FLAP_SPAN = (2.80, 5.30)      # iç kanatta flap (sabit; yalnız ek yeri görünür)
FLAP_CUT = (0.72, 0.74)

# Motor yuvası: x, ve eksen boyunca (z, yarıçap, y). Kanadın ortasından geçer, üstü kanattan belirgin taşar
# (fotoğraf). Pervane düzlemi z -4,42; oyun pervaneyi modeldeki "Propeller<taraf>" noktasına koyar.
NACELLE_X = 2.31
INTAKE_Y = -0.05   # pervanenin altındaki hava ağzının merkezi
NACELLE = [
    (-4.42, 0.19, 0.22), (-4.30, 0.28, 0.23), (-4.05, 0.34, 0.25), (-3.60, 0.365, 0.28), (-2.80, 0.37, 0.31),
    (-2.00, 0.35, 0.34), (-1.30, 0.27, 0.38), (-0.85, 0.13, 0.42), (-0.68, 0.02, 0.44),
]

# Dikey kuyruk: y, hücum kenarı z, veter, kalınlık (m). Kökte sırta uzanan alçak yüzgeç.
FIN = [
    (0.22, 2.60, 3.45, 0.05),
    (0.50, 3.55, 2.45, 0.10),
    (1.20, 4.25, 1.60, 0.11),
    (2.00, 4.80, 1.08, 0.10),
    (2.55, 5.15, 0.86, 0.09),
]
RUDDER_SPAN = (0.75, 2.40)   # y
RUDDER_CUT = (0.70, 0.72)
# Yatay kuyruk yarısı: x, hücum kenarı z, veter, y, yarı kalınlık (veterin payı). Aşağı eğik (~8°).
TAILPLANE = [
    (0.10, 4.40, 1.20, 0.19, 0.055),
    (0.40, 4.48, 1.12, 0.17, 0.055),
    (1.50, 4.68, 0.94, 0.02, 0.050),
    (2.65, 4.95, 0.74, -0.14, 0.050),
]
ELEVATOR_SPAN = (0.45, 2.50)
ELEVATOR_CUT = (0.68, 0.70)

# Kanat altı pilonları: x (kanat boyunca). Mühimmat merkezi pilonun STORE_DROP altında (akinci.gd okur:
# modelde "Station<sıra>" noktaları).
STATIONS = (1.26, 3.81, 4.83, 5.76)
STORE_DROP = 0.36   # veter çizgisinden mühimmat merkezine
STORE_TOP = 0.11    # mühimmat merkezinden pilonun altına

NOSE_WHEEL = (Vector((0.0, -GROUND + 0.22, -4.45)), 0.22, 0.13)   # merkez, yarıçap, genişlik
MAIN_WHEEL = (Vector((1.42, -GROUND + 0.30, -1.35)), 0.30, 0.17)   # iç kanadın altında
TURRET = (Vector((0.0, -0.80, 1.30)), 0.21)
NOSE_BAY = (-5.15, -4.25)   # burun takımı yuvası (kapak menteşeleri boyunca z)
MAIN_BAY = (-1.50, -0.10)   # ana takım yuvası: kanat kökü hizasında karın
MAIN_STOW = (0.25, -0.38, -0.45)   # ana teker merkezinin katlı yeri (x, y, z; sol tarafta x eksi)
MAIN_FOLD_AXIS = (-0.6, -0.8, 0.0)   # sağ bacağın katlanma ekseni (solda y işareti ters): teker gövdeye tam girer

# İşaretler (fotoğraflardan; firma yazısı ve logosu konmaz).
FLAG = (4.79, 1.70, 0.34)            # dikey kuyruk iki yanı: direk tarafının z'si, merkez y, yükseklik
WING_ROUNDEL = (-6.40, -1.70, 0.16)  # yalnız sol kanadın üstü: x, z, yarıçap
BODY_ROUNDEL = (3.00, 0.12, 0.12)    # arka gövde iki yanı: z, y, yarıçap
NO_STEP_X = 1.75                     # kanat kökünde basılmaz alanın dış kenarı (motor yuvasının iç yanı)
NO_STEP_IN = 0.75                    # arka kenar çizgisinin gövdeye vardığı x
NO_STEP_DASH = (0.12, 0.07, 0.028)   # kesik çizgi: çizgi boyu, boşluk, kalınlık

COLORS = {
    "skin": (0.60, 0.62, 0.64, 1.0),
    "skin_light": (0.68, 0.70, 0.72, 1.0),
    "camera": (0.55, 0.56, 0.58, 1.0),
    "dark": (0.05, 0.05, 0.06, 1.0),
    "exhaust": (0.20, 0.18, 0.16, 1.0),
    "metal": (0.58, 0.60, 0.62, 1.0),
    "rubber": (0.03, 0.03, 0.035, 1.0),
    "glass": (0.02, 0.05, 0.09, 1.0),
    "red": (0.72, 0.06, 0.07, 1.0),
    "white": (0.93, 0.93, 0.92, 1.0),
}
model_kit.COLORS.update(COLORS)
model_kit.AO_DISTANCE = 1.0


def fuselage_at(z):
    """Gövdenin z'deki (yarı genişlik, üst y, alt y) değeri."""
    rows = smooth_rows(FUSELAGE, 6)
    for a, b in zip(rows, rows[1:]):
        if a[0] <= z <= b[0]:
            t = (z - a[0]) / (b[0] - a[0])
            return tuple(a[i] + (b[i] - a[i]) * t for i in (1, 2, 3))
    return rows[0][1:4] if z < rows[0][0] else rows[-1][1:4]


def wing_at(x):
    """Kanadın x'teki (hücum kenarı z, veter, veter çizgisi y)."""
    for a, b in zip(WING, WING[1:]):
        if a[0] <= x <= b[0]:
            t = (x - a[0]) / (b[0] - a[0])
            return tuple(a[i] + (b[i] - a[i]) * t for i in (1, 2, 3))
    return WING[-1][1:4]


def build_fuselage():
    rings = []
    for z, hw, top, bottom in smooth_rows(FUSELAGE, 6):
        cy = (top + bottom) / 2
        rings.append(superellipse_ring(0.0, cy, z, hw, top - cy, cy - bottom, 48, *FUSELAGE_ROUND))
    loft("Fuselage", rings, "skin", sharp_deg=60.0)
    # Burun altında kamera kapağı yuvası ve sırtta uydu anteni kubbesi (alçak)
    hw, top, bottom = fuselage_at(-2.6)
    loft("SatcomDome", [superellipse_ring(0, top - 0.06, z, w, h, 0.06, 32, 2.2, 2.2)
                        for z, w, h in ((-3.35, 0.05, 0.01), (-3.20, 0.30, 0.08), (-2.60, 0.38, 0.12),
                                        (-2.00, 0.30, 0.08), (-1.80, 0.05, 0.01))], "skin")
    # Sırt ve karın antenleri
    for z, h in ((-0.6, 0.22), (2.3, 0.16)):
        _, top, _ = fuselage_at(z)
        loft("Antenna%d" % int(z * 10 + 40), [airfoil(Vector((0, top - 0.02, z)), Vector((0, 0, 0.20)), Vector((1, 0, 0)), 0.08, 0.08, 16),
                                               airfoil(Vector((0, top + h, z + 0.08)), Vector((0, 0, 0.10)), Vector((1, 0, 0)), 0.08, 0.08, 16)],
             "dark")
    for z in (-1.4, 2.8):
        _, _, bottom = fuselage_at(z)
        loft("BellyAntenna%d" % int(z * 10 + 40), [airfoil(Vector((0, bottom + 0.02, z)), Vector((0, 0, 0.16)), Vector((1, 0, 0)), 0.08, 0.08, 16),
                                                   airfoil(Vector((0, bottom - 0.14, z + 0.06)), Vector((0, 0, 0.08)), Vector((1, 0, 0)), 0.08, 0.08, 16)],
             "dark")
    # Kuyruk altındaki küçük kaporta (anten/sensör)
    pod = []
    for z, r in smooth_rows([(3.95, 0.02), (4.05, 0.10), (4.30, 0.14), (4.70, 0.12), (4.95, 0.02)], 4):
        _, _, bottom = fuselage_at(z)
        pod.append(superellipse_ring(0, bottom - 0.06, z, r, 0.10, r * 0.9, 24, 2.2, 2.2))
    loft("VentralPod", pod, "skin")
    # Kamera topu: gövde altında, kısa boyunla
    c, r = TURRET
    cylinder("TurretNeck", c + Vector((0, 0.12, 0)), c + Vector((0, 0.30, 0)), r * 0.65, "camera", sides=24)
    sphere("Turret", c, r, "camera", scale=(1.0, 1.0, 1.0))
    sphere("TurretWindow", c + Vector((0, -0.03, -r * 0.80)), 1.0, "glass", scale=(r * 0.45, r * 0.38, r * 0.28))
    # Burun pitot borusu
    cylinder("Probe", (0.0, 0.0, -6.05), (0.0, 0.0, -6.45), 0.012, "metal", sides=8)


def build_wings():
    rows = smooth_rows(WING, 4)
    def nearest(x):
        return min(range(len(rows)), key=lambda i: abs(rows[i][0] - x))
    f0, f1, a0, a1 = nearest(FLAP_SPAN[0]), nearest(FLAP_SPAN[1]), nearest(AILERON_SPAN[0]), nearest(AILERON_SPAN[1])
    for side, tag in ((-1, "L"), (1, "R")):
        def rings(part, x0=0.0, x1=1.0):
            out = []
            for x, le, chord, y, upper, lower, cant in part:
                c = math.radians(cant)
                up = Vector((-side * math.sin(c), math.cos(c), 0))
                out.append(airfoil(Vector((side * x, y, le)), Vector((0, 0, chord)), up, upper, lower, 48, x0=x0, x1=x1))
            return out
        loft("WingRoot" + tag, rings(rows[:f0 + 1]), "skin", sharp_deg=55.0)
        loft("WingInner" + tag, rings(rows[f0:f1 + 1], 0.0, FLAP_CUT[0]), "skin", sharp_deg=55.0)
        loft("Flap" + tag, rings(rows[f0:f1 + 1], FLAP_CUT[1], 1.0), "skin", sharp_deg=55.0)
        loft("WingMid" + tag, rings(rows[f1:a0 + 1]), "skin", sharp_deg=55.0)
        loft("WingOuter" + tag, rings(rows[a0:a1 + 1], 0.0, AILERON_CUT[0]), "skin", sharp_deg=55.0)
        loft("Aileron" + tag, rings(rows[a0:a1 + 1], AILERON_CUT[1], 1.0), "skin", sharp_deg=55.0)
        loft("WingTip" + tag, rings(rows[a1:]), "skin", sharp_deg=55.0)
        for name, row in (("HingeA", rows[a0]), ("HingeB", rows[a1])):
            x, le, chord, y = row[0], row[1], row[2], row[3]
            marker("Aileron" + tag + name, (side * x, y, le + chord * AILERON_CUT[1]))
        # Kanat ucu: beyaz çakar kıvrık ucun tepesinde
        x, le, chord, y = WING[-1][:4]
        marker("Strobe" + tag, (side * (x + 0.02), y + 0.04, le + chord * 0.5))


def build_nacelles():
    for side, tag in ((-1, "L"), (1, "R")):
        x = side * NACELLE_X
        tube("Nacelle" + tag, [((x, y, z), r) for z, r, y in smooth_rows(NACELLE, 4)], "skin", sides=32)
        # Pervanenin altındaki hava ağzı: oval dudak, koyu iç, nacelle altına uzanan kaporta
        scoop = []
        for z, hw, h in smooth_rows([(-4.16, 0.14, 0.075), (-4.05, 0.16, 0.09), (-3.70, 0.15, 0.085),
                                     (-3.10, 0.10, 0.05), (-2.70, 0.03, 0.02)], 4):
            scoop.append(superellipse_ring(x, INTAKE_Y, z, hw, h, h, 28, 2.6, 2.6))
        loft("Intake" + tag, scoop, "skin", caps=(False, True))
        loft("IntakeMouth" + tag, [superellipse_ring(x, INTAKE_Y, z, 0.11, 0.05, 0.05, 28, 2.6, 2.6) for z in (-4.155, -4.0)],
             "dark", caps=(True, False))
        # Egzozlar: motor yuvasının iki yanında, dışa ve arkaya kıvrık kısa borular
        for s in (-1, 1):
            a = Vector((x + s * 0.29, 0.36, -3.30))
            b = Vector((x + s * 0.42, 0.44, -2.95))
            tube("Exhaust%s%d" % (tag, s + 1), [(a, 0.075), (a.lerp(b, 0.5), 0.08), (b, 0.085)], "exhaust", sides=16)
            cylinder("ExhaustHole%s%d" % (tag, s + 1), b - (b - a).normalized() * 0.04, b + (b - a).normalized() * 0.002,
                     0.065, "dark", sides=16)
        marker("Propeller" + tag, (x, NACELLE[0][2], NACELLE[0][0]))


def build_tail():
    rows = smooth_rows(FIN, 4)
    def fin_rings(part, x0=0.0, x1=1.0):
        return [airfoil(Vector((0, y, le)), Vector((0, 0, chord)), Vector((1, 0, 0)), thick / chord / 2, thick / chord / 2,
                        32, x0=x0, x1=x1) for y, le, chord, thick in part]
    r0 = min(range(len(rows)), key=lambda i: abs(rows[i][0] - RUDDER_SPAN[0]))
    r1 = min(range(len(rows)), key=lambda i: abs(rows[i][0] - RUDDER_SPAN[1]))
    loft("Fin", fin_rings(rows[:r0 + 1]), "skin", sharp_deg=55.0)
    loft("FinMid", fin_rings(rows[r0:r1 + 1], 0.0, RUDDER_CUT[0]), "skin", sharp_deg=55.0)
    loft("Rudder", fin_rings(rows[r0:r1 + 1], RUDDER_CUT[1], 1.0), "skin", sharp_deg=55.0)
    loft("FinTop", fin_rings(rows[r1:]), "skin", sharp_deg=55.0)
    for name, row in (("HingeA", rows[r0]), ("HingeB", rows[r1])):
        y, le, chord = row[0], row[1], row[2]
        marker("Rudder" + name, (0.0, y, le + chord * RUDDER_CUT[1]))
    y, le, chord, thick = FIN[-1]
    sphere("FinCap", (0.0, y, le + chord * 0.45), 1.0, "skin", scale=(thick / 2, 0.035, chord * 0.5))
    marker("BeaconTop", (0.0, y + 0.05, le + chord * 0.35))
    rows = smooth_rows(TAILPLANE, 4)
    e0 = min(range(len(rows)), key=lambda i: abs(rows[i][0] - ELEVATOR_SPAN[0]))
    e1 = min(range(len(rows)), key=lambda i: abs(rows[i][0] - ELEVATOR_SPAN[1]))
    for side, tag in ((-1, "L"), (1, "R")):
        def tail_rings(part, x0=0.0, x1=1.0):
            return [airfoil(Vector((side * x, y, le)), Vector((0, 0, chord)), Vector((0, 1, 0)), thick, thick, 32, x0=x0, x1=x1)
                    for x, le, chord, y, thick in part]
        loft("Tailplane" + tag, tail_rings(rows[:e0 + 1]), "skin", sharp_deg=55.0)
        loft("TailplaneMid" + tag, tail_rings(rows[e0:e1 + 1], 0.0, ELEVATOR_CUT[0]), "skin", sharp_deg=55.0)
        loft("Elevator" + tag, tail_rings(rows[e0:e1 + 1], ELEVATOR_CUT[1], 1.0), "skin", sharp_deg=55.0)
        loft("TailplaneTip" + tag, tail_rings(rows[e1:]), "skin", sharp_deg=55.0)
        for name, row in (("HingeA", rows[e0]), ("HingeB", rows[e1])):
            x, le, chord, y = row[0], row[1], row[2], row[3]
            marker("Elevator" + tag + name, (side * x, y, le + chord * ELEVATOR_CUT[1]))


def build_pylons():
    """Kanat altı pilonları: mühimmat atılınca da yerinde kalır. "Station<sıra>" mühimmat merkezidir."""
    index = 0
    for side, tag in ((-1, "L"), (1, "R")):
        for x in STATIONS:
            le, chord, y = wing_at(x)
            store_y = y - STORE_DROP
            front = le + chord * 0.12
            length = chord * 0.62
            rings = [airfoil(Vector((side * x, h, front)), Vector((0, 0, length)), Vector((1, 0, 0)), 0.10, 0.10, 24)
                     for h in (store_y + STORE_TOP, store_y + STORE_TOP + 0.02, y)]
            loft("Pylon%s%d" % (tag, int(x * 10)), rings, "skin_light", sharp_deg=60.0)
            marker("Station%d" % index, (side * x, store_y, front + length * 0.45))
            index += 1


def door(name, parent, hinge_a, hinge_b, down, mat="skin"):
    """İnce kapak: menteşe çizgisinden down kadar sarkar (açık takım kapağı)."""
    a, b, d = Vector(hinge_a), Vector(hinge_b), Vector(down)
    side = (b - a).cross(d).normalized() * 0.012
    rings = [[a - side, b - side, b + d - side, a + d - side], [a + side, b + side, b + d + side, a + d + side]]
    return loft(name, rings, mat, parent, sharp_deg=30.0)


def hinge(name, a, b, parent):
    """Takım menteşesi: oyun "<ad>HingeA" → "<ad>HingeB" ekseninde katlar (akinci.gd RETRACT)."""
    marker(name + "HingeA", a, parent)
    marker(name + "HingeB", b, parent)


def build_gear():
    """Katlanır takım (alttan uçuş fotoğrafı: yuvaların içi astar sarısı). Burun bacağı öne, karındaki iki
    kapaklı yuvaya; ana bacaklar geriye, kanat kökü ile gövdenin birleştiği alt yandaki yuvaya katlanır.
    Model açık (yerdeki) duruştadır; oyun menteşelerde akinci.gd RETRACT açılarıyla katlar."""
    gear = empty("Gear")
    # Burun: dik bacak, öndeki çapraz destek, çatal, tek teker
    c, r, w = NOSE_WHEEL
    _, _, bottom = fuselage_at(c.z)
    top = Vector((0, bottom + 0.06, c.z + 0.10))
    knee = Vector((0, c.y + 0.42, c.z + 0.08))
    hinge("NoseLeg", top + Vector((-0.1, 0, 0)), top + Vector((0.1, 0, 0)), gear)
    tube("NoseLeg", [(top, 0.065), (knee, 0.060), (knee + Vector((0, -0.10, 0)), 0.05)], "metal", gear, 14)
    tube("NoseStrut", [(top + Vector((0, -0.02, -0.45)), 0.03), (knee + Vector((0, 0.30, -0.02)), 0.03)], "metal", gear, 10)
    for s in (-1, 1):
        tube("NoseFork%d" % (s + 1), [(knee + Vector((s * 0.09, -0.08, 0)), 0.03), (c + Vector((s * 0.09, 0, 0)), 0.028)],
             "metal", gear, 10)
    tube("NoseAxle", [(c + Vector((-0.10, 0, 0)), 0.022), (c + Vector((0.10, 0, 0)), 0.022)], "metal", gear, 8)
    wheel("Nose", gear, c, r, w)
    za, zb = NOSE_BAY
    for side, tag in ((-1, "L"), (1, "R")):
        y = fuselage_at((za + zb) / 2)[2] + 0.05
        a, b = (side * 0.16, y, za), (side * 0.16, y, zb)
        door("NoseDoor" + tag, gear, a, b, (side * 0.06, -0.30, 0))
        hinge("NoseDoor" + tag, a, b, gear)
    # Ana takım: gövdenin alt yanından dışa açılan uzun bacak, arkadan destek, tek büyük teker
    c, r, w = MAIN_WHEEL
    for side, tag in ((-1, "L"), (1, "R")):
        hub = Vector((side * c.x, c.y, c.z))
        hw, _, bottom = fuselage_at(c.z - 0.05)
        root = Vector((side * hw * 0.70, bottom * 0.75, c.z - 0.05))
        foot = hub - Vector((side * (w * 0.5 + 0.07), -0.06, 0))
        tube("MainLeg" + tag, [(root, 0.085), (root.lerp(foot, 0.5), 0.075), (foot, 0.06)], "metal", gear, 14)
        tube("MainBrace" + tag, [(Vector((side * hw * 0.55, bottom * 0.85, c.z + 0.70)), 0.04), (root.lerp(foot, 0.55), 0.04)],
             "metal", gear, 10)
        tube("MainAxle" + tag, [(foot, 0.04), (hub, 0.04)], "metal", gear, 10)
        wheel("Main" + tag, gear, hub, r, w)
        cylinder("Brake" + tag, hub - Vector((side * w * 0.55, 0, 0)), hub - Vector((side * w * 0.42, 0, 0)), r * 0.45, "dark", gear)
        # Tek eksenli katlanma: teker merkezi kökten geriye-içe, karındaki yuvaya döner (eksen, teker tümüyle
        # gövdeye girecek biçimde seçildi; açı yalnız bilgi için yazdırılır, akinci.gd RETRACT ile aynı olmalı).
        axis = Vector((MAIN_FOLD_AXIS[0], MAIN_FOLD_AXIS[1] * side, MAIN_FOLD_AXIS[2])).normalized()
        reach = hub - root
        stowed = Vector((side * MAIN_STOW[0], MAIN_STOW[1], MAIN_STOW[2])) - root
        hp, tp = reach - axis * axis.dot(reach), stowed - axis * axis.dot(stowed)
        hinge("MainLeg" + tag, root, root + axis * 0.2, gear)
        print("MainLeg%s fold %.1f deg" % (tag, math.degrees(math.atan2(axis.dot(hp.cross(tp)), hp.dot(tp)))))
        # Kapaklar karın ortasına yakın menteşeli, açıkken aşağı sarkar, kapanırken dışa-yukarı yatar.
        za, zb = MAIN_BAY
        y = fuselage_at((za + zb) / 2)[2] + 0.02
        a, b = (side * 0.05, y, za), (side * 0.05, y, zb)
        door("MainDoor" + tag, gear, a, b, (side * 0.06, -0.53, 0))
        hinge("MainDoor" + tag, a, b, gear)
    _, _, bottom = fuselage_at(-0.4)
    marker("BeaconBelly", (0.0, bottom - 0.03, -0.4))


def dashes(points, dash, gap, width):
    """Kesik çizgi üçgenleri (x, z düzleminde); points çizginin köşeleri."""
    tris = []
    for a, b in zip(points, points[1:]):
        a, b = Vector(a), Vector(b)
        span = (b - a).length
        d = (b - a) / span
        n = Vector((-d.y, d.x)) * (width / 2)
        t = 0.0
        while t < span:
            p0, p1 = a + d * t, a + d * min(t + dash, span)
            tris += [((p0 - n)[:], (p1 - n)[:], (p1 + n)[:]), ((p0 - n)[:], (p1 + n)[:], (p0 + n)[:])]
            t += dash + gap
    return tris


def build_markings():
    import bpy
    fin = surface_tree(*[bpy.data.objects[n] for n in ("Fin", "FinMid", "FinTop")])
    z0, yc, g = FLAG
    for side, tag in ((-1, "L"), (1, "R")):
        turkish_flag("Flag" + tag, projector(fin, (0, yc, z0), (0, 0, 1), (0, 1, 0), (-side, 0, 0)), g)
    def roundel(prefix, mapping, r):
        decal(prefix + "Outer", disc_tris(0.0, 0.0, r), mapping, 0, "red")
        decal(prefix + "Ring", disc_tris(0.0, 0.0, r * 0.7), mapping, 1, "white")
        decal(prefix + "Core", disc_tris(0.0, 0.0, r * 0.36), mapping, 2, "red")
    x, z, r = WING_ROUNDEL
    wing = surface_tree(bpy.data.objects["WingOuterL"])
    roundel("WingRoundel", projector(wing, (x, 2.0, z), (1, 0, 0), (0, 0, -1), (0, -1, 0)), r)
    body = surface_tree(bpy.data.objects["Fuselage"])
    z, y, r = BODY_ROUNDEL
    for side, tag in ((-1, "L"), (1, "R")):
        roundel("BodyRoundel" + tag, projector(body, (0, y, z), (0, 0, 1), (0, 1, 0), (-side, 0, 0)), r)
    # Kanat kökünde basılmaz alan: motor yuvasının iç yanında boyuna, arka kenar boyunca gövdeye kesik kırmızı çizgi.
    dash, gap, width = NO_STEP_DASH
    for side, tag in ((-1, "L"), (1, "R")):
        root = surface_tree(bpy.data.objects["WingRoot" + tag])
        le, chord, _ = wing_at(NO_STEP_X)
        corner = (NO_STEP_X, le + chord - 0.14)
        edge = [corner] + [(x, wing_at(x)[0] + wing_at(x)[1] - 0.14) for x in (1.45, 1.15, 0.95, NO_STEP_IN)]
        line = [(NO_STEP_X, le + 0.16)] + edge
        tris = [tuple((side * px, pz) for px, pz in tri) for tri in dashes(line, dash, gap, width)]
        decal("NoStep" + tag, tris, projector(root, (0, 2.0, 0), (1, 0, 0), (0, 0, 1), (0, -1, 0)), 0, "red")


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build_fuselage()
    build_wings()
    build_nacelles()
    build_tail()
    build_pylons()
    build_gear()
    build_markings()
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("AKINCI parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


main()
