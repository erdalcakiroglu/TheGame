"""TUSAŞ ANKA-3 görünüm modelini kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/anka3_model.py -- assets/models/aircraft/anka3.glb

Ölçüler (üretici teknik sayfası): boy 8,9 m, kanat açıklığı 13,1 m, yükseklik 2,5 m. Biçim için yerel arşiv ve
TUSAŞ ANK3-001 uçuş fotoğrafları (TAI09544, TAI09599, TAI09937) kullanıldı.
Godot eksenlerinde x sağa, y yukarı ve burun -z yönüne bakar. Gövde merkezi y = 0, tekerlek altı y = -GROUND.
Parçaların dönüşümü birimdir, UV metredir.
Malzeme adları oyunda kendi malzemeleriyle değiştirilir (scripts/view3d/aircraft/anka3.gd).

Uçak tek parça "karışık gövde-kanat"tır: soldan sağa kanat kesitleri birleştirilir; ortadaki kesitler kalın ve
sivri burunlu (gövde), dışa doğru ince kanat profiline geçer. Sırtta burnun arkasında hava girişi, arkada
yuvarlak lüle, kesik kanat uçları, firar kenarında iki parça elevon.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402

import bpy
import bmesh
from mathutils import Vector  # noqa: E402

GROUND = 1.74
BAY_IN, BAY_OUT = 0.055, 0.91
BAY_FRONT, BAY_REAR = -1.94, 2.06
BODY_RING = 80
NOSE_Z = -4.45
SWEEP = math.tan(math.radians(48.4))   # hücum kenarı ok açısı
ANHEDRAL = math.tan(math.radians(2.3))  # gövde omzundan sonra kanat hafif aşağı

# Yarım açıklık kesitleri: x, firar kenarı z, üst kalınlık, alt kalınlık (veterin payı), gövde payı (1: sivri
# burunlu kalın gövde profili, 0: NACA kanat profili). Hücum kenarı NOSE_Z + x·SWEEP.
PLAN = [
    (-0.35, 4.02, 0.041, 0.054, 1.0),   # ayna satırı: ortadaki yumuşatma simetrik olsun diye
    (0.00, 4.05, 0.041, 0.055, 1.0),
    (0.35, 4.02, 0.041, 0.054, 1.0),
    (0.75, 3.93, 0.042, 0.051, 1.0),
    (1.10, 3.80, 0.043, 0.044, 0.8),
    (1.45, 3.79, 0.041, 0.036, 0.4),
    (1.90, 3.79, 0.037, 0.029, 0.1),
    (3.20, 3.81, 0.034, 0.028, 0.0),
    (5.00, 3.86, 0.036, 0.029, 0.0),
    (5.75, 3.87, 0.038, 0.031, 0.0),
    (6.20, 3.68, 0.039, 0.032, 0.0),
    (6.55, 3.44, 0.041, 0.034, 0.0),
]
BODY_PEAK = 0.32   # gövde profilinin en kalın yeri (veterin payı)

# Elevonlar: firar kenarında iki parça (iç ve dış); arada kesik. Oyun "<ad>HingeA" → "<ad>HingeB" ekseninde döndürür.
ELEVONS = (("ElevonIn", 1.95, 3.90), ("ElevonOut", 3.90, 5.75))
ELEVON_CUT = (0.867, 0.87)   # sabit kanadın bittiği / elevonun başladığı veter payı

# Hava ağzının alt ve üst kenarları aynı kesitte iki ayrı noktadır.
# Dış omuzlara doğru aralık kapanır. Sırt ve burun ana yüzeyin devamıdır.
INLET_HALF = 0.54
INLET_Z = -2.80
BREAK = 0.20
SPINE = [  # z, sırt tepe yüksekliği, omuz yarı genişliği
    (-2.80, 0.765, 0.54), (-2.54, 0.813, 0.88), (-2.10, 0.848, 1.42),
    (-1.38, 0.874, 1.97), (0.00, 0.864, 2.27), (1.40, 0.825, 2.19),
    (2.60, 0.765, 1.90), (3.42, 0.690, 1.22), (3.85, 0.652, 0.75),
    (4.05, 0.635, 0.57),
]
NOZZLE = (Vector((0.0, 0.31, 3.37)), Vector((0.0, 0.31, 4.34)), 0.31)   # lüle başı, ucu, yarıçap

AFT_FAIRING = (1.76, 2.91, 0.178, 0.18)   # sırt arkasındaki koyu kaporta: z başı, z sonu, yarı genişlik, yükseklik

NOSE_GEAR = (Vector((0.0, -GROUND + 0.20, -2.62)), 0.20, 0.12)   # iki teker: merkez, yarıçap, genişlik
MAIN_GEAR = (Vector((1.85, -GROUND + 0.34, 0.62)), 0.34, 0.20)

COLORS = {
    "skin": (0.19, 0.24, 0.28, 1.0),
    "inlet": (0.085, 0.11, 0.135, 1.0),
    "skin_light": (0.40, 0.43, 0.47, 1.0),
    "skin_dark": (0.24, 0.25, 0.27, 1.0),
    "strut": (0.65, 0.69, 0.72, 1.0),
    "panel": (0.19, 0.24, 0.27, 1.0),
    "panel_edge": (0.105, 0.144, 0.18, 1.0),
    "stencil": (0.54, 0.62, 0.68, 1.0),
    "stripe": (0.62, 0.64, 0.66, 1.0),
    "dark": (0.04, 0.04, 0.05, 1.0),
    "nozzle": (0.08, 0.08, 0.09, 1.0),
    "metal": (0.40, 0.41, 0.43, 1.0),
    "rubber": (0.03, 0.03, 0.035, 1.0),
    "grille": (0.17, 0.15, 0.12, 1.0),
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
    return -(math.hypot(x, 1.1) - 1.1) * ANHEDRAL


def body_shape(x):
    """Kalın gövde profili: önde sivri (parabol), en kalın yerden sonra firar kenarına yumuşak iniş."""
    x = min(max(x, 0.0), 1.0)
    if x < BODY_PEAK:
        u = 1 - x / BODY_PEAK
        return 1 - u * u
    return 1 - 0.97 * smoothstep(BODY_PEAK, 1.0, x)


def thickness(x, body):
    return body * body_shape(x) + (1 - body) * naca(x)


# Gövde, kanat ve elevon aynı veter örneklerini paylaşır. Ek yerlerinde
# farklı çözünürlükten kaynaklanan açıklıklar kalmaz.
CHORD_SAMPLES = sorted([(1 - math.cos(math.pi * j / (BODY_RING // 2))) / 2
                        for j in range(BODY_RING // 2 + 1)] + [BREAK, *ELEVON_CUT])


def elevon_section(row, side):
    x, te, upper, lower, body = row
    le = leading(x)
    chord = te - le
    y = chord_y(x)
    samples = [u for u in CHORD_SAMPLES if u >= ELEVON_CUT[1]]

    def point(u, scale):
        return Vector((side * x, y + thickness(u, body) * chord * scale, le + chord * u))

    return ([point(u, upper) for u in samples]
            + [point(u, -lower) for u in reversed(samples) if 0.0 < u < 1.0])


def interpolate(rows, at):
    for a, b in zip(rows, rows[1:]):
        if a[0] <= at <= b[0]:
            f = (at - a[0]) / (b[0] - a[0])
            return tuple(u + (v - u) * f for u, v in zip(a, b))
    return rows[0] if at < rows[0][0] else rows[-1]


def span_rows():
    # Kesitleri tam menteşe uçlarından ve giriş köşelerinden geçir.
    rows = smooth_rows(PLAN, 8)
    keys = [INLET_HALF * i / 14 for i in range(15)] + [ELEVONS[0][1], ELEVONS[0][2], ELEVONS[1][2]]
    keys += [r[0] for r in rows if r[0] > 0.56 and min(abs(r[0]-k) for k in keys) > 0.025]
    return [(x, *interpolate(rows, x)[1:]) for x in sorted(keys)]


BODY_ROWS = span_rows()
SPINE_ROWS = smooth_rows(SPINE, 8)


def surface_y(x, z, top=True):
    """Gövde-kanat yüzeyinin (x, z) noktasındaki yüksekliği (kesitlerle aynı biçim)."""
    x = abs(x)
    row = interpolate(BODY_ROWS, x)
    le = leading(x)
    chord = row[1] - le
    u = (z - le) / chord
    if u < 0.0 or u > 1.0:
        return chord_y(x)
    return chord_y(x) + thickness(u, row[4]) * chord * (row[2] if top else -row[3])


def spine_top(z):
    return interpolate(SPINE_ROWS, z)[1]


def upper_point(x, te, u, roof):
    """Aynı ağda ön güverte, giriş dudağı, sırt ve kanat. Dudak dışında kesinti yok."""
    le = leading(x)
    ax = abs(x)
    lip = INLET_Z + 0.07 * math.exp(-(x / 0.105)**2) - 0.05 * min(1, ax / INLET_HALF)**2
    # Merkezde kesitleri giriş ağzına hizala. Omuzda aynı z çizgisini koru.
    weight = 1 - smoothstep(1.08, 1.75, ax)
    usual = le + (te - le) * BREAK
    cut = usual + (lip - usual) * weight
    z = le + (te - le) * u + (cut - usual) * min(u / BREAK, (1-u) / (1-BREAK))
    y = surface_y(x, z)
    if ax >= 2.3 or u == 0:
        return Vector((x, y, z))
    # Burun omuzu: ön kenarda sıfıra inen, merkezde yuvarlatılmış kesit.
    shoulder = (1 - smoothstep(0.43, 1.34, ax)) * smoothstep(0.0, 0.75, z-le)
    deck = 0.315 * smoothstep(-4.52, -2.70, z) + 0.05 * math.sin(math.pi * smoothstep(-4.45, -2.7, z))
    fore = y + (deck - y) * shoulder * (1 - smoothstep(INLET_Z, -2.02, z))
    # Omuzda örnekleme sınırının iki tarafında da aynı yüksekliği kullan.
    if not roof and ax < INLET_HALF:
        return Vector((x, fore, z))

    # Girişin iki köşesini yumuşat, düz üst dudağı hafifçe içeri al.
    q = min(1.0, ax / INLET_HALF)
    opening = (1 - 0.075*q*q - 0.925*smoothstep(0.40, 1.0, q)) * (1 - 0.054*math.exp(-(q/0.15)**2))
    rim = fore + (0.765 - fore) * max(0.0, opening)
    _, crest, width = interpolate(SPINE_ROWS, z)
    r = min(1.0, ax / width)
    # Kök kesitinin eğimi kanatta sıfırlanır. Arka kısım lüle çevresini sarar.
    profile = (1 - r*r)**1.80
    profile += (1 - smoothstep(0.4, 1.0, r) - profile) * smoothstep(3.25, 4.05, z)
    back = y + (crest - y) * profile
    back = y + (back - y) * smoothstep(0.0, 0.48, z-le)
    # Dudağın dışında boyuna geçiş bütün açıklıkta aynı z'de başlar.
    blend = smoothstep(0.0, 0.86, z - (cut if ax < INLET_HALF else INLET_Z))
    # Sırtın sonunda egzozu yuvasına göm. İki yanak arka kenara dek incelir.
    recess = smoothstep(3.38, 3.56, z) * (1 - smoothstep(0.26, 0.52, ax))
    # Kovanın yanında omuzun yüksekliği de azalır.
    back = y + (back-y) * (1-recess) * (1-0.71*smoothstep(3.46, 4.05, z))
    # Öne uzanan üst dudak köşelerde alt güverteyle birleşir.
    overhang = 0.185 * (1 - smoothstep(0.45, 1.0, q)) * (1 - blend)
    return Vector((x, rim + (back-rim)*blend, z-overhang))


def build_skin():
    """Sabit yüzeyde ortak köşeler ve kesintisiz normaller. Yalnız elevonlar ayrıdır."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    rows = [(-r[0], *r[1:]) for r in reversed(BODY_ROWS[1:])] + BODY_ROWS
    samples = sorted(CHORD_SAMPLES + [BREAK, 0.206, 0.216, 0.232, 0.248, 0.267, 0.29, 0.32, 0.35])
    cut = samples.index(BREAK)
    hinge = samples.index(ELEVON_CUT[0])
    inlet_top, inlet_base = [], []

    def facet(*verts):
        corners = list(dict.fromkeys(verts))
        if len(corners) < 3:
            return
        face = bm.faces.new(corners)
        for loop in face.loops:
            x, z, _ = loop.vert.co
            loop[uv].uv = (abs(x) + 0.36, -z + 4.72)

    def ends(section, start, stop):
        top, bottom = section
        for j in range(start, stop):
            facet(top[j], top[j+1], bottom[j+1], bottom[j])

    prev = None
    for x, te, _, lower, body in rows:
        top, bottom = [], []
        le = leading(x)
        for j, u in enumerate(samples):
            if j == cut + 1 and abs(x) >= INLET_HALF:
                top.append(top[-1])
            else:
                top.append(bm.verts.new(to_blender(upper_point(x, te, u, j > cut))))
            if j == cut + 1:
                bottom.append(bottom[-1])
            elif u == 0 or (u == 1 and top[-1].co.z <= chord_y(x) + 0.00001):
                bottom.append(top[-1])
            else:
                y = chord_y(x) - lower * (te-le) * thickness(u, body)
                bottom.append(bm.verts.new(to_blender((x, y, le + u*(te-le)))))
        if abs(x) <= INLET_HALF:
            inlet_base.append(from_blender(top[cut].co))
            inlet_top.append(from_blender(top[cut+1].co))
        if prev:
            mid = abs((prev[0][0].co.x + x) / 2)
            last = hinge if ELEVONS[0][1] < mid < ELEVONS[-1][2] else len(samples)-1
            for a, b in zip(prev, (top, bottom)):
                for j in range(last):
                    if j != cut:
                        facet(a[j], b[j], b[j+1], a[j+1])
            facet(prev[0][last], top[last], bottom[last], prev[1][last])
        if abs(x) in (ELEVONS[0][1], ELEVONS[-1][2]):
            ends((top, bottom), hinge, len(samples)-1)
        if abs(x) == PLAN[-1][0]:
            ends((top, bottom), 0, len(samples)-1)
        prev = (top, bottom)

    # Yalnız kanalın ağzı açık kalır. Yanlış kesit eşleşmesi varsa üretimi durdur.
    assert sum(e.is_boundary for e in bm.edges) == 2*(len(inlet_top)-1)
    finish("Body", bm, "skin", sharp_deg=46)
    # Aynı açıklığın çevresini içeri kıvır. Dış dudak ve kanal tam oturur.
    edge = inlet_top + inlet_base[-2:0:-1]

    def inset(depth, scale, rise):
        return [Vector((p.x*scale, 0.495 + (p.y-0.495)*scale + rise, p.z+depth)) for p in edge]

    inner = inset(0.072, 0.89, 0.004)
    lip = inset(0.025, 0.935, 0)
    loft("IntakeLip", [edge, inset(0.006, 0.97, 0), lip], "panel", caps=(False, False))
    # Dudağın öne taşan kesitini kanalın düz arka duvarına aktarma.
    wall = [Vector((p.x, p.y, INLET_Z+0.86)) for p in inset(0, 0.69, 0.095)]
    duct = loft("IntakeDuct", [lip, inner, inset(0.32, 0.81, 0.044), wall], "inlet", caps=(False, True))
    # Girişin arka duvarı buruna (Blender +Y) bakmalı. Açık ağın
    # yönünü Blender sürümünün otomatik seçimine bırakma.
    cap = max(duct.data.polygons, key=lambda f: len(f.vertices))
    if cap.normal.y < 0:
        duct.data.flip_normals()
    cylinder("ProbeSocket", (0, 0, -4.51), (0, 0, -4.38), 0.023, "metal", sides=12)


def build_body():
    build_skin()
    rows = BODY_ROWS
    wicks, lenses = [], []
    first, middle, last = [next(i for i, r in enumerate(rows) if r[0] == x)
                           for x in (ELEVONS[0][1], ELEVONS[0][2], ELEVONS[1][2])]
    for side, tag in ((-1, "L"), (1, "R")):
        # Menteşe arkasındaki gölge şeridi hareketli yüzeyle kanat arasını örter.
        seal = []
        for x, te, *_ in rows[first:last + 1]:
            z = leading(x) + (te - leading(x)) * ELEVON_CUT[1]
            seal.append([Vector((side*x, chord_y(x)+dy, z+dz))
                         for dy, dz in ((0.004, -0.025), (0.004, 0.008), (-0.004, 0.008), (-0.004, -0.025))])
        loft("HingeSeal" + tag, seal, "dark")
        for (name, _, _), (a, b) in zip(ELEVONS, ((first, middle), (middle, last))):
            loft(name + tag, [elevon_section(row, side) for row in rows[a:b + 1]], "skin", sharp_deg=50.0)
            for hinge, i in (("HingeA", a), ("HingeB", b)):
                x = rows[i][0]
                le = leading(x)
                marker(name + tag + hinge, (side * x, chord_y(x), le + (rows[i][1] - le) * ELEVON_CUT[1]))
        # ANK3-001 uçuş fotoğraflarında çakar, kesik kanat ucuna gömülüdür.
        x, z = 6.49, 3.20
        y = surface_y(x, z)
        lenses.append(sphere("Lens", (side*x, y, z), 1, "metal", scale=(0.052, 0.017, 0.075),
                             stacks=6, sides=10))
        marker("Strobe" + tag, (side*x, y + 0.018, z))
        # Firar kenarındaki statik boşaltma çubukları sabit yüzeye bağlıdır.
        for x in (5.85, 6.06, 6.35):
            te = interpolate(rows, x)[1]
            y = surface_y(x, te-0.075)
            wicks.append(cylinder("Wick", (side*x, y-0.003, te-0.075), (side*x, y, te+0.14),
                                  0.0045, "metal", sides=5))
        for x in (0.51, 0.64):
            te = interpolate(rows, x)[1]
            wicks.append(cylinder("TailWick", (side*x, 0, te-0.07), (side*x, 0, te+0.145),
                                  0.004, "metal", sides=5))
    marker("NavTip", (6.51, chord_y(6.51), leading(6.51)+0.064))
    combine("TipLenses", lenses)
    combine("StaticWicks", wicks)


def build_exhaust():
    """Gövdeye giren grafit kovan, dalgalı ince ağız ve içe kıvrılan dudak."""
    a, b, r = NOZZLE

    def ring(z, radius, scallop=0.0):
        return [Vector((radius * math.cos(i * math.tau / 48), b.y + radius * math.sin(i * math.tau / 48),
                        z - scallop * abs(i % 6 - 3) / 3)) for i in range(48)]

    loft("Nozzle", [ring(a.z, r), ring(3.62, r), ring(4.18, 0.287), ring(4.28, 0.282, 0.038),
                    ring(b.z, 0.268, 0.042), ring(b.z, 0.253, 0.042), ring(4.23, 0.25),
                    ring(4.08, 0.236)], "nozzle", sharp_deg=35)
    loft("NozzleCollar", [ring(3.43, 0.33), ring(3.55, 0.328), ring(3.59, 0.312)],
         "inlet", caps=(False, False))
    cylinder("NozzleLiner", (0, b.y, 4.09), (0, b.y, 4.11), 0.237, "dark", sides=48)
    torus("InnerBand", (0, b.y, 4.17), (0, 0, 1), 0.235, 0.008, "nozzle", sides=48, tube_sides=6)


def combine(name, parts):
    """Aynı malzemeli, birlikte hareket eden ayrıntıları tek çizim çağrısında tut."""
    with bpy.context.temp_override(active_object=parts[0], selected_editable_objects=parts):
        bpy.ops.object.join()
    parts[0].name = name


def build_details():
    # Burun pitot borusu
    cylinder("Probe", (0.0, 0.0, NOSE_Z + 0.08), (0.0, 0.0, NOSE_Z - 0.62), 0.012, "metal", sides=8)
    cylinder("ProbeMast", (0, 0, -4.88), (0, 0.124, -4.88), 0.005, "metal", sides=6)
    cylinder("ProbeVane", (0, 0.124, -4.96), (0, 0.124, -4.80), 0.006, "metal", sides=6)
    # Burun altında elektro-optik hedefleme penceresi
    sphere("SensorWindow", (0.0, surface_y(0.0, -3.35, False) + 0.02, -3.35), 1.0, "glass", scale=(0.16, 0.07, 0.24))
    # Sırt antenleri: girişin üstünde öne yatık açık renkli bıçak, arkada koyu mat kaporta üstünde ince dik anten
    y = spine_top(-2.15) - 0.02
    loft("AntennaFront", [airfoil(Vector((0, y, -2.15)), Vector((0, 0, 0.30)), Vector((1, 0, 0)), 0.07, 0.07, 16),
                          airfoil(Vector((0, y + 0.30, -2.30)), Vector((0, 0, 0.14)), Vector((1, 0, 0)), 0.07, 0.07, 16)],
         "skin_light")
    cylinder("AntennaCrossbar", (0, y+0.30, -2.43), (0, y+0.30, -2.02), 0.009, "white", sides=8)
    za, zb, hw, h = AFT_FAIRING
    y = spine_top((za + zb) / 2) - 0.03
    loft("AftFairing", [superellipse_ring(0.0, y + h / 2, z, w, h / 2, h / 2, 28, 6.0, 6.0)
                        for z, w in ((za, hw * 0.4), (za + 0.18, hw * 0.85), (zb - 0.17, hw), (zb, hw * 0.55))], "skin_dark", sharp_deg=40.0)
    cylinder("AntennaAft", (0.0, y + h - 0.01, zb - 0.22), (0.0, y + h + 0.30, zb - 0.25), 0.018, "dark", sides=8)
    sphere("AntennaAftTip", (0.0, y + h + 0.30, zb - 0.25), 0.03, "dark")
    # Anten tablası, açık renkli arka başlık ve iki kademeli arka anten.
    cylinder("AftCap", (0, y + h - 0.012, zb-0.19), (0, y + h + 0.022, zb-0.19),
             0.14, "skin_light", sides=24)
    cylinder("AftSocket", (0, y + h - 0.02, zb-0.22), (0, y + h + 0.095, zb-0.23),
             0.048, "nozzle", sides=12)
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
    # Açık kapağın kenarlarını pahla, iç yüzde iki takviye bırak.
    edge = (b-a).normalized() * 0.065
    shape = [a, b, b + 0.82*d, b + d - edge, a + d + edge, a + 0.82*d]
    shell = loft(name, [[v + k*side for v in shape] for k in (-1, 1)], mat, parent, sharp_deg=30)
    pieces = [shell]
    inner = -side if a.x > 0 else side
    for t in (0.21, 0.79):
        start = a.lerp(b, t) + inner
        pieces.append(cylinder("Rib", start + 0.1*d, start + 0.87*d, 0.017, mat, parent, sides=6))
    combine(name, pieces)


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
    tube("NoseFork", [(knee + Vector((0, -0.05, 0)), 0.04), (c, 0.035)], "metal", gear, 10)
    tube("Steering", [(top.lerp(knee, t), r0) for t, r0 in
                      ((0.25, 0.067), (0.55, 0.068), (0.57, 0.078), (0.63, 0.078))], "strut", gear, 14)
    for side, tag in ((-1, "L"), (1, "R")):
        wheel("Nose" + tag, gear, c + Vector((side * 0.13, 0, 0)), r, w)
        y = surface_y(0.0, c.z, False)
        a, b = (side * 0.24, y + 0.02, c.z - 0.55), (side * 0.24, y + 0.02, c.z + 0.35)
        door("NoseDoor" + tag, gear, a, b, (side * 0.055, -0.23, 0))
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
        tube("Oleo" + tag, [(root.lerp(foot, 0.46), 0.081), (root.lerp(foot, 0.62), 0.081),
                            (root.lerp(foot, 0.66), 0.065)], "dark", gear, 14)
        tube("MainBrace" + tag, [(root + Vector((side * 0.02, -0.02, 0.55)), 0.035), (root.lerp(foot, 0.55), 0.035)], "metal", gear, 10)
        tube("MainAxle" + tag, [(foot, 0.035), (hub, 0.035)], "metal", gear, 10)
        # Makas bağlantısı ve dıştaki fren hortumu bacakla birlikte katlanır.
        knee = root.lerp(foot, 0.75) + Vector((0, 0, 0.17))
        links = [cylinder("Link", start, knee, 0.023, "strut", gear, sides=10)
                 for start in (root.lerp(foot, 0.57), foot)]
        links.append(cylinder("Pin", knee - Vector((0.062, 0, 0)), knee + Vector((0.062, 0, 0)),
                              0.032, "strut", gear, sides=10))
        links.append(cylinder("Barrel", root.lerp(foot, 0.03), root.lerp(foot, 0.49),
                              0.081, "strut", gear, sides=14))
        combine("Scissor" + tag, links)
        tube("BrakeLine" + tag, [(root.lerp(foot, t) + Vector((side*dx, 0, dz)), 0.012) for t, dx, dz in
                                ((0, -0.09, -0.04), (0.35, -0.09, -0.05), (0.57, -0.11, -0.06),
                                 (0.78, -0.115, -0.09), (0.96, -0.065, -0.10), (1.0, 0.066, -0.076))],
             "rubber", gear, 8)
        wheel("Main" + tag, gear, hub, r, w)
        cylinder("Brake" + tag, hub - Vector((side * w * 0.55, 0, 0)), hub - Vector((side * w * 0.42, 0, 0)), r * 0.45, "dark", gear)
        y = surface_y(c.x + 0.45, c.z, False)
        a, b = (side * (c.x + 0.45), y + 0.02, c.z - 0.55), (side * (c.x + 0.45), y + 0.02, c.z + 0.45)
        door("MainDoor" + tag, gear, a, b, (side * 0.215, -1.10, 0))
        hinge("MainDoor" + tag, a, b, gear)


# İşaretler: kamburun arka yanlarında bayrak (direk tarafı öne), kanat üstünde kokart, dış kanatta hücum
# kenarına paralel açık şerit, kamburun üstünde koyu panel. Hepsi yüzeye ışınla oturtulan ince ağlardır.
FLAG = (2.82, 0.63, 0.208)          # bayrağın direk tarafı z, merkez |x|, yükseklik (m)
ROUNDEL = (4.66, 2.65, 0.185)      # x, z, dış yarıçap
LE_STRIPE = (2.6, 6.05, 0.36, 0.075)   # x başı, x sonu, hücum kenarından geriye (z), genişlik
SPINE_PANEL = (-1.68, 1.52, 1.06)     # z başı, z sonu, yarı genişlik


def insignia(radius):
    """Beyaz çember ve ay yıldız. Hilalin boşluğundan kanat boyası görünür."""
    def arc(r, y=0, start=0):
        angles = [start + (math.tau-2*start)*i/48 for i in range(49)]
        return [(radius*r*math.sin(a), radius*(y+r*math.cos(a))) for a in angles]

    def band(outer, inner):
        result = []
        for a, b, c, d in zip(outer, inner, outer[1:], inner[1:]):
            if math.dist(a, b) > 1e-6:
                result.append((a, b, c))
            if math.dist(c, d) > 1e-6:
                result.append((c, b, d))
        return result

    r, cut, offset = 0.49, 0.392, 0.15
    h = (r*r - cut*cut + offset*offset) / (2*offset)
    moon = band(arc(r, -0.14, math.acos(h/r)), arc(cut, -0.14+offset, math.acos((h-offset)/cut)))
    return band(arc(1), arc(0.89)) + moon + star_tris(0, radius*0.38, radius*0.23, math.pi/2)


def lettering(text, width, height):
    """Blender'ın yerleşik yazı tipini yüzeye izdüşürülecek üçgenlere çevir."""
    font = bpy.data.curves.new("Stencil", "FONT")
    font.body = text
    font.resolution_u = 3
    obj = bpy.data.objects.new("Stencil", font)
    bpy.context.collection.objects.link(obj)
    evaluated = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = evaluated.to_mesh()
    xs, ys = zip(*[(v.co.x, v.co.y) for v in mesh.vertices])
    x0, y0 = min(xs), min(ys)
    sx, sy = width/(max(xs)-x0), height/(max(ys)-y0)
    pts = [((x-x0)*sx-width/2, (y-y0)*sy) for x, y in zip(xs, ys)]
    tris = [tuple(pts[i] for i in tri.vertices) for tri in mesh.loop_triangles]
    evaluated.to_mesh_clear()
    bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.curves.remove(font)
    return tris


def build_markings():
    names = ["Body"] + ["%s%s" % (n, t) for n in ("ElevonIn", "ElevonOut") for t in "LR"]
    tree = surface_tree(*[bpy.data.objects[n] for n in names])
    # Gövde kıvrımında üstten izdüşürmek, bayrağın en dik kesitte uzamasını önler.
    z0, xc, g = FLAG
    serial = [lettering(code, 0.67, 0.078) for code in ("TUS-U003", "ANK3-001")]
    warning = lettering("DANGER", 0.207, 0.032)
    stencils, warnings = [], []
    for side, tag in ((-1, "L"), (1, "R")):
        flag = projector(tree, (side*xc, 2, z0), (0, 0, 1), (-side*0.79, 0, 0), (0, -1, 0), lift=0.007)
        turkish_flag("Flag" + tag, flag, g)
        for i, line in enumerate(serial):
            at = projector(tree, (side*(1.036+i*0.114), 2, 2.72), (0, 0, -side), (-side, 0, 0), (0, -1, 0))
            stencils.append(decal("Serial", line, at, 1, "white"))
        # Küçük oklar egzoz ağzını gösterir.
        arrow = rect_tris(-0.026, 0.026, 0, 0.276, 2, 10) + [((-0.054, 0.276), (0.054, 0.276), (0, 0.36))]
        tail = projector(tree, (side*0.73, 2, 3.42), (side, 0, 0.36), (-side*0.36, 0, 1), (0, -1, 0))
        stencils.append(decal("Caution", arrow, tail, 1, "white"))

        def on_arrow(u, v, layer):
            return tail(side*(0.016-v), 0.138-side*u, layer)
        warnings.append(decal("Warning", warning, on_arrow, 3, "inlet"))
    combine("PrototypeMarkings", stencils)
    combine("NozzleWarnings", warnings)
    x, z, r = ROUNDEL
    marks = []
    for side, tag in ((-1, "L"), (1, "R")):
        # TAI09544 karesinde yıldız, hilalin firar kenarına bakan tarafındadır.
        on_wing = projector(tree, (side * x, 2.0, z), (1, 0, 0), (0, 0, 1), (0, -1, 0))
        marks.append(decal("Roundel" + tag, insignia(r), on_wing, 0, "white"))
    combine("WingInsignia", marks)
    x0, x1, back, width = LE_STRIPE
    along = Vector((1.0, 0.0, SWEEP)).normalized()
    length = (x1 - x0) / along.x
    for side, tag in ((-1, "L"), (1, "R")):
        start = (side * x0, 2.0, leading(x0) + back)
        line = projector(tree, start, Vector((side * along.x, 0, along.z)), (0, 0, 1), (0, -1, 0))
        decal("Stripe" + tag, rect_tris(0.0, length, -width / 2, width / 2, 32, 1), line, 0, "panel")
    # Arka kanada paralel şerit, hareketli elevonun hemen önünde kalır.
    def edge_stripe(x, t, layer):
        te = interpolate(BODY_ROWS, x)[1]
        z = leading(x) + (te - leading(x)) * ELEVON_CUT[0]
        return above(x, z - 0.072 + t, layer)

    def hatch(x, z, w, h, sweep=0):
        # Köşeleri kırılmış kapak, bir tarafta iki kısa menteşe.
        d = min(w, h) * 0.19
        points = [(d, 0), (w-d, 0), (w, d), (w, h-d),
                  (w-d, h), (d, h), (0, h-d), (0, d), (d, 0)]
        strip = []
        for (a, b), (c, e) in zip(points, points[1:]):
            count = math.ceil(math.hypot(c-a, e-b) / 0.09)
            for i in range(count):
                u, v = a + (c-a)*i/count, b + (e-b)*i/count
                dx, dz = 0.012 * (1 - 2*u/w), 0.012 * (1 - 2*v/h)
                strip.append(((x+u, z+v+sweep*u), (x+u+dx, z+v+dz+sweep*(u+dx))))
        edges = []
        for (a, b), (c, d) in zip(strip, strip[1:] + strip[:1]):
            edges.extend([(a, b, c), (b, d, c)])
        return edges

    overlays, fittings, bolts, streaks, grilles = [], [], [], [], []
    for side, tag in ((-1, "L"), (1, "R")):
        above = projector(tree, (0, 2, 0), (side, 0, 0), (0, 0, 1), (0, -1, 0))
        streaks.append(decal("RearStripe" + tag, rect_tris(2.04, 5.75, -0.058, 0.058, 42, 1),
                            edge_stripe, 0, "stripe"))
        # Kapaklar ve bağlantı elemanları kanadın ok açısını izler.
        edges, fasteners = [], []
        for x, z, w, h, sweep in [(1.27, -1.20, 0.28, 0.59, SWEEP), (1.58, -0.64, 0.18, 1.97, SWEEP),
                                  (1.98, -0.45, 0.26, 0.90, SWEEP), (2.52, 0.12, 0.25, 0.71, SWEEP),
                                  (3.03, 0.70, 0.20, 0.58, SWEEP), (3.53, 1.22, 0.17, 0.42, SWEEP),
                                  (0.28, 1.73, 0.62, 0.89, 0), (1.16, 1.61, 0.24, 0.75, 0)]:
            edges += hatch(x, z, w, h, sweep)
            for t in (0.20, 0.80):
                edges += rect_tris(x, x+0.034, z+h*t, z+h*t+0.052, 1, 1)
                fasteners += disc_tris(x+w-0.034, z+h*t+sweep*(w-0.034), 0.012, 8)
        for x, z in ((1.27, -0.46), (1.91, 0.08), (1.43, 1.72)):
            fasteners += disc_tris(x, z, 0.037, 16)
            fasteners += rect_tris(x+0.065, x+0.145, z-0.011, z+0.011, 2, 1)
        overlays.append(decal("Access" + tag, edges, above, 0, "panel_edge"))
        bolts.append(decal("Fasteners" + tag, fasteners, above, 1, "stencil"))
        # Çift servis kaportası ve geriye açılan hava çıkışı.
        for x, z, h in ((0.58, 2.02, 0.061), (0.56, 2.48, 0.096)):
            rings = []
            for dz, width, rise in [(-0.25, 0.028, 0.0), (-0.17, 0.098, 0.30),
                                    (-0.03, 0.118, 0.82), (0.115, 0.113, 1.0)]:
                cross = []
                for i in range(13):
                    q = i/6 - 1
                    pt, n = above(x + q*width, z+dz, 0)
                    cross.append(pt+n*(h*rise*math.sqrt(max(0,1-q*q))-0.01))
                rings.append(cross)
            fittings.append(loft("Scoop", rings, "panel", sharp_deg=48))
            if z > 2.4:
                rim = rings[-1]
                centre = sum(rim, Vector()) / len(rim)
                cap = [centre + (v-centre)*0.80 for v in rim]
                loft("Outlet" + tag, [cap, [v+Vector((0,0,0.009)) for v in cap]], "inlet")
        # Önde daralan trapez ızgara. Kanatlar omuzun eğimini izler.
        shoulder = projector(tree, (0, 0.0, 0), (0, 0, 1), (0, 1, 0), (-side, 0, 0))

        def grille(scale, level):
            def project(u, v, layer):
                y = 0.434 + scale * ((0.096+0.115*v)*u - 0.084)
                z = -2.14 + scale * (0.357*v - 0.1785)
                pt, normal = shoulder(z, y, layer)
                return pt + normal * level, normal
            return project

        tris = rect_tris(0, 1, 0, 1, 6, 10)
        fittings.append(decal("Bezel", tris, grille(1.08, 0), 0, "panel"))
        grilles.append(decal("Grille" + tag, tris, grille(1, 0.004), 0, "grille"))
        bars = []
        for i in range(1, 9):
            bars += rect_tris(0.04, 0.96, i/9-0.012, i/9+0.012, 6, 1)
        overlays.append(decal("Slats", bars, grille(1, 0.007), 0, "panel_edge"))
    combine("ShoulderGrilles", grilles)
    combine("AccessPanels", overlays)
    combine("ScoopFairings", fittings)
    combine("ServiceMarks", bolts)
    combine("RearStripes", streaks)

    # Alt kapaklar.
    def outline(x, z, w, h, t=0.014):
        return (rect_tris(x, x+w, z, z+t, 12, 1) + rect_tris(x, x+w, z+h-t, z+h, 12, 1)
                + rect_tris(x, x+t, z+t, z+h-t, 1, 16) + rect_tris(x+w-t, x+w, z+t, z+h-t, 1, 16))

    ribs = []
    for side, tag in ((-1, "L"), (1, "R")):
        below = projector(tree, (0, -2, 0), (side, 0, 0), (0, 0, 1), (0, 1, 0))
        decal("BayDoors" + tag, outline(BAY_IN-0.012, BAY_FRONT-0.012, BAY_OUT-BAY_IN+0.024, BAY_REAR-BAY_FRONT+0.024)
              + outline(1.12, 0.05, 1.18, 1.06)
              + outline(0.01, -3.12, 0.24, 0.98), below, 0, "skin_dark")
        # Takım toplandığında yuva gölgeleri de Gear ile gizlenir.
        wells = rect_tris(1.15, 2.27, 0.095, 1.045, 12, 12) + rect_tris(0, 0.23, -3.10, -2.16, 4, 12)
        gear = bpy.data.objects["Gear"]
        decal("WheelWell" + tag, wells, below, 0, "inlet", gear)
        crossbars = []
        for z in (0.14, 0.38, 0.72, 0.97):
            crossbars += rect_tris(1.17, 2.26, z, z+0.029, 16, 1)
        for z in (-3.03, -2.73, -2.42, -2.22):
            crossbars += rect_tris(0, 0.225, z, z+0.024, 4, 1)
        ribs.append(decal("WellRibs" + tag, crossbars, below, 3, "panel", gear))
    combine("WellFrames", ribs)
    za, zb, hw = SPINE_PANEL
    top = projector(tree, (0, 2.0, za), (1, 0, 0), (0, 0, 1), (0, -1, 0), lift=0.009)

    def dorsal(x, t, layer):
        # Ön kenar kavisli, arka anten tablasının iki yanında kırımlı.
        ax = abs(x)
        front = 0.19*ax*ax
        end = zb-za - 0.46*smoothstep(0.45, 0.49, ax) - 0.09*ax
        return top(x, front + t*(end-front), layer)
    decal("SpinePanel", rect_tris(-hw, hw, 0, 1, 44, 44), dorsal, 0, "skin_dark")


def build_bays():
    """Kapakları boyanmış alt yüzeyden ayır. Kapalıyken eğrilik, UV ve köşe renkleri korunur."""
    body = bpy.data.objects["Body"].data
    bm = bmesh.new()
    bm.from_mesh(body)
    for axis, offsets in [(0, (-BAY_OUT, -BAY_IN, BAY_IN, BAY_OUT)), (1, (-BAY_REAR, -BAY_FRONT))]:
        for offset in offsets:
            faces = [f for f in bm.faces if all(v.co.z < 0 for v in f.verts)
                     and any(abs(v.co.x) < 1.25 and abs(v.co.y) < 2.5 for v in f.verts)]
            edges = {e for f in faces for e in f.edges}
            verts = {v for e in edges for v in e.verts}
            normal = Vector((0, 0, 0))
            normal[axis] = 1
            bmesh.ops.bisect_plane(bm, geom=faces + list(edges) + list(verts),
                                   plane_co=normal * offset, plane_no=normal, dist=0.00001)

    for side, tag in [(-1, "L"), (1, "R")]:
        def inside(face):
            x, y, z = face.calc_center_median()
            return z < 0 and BAY_IN < side*x < BAY_OUT and BAY_FRONT < -y < BAY_REAR

        door_mesh = bm.copy()
        bmesh.ops.delete(door_mesh, geom=[f for f in door_mesh.faces if not inside(f)], context="FACES")
        assert len(door_mesh.faces) > 10
        door_mesh.verts.index_update()
        boundary = [(e.verts[0].index, e.verts[1].index) for e in door_mesh.edges if e.is_boundary]
        door_obj = finish("BayHatch" + tag, door_mesh, "skin", recalc=False)
        door_obj.modifiers.new("Thickness", "SOLIDIFY").thickness = 0.024
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if inside(f)], context="FACES")
        # Haznenin dört duvarı açıklık çevresini izler. Tavan içe bakar.
        well = bmesh.new()
        lip, roof = {}, {}
        for i, j in boundary:
            for k in (i, j):
                if k not in lip:
                    v = door_obj.data.vertices[k].co
                    lip[k] = well.verts.new(v)
                    roof[k] = well.verts.new((v.x, v.y, 0.49))
            well.faces.new((lip[i], lip[j], roof[j], roof[i]))
        rim = [e for e in well.edges if all(v.co.z > 0.48 for v in e.verts)]
        bmesh.ops.holes_fill(well, edges=rim)
        bmesh.ops.recalc_face_normals(well, faces=well.faces[:])
        if max(well.faces, key=lambda f: f.calc_center_median().z).normal.z > 0:
            bmesh.ops.reverse_faces(well, faces=well.faces[:])
        finish("BayWell" + tag, well, "inlet", recalc=False)
        for end, z in [("A", BAY_FRONT), ("B", BAY_REAR)]:
            marker("BayHatch" + tag + "Hinge" + end, (side*BAY_OUT, surface_y(BAY_OUT, z, False)-0.04, z))
    bm.to_mesh(body)
    bm.free()


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build_body()
    build_exhaust()
    build_details()
    build_gear()
    bake_ao()
    build_markings()  # İnce boya katmanları gövdeye gölge düşürmez.
    build_bays()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("ANKA3 parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


main()
