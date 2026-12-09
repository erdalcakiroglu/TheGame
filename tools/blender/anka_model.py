"""TUSAŞ ANKA görünüm modelini kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/anka_model.py -- assets/models/aircraft/anka.glb

Ölçüler (üretici değerleri): kanat açıklığı 17,5 m, boy 8,6 m, yükseklik 3,25 m, tek pistonlu motor ve arkada
itici pervane. Biçim kullanıcının topladığı fotoğraflardan (yalnızca ölçü ve biçim için; oyuna resim eklenmez).
Koordinatlar Godot düzenindedir (x sağ, y yukarı, burun -z); gövde ekseni y = 0, tekerlek altı y = -GROUND.
Parçaların dönüşümü birimdir, UV metredir. Malzeme adları oyunda kendi malzemeleriyle değiştirilir
(scripts/view3d/aircraft/anka.gd). Pervane ve mühimmat oyunda koddan eklenir; modelde yerleri işaretlidir.

Uçak: iri yuvarlak burunlu, düzgün kesitli gövde; gövdenin üst yanından çıkan uzun, ince, hafif sivrilen ve
hafif yukarı açılı kanat; geniş açılı yukarı V kuyruk; kuyruk kökünde sırtta öne bakan motor hava girişi; arkada
üç palli itici pervane; burun altında kamera topu, arka karında kaporta ve iki egzoz; burun yanında pitot borusu;
üç tekerlekli takım (ana bacaklar gövdenin alt yanından dışa açılır).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402

from mathutils import Vector  # noqa: E402

GROUND = 1.26   # gövde ekseninden tekerlek altına (V kuyruk ucu +1,99: toplam yükseklik 3,25 m)

# Gövde kesitleri: z, yarı genişlik, üst y, alt y. Burun -z (z -4,30), pervane düzlemi z 3,94 (göbek ucu 4,30).
# ANKA-S yandan uçuş fotoğrafından ölçüldü (85 piksel/m): ön gövdenin üstü uydu anteni kubbesiyle ~0,28 m yükselir
# ve kanadın önünde gövde çizgisine iner; alt çizgi düz, arka gövde alttan yükselerek pervaneye incelir.
FUSELAGE = [
    (-4.30, 0.04, -0.17, -0.25),
    (-4.18, 0.24, 0.18, -0.36),
    (-4.00, 0.34, 0.40, -0.40),
    (-3.55, 0.42, 0.62, -0.44),
    (-2.85, 0.45, 0.71, -0.44),
    (-2.00, 0.45, 0.67, -0.44),
    (-1.55, 0.44, 0.52, -0.44),
    (-1.15, 0.43, 0.43, -0.43),
    (0.40, 0.42, 0.43, -0.42),
    (1.90, 0.37, 0.43, -0.36),
    (2.95, 0.28, 0.34, -0.26),
    (3.60, 0.20, 0.26, -0.15),
    (3.92, 0.15, 0.19, -0.11),
]
FUSELAGE_ROUND = (2.2, 2.4)   # süperelips üsleri: üst ve alt yuvarlak
SPINNER = (3.94, 4.30, 0.15)  # pervane göbeği: başlangıç z, uç z, yarıçap (eksen y = 0,045)
PROP_Y = 0.045

# Kanat yarısı: x, hücum kenarı z, veter, veter çizgisi y, üst kalınlık, alt kalınlık (veterin payı).
# Kökte kanat gövdeye geniş bir geçişle oturur; hücum kenarı hafif geriye, firar kenarı uca doğru öne gelir;
# hafif yukarı açı (~1,5°); kök gövdenin üst yarısında (fotoğrafta y ~0,28).
WING = [
    (0.25, -0.92, 1.80, 0.28, 0.090, 0.050),
    (0.50, -0.80, 1.58, 0.29, 0.090, 0.050),
    (0.85, -0.76, 1.48, 0.30, 0.090, 0.050),
    (2.00, -0.71, 1.32, 0.33, 0.085, 0.045),
    (5.00, -0.58, 0.98, 0.41, 0.080, 0.040),
    (8.40, -0.42, 0.58, 0.50, 0.075, 0.035),
    (8.75, -0.38, 0.46, 0.51, 0.060, 0.030),
]
AILERON_SPAN = (5.85, 8.40)   # flap ile arada bir kanat kesiti kalır (aynı kesite oturmaz)
AILERON_CUT = (0.72, 0.74)
FLAP_SPAN = (1.00, 5.00)      # iç kanatta flap (sabit; yalnız ek yeri görünür)
FLAP_CUT = (0.72, 0.74)

# V kuyruk yarısı: kökten açıklık boyunca s, hücum kenarı z, veter, kalınlık (m). Düzlem dikeyden FIN_CANT
# kadar dışa yatık; kök FIN_ROOT (x, y) noktasında.
FIN_ROOT = (0.16, 0.30)
FIN_CANT = 48.0
FIN = [   # geniş veterli, uca doğru az daralan (ANKA-S fotoğrafları); uç y 1,99 (yükseklik 3,25 m)
    (0.00, 2.10, 1.30, 0.10),
    (0.50, 2.18, 1.22, 0.09),
    (1.50, 2.32, 1.10, 0.08),
    (2.53, 2.45, 1.00, 0.065),
]
RUDDERVATOR_SPAN = (0.30, 2.15)
RUDDERVATOR_CUT = (0.68, 0.70)

# Sırt kamburu (motor kaportası): önünde öne bakan hava girişi, arkada pervane göbeğine iner. z, merkez y, yarıçap.
SCOOP = [(1.80, 0.53, 0.17), (1.95, 0.54, 0.20), (2.60, 0.52, 0.21), (3.20, 0.42, 0.18), (3.70, 0.25, 0.12),
         (3.90, 0.12, 0.08)]

# Kanat altı istasyonları: x (kanat boyunca). Mühimmat merkezi pilonun STORE_DROP altında (anka.gd okur).
STATIONS = (2.10, 3.00)
STORE_DROP = 0.30
STORE_TOP = 0.10

NOSE_WHEEL = (Vector((0.0, -GROUND + 0.17, -2.95)), 0.17, 0.10)   # merkez, yarıçap, genişlik
MAIN_WHEEL = (Vector((1.20, -GROUND + 0.21, 0.32)), 0.21, 0.12)
TURRET = (Vector((0.0, -0.56, -3.92)), 0.18)   # burnun hemen altında

COLORS = {
    "skin": (0.66, 0.69, 0.71, 1.0),
    "camera": (0.62, 0.65, 0.67, 1.0),
    "dark": (0.05, 0.05, 0.06, 1.0),
    "exhaust": (0.20, 0.18, 0.16, 1.0),
    "metal": (0.58, 0.60, 0.62, 1.0),
    "rubber": (0.03, 0.03, 0.035, 1.0),
    "glass": (0.02, 0.05, 0.09, 1.0),
    "red": (0.72, 0.06, 0.07, 1.0),
    "white": (0.93, 0.93, 0.92, 1.0),
}
model_kit.COLORS.update(COLORS)
model_kit.AO_DISTANCE = 0.8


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


def build_fuselage():
    rings = []
    for z, hw, top, bottom in smooth_rows(FUSELAGE, 6):
        cy = (top + bottom) / 2
        rings.append(superellipse_ring(0.0, cy, z, hw, top - cy, cy - bottom, 48, *FUSELAGE_ROUND))
    loft("Fuselage", rings, "skin", sharp_deg=60.0)
    # Pervane göbeği (koni): oyun pervaneyi "Propeller" noktasına koyar
    z0, z1, r = SPINNER
    loft("Spinner", [superellipse_ring(0, PROP_Y, z, r * k, r * k, r * k, 32, 2.0, 2.0)
                     for z, k in ((z0, 1.0), (z0 + 0.12, 0.92), (z0 + 0.24, 0.62), (z1 - 0.04, 0.18), (z1, 0.02))], "skin")
    marker("Propeller", (0.0, PROP_Y, z0 + 0.04))
    # Sırtta motor hava girişi: öne bakan yuvarlak ağız, arkaya gövdeye gömülür
    tube("Scoop", [((0, y, z), r) for z, y, r in smooth_rows(SCOOP, 4)], "skin", sides=32)
    z, y, r = SCOOP[0]
    cylinder("ScoopMouth", (0, y, z - 0.002), (0, y, z + 0.10), r * 0.78, "dark", sides=32)
    # Arka karında kaporta (anten/veri bağı) ve damla kaporta, altında iki egzoz
    box = []
    for z, w, h in smooth_rows([(0.85, 0.04, 0.02), (1.00, 0.15, 0.14), (1.45, 0.16, 0.15), (1.65, 0.11, 0.10),
                                (1.80, 0.03, 0.02)], 4):
        _, _, bottom = fuselage_at(z)
        box.append(superellipse_ring(0, bottom + 0.04 - h / 2, z, w, h / 2, h / 2, 28, 3.2, 3.2))
    loft("VentralBox", box, "skin")
    pod = []
    for z, r in smooth_rows([(1.95, 0.03), (2.08, 0.15), (2.30, 0.20), (2.60, 0.18), (2.85, 0.10), (2.98, 0.02)], 4):
        pod.append(superellipse_ring(0, -0.68, z, r, r, r, 24, 2.2, 2.2))
    loft("VentralPod", pod, "skin")   # sarkık damla kaporta (radar), kısa boyunla gövdeye bağlı
    _, _, bottom = fuselage_at(2.4)
    loft("VentralPodNeck", [airfoil(Vector((0, y, 2.20)), Vector((0, 0, 0.42)), Vector((1, 0, 0)), 0.09, 0.09, 16)
                            for y in (-0.62, bottom + 0.03)], "skin")
    for s in (-1, 1):
        a, b = Vector((s * 0.15, -0.20, 2.75)), Vector((s * 0.17, -0.24, 3.30))
        tube("Exhaust%d" % (s + 1), [(a, 0.045), (b, 0.05)], "exhaust", sides=16)
        cylinder("ExhaustHole%d" % (s + 1), b - (b - a).normalized() * 0.03, b + (b - a).normalized() * 0.002, 0.038,
                 "dark", sides=16)
    # Kamera topu: burun altında, kısa boyunla
    c, r = TURRET
    cylinder("TurretNeck", c + Vector((0, 0.10, 0)), c + Vector((0, 0.30, 0)), r * 0.70, "camera", sides=24)
    sphere("Turret", c, r, "camera")
    sphere("TurretWindow", c + Vector((0, -0.03, -r * 0.82)), 1.0, "glass", scale=(r * 0.42, r * 0.36, r * 0.24))
    # Antenler: burun sırtında direk, sırtta T anten, karında iki bıçak
    _, top, _ = fuselage_at(-3.25)
    cylinder("NoseMast", (0, top - 0.03, -3.25), (0, top + 0.20, -3.25), 0.018, "dark", sides=8)
    cylinder("NoseMastBar", (-0.07, top + 0.17, -3.25), (0.07, top + 0.17, -3.25), 0.012, "dark", sides=8)
    _, top, _ = fuselage_at(-1.40)
    loft("TAntenna", [airfoil(Vector((0, top - 0.02, -1.45)), Vector((0, 0, 0.16)), Vector((1, 0, 0)), 0.10, 0.10, 16),
                      airfoil(Vector((0, top + 0.26, -1.40)), Vector((0, 0, 0.10)), Vector((1, 0, 0)), 0.10, 0.10, 16)], "skin")
    loft("TAntennaBar", [airfoil(Vector((x, top + 0.27, -1.43)), Vector((0, 0, 0.14)), Vector((0, 1, 0)), 0.08, 0.08, 16)
                         for x in (-0.22, 0.22)], "skin")
    for z in (-1.0, 1.0):
        _, _, bottom = fuselage_at(z)
        loft("BellyAntenna%d" % int(z * 10 + 20), [airfoil(Vector((0, bottom + 0.02, z)), Vector((0, 0, 0.16)), Vector((1, 0, 0)), 0.08, 0.08, 16),
                                                   airfoil(Vector((0, bottom - 0.15, z + 0.07)), Vector((0, 0, 0.08)), Vector((1, 0, 0)), 0.08, 0.08, 16)],
             "dark")
    # Pitot borusu: burun ucundan öne uzanır (ANKA-S yandan fotoğraf)
    cylinder("Probe", (0.0, -0.21, -4.20), (0.0, -0.21, -5.20), 0.014, "metal", sides=8)


def build_wings():
    rows = smooth_rows(WING, 4)
    def nearest(x):
        return min(range(len(rows)), key=lambda i: abs(rows[i][0] - x))
    f0, f1, a0, a1 = nearest(FLAP_SPAN[0]), nearest(FLAP_SPAN[1]), nearest(AILERON_SPAN[0]), nearest(AILERON_SPAN[1])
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
        x, le, chord, y = WING[-1][:4]
        marker("Strobe" + tag, (side * (x + 0.02), y, le + chord * 0.5))


def build_tail():
    rows = smooth_rows(FIN, 4)
    r0 = min(range(len(rows)), key=lambda i: abs(rows[i][0] - RUDDERVATOR_SPAN[0]))
    r1 = min(range(len(rows)), key=lambda i: abs(rows[i][0] - RUDDERVATOR_SPAN[1]))
    for side, tag in ((-1, "L"), (1, "R")):
        base, up, normal = fin_frame(side)
        def fin_rings(part, x0=0.0, x1=1.0):
            return [airfoil(base + up * s + Vector((0, 0, le)), Vector((0, 0, chord)), normal,
                            thick / chord / 2, thick / chord / 2, 32, x0=x0, x1=x1) for s, le, chord, thick in part]
        loft("Fin" + tag, fin_rings(rows[:r0 + 1]), "skin", sharp_deg=50.0)
        loft("FinMid" + tag, fin_rings(rows[r0:r1 + 1], 0.0, RUDDERVATOR_CUT[0]), "skin", sharp_deg=50.0)
        loft("Ruddervator" + tag, fin_rings(rows[r0:r1 + 1], RUDDERVATOR_CUT[1], 1.0), "skin", sharp_deg=50.0)
        loft("FinTop" + tag, fin_rings(rows[r1:]), "skin", sharp_deg=50.0)
        for name, row in (("HingeA", rows[r0]), ("HingeB", rows[r1])):
            s, le, chord = row[:3]
            p = base + up * s
            marker("Ruddervator" + tag + name, (p.x, p.y, le + chord * RUDDERVATOR_CUT[1]))
    marker("BeaconTop", (0.0, SCOOP[1][1] + SCOOP[1][2] + 0.02, 2.10))
    _, _, bottom = fuselage_at(-0.3)
    marker("BeaconBelly", (0.0, bottom - 0.03, -0.3))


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


def build_gear():
    """Takım açık (yerdeki) duruştadır. Burun: dik bacak, çatal, tek teker. Ana: gövdenin alt yanından dışa ve
    aşağı açılan bacak, önde çapraz destek, tek teker (alttan ve yandan fotoğraflar)."""
    gear = empty("Gear")
    c, r, w = NOSE_WHEEL
    _, _, bottom = fuselage_at(c.z)
    top = Vector((0, bottom + 0.06, c.z - 0.05))
    knee = Vector((0, c.y + 0.32, c.z - 0.04))
    tube("NoseLeg", [(top, 0.05), (knee, 0.045), (knee + Vector((0, -0.08, 0)), 0.04)], "metal", gear, 14)
    tube("NoseStrut", [(top + Vector((0, -0.02, 0.35)), 0.022), (knee + Vector((0, 0.22, 0.02)), 0.022)], "metal", gear, 10)
    for s in (-1, 1):
        tube("NoseFork%d" % (s + 1), [(knee + Vector((s * 0.07, -0.06, 0)), 0.022), (c + Vector((s * 0.07, 0, 0)), 0.02)],
             "metal", gear, 10)
    tube("NoseAxle", [(c + Vector((-0.08, 0, 0)), 0.016), (c + Vector((0.08, 0, 0)), 0.016)], "metal", gear, 8)
    wheel("Nose", gear, c, r, w)
    c, r, w = MAIN_WHEEL
    for side, tag in ((-1, "L"), (1, "R")):
        hub = Vector((side * c.x, c.y, c.z))
        hw, _, bottom = fuselage_at(c.z)
        root = Vector((side * hw * 0.72, bottom * 0.55, c.z - 0.05))
        foot = hub - Vector((side * (w * 0.5 + 0.06), -0.05, 0))
        tube("MainLeg" + tag, [(root, 0.06), (root.lerp(foot, 0.5), 0.055), (foot, 0.045)], "metal", gear, 14)
        tube("MainBrace" + tag, [(Vector((side * hw * 0.62, bottom * 0.75, c.z - 0.60)), 0.03), (root.lerp(foot, 0.6), 0.03)],
             "metal", gear, 10)
        tube("MainAxle" + tag, [(foot, 0.03), (hub, 0.03)], "metal", gear, 10)
        wheel("Main" + tag, gear, hub, r, w)


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build_fuselage()
    build_wings()
    build_tail()
    build_pylons()
    build_gear()
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("ANKA parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


main()
