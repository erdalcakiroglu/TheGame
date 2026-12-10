"""TUSAŞ AKSUNGUR görünüm modelini kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/aksungur_model.py -- assets/models/aircraft/aksungur.glb

Ölçüler (TUSAŞ ürün sayfası ve broşürü): kanat açıklığı 24,2 m, boy 12,5 m, yükseklik 3,1 m, iki PD-170 motor.
Biçim kullanıcının topladığı fotoğraflardan (yalnızca ölçü ve biçim için; oyuna resim ya da logo eklenmez).
Koordinatlar Godot düzenindedir (x sağ, y yukarı, burun -z); gövde merkezi y = 0, tekerlek altı y = -GROUND.
Parçaların dönüşümü birimdir, UV metredir. Malzeme adları oyunda kendi malzemeleriyle değiştirilir
(scripts/view3d/aircraft/aksungur.gd). Pervaneler ve mühimmat oyunda koddan eklenir; modelde yerleri işaretlidir.

Uçak: kısa, iri, yuvarlak burunlu gövde (burnun üstü SATCOM kubbesiyle şişkin), gövdenin üstüne oturan uzun düz
kanat (dış kanatta firar kenarı daralır), kanadın altına asılı iki motor yuvası (önde çekici pervane, altında
hava ağzı) ve yuvalardan arkaya uzanan iki ince kuyruk kirişi; kirişlerin ucunda firar kenarı dik, kirişin altına
da uzanan dik kuyruklar, aralarında kiriş hizasında yatay kuyruk. Burun altında en önde kamera topu, arkasında
burun tekeri; ana tekerler motor yuvalarının altında, yuvaya geriye katlanır. Kanat başına üç istasyon, kanadın
arkasında sırtta anten direği, burunda uzun pitot borusu.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402

from mathutils import Vector  # noqa: E402

GROUND = 1.40   # gövde merkezinden tekerlek altına (dik kuyruk tepesi +1,70: toplam yükseklik 3,1 m)

# Gövde kesitleri: z, yarı genişlik, üst y, alt y. Burun -z (z -6,25); gövde kanadın 2 m arkasında sivri biter.
FUSELAGE = [
    (-6.25, 0.04, -0.02, -0.14),
    (-6.17, 0.24, 0.22, -0.36),
    (-6.00, 0.40, 0.42, -0.50),
    (-5.70, 0.53, 0.57, -0.59),
    (-5.25, 0.60, 0.65, -0.63),
    (-4.60, 0.63, 0.67, -0.64),
    (-3.60, 0.63, 0.65, -0.64),
    (-2.40, 0.62, 0.61, -0.63),
    (-1.20, 0.58, 0.58, -0.59),
    (-0.30, 0.50, 0.54, -0.46),
    (0.40, 0.38, 0.48, -0.28),
    (0.90, 0.24, 0.42, -0.08),
    (1.25, 0.10, 0.36, 0.10),
    (1.40, 0.02, 0.32, 0.20),
]
FUSELAGE_ROUND = (2.2, 2.5)   # süperelips üsleri: üst yuvarlak, alt biraz dolgun

# Kanat yarısı: x, hücum kenarı z, veter, veter çizgisi y, üst kalınlık, alt kalınlık (veterin payı), eğim (°).
# Kök gövdenin üstüne oturur; iç kanat sabit veterli, dış kanatta firar kenarı öne gelir; hafif dihedral.
WING = [
    (0.25, -2.42, 1.87, 0.66, 0.10, 0.060, 0.0),
    (0.70, -2.40, 1.85, 0.67, 0.10, 0.060, 0.0),
    (2.10, -2.38, 1.83, 0.68, 0.10, 0.060, 0.0),
    (3.30, -2.36, 1.76, 0.69, 0.10, 0.060, 0.0),
    (6.00, -2.25, 1.42, 0.73, 0.095, 0.055, 0.0),
    (9.00, -2.13, 1.09, 0.77, 0.090, 0.050, 0.0),
    (11.85, -2.03, 0.80, 0.81, 0.085, 0.050, 0.0),
    (12.10, -2.00, 0.68, 0.82, 0.080, 0.045, 0.0),
]
# Kumanda yüzeyleri: oyun her yüzeyi "<ad>HingeA" → "<ad>HingeB" ekseninde döndürür (aksungur.gd, aircraft_view.gd).
AILERON_SPAN = (6.75, 11.85)   # en yakın kanat kesitine oturur
AILERON_CUT = (0.72, 0.74)
FLAP_SPAN = (2.70, 6.00)   # sabit flap (yalnız ek yeri görünür)
FLAP_CUT = (0.72, 0.74)

# Motor yuvası ve kuyruk kirişi tek parça: z, yarı genişlik, üst, alt, merkez y. Önü pervane düzlemi.
ENGINE_X = 2.10
NACELLE = [
    (-4.15, 0.17, 0.17, 0.17, 0.28),
    (-4.05, 0.26, 0.27, 0.28, 0.28),
    (-3.80, 0.34, 0.36, 0.41, 0.28),
    (-3.30, 0.37, 0.42, 0.50, 0.30),
    (-2.40, 0.38, 0.44, 0.54, 0.32),
    (-1.40, 0.37, 0.44, 0.53, 0.32),
    (-0.40, 0.32, 0.38, 0.44, 0.34),
    (0.40, 0.21, 0.25, 0.25, 0.38),
    (1.00, 0.145, 0.15, 0.15, 0.40),
    (1.60, 0.130, 0.135, 0.135, 0.40),
    (3.40, 0.120, 0.125, 0.125, 0.40),
    (5.20, 0.110, 0.115, 0.115, 0.40),
    (6.20, 0.090, 0.090, 0.090, 0.40),
    (6.40, 0.020, 0.020, 0.020, 0.40),
]
INTAKE_Y = -0.03   # pervanenin altındaki hava ağzının merkezi

# Dik kuyruk (her kirişte): y, hücum kenarı z, veter, kalınlık. Firar kenarı dik (z 6,27); kirişin üstünde
# öne uzanan yumuşak geçiş, altında kısa alt kuyruk.
FIN = [
    (0.40, 4.05, 2.22, 0.09),
    (0.55, 4.25, 2.02, 0.10),
    (0.75, 4.70, 1.57, 0.10),
    (1.05, 5.02, 1.25, 0.095),
    (1.40, 5.22, 1.05, 0.09),
    (1.70, 5.42, 0.85, 0.08),
]
VENTRAL = [(-0.02, 5.35, 0.92, 0.06), (0.42, 5.05, 1.22, 0.08)]
RUDDER_SPAN = (0.75, 1.40)   # y
RUDDER_CUT = (0.70, 0.72)
# Yatay kuyruk yarısı (ortadan kirişe): x, hücum kenarı z, veter, y, yarı kalınlık (veterin payı).
TAILPLANE = [
    (0.00, 4.40, 1.05, 0.40, 0.060),
    (1.00, 4.40, 1.05, 0.40, 0.060),
    (2.10, 4.40, 1.05, 0.40, 0.060),
]
ELEVATOR_SPAN = (0.25, 1.80)
ELEVATOR_CUT = (0.68, 0.70)

# Kanat altı pilonları: x (kanat boyunca). Mühimmat merkezi pilonun STORE_DROP altında (aksungur.gd okur:
# modelde "Station<sıra>" noktaları).
STATIONS = (3.30, 4.70, 6.10)
STORE_DROP = 0.36   # veter çizgisinden mühimmat merkezine
STORE_TOP = 0.11    # mühimmat merkezinden pilonun altına

NOSE_WHEEL = (Vector((0.0, -GROUND + 0.20, -4.95)), 0.20, 0.12)   # merkez, yarıçap, genişlik
NOSE_HINGE = Vector((0.0, -0.45, -4.90))
NOSE_FOLD = -95.0     # burun bacağı geriye katlanır (x ekseni; eksi: teker arkaya)
NOSE_BAY = (-5.10, -4.05)
MAIN_WHEEL = (Vector((ENGINE_X, -GROUND + 0.30, -1.55)), 0.30, 0.17)   # motor yuvasının altında
MAIN_HINGE = Vector((ENGINE_X, 0.05, -1.70))
MAIN_FOLD = -97.0     # ana bacak motor yuvasına geriye katlanır
MAIN_BAY = (-1.95, -0.25)
TURRET = (Vector((0.0, -0.80, -5.72)), 0.23)
MAST = (-0.35, 0.42)   # sırttaki anten direği: z, boy

# İşaretler (fotoğraflardan; firma yazısı, logo ve kuyruk numarası konmaz).
FLAG = (5.42, 1.50, 0.28)             # dik kuyrukların dış yanı: direk tarafının z'si, merkez y, yükseklik
BOOM_ROUNDEL = (2.20, 0.40, 0.095)    # kirişlerin dış yanı: z, y, yarıçap
WING_ROUNDEL = (-9.50, -1.70, 0.22)   # yalnız sol kanadın üstü: x, z, yarıçap

COLORS = {
    "skin": (0.62, 0.65, 0.68, 1.0),
    "skin_light": (0.70, 0.72, 0.74, 1.0),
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


def lerp_rows(rows, key, cols):
    """Satırlarda key'e göre doğrusal ara değer (cols sütunları)."""
    for a, b in zip(rows, rows[1:]):
        if a[0] <= key <= b[0]:
            t = (key - a[0]) / (b[0] - a[0])
            return tuple(a[i] + (b[i] - a[i]) * t for i in cols)
    return tuple((rows[0] if key < rows[0][0] else rows[-1])[i] for i in cols)


def fuselage_at(z):
    """Gövdenin z'deki (yarı genişlik, üst y, alt y) değeri."""
    return lerp_rows(smooth_rows(FUSELAGE, 6), z, (1, 2, 3))


def wing_at(x):
    """Kanadın x'teki (hücum kenarı z, veter, veter çizgisi y)."""
    return lerp_rows(WING, x, (1, 2, 3))


def nacelle_bottom(z):
    hw, top, bottom, cy = lerp_rows(NACELLE, z, (1, 2, 3, 4))
    return cy - bottom


def build_fuselage():
    rings = []
    for z, hw, top, bottom in smooth_rows(FUSELAGE, 6):
        cy = (top + bottom) / 2
        rings.append(superellipse_ring(0.0, cy, z, hw, top - cy, cy - bottom, 48, *FUSELAGE_ROUND))
    loft("Fuselage", rings, "skin", sharp_deg=60.0)
    # Kanadın arkasında sırtta anten direği: ince gövde, tepede yassı başlık
    z, h = MAST
    _, top, _ = fuselage_at(z)
    tube("Mast", [((0, top - 0.04, z), 0.065), ((0, top + h * 0.5, z), 0.055), ((0, top + h, z), 0.05)], "skin", sides=16)
    cylinder("MastCap", (0, top + h, z), (0, top + h + 0.07, z), 0.09, "skin", sides=20)
    # Karın ve sırt antenleri
    for z, h, up in ((-2.8, 0.18, True), (-1.6, 0.14, False), (0.2, 0.14, False)):
        _, top, bottom = fuselage_at(z)
        y0, y1 = (top - 0.02, top + h) if up else (bottom + 0.02, bottom - h)
        loft("Antenna%d" % int(z * 10 + 40), [airfoil(Vector((0, y0, z)), Vector((0, 0, 0.20)), Vector((1, 0, 0)), 0.08, 0.08, 16),
                                               airfoil(Vector((0, y1, z + 0.08)), Vector((0, 0, 0.10)), Vector((1, 0, 0)), 0.08, 0.08, 16)],
             "dark")
    # Kamera topu: burun altında en önde, kısa boyunla
    c, r = TURRET
    _, _, bottom = fuselage_at(c.z)
    cylinder("TurretNeck", c + Vector((0, r * 0.5, 0)), Vector((0, bottom + 0.05, c.z)), r * 0.62, "camera", sides=24)
    sphere("Turret", c, r, "camera")
    sphere("TurretWindow", c + Vector((0, -0.03, -r * 0.80)), 1.0, "glass", scale=(r * 0.45, r * 0.38, r * 0.28))
    # Burunda uzun pitot borusu
    cylinder("Probe", (0.0, -0.10, -6.20), (0.0, -0.12, -7.15), 0.014, "metal", sides=8)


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
        x, le, chord, y = WING[-1][:4]
        marker("Strobe" + tag, (side * (x + 0.03), y, le + chord * 0.5))


def build_nacelles():
    for side, tag in ((-1, "L"), (1, "R")):
        x = side * ENGINE_X
        loft("Nacelle" + tag, [superellipse_ring(x, cy, z, hw, top, bottom, 32, 2.2, 2.4)
                               for z, hw, top, bottom, cy in smooth_rows(NACELLE, 4)], "skin", sharp_deg=60.0)
        # Pervanenin altındaki hava ağzı: oval dudak, koyu iç, yuvanın altına uzanan kaporta
        scoop = []
        for z, hw, h in smooth_rows([(-3.98, 0.11, 0.06), (-3.88, 0.13, 0.07), (-3.55, 0.12, 0.065),
                                     (-3.05, 0.08, 0.04), (-2.70, 0.02, 0.015)], 4):
            scoop.append(superellipse_ring(x, INTAKE_Y, z, hw, h, h, 28, 2.6, 2.6))
        loft("Intake" + tag, scoop, "skin", caps=(False, True))
        loft("IntakeMouth" + tag, [superellipse_ring(x, INTAKE_Y, z, 0.09, 0.04, 0.04, 28, 2.6, 2.6) for z in (-3.975, -3.85)],
             "dark", caps=(True, False))
        # Egzoz: motor yuvasının dış yanında kısa, arkaya bakan boru
        a = Vector((x + side * 0.30, 0.16, -2.75))
        b = Vector((x + side * 0.38, 0.12, -2.35))
        tube("Exhaust" + tag, [(a, 0.065), (a.lerp(b, 0.5), 0.07), (b, 0.075)], "exhaust", sides=16)
        cylinder("ExhaustHole" + tag, b - (b - a).normalized() * 0.04, b + (b - a).normalized() * 0.002, 0.058, "dark", sides=16)
        marker("Propeller" + tag, (x, NACELLE[0][4], NACELLE[0][0]))


def build_tail():
    rows = smooth_rows(FIN, 3)
    r0 = min(range(len(rows)), key=lambda i: abs(rows[i][0] - RUDDER_SPAN[0]))
    r1 = min(range(len(rows)), key=lambda i: abs(rows[i][0] - RUDDER_SPAN[1]))
    for side, tag in ((-1, "L"), (1, "R")):
        x = side * ENGINE_X
        def fin_rings(part, x0=0.0, x1=1.0):
            return [airfoil(Vector((x, y, le)), Vector((0, 0, chord)), Vector((1, 0, 0)), thick / chord / 2, thick / chord / 2,
                            32, x0=x0, x1=x1) for y, le, chord, thick in part]
        loft("Fin" + tag, fin_rings(rows[:r0 + 1]), "skin", sharp_deg=55.0)
        loft("FinMid" + tag, fin_rings(rows[r0:r1 + 1], 0.0, RUDDER_CUT[0]), "skin", sharp_deg=55.0)
        loft("Rudder" + tag, fin_rings(rows[r0:r1 + 1], RUDDER_CUT[1], 1.0), "skin", sharp_deg=55.0)
        loft("FinTop" + tag, fin_rings(rows[r1:]), "skin", sharp_deg=55.0)
        loft("Ventral" + tag, fin_rings(VENTRAL), "skin", sharp_deg=55.0)
        for name, row in (("HingeA", rows[r0]), ("HingeB", rows[r1])):
            y, le, chord = row[0], row[1], row[2]
            marker("Rudder" + tag + name, (x, y, le + chord * RUDDER_CUT[1]))
        y, le, chord, thick = FIN[-1]
        sphere("FinCap" + tag, (x, y, le + chord * 0.5), 1.0, "skin", scale=(thick / 2, 0.03, chord * 0.5))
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
    """Takım menteşesi: oyun "<ad>HingeA" → "<ad>HingeB" ekseninde katlar (aksungur.gd RETRACT)."""
    marker(name + "HingeA", a, parent)
    marker(name + "HingeB", b, parent)


def door_pair(prefix, parent, centre_x, half_gap, y_at, z0, z1, drop):
    """Takım yuvasının iki kapağı: menteşeler yuvanın iki kenarında, açıkken aşağı sarkar, kapanırken içe yatar.
    Kapanma açısı yazdırılır (aksungur.gd RETRACT ile aynı olmalı)."""
    for s, tag in ((-1, "L"), (1, "R")):
        x = centre_x + s * half_gap
        a, b = (x, y_at(z0) + 0.02, z0), (x, y_at(z1) + 0.02, z1)
        d = (s * 0.03, -drop, 0)
        door(prefix + tag, parent, a, b, d)
        hinge(prefix + tag, a, b, parent)
        print("%s%s fold %.1f deg" % (prefix, tag, -s * (90.0 + math.degrees(math.atan2(0.03, drop)))))


def leg_fold(name, hinge_at, wheel_at, angle):
    """Bacak katlanınca tekerin vardığı yer (x ekseni çevresinde angle derece)."""
    r = Vector(wheel_at) - Vector(hinge_at)
    a = math.radians(angle)
    stowed = Vector((r.x, r.y * math.cos(a) - r.z * math.sin(a), r.y * math.sin(a) + r.z * math.cos(a))) + Vector(hinge_at)
    print("%s stowed wheel at y %.2f z %.2f" % (name, stowed.y, stowed.z))


def build_gear():
    """Katlanır takım. Burun bacağı geriye, gövdedeki iki kapaklı yuvaya; ana bacaklar geriye, motor yuvalarının
    altındaki iki kapaklı yuvaya katlanır. Model açık (yerdeki) duruştadır; oyun menteşelerde aksungur.gd
    RETRACT açılarıyla katlar."""
    gear = empty("Gear")
    # Burun: dik bacak, çatal, tek teker
    c, r, w = NOSE_WHEEL
    top = NOSE_HINGE
    knee = Vector((0, c.y + 0.34, c.z + 0.02))
    hinge("NoseLeg", top + Vector((-0.1, 0, 0)), top + Vector((0.1, 0, 0)), gear)
    tube("NoseLeg", [(top, 0.06), (knee, 0.055), (knee + Vector((0, -0.08, 0)), 0.045)], "metal", gear, 14)
    tube("NoseStrut", [(top + Vector((0, 0.02, 0.38)), 0.028), (knee + Vector((0, 0.18, 0.01)), 0.028)], "metal", gear, 10)
    for s in (-1, 1):
        tube("NoseFork%d" % (s + 1), [(knee + Vector((s * 0.085, -0.06, 0)), 0.028), (c + Vector((s * 0.085, 0, 0)), 0.026)],
             "metal", gear, 10)
    tube("NoseAxle", [(c + Vector((-0.095, 0, 0)), 0.02), (c + Vector((0.095, 0, 0)), 0.02)], "metal", gear, 8)
    wheel("Nose", gear, c, r, w)
    leg_fold("NoseLeg", top, c, NOSE_FOLD)
    door_pair("NoseDoor", gear, 0.0, 0.13, lambda z: fuselage_at(z)[2], NOSE_BAY[0], NOSE_BAY[1], 0.125)
    # Ana takım: motor yuvasının altından inen bacak, arkada destek, çatallı tek büyük teker
    c, r, w = MAIN_WHEEL
    for side, tag in ((-1, "L"), (1, "R")):
        hub = Vector((side * c.x, c.y, c.z))
        root = Vector((side * MAIN_HINGE.x, MAIN_HINGE.y, MAIN_HINGE.z))
        knee = Vector((hub.x, hub.y + r + 0.14, hub.z - 0.03))
        tube("MainLeg" + tag, [(root, 0.075), (root.lerp(knee, 0.5), 0.07), (knee, 0.065), (knee + Vector((0, -0.08, 0)), 0.05)],
             "metal", gear, 14)
        tube("MainBrace" + tag, [(root + Vector((0, -0.02, 0.36)), 0.032), (root.lerp(knee, 0.55), 0.032)], "metal", gear, 10)
        for s in (-1, 1):
            tube("MainFork%s%d" % (tag, s + 1), [(knee + Vector((s * (w * 0.5 + 0.035), -0.06, 0)), 0.032),
                                                (hub + Vector((s * (w * 0.5 + 0.035), 0, 0)), 0.03)], "metal", gear, 10)
        tube("MainAxle" + tag, [(hub - Vector((w * 0.5 + 0.05, 0, 0)), 0.03), (hub + Vector((w * 0.5 + 0.05, 0, 0)), 0.03)],
             "metal", gear, 8)
        wheel("Main" + tag, gear, hub, r, w)
        cylinder("Brake" + tag, hub + Vector((side * w * 0.42, 0, 0)), hub + Vector((side * w * 0.55, 0, 0)), r * 0.45, "dark", gear)
        hinge("MainLeg" + tag, root + Vector((-0.1, 0, 0)), root + Vector((0.1, 0, 0)), gear)
        leg_fold("MainLeg" + tag, root, hub, MAIN_FOLD)
        door_pair("MainDoor" + tag, gear, side * ENGINE_X, 0.17, nacelle_bottom, MAIN_BAY[0], MAIN_BAY[1], 0.165)
    _, _, bottom = fuselage_at(-2.2)
    marker("BeaconBelly", (0.0, bottom - 0.03, -2.2))
    z, h = MAST
    _, top, _ = fuselage_at(z)
    marker("BeaconTop", (0.0, top + h + 0.10, z))


def build_markings():
    import bpy
    z0, yc, g = FLAG
    for side, tag in ((-1, "L"), (1, "R")):
        fin = surface_tree(*[bpy.data.objects[n + tag] for n in ("Fin", "FinMid", "FinTop", "Rudder")])
        turkish_flag("Flag" + tag, projector(fin, (side * ENGINE_X, yc, z0), (0, 0, 1), (0, 1, 0), (-side, 0, 0)), g)
    def roundel(prefix, mapping, r):
        decal(prefix + "Outer", disc_tris(0.0, 0.0, r), mapping, 0, "red")
        decal(prefix + "Ring", disc_tris(0.0, 0.0, r * 0.7), mapping, 1, "white")
        decal(prefix + "Core", disc_tris(0.0, 0.0, r * 0.36), mapping, 2, "red")
    z, y, r = BOOM_ROUNDEL
    for side, tag in ((-1, "L"), (1, "R")):
        boom = surface_tree(bpy.data.objects["Nacelle" + tag])
        roundel("BoomRoundel" + tag, projector(boom, (side * ENGINE_X, y, z), (0, 0, 1), (0, 1, 0), (-side, 0, 0)), r)
    x, z, r = WING_ROUNDEL
    wing = surface_tree(bpy.data.objects["WingOuterL"])
    roundel("WingRoundel", projector(wing, (x, 2.0, z), (1, 0, 0), (0, 0, -1), (0, -1, 0)), r)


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
    print("AKSUNGUR parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


main()
