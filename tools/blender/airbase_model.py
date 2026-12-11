"""Oyuncunun hava üssündeki binaları (2.0 YER-5) kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/airbase_model.py -- assets/models/ground/airbase.glb

Koordinatlar Godot düzeninde ve üs eksenlerindedir (scripts/view3d/base_model.gd: z pist boyunca, x pistin sağı;
y = 0 zemin). Ölçüler betikte üs birimiyle yazılır (base_model.gd'deki yerler ve boyutlar aynen) ve dışa aktarırken
metreye çevrilir (÷ 2,5); oyun modeli metre × 2,5 kurar. Yerler, yer izleri, hangar iç ölçüleri, kapı yükseklikleri,
çatı ve yazı yüzeylerinin yükseklikleri kod çizimiyle aynıdır (yazılar, ışıklar, iç donanım, pist, araçlar ve çit
kodda kalır). Gerçek askeri hava üslerindeki gibi:
- Hangarlar: dikey oluklu sac duvarlar, beton kaide, dışta çelik kolonlar, üst pencere bandı, oluklu sac kemer çatı
  (mahyada havalandırmalar, oluk ve yağmur inişleri), ön ve arka alınlık, kapı üstünde ray kirişi; açık hangarlarda
  kanatlar iki yana toplanmış sürgülü kapılar, kapalı hangarda kapalı kapı kanatları; arkada insan kapıları.
- Kontrol kulesi: pencere bantlı harekât binası (giriş saçağı, çatıda klima ve çanak), pencere şeritli kare gövde,
  sekizgen kabin döşemesi, korkuluklu dış gezinti yolu, dışa eğik kabin camları ve dikmeleri, saçaklı çatı, anten
  direği (rüzgâr ölçer).
- Hava trafik radarı ("RadarHead": döner): kafes direk, ara sahanlıklar, merdiven, korkuluklu üst platform; kaide,
  geriye yatık eğri yansıtıcı, besleme kolu ve boynuz.
- Yakıt sahası: taşma duvarlı beton havuz, üç yatay yakıt tankı (bombeli uçlar, beton beşikler, üstte yürüme yolu
  ve korkuluk, merdiven, havalandırma), toplama borusu ve dolum boruları, pompa odası.
- Kışla: iki tek katlı sıvalı blok (düz çatı, parapet, pencereler, uçta kapı, saçak, basamak, klimalar).
- İtfaiye: piste bakan üç bölmeli bina (kırmızı seksiyonel kapılar, kırmızı alın bandı), arka köşede hortum kulesi,
  çatıda siren, pencereler, insan kapısı.
- Apron aydınlatma direkleri (konik direk, merdiven, başlık çerçevesi) ve çitin köşelerinde gözetleme kuleleri
  (çaprazlı çelik ayaklar, sahanlık, camlı kabin, çatı, projektör, merdiven).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402
from structure_kit import solid, box, cbox, slab, bar  # noqa: E402

from mathutils import Matrix, Vector  # noqa: E402

UNIT = 2.5
COLORS = {
    "clad_x": (0.5, 0.49, 0.44, 1.0),
    "clad_z": (0.5, 0.49, 0.44, 1.0),
    "hangar_roof": (0.32, 0.35, 0.35, 1.0),
    "hangar_door": (0.4, 0.43, 0.44, 1.0),
    "fire_door": (0.62, 0.06, 0.04, 1.0),
    "fire_red": (0.62, 0.06, 0.04, 1.0),
    "concrete": (0.56, 0.55, 0.52, 1.0),
    "plaster": (0.6, 0.57, 0.5, 1.0),
    "stucco": (0.66, 0.62, 0.53, 1.0),
    "steel": (0.32, 0.34, 0.33, 1.0),
    "rail": (0.62, 0.63, 0.6, 1.0),
    "glass": (0.1, 0.13, 0.15, 1.0),
    "frame": (0.2, 0.21, 0.22, 1.0),
    "door": (0.27, 0.31, 0.2, 1.0),
    "white": (0.8, 0.8, 0.78, 1.0),
    "tank": (0.7, 0.71, 0.66, 1.0),
    "olive": (0.29, 0.33, 0.21, 1.0),
    "dark": (0.06, 0.06, 0.06, 1.0),
    "reflector": (0.66, 0.68, 0.66, 1.0),
    "red": (0.6, 0.1, 0.08, 1.0),
    "yellow": (0.8, 0.62, 0.12, 1.0),
}
model_kit.COLORS.update(COLORS)
model_kit.AO_DISTANCE = 4.0
model_kit.AO_SAMPLES = 48

EDGE = 55.0   # pist kenarı (base_model.gd › EDGE); yapıların x yeri buna göredir
HANGARS = [("Hangar1", (EDGE + 56, 0, -134), (24, 8, 24), 6.5, False),
           ("Hangar2", (EDGE + 59, 0, -60), (44, 14.5, 112), 13.0, True),
           ("Hangar3", (EDGE + 59, 0, 60), (44, 14.5, 112), 13.0, True)]


def V(*a):
    return Vector(a)


def ellipse(cz, cy, half, rise, n=20):
    """Yarım elips noktaları (z, y): +z'den -z'ye."""
    return [(cz + math.cos(math.pi * i / n) * half, cy + math.sin(math.pi * i / n) * rise) for i in range(n + 1)]


def poly_ring(cx, cy, cz, radius, sides=8, phase=math.pi / 8):
    return [V(cx + math.cos(phase + 2 * math.pi * k / sides) * radius, cy, cz + math.sin(phase + 2 * math.pi * k / sides) * radius)
            for k in range(sides)]


def window(name, centre, size, normal, root):
    """Duvar yüzünde pencere: cam, çerçeve, denizlik. normal: (±1,0,0) ya da (0,0,±1)."""
    c, n = V(*centre), V(*normal)
    w, h = size
    along = V(0, 0, 1) if abs(n.x) > 0.5 else V(1, 0, 0)
    dim = lambda a, b, t: tuple(abs(along[i]) * a + abs(n[i]) * t + (b if i == 1 else 0.0) for i in range(3))
    cbox(name + "Glass", c + n * 0.02, dim(w, h, 0.06), "glass", root)
    cbox(name + "Head", c + n * 0.06 + V(0, h / 2, 0), dim(w + 0.2, 0.15, 0.1), "frame", root)
    cbox(name + "Sill", c + n * 0.12 + V(0, -h / 2 - 0.08, 0), dim(w + 0.4, 0.14, 0.3), "concrete", root)
    for k, s in enumerate((-1, 1)):
        cbox("%sJamb%d" % (name, k), c + n * 0.06 + along * (s * w / 2), dim(0.15, h, 0.1), "frame", root)
    cbox(name + "Mullion", c + n * 0.06, dim(0.1, h, 0.1), "frame", root)


# --- Hangarlar ---------------------------------------------------------------------------------------------------------

def hangar(name, at, size, rise, open_, root):
    ax, _, az = at
    D, H, W = size
    front, back, half = ax - D / 2, ax + D / 2, W / 2
    zl, zr = az - half, az + half
    stub = 3.0
    # Kaide, yan ve arka duvar (dikey oluklu sac), ön duvar uçları
    for s in (-1, 1):
        zo, zi = az + s * half, az + s * (half - 0.6)
        box("%sSide%d" % (name, s + 1), (front + (0.0 if open_ else 0.6), 0, min(zo, zi)), (back, H, max(zo, zi)), "clad_x", root)
        box("%sPlinth%d" % (name, s + 1), (front, 0, min(zo, zo + s * 0.12)), (back + 0.12, 1.0, max(zo, zo + s * 0.12)), "concrete", root)
        # Üst pencere bandı ve dıştaki kolonlar
        cbox("%sBand%d" % (name, s + 1), (ax, H * 0.68, zo + s * 0.05), (D * 0.6, 1.4, 0.1), "glass", root)
        for k, y in enumerate((H * 0.68 - 0.75, H * 0.68 + 0.75)):
            cbox("%sBandFrame%d_%d" % (name, s + 1, k), (ax, y, zo + s * 0.07), (D * 0.6 + 0.2, 0.15, 0.14), "frame", root)
        bays = int(D / 6.0)
        for k in range(bays + 1):
            x = front + 0.4 + k * (D - 0.8) / bays
            cbox("%sColumn%d_%d" % (name, s + 1, k), (x, H / 2 + 0.1, zo + s * 0.16), (0.5, H + 0.2, 0.3), "steel", root)
        # Saçak oluğu ve yağmur inişleri
        cylinder("%sGutter%d" % (name, s + 1), (front - 0.3, H - 0.1, zo + s * 0.3), (back + 0.3, H - 0.1, zo + s * 0.3), 0.14, "steel", root, sides=8)
        for k, x in enumerate((front + D * 0.25, back - 2.0)):
            cylinder("%sDownpipe%d_%d" % (name, s + 1, k), (x, H - 0.1, zo + s * 0.3), (x, 0.3, zo + s * 0.3), 0.1, "steel", root, sides=8)
    box(name + "Back", (back - 0.6, 0, zl), (back, H, zr), "clad_z", root)
    box(name + "PlinthB", (back, 0, zl), (back + 0.12, 1.0, zr), "concrete", root)
    # Kemer çatı: kalınlıklı oluklu sac kabuk; ön ve arka alınlık
    outer = ellipse(az, H, half + 0.2, rise)
    inner = list(reversed(ellipse(az, H, half - 0.1, rise - 0.3)))
    rings = [[V(x, y, z) for z, y in outer + inner] for x in (front - 0.3, back + 0.3)]
    loft(name + "Roof", rings, "hangar_roof", root, sharp_deg=50.0)
    for x0, x1, nm in ((front - 0.3, front + 0.1, "GableF"), (back - 0.6, back, "GableB")):
        pts = ellipse(az, H, half - 0.1, rise - 0.3, n=16)
        solid(name + nm, [(x, y, z) for x in (x0, x1) for z, y in pts], "clad_z", root)
    for k in range(int(D / 8.0)):   # mahyada havalandırmalar
        x = front + 4.0 + k * 8.0
        cbox("%sVent%d" % (name, k), (x, H + rise + 0.25, az), (1.6, 0.6, 1.2), "steel", root)
    # Kapı üstü ray kirişi
    box(name + "Header", (front - 0.9, H - 0.8, zl - 0.2), (front + 0.6, H, zr + 0.2), "steel", root)
    door_h = H - 0.8   # açık kapı yüksekliği kod çizimiyle aynı (en yüksek uçak geçer)
    if open_:
        for s in (-1, 1):
            zo = az + s * half
            box("%sStub%d" % (name, s + 1), (front, 0, min(zo, zo - s * stub)), (front + 0.6, H, max(zo, zo - s * stub)), "clad_z", root)
            for k in range(3):   # iki yana toplanmış sürgülü kapı kanatları
                x = front - 0.3 - k * 0.45
                box("%sLeaf%d_%d" % (name, s + 1, k), (x - 0.18, 0.05, min(zo - s * 0.1, zo - s * 2.9)), (x + 0.18, door_h, max(zo - s * 0.1, zo - s * 2.9)),
                    "hangar_door", root)
    else:
        door = W - 2 * stub
        for s in (-1, 1):
            zo = az + s * half
            box("%sStub%d" % (name, s + 1), (front, 0, min(zo, zo - s * stub)), (front + 0.6, H, max(zo, zo - s * stub)), "clad_z", root)
        box(name + "Closure", (front, 0, az - door / 2), (front + 0.6, H, az + door / 2), "clad_z", root)
        panels = int(door / 5.0)
        panel = door / panels
        for k in range(panels):
            z = az - door / 2 + (k + 0.5) * panel
            box("%sLeaf%d" % (name, k), (front - 0.3, 0.05, z - panel / 2 + 0.05), (front, door_h, z + panel / 2 - 0.05), "hangar_door", root)
            cbox("%sWicket%d" % (name, k), (front - 0.32, 1.1, z), (0.04, 2.0, 0.9), "frame", root) if k == panels // 2 else None
    # Arkada insan kapıları ve saçakları
    for k, z in enumerate((az - half * 0.55, az + half * 0.55)):
        cbox("%sPDoor%d" % (name, k), (back + 0.03, 1.2, z), (0.06, 2.2, 1.0), "door", root)
        slab("%sPCanopy%d" % (name, k), (back, 2.6, z - 0.9), (back, 2.6, z + 0.9), (back + 1.0, 2.45, z - 0.9), 0.08, "steel", root)
        box("%sPStep%d" % (name, k), (back, 0.0, z - 0.8), (back + 0.8, 0.25, z + 0.8), "concrete", root)


# --- Kule ve radar -----------------------------------------------------------------------------------------------------

def tower(at, root):
    X, _, Z = at
    box("TowerPodium", (X - 8, 0, Z - 7), (X + 8, 6, Z + 7), "plaster", root)
    box("TowerPodiumRoof", (X - 8.4, 6, Z - 7.4), (X + 8.4, 6.7, Z + 7.4), "concrete", root)
    for s in (-1, 1):   # parapet kenarları
        box("TowerParapetX%d" % (s + 1), (X - 8.4, 6.7, min(Z + s * 7.4, Z + s * 7.0)), (X + 8.4, 7.0, max(Z + s * 7.4, Z + s * 7.0)), "concrete", root)
        box("TowerParapetZ%d" % (s + 1), (min(X + s * 8.4, X + s * 8.0), 6.7, Z - 7.4), (max(X + s * 8.4, X + s * 8.0), 7.0, Z + 7.4), "concrete", root)
    for k in range(5):   # pencere bantları: dört yüzde
        z = Z - 5.0 + k * 2.5
        for s in (-1, 1):
            if not (s < 0 and k == 4):
                window("TowerWinX%d_%d" % (s + 1, k), (X + s * 8.0, 3.4, z), (1.8, 1.4), (s, 0, 0), root)
    for k in range(5):
        x = X - 5.6 + k * 2.8
        for s in (-1, 1):
            window("TowerWinZ%d_%d" % (s + 1, k), (x, 3.4, Z + s * 7.0), (1.8, 1.4), (0, 0, s), root)
    cbox("TowerDoor", (X - 8.03, 1.25, Z + 4.5), (0.06, 2.5, 2.0), "door", root)
    slab("TowerCanopy", (X - 8, 3.2, Z + 3.0), (X - 8, 3.2, Z + 6.0), (X - 9.4, 3.05, Z + 3.0), 0.15, "concrete", root)
    box("TowerStep", (X - 9.4, 0, Z + 3.2), (X - 8, 0.3, Z + 5.8), "concrete", root)
    cbox("TowerAc", (X + 5.5, 7.3, Z - 4.5), (2.4, 1.2, 2.0), "white", root)
    cbox("TowerAcFan", (X + 5.5, 7.92, Z - 4.5), (1.4, 0.04, 1.2), "dark", root)
    dish_c = V(X + 5.5, 8.0, Z + 4.0)
    cylinder("TowerDishPost", (X + 5.5, 6.7, Z + 4.0), (X + 5.5, 7.6, Z + 4.0), 0.12, "steel", root, sides=8)
    from structure_kit import dish
    dish("TowerDish", dish_c, (0.3, 0.5, -0.8), 1.3, 0.35, "white", root)
    # Gövde: kare, merdiven pencere şeridi
    box("TowerShaft", (X - 3, 6.7, Z - 3), (X + 3, 24.2, Z + 3), "stucco", root)
    cbox("TowerSlit", (X - 3.02, 15.5, Z), (0.06, 15.0, 1.0), "glass", root)
    for k in range(6):
        cbox("TowerSpandrel%d" % k, (X - 3.05, 8.6 + k * 2.75, Z), (0.06, 0.35, 1.1), "stucco", root)
    for s in (-1, 1):
        cbox("TowerFin%d" % (s + 1), (X - 3.15, 15.5, Z + s * 0.62), (0.3, 15.4, 0.24), "stucco", root)
    # Kabin: sekizgen döşeme, gezinti yolu korkuluğu, dışa eğik camlar, saçaklı çatı
    loft("TowerCabFloor", [poly_ring(X, 23.9, Z, 6.0), poly_ring(X, 24.9, Z, 7.2)], "concrete", root, sharp_deg=30.0)
    loft("TowerCabBase", [poly_ring(X, 24.9, Z, 5.0), poly_ring(X, 25.7, Z, 5.05)], "stucco", root, sharp_deg=30.0)
    loft("TowerCabGlass", [poly_ring(X, 25.7, Z, 5.05), poly_ring(X, 29.2, Z, 6.35)], "glass", root, sharp_deg=30.0)
    lo, hi = poly_ring(X, 25.7, Z, 5.1), poly_ring(X, 29.2, Z, 6.42)
    for k in range(8):
        bar("TowerMullion%d" % k, lo[k], hi[k], 0.09, "frame", root)
    rail = poly_ring(X, 25.9, Z, 7.1)
    for k in range(8):
        a, b = rail[k], rail[(k + 1) % 8]
        bar("TowerRail%d" % k, a, b, 0.05, "rail", root)
        bar("TowerRailMid%d" % k, a - V(0, 0.5, 0), b - V(0, 0.5, 0), 0.03, "rail", root)
        bar("TowerPost%d" % k, a - V(0, 1.0, 0), a, 0.05, "rail", root)
    loft("TowerCabRoof", [poly_ring(X, 29.2, Z, 7.4), poly_ring(X, 29.7, Z, 7.4), poly_ring(X, 30.8, Z, 4.0)], "steel", root, sharp_deg=30.0)
    tube("TowerMast", [((X, 30.8, Z), 0.35), ((X, 39.5, Z), 0.2)], "steel", root, sides=8)
    bar("TowerArm", (X - 1.6, 36.0, Z), (X + 1.6, 36.0, Z), 0.06, "steel", root)
    for s in (-1, 1):
        cylinder("TowerCup%d" % (s + 1), (X + s * 1.6, 36.0, Z), (X + s * 1.6, 36.5, Z), 0.18, "white", root, sides=8)


def radar(at, root):
    X, _, Z = at
    box("RadarPad", (X - 2.5, 0, Z - 2.5), (X + 2.5, 0.6, Z + 2.5), "concrete", root)
    legs = [(-1.4, -1.4), (1.4, -1.4), (1.4, 1.4), (-1.4, 1.4)]
    levels = [0.6, 3.5, 7.0, 10.6]
    for k, (dx, dz) in enumerate(legs):
        bar("RadarLeg%d" % k, (X + dx, 0.6, Z + dz), (X + dx, 10.6, Z + dz), 0.15, "steel", root)
    for i in range(len(levels) - 1):
        for k in range(4):
            a, b = legs[k], legs[(k + 1) % 4]
            bar("RadarBrace%d_%d" % (i, k), (X + a[0], levels[i], Z + a[1]), (X + b[0], levels[i + 1], Z + b[1]), 0.06, "steel", root)
            bar("RadarTie%d_%d" % (i, k), (X + a[0], levels[i + 1], Z + a[1]), (X + b[0], levels[i + 1], Z + b[1]), 0.07, "steel", root)
    for y in (3.5, 7.0):
        box("RadarLanding%d" % int(y), (X - 1.55, y - 0.1, Z - 1.55), (X + 1.55, y + 0.1, Z + 1.55), "steel", root)
    box("RadarTop", (X - 1.8, 10.6, Z - 1.8), (X + 1.8, 11.0, Z + 1.8), "steel", root)
    for k in range(4):
        a, b = legs[k], legs[(k + 1) % 4]
        bar("RadarTopRail%d" % k, (X + a[0] * 1.27, 12.0, Z + a[1] * 1.27), (X + b[0] * 1.27, 12.0, Z + b[1] * 1.27), 0.04, "rail", root)
        bar("RadarTopPost%d" % k, (X + a[0] * 1.27, 11.0, Z + a[1] * 1.27), (X + a[0] * 1.27, 12.0, Z + a[1] * 1.27), 0.04, "rail", root)
    from structure_kit import ladder
    ladder("RadarLadder", (X + 1.75, 0.6, Z), (X + 1.75, 10.6, Z), 0.5, 0.35, "steel", root, normal=(1, 0, 0))
    # Döner başlık (işaretçi kaidede): kaide, eğri yansıtıcı, besleme kolu ve boynuz
    hub = V(X, 11.0, Z)
    cylinder("RadarHeadPedestal", hub, hub + V(0, 1.0, 0), 0.6, "dark", root, sides=12)
    cbox("RadarHeadYoke", hub + V(0, 1.2, 0.2), (1.6, 0.4, 0.8), "steel", root)
    tilt = 0.25
    rows = []
    for j in range(5):
        v = j / 4
        y = 1.0 + v * 1.8 * math.cos(tilt)
        z0 = 0.4 + v * 1.8 * math.sin(tilt)
        front_pts = [V(u * 4.0, y, z0 + 0.25 * u * u) for u in [i / 6 - 1 for i in range(13)]]
        back_pts = [p + V(0, 0, 0.12) for p in reversed(front_pts)]
        rows.append([hub + p for p in front_pts + back_pts])
    loft("RadarHeadReflector", rows, "reflector", root, sharp_deg=60.0)
    for i in range(5):
        u = i / 2 - 1
        bar("RadarHeadRib%d" % i, hub + V(u * 4.0, 1.0, 0.55 + 0.25 * u * u), hub + V(u * 4.0, 2.75, 1.05 + 0.25 * u * u), 0.06, "steel", root)
    bar("RadarHeadFeedArm", hub + V(0, 1.1, 0.4), hub + V(0, 1.4, -1.7), 0.08, "steel", root)
    cbox("RadarHeadHorn", hub + V(0, 1.45, -1.8), (0.5, 0.35, 0.3), "dark", root)
    marker("RadarHeadAxis", hub, root)


# --- Yakıt, kışla, itfaiye ------------------------------------------------------------------------------------------

def fuel(at, root):
    X, _, Z = at
    box("FuelFloor", (X - 13, 0, Z - 17), (X + 13, 0.65, Z + 17), "concrete", root)
    for s in (-1, 1):
        box("FuelBundX%d" % (s + 1), (min(X + s * 13, X + s * 13.5), 0, Z - 17.5), (max(X + s * 13, X + s * 13.5), 1.55, Z + 17.5), "concrete", root)
        box("FuelBundZ%d" % (s + 1), (X - 13, 0, min(Z + s * 17, Z + s * 17.5)), (X + 13, 1.55, max(Z + s * 17, Z + s * 17.5)), "concrete", root)
    for k, dz in enumerate((-10.0, 0.0, 10.0)):
        c = V(X - 2, 4.4, Z + dz)
        rings = []
        for t, r in ((-9.6, 2.2), (-9.3, 3.0), (-8.8, 3.4), (8.8, 3.4), (9.3, 3.0), (9.6, 2.2), (9.7, 0.4)):
            rings.append([c + V(t, math.sin(2 * math.pi * j / 20) * r, math.cos(2 * math.pi * j / 20) * r) for j in range(20)])
        rings.insert(0, [c + V(-9.7, math.sin(2 * math.pi * j / 20) * 0.4, math.cos(2 * math.pi * j / 20) * 0.4) for j in range(20)])
        loft("FuelTank%d" % k, rings, "tank", root, sharp_deg=60.0)
        for x in (-6.0, 4.0):   # beton beşikler
            solid("FuelSaddle%d_%d" % (k, int(x)), [(X + x + dx, y, Z + dz + s * w) for dx in (-0.6, 0.6) for y, w in ((0.65, 2.6), (2.4, 2.6), (1.6, 3.0))
                                                    for s in (-1, 1)], "concrete", root)
        top = c + V(0, 3.4, 0)
        box("FuelWalk%d" % k, (top.x - 7.6, top.y - 0.05, top.z - 0.45), (top.x + 7, top.y + 0.08, top.z + 0.45), "steel", root)
        box("FuelLanding%d" % k, (top.x - 7.6, top.y - 0.05, top.z + 0.45), (top.x - 6.6, top.y + 0.08, top.z + 3.9), "steel", root)
        for i in range(4):   # merdivenin iniş sahanlığını taşıyan dikmeler
            bar("FuelLandingLeg%d_%d" % (k, i), (top.x - 7.5 + (i % 2) * 0.8, 0.65, top.z + 3.0 + (i // 2) * 0.8),
                (top.x - 7.5 + (i % 2) * 0.8, top.y - 0.05, top.z + 3.0 + (i // 2) * 0.8), 0.06, "steel", root)
        for s in (-1, 1):
            bar("FuelRail%d_%d" % (k, s + 1), top + V(-7, 1.0, s * 0.45), top + V(7, 1.0, s * 0.45), 0.04, "rail", root)
            for i in range(5):
                bar("FuelPost%d_%d_%d" % (k, s + 1, i), top + V(-7 + i * 3.5, 0.0, s * 0.45), top + V(-7 + i * 3.5, 1.0, s * 0.45), 0.04, "rail", root)
        cylinder("FuelVent%d" % k, top + V(-4, 0, 0.9), top + V(-4, 1.4, 0.9), 0.12, "steel", root, sides=8)
        cylinder("FuelHatch%d" % k, top + V(2, 0.0, 0.0), top + V(2, 0.25, 0.0), 0.5, "steel", root, sides=12)
        from structure_kit import ladder
        ladder("FuelLadder%d" % k, (top.x - 7.1, 0.65, top.z + 3.95), (top.x - 7.1, top.y, top.z + 3.95), 0.5, 0.35, "steel", root, normal=(0, 0, 1))
        cylinder("FuelFill%d" % k, (X + 7.3, 0.65, Z + dz + 2.0), (X + 7.3, 4.6, Z + dz + 2.0), 0.3, "steel", root, sides=10)
        bar("FuelFillArm%d" % k, (X + 7.3, 4.6, Z + dz + 2.0), (X + 7.3 - 0.4, 4.6, Z + dz + 0.6), 0.2, "steel", root)
        cylinder("FuelValve%d" % k, (X + 7.3, 1.0, Z + dz + 2.0) , (X + 7.9, 1.0, Z + dz + 2.0), 0.45, "red", root, sides=10)
    cylinder("FuelManifold", (X + 7.3, 1.0, Z - 12.0), (X + 7.3, 1.0, Z + 12.0), 0.4, "steel", root, sides=10)
    box("FuelPump", (X + 8.5, 0.65, Z - 14.5), (X + 11.5, 3.25, Z - 10.5), "plaster", root)
    box("FuelPumpRoof", (X + 8.3, 3.25, Z - 14.7), (X + 11.7, 3.5, Z - 10.3), "concrete", root)
    cbox("FuelPumpDoor", (X + 11.53, 1.75, Z - 12.5), (0.06, 2.1, 1.1), "door", root)


def barracks(at, root):
    X, _, Z0 = at
    for b, dz in enumerate((-16.0, 6.0)):
        Z = Z0 + dz
        p = "Barracks%d" % b
        box(p + "Body", (X - 9, 0, Z - 6), (X + 9, 5, Z + 6), "plaster", root)
        box(p + "Plinth", (X - 9.1, 0, Z - 6.1), (X + 9.1, 0.7, Z + 6.1), "concrete", root)
        box(p + "Roof", (X - 9.5, 5, Z - 6.5), (X + 9.5, 5.7, Z + 6.5), "concrete", root)
        for s in (-1, 1):
            box("%sParapetZ%d" % (p, s + 1), (X - 9.5, 5.7, min(Z + s * 6.5, Z + s * 6.2)), (X + 9.5, 6.0, max(Z + s * 6.5, Z + s * 6.2)), "concrete", root)
            box("%sParapetX%d" % (p, s + 1), (min(X + s * 9.5, X + s * 9.2), 5.7, Z - 6.5), (max(X + s * 9.5, X + s * 9.2), 6.0, Z + 6.5), "concrete", root)
            for k in range(6):
                window("%sWin%d_%d" % (p, s + 1, k), (X - 7.5 + k * 3.0, 3.0, Z + s * 6.0), (1.6, 1.4), (0, 0, s), root)
            window("%sWinEnd%d" % (p, s + 1), (X - 9.0, 3.0, Z + s * 3.0), (1.6, 1.4), (-1, 0, 0), root)
            cbox("%sAc%d" % (p, s + 1), (X - 3.0 + s * 3.0, 4.2, Z - 6.25), (1.2, 0.8, 0.5), "white", root)
        cbox(p + "Door", (X + 9.03, 1.3, Z), (0.06, 2.4, 1.8), "door", root)
        slab(p + "Canopy", (X + 9, 3.2, Z - 1.6), (X + 9, 3.2, Z + 1.6), (X + 10.6, 3.05, Z - 1.6), 0.15, "concrete", root)
        box(p + "Step", (X + 9, 0, Z - 1.5), (X + 10.6, 0.3, Z + 1.5), "concrete", root)
        cbox(p + "RoofAc", (X - 6.0, 6.2, Z + 3.0), (2.2, 1.0, 1.6), "white", root)
        cbox(p + "RoofAcFan", (X - 6.0, 6.72, Z + 3.0), (1.2, 0.04, 1.0), "dark", root)


def fire_station(at, root):
    X, _, Z = at
    box("FireBody", (X - 8, 0, Z - 11), (X + 8, 6.5, Z + 11), "plaster", root)
    box("FireRoof", (X - 8.4, 6.5, Z - 11.4), (X + 8.4, 7.1, Z + 11.4), "concrete", root)
    box("FireFascia", (X + 8, 5.2, Z - 10.5), (X + 8.15, 6.1, Z + 10.5), "fire_red", root)
    for k, z in enumerate((-7.0, 0.0, 7.0)):
        box("FireDoor%d" % k, (X + 8, 0.05, Z + z - 2.7), (X + 8.2, 4.85, Z + z + 2.7), "fire_door", root)
        for s in (-1, 1):
            cbox("FireJamb%d_%d" % (k, s + 1), (X + 8.15, 2.5, Z + z + s * 2.85), (0.3, 5.0, 0.3), "frame", root)
        cbox("FireDoorHead%d" % k, (X + 8.15, 4.95, Z + z), (0.3, 0.2, 6.0), "frame", root)
        cbox("FireDoorGlass%d" % k, (X + 8.21, 3.6, Z + z), (0.02, 0.5, 4.6), "glass", root)
    for k in range(4):
        window("FireWinB%d" % k, (X - 8.0, 3.6, Z - 8.0 + k * 4.0), (1.8, 1.4), (-1, 0, 0), root)
    for s in (-1, 1):
        window("FireWinE%d" % (s + 1), (X - 3.0, 3.6, Z + s * 11.0), (1.8, 1.4), (0, 0, s), root)
    cbox("FirePDoor", (X + 3.0, 1.2, Z + 11.03), (1.0, 2.2, 0.06), "door", root)
    # Hortum kulesi (arka köşe) ve siren
    box("FireHoseTower", (X - 8.0, 0, Z + 7.5), (X - 4.5, 12.0, Z + 11.0), "plaster", root)
    box("FireHoseRoof", (X - 8.2, 12.0, Z + 7.3), (X - 4.3, 12.4, Z + 11.2), "concrete", root)
    for k in range(3):
        cbox("FireHoseLouvre%d" % k, (X - 8.02, 8.0 + k * 1.2, Z + 9.25), (0.06, 0.8, 2.0), "frame", root)
    cylinder("FireSirenPole", (X - 6.0, 7.1, Z - 8.0), (X - 6.0, 9.0, Z - 8.0), 0.08, "steel", root, sides=8)
    cylinder("FireSiren", (X - 6.0, 9.0, Z - 8.0), (X - 6.0, 9.5, Z - 8.0), 0.45, "white", root, sides=12)


# --- Direkler ve gözetleme kuleleri ----------------------------------------------------------------------------------

def flood_mast(name, at, root):
    X, _, Z = at
    box(name + "Base", (X - 0.9, 0, Z - 0.9), (X + 0.9, 0.5, Z + 0.9), "concrete", root)
    tube(name + "Pole", [((X, 0.5, Z), 0.5), ((X, 22.0, Z), 0.3)], "rail", root, sides=10)
    box(name + "Head", (X - 2.2, 21.8, Z - 0.2), (X + 2.2, 22.2, Z + 0.2), "steel", root)
    for x in (-1.6, -0.55, 0.55, 1.6):   # projektör başlıkları (ışık kutusu kodda, başlığın altında)
        cbox("%sHousing%d" % (name, int(x * 10)), (X + x, 21.85, Z), (1.05, 0.35, 1.05), "steel", root)
    for k in range(12):
        y = 1.0 + k * 1.7
        r = 0.5 - 0.2 * (y - 0.5) / 21.5
        cbox("%sRung%d" % (name, k), (X, y, Z - r - 0.12), (0.45, 0.04, 0.04), "steel", root)


def watchtower(name, at, root):
    X, _, Z = at
    corners = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    for k, (sx, sz) in enumerate(corners):
        bar("%sLeg%d" % (name, k), (X + sx * 1.6, 0, Z + sz * 1.6), (X + sx * 1.6, 7.2, Z + sz * 1.6), 0.18, "olive", root)
        cbox("%sFoot%d" % (name, k), (X + sx * 1.6, 0.2, Z + sz * 1.6), (0.7, 0.4, 0.7), "concrete", root)
    for i, (y0, y1) in enumerate(((0.3, 3.6), (3.6, 7.0))):
        for k in range(4):
            a, b = corners[k], corners[(k + 1) % 4]
            w0, w1 = 1.6, 1.6
            bar("%sBrace%d_%d" % (name, i, k), (X + a[0] * w0, y0, Z + a[1] * w0), (X + b[0] * w1, y1, Z + b[1] * w1), 0.07, "olive", root)
            bar("%sBraceB%d_%d" % (name, i, k), (X + b[0] * w0, y0, Z + b[1] * w0), (X + a[0] * w1, y1, Z + a[1] * w1), 0.07, "olive", root)
    box(name + "Deck", (X - 2.2, 7.0, Z - 2.2), (X + 2.2, 7.4, Z + 2.2), "olive", root)
    box(name + "Wall", (X - 2.2, 7.4, Z - 2.2), (X + 2.2, 8.6, Z + 2.2), "olive", root)
    box(name + "Glass", (X - 2.1, 8.6, Z - 2.1), (X + 2.1, 9.9, Z + 2.1), "glass", root)
    for sx, sz in corners:
        cbox("%sPost%d%d" % (name, sx + 1, sz + 1), (X + sx * 2.1, 9.25, Z + sz * 2.1), (0.25, 1.3, 0.25), "olive", root)
    solid(name + "Roof", [(X + sx * 2.5, 9.9, Z + sz * 2.5) for sx, sz in corners] + [(X + sx * 2.5, 10.05, Z + sz * 2.5) for sx, sz in corners]
          + [(X + sx * 0.6, 10.5, Z + sz * 0.6) for sx, sz in corners], "steel", root)
    cylinder(name + "Lamp", (X, 10.4, Z), (X, 10.8, Z), 0.25, "steel", root, sides=10)
    from structure_kit import ladder
    ladder(name + "Ladder", (X + 1.9, 0, Z), (X + 1.9, 7.0, Z), 0.5, 0.35, "steel", root, normal=(1, 0, 0))


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    root = empty("Airbase")
    marker("AirbaseOrigin", (0, 0, 0), root)
    for name, at, size, rise, open_ in HANGARS:
        hangar(name, at, size, rise, open_, root)
    tower((-EDGE - 32, 0, 62), root)
    radar((-EDGE - 14, 0, 68), root)
    fuel((-EDGE - 32, 0, 30), root)
    barracks((-EDGE - 29, 0, -34), root)
    fire_station((-EDGE - 29, 0, -84), root)
    for k, at in enumerate([(EDGE + 19, 0, -144), (EDGE + 34, 0, 0), (EDGE + 72, 0, -144)]):
        flood_mast("Flood%d" % k, at, root)
    for k, at in enumerate([(-EDGE - 49, 0, -148), (EDGE + 86, 0, -148), (-EDGE - 49, 0, 122), (EDGE + 86, 0, 122)]):
        watchtower("Watch%d" % k, at, root)
    bake_ao()
    # Üs biriminden metreye (oyun metre × 2,5 kurar)
    shrink = Matrix.Scale(1.0 / UNIT, 4)
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            obj.data.transform(shrink)
        elif obj.parent is not None:
            obj.location = obj.location / UNIT
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("AIRBASE parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


main()
