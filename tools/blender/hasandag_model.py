"""HASANDAĞ görünüm modelini kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/hasandag_model.py -- assets/models/aircraft/hasandag.glb

Gerçek örneği çok yüksekten uçan, tek jet motorlu, silahsız keşif İHA'sıdır (kaynaklar docs/TEKNIK_BILGILER.md ›
HASANDAĞ; oyunda gerçek ad geçmez). Ölçüler: kanat açıklığı 39,9 m, boy 14,5 m, yükseklik ~4,7 m.
Koordinatlar Godot düzenindedir (x sağ, y yukarı, burun -z); gövde ekseni y = 0, tekerlek altı y = -GROUND.
Parçaların dönüşümü birimdir, UV metredir. Malzeme adları oyunda kendi malzemeleriyle değiştirilir
(scripts/view3d/aircraft/hasandag.gd).

Uçak: uydu antenini örten şişkin alınlı burun, oval gövde, alttan oturan çok uzun ve ince kanat (hafif geriye ok,
~2° yukarı açı); arka gövdenin sırtında jet motoru kaportası (öne bakan hava girişi, V kuyruğun arasından çıkan
egzoz); dışa yatık yukarı V kuyruk; burun altında kamera topu, karında uzun radar kaportası; burunda tek, ana
bacaklarda çift tekerlekli katlanır takım. Silah istasyonu yoktur. Boya: gövde orta gri, kanat beyaz. Kaporta,
takım ve radar kaportasının biçimi fotoğrafla doğrulanmadı (yaklaşık).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402

from mathutils import Vector  # noqa: E402

GROUND = 1.60   # gövde ekseninden tekerlek altına (V kuyruk ucu +3,08: toplam yükseklik ~4,7 m)

# Gövde kesitleri: z, yarı genişlik, üst y, alt y. Burun ucu z -7,55; alın (uydu anteni) z -5,4'te en yüksek, kanadın
# önünde sırt çizgisine iner; alt çizgi düz, arka gövde alttan yükselerek motorun altında incelir.
FUSELAGE = [
    (-7.55, 0.06, -0.18, -0.34),
    (-7.42, 0.32, 0.12, -0.52),
    (-7.10, 0.50, 0.44, -0.62),
    (-6.55, 0.64, 0.78, -0.69),
    (-5.85, 0.72, 0.99, -0.73),
    (-5.10, 0.74, 1.03, -0.75),
    (-4.20, 0.73, 0.94, -0.76),
    (-3.20, 0.72, 0.81, -0.76),
    (-2.20, 0.71, 0.73, -0.75),
    (-0.50, 0.70, 0.69, -0.73),
    (1.20, 0.68, 0.67, -0.69),
    (2.60, 0.62, 0.63, -0.57),
    (3.80, 0.52, 0.56, -0.36),
    (4.80, 0.42, 0.49, -0.13),
    (5.70, 0.30, 0.41, 0.06),
    (6.35, 0.14, 0.31, 0.17),
]
FUSELAGE_ROUND = (2.2, 2.6)   # süperelips üsleri

# Sırttaki motor kaportası: z, yarı genişlik, üst y, alt y (altı gövdenin içinde). Önde hava girişi, arkada egzoz.
NACELLE = [
    (0.00, 0.50, 1.50, 0.60),
    (0.15, 0.55, 1.57, 0.56),
    (0.90, 0.62, 1.66, 0.44),
    (2.00, 0.65, 1.67, 0.40),
    (3.20, 0.62, 1.59, 0.38),
    (4.30, 0.53, 1.42, 0.42),
    (5.00, 0.44, 1.29, 0.50),
    (5.45, 0.38, 1.22, 0.54),
]
NOZZLE_Y = 0.88               # egzoz merkezi (son kesitin ortası)
# Karındaki radar kaportası: z, yarı genişlik, alt y.
RADOME = [(-2.90, 0.10, -0.74), (-2.60, 0.34, -0.86), (-1.90, 0.46, -0.98), (-0.90, 0.48, -1.00), (0.00, 0.44, -0.94),
          (0.60, 0.30, -0.82), (0.95, 0.10, -0.70)]

# Kanat yarısı: x, hücum kenarı z, veter, veter çizgisi y, üst kalınlık, alt kalınlık (veterin payı).
# Çeyrek veterde ~5,5° geriye ok, ~2° yukarı açı.
WING = [
    (0.30, -1.34, 2.25, -0.44, 0.100, 0.060),
    (0.80, -1.29, 2.18, -0.425, 0.100, 0.060),
    (1.40, -1.23, 2.11, -0.40, 0.100, 0.060),
    (5.00, -0.82, 1.83, -0.275, 0.098, 0.058),
    (10.00, -0.26, 1.49, -0.10, 0.095, 0.055),
    (15.00, 0.31, 1.16, 0.075, 0.090, 0.050),
    (19.60, 0.83, 0.88, 0.235, 0.085, 0.045),
    (19.95, 0.92, 0.74, 0.25, 0.060, 0.030),
]
FLAP_SPAN = (1.40, 9.00)
FLAP_CUT = (0.76, 0.775)
AILERON_SPAN = (10.00, 18.50)  # flap ile arada bir kanat kesiti kalır
AILERON_CUT = (0.74, 0.755)

# V kuyruk yarısı: kökten açıklık boyunca s, hücum kenarı z, veter, kalınlık (m). Düzlem dikeyden FIN_CANT kadar
# dışa yatık (yatayla 50°); kök FIN_ROOT (x, y) noktasında, gövdenin içinde.
FIN_ROOT = (0.20, 0.25)
FIN_CANT = 40.0
FIN = [
    (0.00, 4.25, 1.85, 0.20),
    (0.60, 4.52, 1.74, 0.18),
    (1.90, 5.12, 1.42, 0.14),
    (3.70, 5.98, 0.97, 0.09),
]
RUDDERVATOR_SPAN = (0.90, 3.40)
RUDDERVATOR_CUT = (0.68, 0.70)

NOSE_WHEEL = (Vector((0.0, -GROUND + 0.23, -4.55)), 0.23, 0.15)   # merkez, yarıçap, genişlik
MAIN_WHEEL = (Vector((1.55, -GROUND + 0.29, 0.95)), 0.29, 0.15)   # merkez: iki tekerin ortası
MAIN_TWIN = 0.14                  # çift tekerin dingildeki yarı aralığı
GEAR_DEPTH = 0.24                 # burun bacağı kökü alt yüzeyin bu kadar içinde
MAIN_ROOT = (0.46, 0.16)          # ana bacak kökü: x, alt yüzeyin içinde derinlik
NOSE_STOW = (0.0, 0.10, 1.0)      # burun bacağının katlı yönü (geriye, hafif yukarı)
MAIN_STOW = (0.26, -0.20, 2.30)   # sağ ana dingil merkezinin katlı yeri için hedef (x, y, z)
MAIN_BRACE = 0.18                 # çapraz desteğin karın bağlantısı: kökten içe (x) uzaklık
NOSE_BAY = (-4.80, -3.40)         # burun yuvası z aralığı
NOSE_DOOR_X = 0.17
P_BOTTOM = 2.6                    # gövde kesitinin alt süperelips üssü (FUSELAGE_ROUND[1])
TURRET = (Vector((0.0, -0.76, -6.10)), 0.27)   # burun altında, tekerin önünde

# İşaretler (oyundaki öteki uçaklar gibi; firma yazısı ve logosu konmaz).
FLAG = (2.30, 0.28, 0.34)          # V kuyruk dış yüzü: açıklık boyunca s, hücum kenarından geri, bayrak yüksekliği
BODY_ROUNDEL = (3.10, 0.10, 0.24)  # arka gövde iki yanı: z, merkez y, yarıçap
SEAM = 0.05

COLORS = {
    "skin": (0.50, 0.52, 0.55, 1.0),
    "wing": (0.86, 0.87, 0.88, 1.0),
    "radome": (0.60, 0.62, 0.64, 1.0),
    "camera": (0.40, 0.42, 0.45, 1.0),
    "dark": (0.05, 0.05, 0.06, 1.0),
    "nozzle": (0.09, 0.09, 0.10, 1.0),
    "metal": (0.58, 0.60, 0.62, 1.0),
    "rubber": (0.03, 0.03, 0.035, 1.0),
    "glass": (0.02, 0.05, 0.09, 1.0),
    "red": (0.72, 0.06, 0.07, 1.0),
    "white": (0.93, 0.93, 0.92, 1.0),
}
model_kit.COLORS.update(COLORS)
model_kit.AO_DISTANCE = 1.1


def fuselage_at(z):
    """Gövdenin z'deki (yarı genişlik, üst y, alt y) değeri."""
    rows = smooth_rows(FUSELAGE, 6)
    for a, b in zip(rows, rows[1:]):
        if a[0] <= z <= b[0]:
            t = (z - a[0]) / (b[0] - a[0])
            return tuple(a[i] + (b[i] - a[i]) * t for i in (1, 2, 3))
    return rows[0][1:4] if z < rows[0][0] else rows[-1][1:4]


def fin_frame(side):
    """V kuyruk düzlemi: kök noktası, açıklık yönü (dışa yatık), düzlemin dış normali."""
    c = math.radians(FIN_CANT)
    base = Vector((side * FIN_ROOT[0], FIN_ROOT[1], 0.0))
    up = Vector((side * math.sin(c), math.cos(c), 0.0))
    normal = Vector((up.y, -up.x, 0.0)) * side
    return base, up, normal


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
        rings.append(superellipse_ring(0.0, cy, z, hw, top - cy, cy - bottom, 56, *FUSELAGE_ROUND))
    loft("Fuselage", rings, "skin", sharp_deg=60.0)
    build_nacelle()
    # Karındaki radar kaportası
    rings = [superellipse_ring(0.0, -0.55, z, hw, 0.05, -0.55 - bottom, 40, 2.0, 2.3)
             for z, hw, bottom in smooth_rows(RADOME, 5)]
    loft("BellyRadome", rings, "radome", sharp_deg=60.0)
    # Kamera topu: burun altında
    c, r = TURRET
    cylinder("TurretNeck", c + Vector((0, 0.06, 0)), c + Vector((0, 0.34, 0)), r * 0.80, "camera", sides=28)
    sphere("Turret", c, r, "camera")
    sphere("TurretWindow", c + Vector((0, -0.04, -r * 0.82)), 1.0, "glass", scale=(r * 0.42, r * 0.36, r * 0.24))
    # Antenler: sırtta bıçak anten, karında iki bıçak; burunda iki yanda hava veri çubuğu
    _, top, _ = fuselage_at(-1.60)
    loft("TopAntenna", [airfoil(Vector((0, top - 0.02, -1.70)), Vector((0, 0, 0.26)), Vector((1, 0, 0)), 0.09, 0.09, 16),
                        airfoil(Vector((0, top + 0.30, -1.56)), Vector((0, 0, 0.13)), Vector((1, 0, 0)), 0.09, 0.09, 16)], "dark")
    for z in (1.70, 2.70):
        _, _, bottom = fuselage_at(z)
        loft("BellyAntenna%d" % int(z * 10), [airfoil(Vector((0, bottom + 0.03, z)), Vector((0, 0, 0.18)), Vector((1, 0, 0)), 0.08, 0.08, 16),
                                              airfoil(Vector((0, bottom - 0.18, z + 0.07)), Vector((0, 0, 0.09)), Vector((1, 0, 0)), 0.08, 0.08, 16)],
             "dark")
    for s in (-1, 1):
        hw, _, _ = fuselage_at(-6.90)
        tube("Probe%d" % (s + 1), [((s * (hw - 0.03), 0.02, -6.90), 0.02), ((s * (hw + 0.14), 0.02, -7.02), 0.018),
                                   ((s * (hw + 0.15), 0.02, -7.32), 0.012)], "metal", sides=10)


def nacelle_ring(z, hw, top, bottom, scale=1.0):
    cy = (top + bottom) / 2
    return superellipse_ring(0.0, cy, z, hw * scale, (top - cy) * scale, (cy - bottom) * scale, 56, 2.2, 2.4)


def build_nacelle():
    """Motor kaportası: öndeki ağız ve arkadaki egzoz içe doğru çukurdur (kapalı yüzey, koyu dip)."""
    rows = smooth_rows(NACELLE, 6)
    z0, zn = rows[0], rows[-1]
    inlet = [nacelle_ring(z0[0] + 0.45, *z0[1:], scale=0.80), nacelle_ring(z0[0] + 0.03, *z0[1:], scale=0.87),
             nacelle_ring(z0[0] - 0.02, *z0[1:], scale=0.93), nacelle_ring(z0[0] - 0.005, *z0[1:], scale=0.98)]
    outlet = [nacelle_ring(zn[0] + 0.01, *zn[1:], scale=0.92), nacelle_ring(zn[0] - 0.30, *zn[1:], scale=0.84)]
    loft("Nacelle", inlet + [nacelle_ring(*row) for row in rows] + outlet, "skin", sharp_deg=50.0)
    loft("InletDark", [nacelle_ring(z0[0] + 0.30, *z0[1:], scale=0.86), nacelle_ring(z0[0] + 0.44, *z0[1:], scale=0.86)], "dark")
    loft("NozzleDark", [nacelle_ring(zn[0] - 0.28, *zn[1:], scale=0.90), nacelle_ring(zn[0] - 0.12, *zn[1:], scale=0.90)], "nozzle")
    # Egzoz kenarı: kaportanın ardından çıkan koyu halka
    torus("NozzleRing", (0, NOZZLE_Y, zn[0] + 0.02), (0, 0, 1), 0.30, 0.05, "nozzle", sides=40)
    marker("Nozzle", (0.0, NOZZLE_Y, zn[0] - 0.06))


def build_wings():
    rows = smooth_rows(WING, 4)
    f0, f1 = nearest(rows, FLAP_SPAN[0]), nearest(rows, FLAP_SPAN[1])
    a0, a1 = nearest(rows, AILERON_SPAN[0]), nearest(rows, AILERON_SPAN[1])
    for side, tag in ((-1, "L"), (1, "R")):
        def rings(part, x0=0.0, x1=1.0):
            return [airfoil(Vector((side * x, y, le)), Vector((0, 0, chord)), Vector((0, 1, 0)), upper, lower, 48, x0=x0, x1=x1)
                    for x, le, chord, y, upper, lower in part]
        loft("WingRoot" + tag, rings(rows[:f0 + 1]), "wing", sharp_deg=55.0)
        loft("WingInner" + tag, rings(rows[f0:f1 + 1], 0.0, FLAP_CUT[0]), "wing", sharp_deg=55.0)
        loft("Flap" + tag, rings(rows[f0:f1 + 1], FLAP_CUT[1], 1.0), "wing", sharp_deg=55.0)
        loft("WingMid" + tag, rings(rows[f1:a0 + 1]), "wing", sharp_deg=55.0)
        loft("WingOuter" + tag, rings(rows[a0:a1 + 1], 0.0, AILERON_CUT[0]), "wing", sharp_deg=55.0)
        loft("Aileron" + tag, rings(rows[a0:a1 + 1], AILERON_CUT[1], 1.0), "wing", sharp_deg=55.0)
        loft("WingTip" + tag, rings(rows[a1:]), "wing", sharp_deg=55.0)
        for name, row in (("HingeA", rows[a0]), ("HingeB", rows[a1])):
            x, le, chord, y = row[:4]
            marker("Aileron" + tag + name, (side * x, y, le + chord * AILERON_CUT[1]))
        x, le, chord, y = WING[-1][:4]
        marker("Strobe" + tag, (side * (x - 0.03), y + 0.04, le + chord * 0.6))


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
    marker("BeaconTop", (0.0, 1.69, 2.00))
    _, _, bottom = fuselage_at(1.35)
    marker("BeaconBelly", (0.0, bottom - 0.03, 1.35))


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
    """Takım menteşesi: oyun "<ad>HingeA" → "<ad>HingeB" ekseninde katlar (hasandag.gd RETRACT)."""
    marker(name + "HingeA", a, parent)
    marker(name + "HingeB", b, parent)


def flap_door(name, parent, a, b, closed, hang):
    """Gövde yüzeyine oturan kapak: a→b menteşesi, kapalıyken closed yönünde yatar, açıkken hang yönüne sarkar.
    Kapanma açısı yazdırılır (hasandag.gd RETRACT)."""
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
    """Takım açık (yerdeki) duruştadır; oyun menteşelerde hasandag.gd RETRACT açılarıyla katlar. Burun: dik bacak,
    arkaya çapraz destek, çatal, tek teker. Ana: gövdenin alt yanından dışa ve aşağı açılan bacak, çapraz destek,
    çift teker."""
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
        foot = hub + Vector((0, 0.05, 0))   # bacak iki tekerin arasına iner
        tube("MainLeg" + tag, [(root, 0.075), (root.lerp(foot, 0.5), 0.07), (foot, 0.05)], "metal", gear, 14)
        tube("MainAxle" + tag, [(hub - Vector((MAIN_TWIN, 0, 0)), 0.036), (hub + Vector((MAIN_TWIN, 0, 0)), 0.036)], "metal", gear, 10)
        wheel("Main%sIn" % tag, gear, hub - Vector((side * MAIN_TWIN, 0, 0)), r, w)
        wheel("Main%sOut" % tag, gear, hub + Vector((side * MAIN_TWIN, 0, 0)), r, w)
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
    print("seam misses", misses[0])


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build_fuselage()
    build_wings()
    build_tail()
    build_gear()
    build_markings()
    build_seams()
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("HASANDAG parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


main()
