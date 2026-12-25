"""Wing Loong II görünüm modelini kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/wing_loong2_model.py -- assets/models/aircraft/wing_loong2.glb

Gerçek örneği tek turboproplu orta MALE sınıfı İHA'dır (kaynaklar docs/TEKNIK_BILGILER.md › Wing Loong II). Ölçüler: kanat açıklığı 20,5 m, boy 11 m, yükseklik 4,1 m. Yapı MQ-9B betiğinin (mq9b_model.py)
kopyasıdır; ölçüler ve biçim sabitleri farklıdır (çalışan modeli değiştirmemek için ortak modüle alınmadı).
Koordinatlar Godot düzenindedir (x sağ, y yukarı, burun -z); gövde ekseni y = 0, tekerlek altı y = -GROUND.
Parçaların dönüşümü birimdir, UV metredir. Malzeme adları oyunda kendi malzemeleriyle değiştirilir
(scripts/view3d/aircraft/wing_loong2.gd). Pervane ve mühimmat oyunda koddan eklenir; modelde yerleri işaretlidir.

Uçak: iri yuvarlak burun ve üstünde uydu anteni kamburu, ince gövde; gövdenin ortasına oturan, firar kenarı uca
doğru daralan kanat ve uçta belirgin yukarı kıvrık kanatçık; dik açılı yüksek yukarı V kuyruk ve altında dümenli
karın yüzgeci; arkada üç palli itici pervane; arka karında motor hava girişi, iki yanda egzoz; burun altında kamera
topu; üç tekerlekli katlanır takım. Kanat başına üç istasyon. Pal sayısı, kamburun ve takımın biçimi fotoğrafla
doğrulanmadı (yaklaşık).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402

from mathutils import Vector  # noqa: E402

GROUND = 1.50   # gövde ekseninden tekerlek altına (V kuyruk ucu +2,60: toplam yükseklik 4,1 m)

# Gövde kesitleri: z, yarı genişlik, üst y, alt y. Burun -z (z -5,25), pervane düzlemi z 5,32 (göbek ucu 5,75).
FUSELAGE = [
    (-5.25, 0.05, -0.12, -0.24),
    (-5.13, 0.25, 0.17, -0.40),
    (-4.90, 0.37, 0.41, -0.47),
    (-4.45, 0.44, 0.64, -0.50),
    (-3.85, 0.46, 0.74, -0.51),
    (-3.20, 0.46, 0.70, -0.51),
    (-2.55, 0.45, 0.55, -0.50),
    (-1.95, 0.44, 0.47, -0.49),
    (-0.70, 0.43, 0.45, -0.46),
    (1.00, 0.40, 0.45, -0.41),
    (2.50, 0.34, 0.42, -0.32),
    (3.70, 0.26, 0.34, -0.21),
    (4.65, 0.18, 0.25, -0.12),
    (5.30, 0.13, 0.17, -0.08),
]
FUSELAGE_ROUND = (2.3, 2.6)   # süperelips üsleri
SPINNER = (5.32, 5.75, 0.15)  # pervane göbeği: başlangıç z, uç z, yarıçap
PROP_Y = 0.05

# Kanat yarısı: x, hücum kenarı z, veter, veter çizgisi y, üst kalınlık, alt kalınlık (veterin payı).
WING = [
    (0.30, -0.76, 1.70, 0.16, 0.095, 0.055),
    (0.60, -0.73, 1.63, 0.17, 0.095, 0.055),
    (1.00, -0.71, 1.58, 0.18, 0.095, 0.055),
    (3.50, -0.63, 1.26, 0.24, 0.090, 0.050),
    (7.00, -0.52, 0.92, 0.32, 0.085, 0.045),
    (9.90, -0.42, 0.64, 0.39, 0.080, 0.040),
    (10.10, -0.41, 0.60, 0.40, 0.070, 0.035),
]
FLAP_SPAN = (1.05, 6.20)
FLAP_CUT = (0.72, 0.74)
AILERON_SPAN = (6.60, 9.90)
AILERON_CUT = (0.72, 0.74)
# Kanat ucu kıvrımı (belirgin): dikeyden WINGLET_CANT kadar dışa yatık; s, hücum kenarı z, veter, kalınlık.
WINGLET_CANT = 15.0
WINGLET = [(0.00, -0.41, 0.60, 0.040), (0.15, -0.35, 0.52, 0.036), (0.42, -0.22, 0.38, 0.030), (0.78, -0.04, 0.22, 0.022)]

# V kuyruk yarısı: s, hücum kenarı z, veter, kalınlık. Düzlem dikeyden FIN_CANT kadar dışa yatık.
FIN_ROOT = (0.10, 0.17)
FIN_CANT = 38.0
FIN = [
    (0.00, 3.60, 1.38, 0.12),
    (0.50, 3.74, 1.26, 0.11),
    (1.70, 4.06, 1.02, 0.09),
    (3.08, 4.42, 0.70, 0.06),
]
RUDDERVATOR_SPAN = (0.40, 2.85)
RUDDERVATOR_CUT = (0.66, 0.68)
VENTRAL_TOP = -0.10
VENTRAL = [(0.00, 3.75, 1.15, 0.10), (0.30, 3.88, 1.00, 0.09), (0.80, 4.16, 0.70, 0.07)]
VENTRAL_RUDDER = (0.15, 0.64)
VENTRAL_CUT = (0.62, 0.64)

BELLY_SCOOP = [(1.45, -0.44, 0.14), (1.60, -0.46, 0.16), (2.25, -0.42, 0.16), (2.85, -0.32, 0.12), (3.30, -0.21, 0.06)]
TOP_SCOOP = [(1.60, 0.46, 0.07), (1.70, 0.47, 0.08), (2.10, 0.45, 0.07), (2.40, 0.41, 0.03)]

STATIONS = (2.00, 3.50, 5.00)
STORE_DROP = 0.32
STORE_TOP = 0.10

NOSE_WHEEL = (Vector((0.0, -GROUND + 0.20, -4.25)), 0.20, 0.12)
MAIN_WHEEL = (Vector((1.25, -GROUND + 0.24, 0.80)), 0.24, 0.14)
GEAR_DEPTH = 0.20
MAIN_ROOT = (0.28, 0.12)
NOSE_STOW = (0.0, 0.06, 1.0)
MAIN_STOW = (0.20, -0.16, 2.10)
MAIN_BRACE = 0.15
NOSE_BAY = (-4.45, -3.20)
NOSE_DOOR_X = 0.15
P_BOTTOM = 2.6
TURRET = (Vector((0.0, -0.70, -2.80)), 0.22)   # karında, burun tekerinin arkasında

FLAG = (2.00, 0.24, 0.24)
BODY_ROUNDEL = (2.55, 0.05, 0.15)
SEAM = 0.04

COLORS = {
    "skin": (0.68, 0.69, 0.70, 1.0),
    "camera": (0.55, 0.58, 0.60, 1.0),
    "dark": (0.05, 0.05, 0.06, 1.0),
    "exhaust": (0.20, 0.18, 0.16, 1.0),
    "metal": (0.58, 0.60, 0.62, 1.0),
    "rubber": (0.03, 0.03, 0.035, 1.0),
    "glass": (0.02, 0.05, 0.09, 1.0),
    "red": (0.72, 0.06, 0.07, 1.0),
    "white": (0.93, 0.93, 0.92, 1.0),
}
model_kit.COLORS.update(COLORS)
model_kit.AO_DISTANCE = 0.9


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


def fin_frame(side):
    """V kuyruk düzlemi: kök noktası, açıklık yönü (dışa yatık), düzlemin dış normali."""
    c = math.radians(FIN_CANT)
    base = Vector((side * FIN_ROOT[0], FIN_ROOT[1], 0.0))
    up = Vector((side * math.sin(c), math.cos(c), 0.0))
    normal = Vector((up.y, -up.x, 0.0)) * side
    return base, up, normal


def ventral_frame():
    """Karın yüzgeci düzlemi: kök noktası, aşağı açıklık yönü, sağa bakan normal."""
    return Vector((0.0, VENTRAL_TOP, 0.0)), Vector((0.0, -1.0, 0.0)), Vector((1.0, 0.0, 0.0))


def surface_rings(frame, part, x0=0.0, x1=1.0, n=32):
    base, up, normal = frame
    return [airfoil(base + up * s + Vector((0, 0, le)), Vector((0, 0, chord)), normal,
                    thick / chord / 2, thick / chord / 2, n, x0=x0, x1=x1) for s, le, chord, thick in part]


def nearest(rows, value):
    return min(range(len(rows)), key=lambda i: abs(rows[i][0] - value))


def build_fuselage():
    rings = []
    for z, hw, top, bottom in smooth_rows(FUSELAGE, 6):
        cy = (top + bottom) / 2
        rings.append(superellipse_ring(0.0, cy, z, hw, top - cy, cy - bottom, 48, *FUSELAGE_ROUND))
    loft("Fuselage", rings, "skin", sharp_deg=60.0)
    z0, z1, r = SPINNER
    marker("Propeller", (0.0, PROP_Y, z0 + 0.04))
    # Arka karında motor hava girişi: öne bakan yuvarlak ağız, arkaya gövdeye gömülür
    tube("BellyScoop", [((0, y, z), r) for z, y, r in smooth_rows(BELLY_SCOOP, 4)], "skin", sides=32, squash=0.8)
    z, y, r = BELLY_SCOOP[0]
    cylinder("BellyScoopMouth", (0, y, z - 0.002), (0, y, z + 0.10), r * 0.75, "dark", sides=32)
    tube("TopScoop", [((0, y, z), r) for z, y, r in smooth_rows(TOP_SCOOP, 4)], "skin", sides=24)
    z, y, r = TOP_SCOOP[0]
    cylinder("TopScoopMouth", (0, y, z - 0.002), (0, y, z + 0.06), r * 0.7, "dark", sides=24)
    # Egzoz: arka gövdenin iki yanında, dışa ve arkaya bakan kısa borular
    for s in (-1, 1):
        hw, _, _ = fuselage_at(3.10)
        a, b = Vector((s * (hw - 0.04), 0.02, 3.05)), Vector((s * (hw + 0.10), -0.01, 3.42))
        tube("Exhaust%d" % (s + 1), [(a, 0.055), (b, 0.06)], "exhaust", sides=16)
        cylinder("ExhaustHole%d" % (s + 1), b - (b - a).normalized() * 0.03, b + (b - a).normalized() * 0.002, 0.046,
                 "dark", sides=16)
    # Kamera topu: karında kısa boyunla
    c, r = TURRET
    cylinder("TurretNeck", c + Vector((0, 0.10, 0)), c + Vector((0, 0.32, 0)), r * 0.70, "camera", sides=24)
    sphere("Turret", c, r, "camera")
    sphere("TurretWindow", c + Vector((0, -0.03, -r * 0.82)), 1.0, "glass", scale=(r * 0.42, r * 0.36, r * 0.24))
    # Antenler: sırtta bıçak anten, karında iki bıçak
    _, top, _ = fuselage_at(-1.50)
    loft("TopAntenna", [airfoil(Vector((0, top - 0.02, -1.58)), Vector((0, 0, 0.20)), Vector((1, 0, 0)), 0.09, 0.09, 16),
                        airfoil(Vector((0, top + 0.24, -1.48)), Vector((0, 0, 0.10)), Vector((1, 0, 0)), 0.09, 0.09, 16)], "dark")
    for z in (-1.6, 0.3):
        _, _, bottom = fuselage_at(z)
        loft("BellyAntenna%d" % int(z * 10 + 20), [airfoil(Vector((0, bottom + 0.02, z)), Vector((0, 0, 0.16)), Vector((1, 0, 0)), 0.08, 0.08, 16),
                                                   airfoil(Vector((0, bottom - 0.15, z + 0.07)), Vector((0, 0, 0.08)), Vector((1, 0, 0)), 0.08, 0.08, 16)],
             "dark")


def build_wings():
    rows = smooth_rows(WING, 4)
    f0, f1 = nearest(rows, FLAP_SPAN[0]), nearest(rows, FLAP_SPAN[1])
    a0, a1 = nearest(rows, AILERON_SPAN[0]), nearest(rows, AILERON_SPAN[1])
    for side, tag in ((-1, "L"), (1, "R")):
        def rings(part, x0=0.0, x1=1.0):
            return [airfoil(Vector((side * x, y, le)), Vector((0, 0, chord)), Vector((0, 1, 0)), upper, lower, 48, x0=x0, x1=x1)
                    for x, le, chord, y, upper, lower in part]
        loft("WingRoot" + tag, rings(rows[:f0 + 1]), "skin", sharp_deg=55.0)
        loft("WingInner" + tag, rings(rows[f0:f1 + 1], 0.0, FLAP_CUT[0]), "skin", sharp_deg=55.0)
        loft("Flap" + tag, rings(rows[f0:f1 + 1], FLAP_CUT[1], 1.0), "skin", sharp_deg=55.0)
        loft("WingMid" + tag, rings(rows[f1:a0 + 1]), "skin", sharp_deg=55.0)
        loft("WingOuter" + tag, rings(rows[a0:a1 + 1], 0.0, AILERON_CUT[0]), "skin", sharp_deg=55.0)
        loft("Aileron" + tag, rings(rows[a0:a1 + 1], AILERON_CUT[1], 1.0), "skin", sharp_deg=55.0)
        loft("WingTip" + tag, rings(rows[a1:]), "skin", sharp_deg=55.0)
        for name, row in (("HingeA", rows[a0]), ("HingeB", rows[a1])):
            x, le, chord, y = row[:4]
            marker("Aileron" + tag + name, (side * x, y, le + chord * AILERON_CUT[1]))
        # Kanat ucu kıvrımı: uç kesitinden yukarı ve hafif dışa
        x, le, chord, y = WING[-1][:4]
        c = math.radians(WINGLET_CANT)
        up = Vector((side * math.sin(c), math.cos(c), 0.0))
        frame = (Vector((side * (x - 0.01), y, 0.0)), up, Vector((up.y, -up.x, 0.0)) * side)
        loft("Winglet" + tag, surface_rings(frame, smooth_rows(WINGLET, 3), n=32), "skin", sharp_deg=55.0)
        s, wle, wchord, _ = WINGLET[-1]
        tip = frame[0] + up * s
        marker("Strobe" + tag, (tip.x, tip.y + 0.02, wle + wchord * 0.6))


def build_tail():
    rows = smooth_rows(FIN, 4)
    r0, r1 = nearest(rows, RUDDERVATOR_SPAN[0]), nearest(rows, RUDDERVATOR_SPAN[1])
    for side, tag in ((-1, "L"), (1, "R")):
        frame = fin_frame(side)
        base, up, _ = frame
        loft("Fin" + tag, surface_rings(frame, rows[:r0 + 1]), "skin", sharp_deg=50.0)
        loft("FinMid" + tag, surface_rings(frame, rows[r0:r1 + 1], 0.0, RUDDERVATOR_CUT[0]), "skin", sharp_deg=50.0)
        loft("Ruddervator" + tag, surface_rings(frame, rows[r0:r1 + 1], RUDDERVATOR_CUT[1], 1.0), "skin", sharp_deg=50.0)
        loft("FinTop" + tag, surface_rings(frame, rows[r1:]), "skin", sharp_deg=50.0)
        for name, row in (("HingeA", rows[r0]), ("HingeB", rows[r1])):
            s, le, chord = row[:3]
            p = base + up * s
            marker("Ruddervator" + tag + name, (p.x, p.y, le + chord * RUDDERVATOR_CUT[1]))
    # Karın yüzgeci ve dümeni (menteşe A üstte, B altta)
    rows = smooth_rows(VENTRAL, 4)
    v0, v1 = nearest(rows, VENTRAL_RUDDER[0]), nearest(rows, VENTRAL_RUDDER[1])
    frame = ventral_frame()
    base, up, _ = frame
    loft("Ventral", surface_rings(frame, rows[:v0 + 1]), "skin", sharp_deg=50.0)
    loft("VentralMid", surface_rings(frame, rows[v0:v1 + 1], 0.0, VENTRAL_CUT[0]), "skin", sharp_deg=50.0)
    loft("Rudder", surface_rings(frame, rows[v0:v1 + 1], VENTRAL_CUT[1], 1.0), "skin", sharp_deg=50.0)
    loft("VentralTip", surface_rings(frame, rows[v1:]), "skin", sharp_deg=50.0)
    for name, row in (("HingeA", rows[v0]), ("HingeB", rows[v1])):
        d, le, chord = row[:3]
        p = base + up * d
        marker("Rudder" + name, (p.x, p.y, le + chord * VENTRAL_CUT[1]))
    marker("BeaconTop", (0.0, TOP_SCOOP[1][1] + TOP_SCOOP[1][2] + 0.02, 1.95))
    _, _, bottom = fuselage_at(-0.6)
    marker("BeaconBelly", (0.0, bottom - 0.03, -0.6))


def build_pylons():
    """Kanat altı pilonları: mühimmat atılınca da yerinde kalır. "Station<sıra>" mühimmat merkezidir."""
    index = 0
    for side, tag in ((-1, "L"), (1, "R")):
        for x in STATIONS:
            le, chord, y = wing_at(x)
            store_y = y - STORE_DROP
            front = le + chord * 0.15
            length = chord * 0.55
            rings = [airfoil(Vector((side * x, h, front)), Vector((0, 0, length)), Vector((1, 0, 0)), 0.10, 0.10, 24)
                     for h in (store_y + STORE_TOP, store_y + STORE_TOP + 0.02, y)]
            loft("Pylon%s%d" % (tag, int(x * 10)), rings, "skin", sharp_deg=60.0)
            marker("Station%d" % index, (side * x, store_y, front + length * 0.45))
            index += 1


def lower_y(z, x):
    """Gövde alt yüzeyinin z kesitinde, |x| genişliğindeki y'si (alt süperelips)."""
    hw, top, bottom = fuselage_at(z)
    cy = (top + bottom) / 2
    u = min(abs(x) / hw, 1.0)
    return cy - (cy - bottom) * (1.0 - u ** P_BOTTOM) ** (1.0 / P_BOTTOM)


def door(name, parent, hinge_a, hinge_b, down, mat="skin"):
    """İnce kapak: menteşe çizgisinden down kadar sarkar (açık takım kapağı)."""
    a, b, d = Vector(hinge_a), Vector(hinge_b), Vector(down)
    side = (b - a).cross(d).normalized() * 0.012
    rings = [[a - side, b - side, b + d - side, a + d - side], [a + side, b + side, b + d + side, a + d + side]]
    return loft(name, rings, mat, parent, sharp_deg=30.0)


def hinge(name, a, b, parent):
    """Takım menteşesi: oyun "<ad>HingeA" → "<ad>HingeB" ekseninde katlar (wing_loong2.gd RETRACT)."""
    marker(name + "HingeA", a, parent)
    marker(name + "HingeB", b, parent)


def flap_door(name, parent, a, b, closed, hang):
    """Gövde yüzeyine oturan kapak: a→b menteşesi, kapalıyken closed yönünde yatar, açıkken hang yönüne sarkar.
    Kapanma açısı yazdırılır (wing_loong2.gd RETRACT)."""
    a, b, closed, hang = Vector(a), Vector(b), Vector(closed), Vector(hang)
    axis = (b - a).normalized()
    c = closed - axis * axis.dot(closed)
    o = (hang - axis * axis.dot(hang)).normalized() * c.length
    door(name, parent, a, b, o)
    hinge(name, a, b, parent)
    print("%s close %.1f deg" % (name, math.degrees(math.atan2(axis.dot(o.cross(c)), o.dot(c)))))


def fold(name, parent, root, leg, axle, stow_leg, stow_axle):
    """Bacağı tek eksende katlayan dönüş: leg yönü stow_leg'e, dingil stow_axle'a olabildiğince yaklaşır.
    Menteşe noktalarını koyar, ekseni ve açıyı yazdırır."""
    from mathutils import Matrix
    def frame(d, a):
        d = Vector(d).normalized()
        w = (Vector(a) - d * d.dot(Vector(a))).normalized()
        return Matrix((d, w, d.cross(w))).transposed()
    rot = frame(stow_leg, stow_axle) @ frame(leg, axle).transposed()
    axis, angle = rot.to_quaternion().to_axis_angle()
    hinge(name, root, root + axis * 0.2, parent)
    print("%s fold %.1f deg axis (%.3f, %.3f, %.3f)" % (name, math.degrees(angle), *axis))
    return rot, axis


def build_gear():
    """Takım açık (yerdeki) duruştadır; oyun menteşelerde wing_loong2.gd RETRACT açılarıyla katlar. Burun: dik bacak,
    arkaya çapraz destek, çatal, tek teker. Ana: gövdenin alt yanından dışa ve aşağı açılan bacak, çapraz destek,
    tek teker."""
    gear = empty("Gear")
    c, r, w = NOSE_WHEEL
    top = Vector((0, lower_y(c.z - 0.05, 0.0) + GEAR_DEPTH, c.z - 0.05))
    knee = Vector((0, c.y + 0.34, c.z - 0.04))
    tube("NoseLeg", [(top, 0.055), (knee, 0.05), (knee + Vector((0, -0.08, 0)), 0.045)], "metal", gear, 14)
    tube("NoseStrut", [(top + Vector((0, -0.10, 0.38)), 0.024), (knee + Vector((0, 0.22, 0.02)), 0.024)], "metal", gear, 10)
    for s in (-1, 1):
        tube("NoseFork%d" % (s + 1), [(knee + Vector((s * 0.08, -0.06, 0)), 0.024), (c + Vector((s * 0.08, 0, 0)), 0.022)],
             "metal", gear, 10)
    tube("NoseAxle", [(c + Vector((-0.09, 0, 0)), 0.018), (c + Vector((0.09, 0, 0)), 0.018)], "metal", gear, 8)
    wheel("Nose", gear, c, r, w)
    fold("NoseLeg", gear, top, c - top, (1, 0, 0), NOSE_STOW, (1, 0, 0))
    za, zb = NOSE_BAY
    zm = (za + zb) / 2
    for side, tag in ((-1, "L"), (1, "R")):
        a = (side * NOSE_DOOR_X, lower_y(za, NOSE_DOOR_X) - 0.012, za)
        b = (side * NOSE_DOOR_X, lower_y(zb, NOSE_DOOR_X) - 0.012, zb)
        closed = (-side * (NOSE_DOOR_X - 0.005), lower_y(zm, 0.0) - lower_y(zm, NOSE_DOOR_X), 0)
        flap_door("NoseDoor" + tag, gear, a, b, closed, (side * 0.06, -1.0, 0))
    c, r, w = MAIN_WHEEL
    for side, tag in ((-1, "L"), (1, "R")):
        hub = Vector((side * c.x, c.y, c.z))
        z = c.z - 0.05
        root = Vector((side * MAIN_ROOT[0], lower_y(z, MAIN_ROOT[0]) + MAIN_ROOT[1], z))
        foot = hub - Vector((side * (w * 0.5 + 0.06), -0.05, 0))
        tube("MainLeg" + tag, [(root, 0.065), (root.lerp(foot, 0.5), 0.06), (foot, 0.05)], "metal", gear, 14)
        tube("MainAxle" + tag, [(foot, 0.032), (hub, 0.032)], "metal", gear, 10)
        wheel("Main" + tag, gear, hub, r, w)
        target = Vector((side * MAIN_STOW[0], MAIN_STOW[1], MAIN_STOW[2]))
        rot, axis = fold("MainLeg" + tag, gear, root, hub - root, (side, 0, 0), target - root, (side, 0, 0))
        print("Main%s stowed hub (%.2f, %.2f, %.2f)" % (tag, *(rot @ (hub - root) + root)))
        brace = root + axis * (MAIN_BRACE / axis.x * -side)
        tube("MainBrace" + tag, [(brace, 0.032), (root.lerp(foot, 0.6), 0.032)], "metal", gear, 10)


def strip_tris(points, width):
    """Sürekli ince şerit üçgenleri (2B); points şeridin orta çizgisi."""
    tris = []
    for a, b in zip(points, points[1:]):
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        n = Vector((-d.y, d.x)) * (width / 2)
        tris += [((a - n)[:], (b - n)[:], (b + n)[:]), ((a - n)[:], (b + n)[:], (a + n)[:])]
    return tris


def build_markings():
    """Bayrak iki V kuyruk yüzünün dışında, kokart arka gövdenin iki yanında."""
    import bpy
    s0, back, g = FLAG
    le = next(a[1] + (b[1] - a[1]) * (s0 - a[0]) / (b[0] - a[0]) for a, b in zip(FIN, FIN[1:]) if a[0] <= s0 <= b[0])
    for side, tag in ((-1, "L"), (1, "R")):
        base, up, normal = fin_frame(side)
        tree = surface_tree(*[bpy.data.objects[n + tag] for n in ("Fin", "FinMid", "FinTop")])
        origin = base + up * s0 + Vector((0, 0, le + back))
        turkish_flag("Flag" + tag, projector(tree, origin, (0, 0, 1), up, -normal), g)
    body = surface_tree(bpy.data.objects["Fuselage"])
    z, y, r = BODY_ROUNDEL
    for side, tag in ((-1, "L"), (1, "R")):
        mapping = projector(body, (0, y, z), (0, 0, side), (0, 1, 0), (-side, 0, 0))
        decal("BodyRoundel%sOuter" % tag, disc_tris(0.0, 0.0, r), mapping, 0, "red")
        decal("BodyRoundel%sRing" % tag, disc_tris(0.0, 0.0, r * 0.7), mapping, 1, "white")
        decal("BodyRoundel%sCore" % tag, disc_tris(0.0, 0.0, r * 0.36), mapping, 2, "red")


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
    spans = (("Flap", nearest(rows, FLAP_SPAN[0]), nearest(rows, FLAP_SPAN[1]), FLAP_CUT[0]),
             ("Aileron", nearest(rows, AILERON_SPAN[0]), nearest(rows, AILERON_SPAN[1]), AILERON_CUT[0]))
    for side, tag in ((-1, "L"), (1, "R")):
        tree = surface_tree(*[bpy.data.objects[n + tag] for n in ("WingRoot", "WingInner", "WingMid", "WingOuter", "WingTip")])
        for part, i0, i1, cut in spans:
            line = [(side * x, le + chord * cut - edge) for x, le, chord in (r[:3] for r in rows[i0:i1 + 1])]
            tris = strip_tris(line, SEAM)
            for row, dx in ((rows[i0], -SEAM * 0.6), (rows[i1], SEAM * 0.6)):
                x, le, chord = row[:3]
                tris += strip_tris([(side * (x + dx), le + chord * cut - edge - SEAM / 2), (side * (x + dx), le + chord * 0.95)], SEAM)
            for face, (y, inward) in (("Top", (2.0, (0, -1, 0))), ("Bottom", (-2.0, (0, 1, 0)))):
                decal(part + "Seam" + face + tag, tris, checked(projector(tree, (0, y, 0), (1, 0, 0), (0, 0, 1), inward), inward),
                      0, "dark")
    def fin_seams(prefix, frame, rows, i0, i1, cut, objects):
        base, up, normal = frame
        tree = surface_tree(*[bpy.data.objects[n] for n in objects])
        line = [(le + chord * cut - edge, s) for s, le, chord in (r[:3] for r in rows[i0:i1 + 1])]
        tris = strip_tris(line, SEAM)
        for row, ds in ((rows[i0], -SEAM * 0.6), (rows[i1], SEAM * 0.6)):
            s, le, chord = row[:3]
            tris += strip_tris([(le + chord * cut - edge - SEAM / 2, s + ds), (le + chord * 0.98, s + ds)], SEAM)
        for face, inward in (("Out", -normal), ("In", normal)):
            decal(prefix + face, tris, checked(projector(tree, base, (0, 0, 1), up, inward), inward), 0, "dark")
    rows = smooth_rows(FIN, 4)
    r0, r1 = nearest(rows, RUDDERVATOR_SPAN[0]), nearest(rows, RUDDERVATOR_SPAN[1])
    for side, tag in ((-1, "L"), (1, "R")):
        fin_seams("RuddervatorSeam%s" % tag, fin_frame(side), rows, r0, r1, RUDDERVATOR_CUT[0],
                  [n + tag for n in ("Fin", "FinMid", "FinTop")])
    rows = smooth_rows(VENTRAL, 4)
    fin_seams("RudderSeam", ventral_frame(), rows, nearest(rows, VENTRAL_RUDDER[0]), nearest(rows, VENTRAL_RUDDER[1]),
              VENTRAL_CUT[0], ("Ventral", "VentralMid", "VentralTip"))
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
    print("ALADAG parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


main()
