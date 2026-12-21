"""Patriot PAC-3 bataryasının birimlerini kurar, .glb olarak kaydeder.

Çalıştırma: blender -b --factory-startup -P tools/blender/patriot_model.py -- assets/models/ground/patriot.glb

Kaynak: kullanıcının topladığı görüntüler ve notlar (Desktop/SavunmaSistemleri/PATRIOT PAC-3). Batarya birkaç birimden
oluşur; hepsi kamyon ya da römorktadır:
- Fırlatma istasyonu (M901): iki dingilli yarı römork, önde jeneratör kutusu, döner tabla, 38° kalkık 2x2 kanister
  paketi (karışık yük: solda iki tekli PAC-2 kutusu, sağda dörder füzeli iki PAC-3 kutusu), dört dengeleme ayağı.
- Radar seti (AN/MPQ-65): yarı römorkta cihaz kabini ve geriye yatık faz dizili anten (büyük yuvarlak ana dizi,
  altında küçük yardımcı diziler). Oyunda anten ve iki rampa uçağı gördüklerinde yatayda ona döner, temas kesildiğinde son yönlerini korur.
- Angajman kontrol istasyonu (ECS): üç dingilli kamyonda kapalı kabin, klima kutuları, kamçı antenler.
- Güç ünitesi (EPP): üç dingilli kamyonda iki jeneratör ve yakıt tankı.
- Anten direği grubu (AMG): üç dingilli kamyonda dikilmiş iki teleskopik direk, tepelerinde davul antenler.
Yalnızca ölçü ve biçim; oyuna resim, yazı ya da logo eklenmez.

Birim metre, Godot koordinatı (araç önü −z, y yukarı). Model atış düzenindedir, açılıp kapanmaz.

Fırlatıcı ("Patriot", x 0): "Pack*" (kanister paketi, "PackAxis"), gövde "Hull*". Kanister ağızları +z'ye bakar
(römorkun arkasına doğru atar). Radar ("PatriotRadar", x 8): "Antenna*" ("AntennaHinge"), gövde "Hull*".
ECS ("PatriotEcs", x 16) ve güç ("PatriotPower", x 24): gövde "Hull*". Direk ("PatriotMast", x 32): "Mast*"
("MastAxis"), gövde "Hull*".
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402
import korkut_model as kk  # noqa: E402
import siper_model as sm  # noqa: E402  (kamyon, kabin, ayak, merdiven yardımcıları)
import thaad_model as th  # noqa: E402  (römork)

import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

model_kit.COLORS.update({
    "paint": (0.24, 0.28, 0.17, 1.0),      # NATO yeşili
    "canister": (0.72, 0.63, 0.44, 1.0),   # PAC-3 kutuları (bej)
    "aperture": (0.74, 0.72, 0.64, 1.0),   # anten dizileri (açık bej)
    "dark": (0.06, 0.06, 0.06, 1.0),
    "metal": (0.32, 0.32, 0.30, 1.0),
    "rubber": (0.03, 0.03, 0.03, 1.0),
    "glass": (0.02, 0.05, 0.08, 1.0),
    "grille": (0.10, 0.10, 0.09, 1.0),
    "seam": (0.13, 0.15, 0.10, 1.0),
})

P = kk.P
box = kk.box
solid = kk.solid
xbox = sm.xbox

# Yarı römork (fırlatıcı ve radar)
TR_Y = 1.30
TR_Z = (-4.80, 5.00)
TR_AXLES = (3.10, 4.30)
TR_WHEEL_R = 0.52
JACKS = (("FL", -1, -2.30), ("FR", 1, -2.30), ("RL", -1, 2.00), ("RR", 1, 2.00))

# Fırlatıcı paketi
ELEV = math.radians(38.0)
PIVOT = Vector((0.0, 2.05, -1.55))   # paketin alt ön menteşesi (kalkık uç +z'de)
PACK_LEN = 6.10
CAN_W, CAN_H = 1.06, 0.98
CAN_X = (-0.56, 0.56)
CAN_N = (0.60, 1.66)

# Kamyon (ECS, güç, direk)
WHEEL_R = 0.58
TRACK = 1.02
AXLES = (-2.95, 1.55, 2.90)
CAB_FRONT = -4.55
BED_Y = 1.45
BED_Z = (-2.35, 4.10)

LAUNCHER_X, RADAR_X, ECS_X, POWER_X, MAST_X = 0.0, 8.0, 16.0, 24.0, 32.0


def W(u, x, n):
    """Paket uzayı: u paket boyunca (ağızlara doğru, +z ve yukarı), x yana, n kalınlık; kök menteşe."""
    U = Vector((0.0, math.sin(ELEV), math.cos(ELEV)))
    N = Vector((0.0, math.cos(ELEV), -math.sin(ELEV)))
    return P(*(PIVOT + Vector((x, 0, 0)) + U * u + N * n))


def ppart(name, xs, us, ns, mat, parent):
    return solid(name, [W(u, x, n) for x in xs for u in us for n in ns], mat, parent)


# --- Fırlatma istasyonu ---------------------------------------------------------------------------

def build_pack(parent):
    marker("PackAxis", P(0, PIVOT.y, 0.20), parent)
    # Taşıyıcı çerçeve: iki boyuna kiriş, enine kirişler, arka dayama
    for side in (-1, 1):
        ppart("PackBeam%d" % side, (side * 0.80 - 0.09, side * 0.80 + 0.09), (-0.10, PACK_LEN - 0.30), (-0.05, 0.11), "paint", parent)
    for k in range(4):
        u = 0.35 + k * 1.70
        ppart("PackCross%d" % k, (-1.18, 1.18), (u - 0.08, u + 0.08), (-0.02, 0.10), "paint", parent)
    ppart("PackStop", (-1.18, 1.18), (-0.16, 0.0), (-0.05, CAN_N[1] + CAN_H / 2), "paint", parent)
    for i, cx in enumerate(CAN_X):
        quad = cx > 0                      # sağ sütun: dörder füzeli PAC-3 kutusu
        mat = "canister" if quad else "paint"
        for j, cn in enumerate(CAN_N):
            tag = "%d%d" % (i, j)
            x0, x1 = cx - CAN_W / 2, cx + CAN_W / 2
            n0, n1 = cn - CAN_H / 2, cn + CAN_H / 2
            ppart("PackCan" + tag, (x0, x1), (0.0, PACK_LEN), (n0, n1), mat, parent)
            # Kuşaklar ve uç çerçeveleri (kutunun dışında ince çıkıntı)
            for k, u in enumerate((0.05, 1.55, 3.05, 4.55, PACK_LEN - 0.12)):
                ppart("PackRib%s%d" % (tag, k), (x0 - 0.025, x1 + 0.025), (u, u + 0.09), (n0 - 0.025, n1 + 0.025), "seam" if k in (0, 4) else "paint", parent)
            # Ağız: PAC-3'te dört kare kapak, PAC-2'de tek yuvarlak kapak
            if quad:
                for a, dx in enumerate((-0.25, 0.25)):
                    for b, dn in enumerate((-0.23, 0.23)):
                        ppart("PackLid%s%d%d" % (tag, a, b), (cx + dx - 0.20, cx + dx + 0.20), (PACK_LEN, PACK_LEN + 0.04),
                              (cn + dn - 0.18, cn + dn + 0.18), "seam", parent)
                        cylinder("PackTube%s%d%d" % (tag, a, b), W(PACK_LEN + 0.04, cx + dx, cn + dn), W(PACK_LEN + 0.07, cx + dx, cn + dn),
                                 0.14, "dark", parent, sides=12)
            else:
                cylinder("PackCap" + tag, W(PACK_LEN, cx, cn), W(PACK_LEN + 0.05, cx, cn), 0.40, "seam", parent, sides=20)
            # Dip: bağlantı kutusu
            ppart("PackPlug" + tag, (cx - 0.22, cx + 0.22), (-0.08, 0.0), (cn - 0.20, cn + 0.20), "dark", parent)
    # Yükseliş destekleri: tabladan paketin altına (paketle birlikte devrilir)
    for side in (-1, 1):
        base = P(side * 0.80, TR_Y + 0.55, 1.60)
        cylinder("PackStrut%d" % side, base, W(3.55, side * 0.80, -0.03), 0.09, "metal", parent, sides=10)
        cylinder("PackStrutSleeve%d" % side, base, base.lerp(W(3.55, side * 0.80, -0.03), 0.55), 0.13, "paint", parent, sides=10)


def launcher_vehicle():
    kk.OFFSET = Vector((LAUNCHER_X, 0, 0))
    root = empty("Patriot")
    marker("PatriotOrigin", P(0, 0, 0.0), root)
    th.build_trailer(root, TR_Z[0], TR_Z[1], TR_Y, TR_AXLES, TR_WHEEL_R)
    # Önde jeneratör ve elektronik kutusu, yanında kablo makarası
    box("HullGenerator", P(-1.15, TR_Y, -4.65), P(1.15, 2.75, -3.10), "paint", root)
    for k in range(6):
        y = 1.75 + k * 0.14
        for side in (-1, 1):
            xbox("HullGenLouver%d%d" % (k, side), side, 1.15, 1.17, y, y + 0.06, -4.45, -3.35, "grille", root)
    cylinder("HullGenExhaust", P(0.75, 2.75, -3.60), P(0.75, 3.15, -3.60), 0.07, "dark", root, sides=10)
    box("HullElectronics", P(-1.10, TR_Y, -2.95), P(-0.20, 2.30, -2.05), "paint", root)
    cylinder("HullCableReel", P(0.25, 1.85, -2.50), P(1.05, 1.85, -2.50), 0.42, "dark", root, sides=16)
    # Döner tabla ve menteşe kulakları
    cylinder("HullTurntable", P(0, TR_Y, 0.20), P(0, TR_Y + 0.30, 0.20), 1.15, "dark", root, sides=24)
    cylinder("HullBearing", P(0, TR_Y + 0.16, 0.20), P(0, TR_Y + 0.25, 0.20), 1.22, "metal", root, sides=32)
    box("PackCradle", P(-1.05, TR_Y + 0.30, -1.85), P(1.05, TR_Y + 0.55, 2.10), "paint", root)
    for side in (-1, 1):
        solid("HullHinge%d" % side, [P(side * 0.80 + dx, y, z) for dx in (-0.14, 0.14)
                                     for y, z in ((TR_Y + 0.55, -2.00), (TR_Y + 0.55, -1.10), (PIVOT.y + 0.10, -1.70), (PIVOT.y + 0.10, -1.40))],
              "paint", root)
        # Geniş açılan dengeleme kolları
        for tag, z in (("F", -2.30), ("R", 2.00)):
            xbox("HullOutrigger%s%d" % (tag, side), side, 1.20, 1.62, TR_Y - 0.32, TR_Y - 0.14, z - 0.10, z + 0.10, "paint", root)
    build_pack(root)
    sm.build_jacks(root, JACKS, 1.62)
    kk.OFFSET = Vector()


# --- AN/MPQ-65 radar seti -------------------------------------------------------------------------

def build_antenna(parent):
    hinge = P(0.0, TR_Y + 0.75, -3.55)
    marker("AntennaHinge", hinge, parent)
    tilt = math.radians(22.0)          # üstü geriye yatık
    up = Vector((0.0, math.cos(tilt), math.sin(tilt)))
    back = Vector((0.0, -math.sin(tilt), math.cos(tilt)))
    w, h, t = 2.70, 3.10, 0.50

    def A(x, v, n):
        return hinge + Vector((x, 0, 0)) + up * v + back * n

    def apart(name, xs, vs, ns, mat):
        return solid(name, [A(x, v, n) for x in xs for v in vs for n in ns], mat, parent)

    apart("AntennaBody", (-w / 2, w / 2), (0.0, h), (0.0, t), "paint")
    apart("AntennaRim", (-w / 2 - 0.06, w / 2 + 0.06), (-0.04, h + 0.06), (0.06, 0.20), "paint")
    apart("AntennaBack", (-w / 2 + 0.30, w / 2 - 0.30), (0.25, h - 0.35), (t, t + 0.45), "paint")
    for k in range(4):                   # arkada soğutma kanatları
        v = 0.55 + k * 0.60
        apart("AntennaFin%d" % k, (-w / 2 + 0.40, w / 2 - 0.40), (v, v + 0.08), (t + 0.45, t + 0.55), "grille")
    # Panelin çevresindeki metal kenar profilleri ve arka dikmeler
    for side in (-1, 1):
        x = side * 1.33
        apart("AntennaRail%d" % side, (x - 0.05, x + 0.05), (0, h), (-0.055, t + 0.04), "metal")
        x = side * 0.99
        apart("AntennaSpine%d" % side, (x - 0.06, x + 0.06), (0.1, h - 0.1), (t, t + 0.53), "seam")
    # Ana dizi (büyük yuvarlak), altında beş küçük dizi, üstte iki dikdörtgen yan lob dizisi
    centre = A(0.0, 1.85, 0.0)
    cylinder("AntennaMain", centre, centre - back * 0.06, 1.18, "aperture", parent, sides=36)
    cylinder("AntennaMainRing", centre, centre - back * 0.03, 1.24, "seam", parent, sides=36)
    for k, x in enumerate((-1.05, -0.55, 0.0, 0.55, 1.05)):
        c = A(x, 0.36, 0.0)
        cylinder("AntennaSmall%d" % k, c, c - back * 0.05, 0.20 if k != 2 else 0.26, "aperture", parent, sides=14)
    for side in (-1, 1):
        apart("AntennaSide%d" % side, (side * 1.22 - 0.10, side * 1.22 + 0.10), (0.95, 1.55), (-0.05, 0.0), "aperture")
        apart("AntennaIff%d" % side, (side * 0.95 - 0.22, side * 0.95 + 0.22), (2.80, 3.00), (-0.05, 0.0), "aperture")
    # Geriye dayanan iki destek kolu (antenle birlikte devrilir)
    for side in (-1, 1):
        cylinder("AntennaBrace%d" % side, A(side * 1.05, 2.30, t + 0.20), P(side * 0.70, TR_Y + 0.88, -2.92), 0.07, "metal", parent, sides=8)


def radar_vehicle():
    kk.OFFSET = Vector((RADAR_X, 0, 0))
    root = empty("PatriotRadar")
    marker("PatriotRadarOrigin", P(0, 0, 0.0), root)
    th.build_trailer(root, TR_Z[0], TR_Z[1], TR_Y, TR_AXLES, TR_WHEEL_R, front_legs=False)
    box("HullPedestal", P(-1.30, TR_Y, -4.30), P(1.30, TR_Y + 0.75, -1.20), "paint", root)
    cylinder("HullRadarBearing", P(0, TR_Y + 0.65, -3.55), P(0, TR_Y + 0.78, -3.55), 1.12, "dark", root, sides=32)
    cylinder("AntennaBase", P(0, TR_Y + 0.78, -3.55), P(0, TR_Y + 0.88, -3.55), 1.04, "metal", root, sides=32)
    # Cihaz kabini: kapı, soğutma panjurları, tepe kutuları, merdiven
    box("HullShelter", P(-1.22, TR_Y, -1.00), P(1.22, 3.70, 4.80), "paint", root)
    for side in (-1, 1):
        for k in range(7):
            y = 2.20 + k * 0.15
            xbox("HullLouver%d%d" % (side, k), side, 1.22, 1.24, y, y + 0.06, 2.90, 4.50, "grille", root)
        for k, z in enumerate((0.20, 1.50)):
            xbox("HullDoor%d%d" % (side, k), side, 1.22, 1.235, TR_Y + 0.15, 3.45, z, z + 0.95, "seam", root)
    box("HullRoofUnit", P(-0.90, 3.70, 2.40), P(0.90, 4.05, 4.40), "paint", root)
    box("HullRoofHatch", P(-0.50, 3.70, 0.10), P(0.50, 3.80, 1.30), "paint", root)
    sm.ladder("HullShelterLadder", P(1.32, 0.20, 4.20), P(1.32, 3.65, 4.20), 0.40, 8, root)
    build_antenna(root)
    sm.build_jacks(root, (("FL", -1, -4.00), ("FR", 1, -4.00), ("RL", -1, 2.00), ("RR", 1, 2.00)), 1.45, "Leg")
    kk.OFFSET = Vector()


# --- Kamyonlar (ECS, güç ünitesi, anten direği) ----------------------------------------------------

def build_truck(parent):
    sm.build_running_gear(parent, AXLES, WHEEL_R, TRACK, (-4.25, 4.20))
    sm.build_cab(parent, CAB_FRONT, AXLES[0] + 0.15)
    box("HullBed", P(-1.25, BED_Y - 0.14, BED_Z[0]), P(1.25, BED_Y, BED_Z[1]), "paint", parent)
    for side, tag in ((-1, "L"), (1, "R")):
        xbox("HullBedEdge" + tag, side, 1.18, 1.27, BED_Y - 0.25, BED_Y + 0.04, BED_Z[0], BED_Z[1], "paint", parent)
        cylinder("HullFuel" + tag, P(side * 0.95, 1.02, -1.55), P(side * 0.95, 1.02, -0.60), 0.30, "paint", parent, sides=14)
        box("HullRearLamp" + tag, P(side * 1.05 - 0.12, 1.00, BED_Z[1]), P(side * 1.05 + 0.12, 1.10, BED_Z[1] + 0.03), "glass", parent)
    cylinder("HullExhaust", P(1.05, 1.60, -2.50), P(1.05, 3.45, -2.50), 0.08, "dark", parent, sides=10)
    box("HullSpare", P(-0.55, BED_Y, -2.30), P(0.55, BED_Y + 1.15, -1.95), "rubber", parent)


def ecs_vehicle():
    kk.OFFSET = Vector((ECS_X, 0, 0))
    root = empty("PatriotEcs")
    marker("PatriotEcsOrigin", P(0, 0, 0.0), root)
    build_truck(root)
    z0, z1, top = -1.75, 3.95, 3.75
    box("HullShelter", P(-1.22, BED_Y, z0), P(1.22, top, z1), "paint", root)
    box("HullShelterSkid", P(-1.25, BED_Y, z0 - 0.03), P(1.25, BED_Y + 0.14, z1 + 0.03), "dark", root)
    # Arka kapı ve basamak, yan kapı, köşe kuşakları
    box("HullRearDoor", P(-0.45, BED_Y + 0.20, z1), P(0.45, top - 0.25, z1 + 0.02), "seam", root)
    box("HullRearStep", P(-0.60, 0.75, z1 + 0.05), P(0.60, 0.82, z1 + 0.55), "dark", root)
    sm.ladder("HullRearLadder", P(0, 0.80, z1 + 0.30), P(0, BED_Y + 0.15, z1 + 0.06), 0.80, 3, root)
    for side in (-1, 1):
        xbox("HullSideDoor%d" % side, side, 1.22, 1.235, BED_Y + 0.20, top - 0.30, 2.20, 3.10, "seam", root)
        for k, z in enumerate((z0 + 0.02, z1 - 0.08)):
            xbox("HullCorner%d%d" % (side, k), side, 1.20, 1.25, BED_Y, top, z, z + 0.06, "paint", root)
        # Klima kutuları (ön duvarın iki yanında) ve panjurları
        xbox("HullAircon%d" % side, side, 0.15, 1.10, 2.35, 3.40, z0 - 0.50, z0, "paint", root)
        for k in range(5):
            y = 2.50 + k * 0.16
            xbox("HullAirconLouver%d%d" % (side, k), side, 0.25, 1.00, y, y + 0.07, z0 - 0.52, z0 - 0.50, "grille", root)
        # Kamçı antenler ve kablo giriş panosu
        cylinder("HullWhipBase%d" % side, P(side * 1.05, top, z1 - 0.35), P(side * 1.05, top + 0.30, z1 - 0.35), 0.06, "dark", root, sides=8)
        cylinder("HullWhip%d" % side, P(side * 1.05, top + 0.30, z1 - 0.35), P(side * 1.05, top + 3.40, z1 - 0.35), 0.018, "dark", root, sides=6)
    xbox("HullCablePanel", -1, 1.22, 1.26, BED_Y + 0.25, BED_Y + 1.05, -1.40, -0.20, "dark", root)
    box("HullRoofVent", P(-0.35, top, 0.60), P(0.35, top + 0.18, 1.30), "paint", root)
    kk.OFFSET = Vector()


def power_vehicle():
    kk.OFFSET = Vector((POWER_X, 0, 0))
    root = empty("PatriotPower")
    marker("PatriotPowerOrigin", P(0, 0, 0.0), root)
    build_truck(root)
    # İki jeneratör (150 kW sınıfı) arka arkaya, aralarında dağıtım panosu
    for k, (z0, z1) in enumerate(((-1.70, 0.55), (1.45, 3.70))):
        box("HullGen%d" % k, P(-1.12, BED_Y, z0), P(1.12, 3.05, z1), "paint", root)
        box("HullGenSkid%d" % k, P(-1.18, BED_Y, z0 - 0.04), P(1.18, BED_Y + 0.12, z1 + 0.04), "dark", root)
        for side in (-1, 1):
            for j in range(7):
                y = 1.95 + j * 0.14
                xbox("HullGenLouver%d%d%d" % (k, side, j), side, 1.12, 1.14, y, y + 0.06, z0 + 0.20, z0 + 1.25, "grille", root)
            xbox("HullGenDoor%d%d" % (k, side), side, 1.12, 1.135, BED_Y + 0.25, 2.90, z1 - 0.75, z1 - 0.15, "seam", root)
        cylinder("HullGenExhaust%d" % k, P(0.70, 3.05, z0 + 0.45), P(0.70, 3.55, z0 + 0.45), 0.09, "dark", root, sides=10)
        cylinder("HullGenCap%d" % k, P(-0.55, 3.05, z1 - 0.55), P(-0.55, 3.13, z1 - 0.55), 0.22, "dark", root, sides=12)
    box("HullPowerPanel", P(-0.95, BED_Y, 0.62), P(0.95, 2.55, 1.38), "paint", root)
    box("HullPowerPanelFace", P(-0.80, 1.75, 0.60), P(0.80, 2.40, 0.62), "dark", root)
    cylinder("HullPowerCable", P(0.40, BED_Y + 0.35, 1.00), P(1.20, BED_Y + 0.35, 1.00), 0.30, "dark", root, sides=14)
    kk.OFFSET = Vector()


def mast_vehicle():
    kk.OFFSET = Vector((MAST_X, 0, 0))
    root = empty("PatriotMast")
    marker("PatriotMastOrigin", P(0, 0, 0.0), root)
    build_truck(root)
    # Alçak cihaz kutusu ve direk yatakları
    box("HullMastBase", P(-1.20, BED_Y, -1.70), P(1.20, 2.35, 3.90), "paint", root)
    for side in (-1, 1):
        xbox("HullMastLocker%d" % side, side, 1.20, 1.215, BED_Y + 0.15, 2.20, -0.90, 0.10, "seam", root)
    axis = P(0.0, 2.35, 1.10)
    marker("MastAxis", axis, root)
    # İki teleskopik direk (üç kademe), tepede davul anten ve yönlü besleme; aralarında bağlantı kirişi
    for k, x in enumerate((-0.70, 0.70)):
        y = 2.35
        for stage, (length, radius) in enumerate(((4.2, 0.17), (4.0, 0.13), (3.8, 0.09))):
            cylinder("MastStage%d%d" % (k, stage), P(x, y, 1.10), P(x, y + length, 1.10), radius, "paint", root, sides=12)
            cylinder("MastCollar%d%d" % (k, stage), P(x, y + length - 0.10, 1.10), P(x, y + length + 0.06, 1.10), radius + 0.04, "dark", root, sides=12)
            y += length
        cylinder("MastDrum%d" % k, P(x, y + 0.55, 0.70), P(x, y + 0.55, 1.50), 0.55, "aperture", root, sides=20)
        cylinder("MastDrumBack%d" % k, P(x, y + 0.55, 1.50), P(x, y + 0.55, 1.62), 0.42, "paint", root, sides=20)
        cylinder("MastNeck%d" % k, P(x, y, 1.10), P(x, y + 0.55, 1.10), 0.06, "dark", root, sides=8)
    box("MastTie", P(-0.70, 2.35 + 4.2 - 0.04, 1.05), P(0.70, 2.35 + 4.2 + 0.04, 1.15), "dark", root)
    sm.build_jacks(root, (("FL", -1, -1.90), ("FR", 1, -1.90), ("RL", -1, 3.80), ("RR", 1, 3.80)), 1.45, "Leg")
    kk.OFFSET = Vector()


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    launcher_vehicle()
    radar_vehicle()
    ecs_vehicle()
    power_vehicle()
    mast_vehicle()
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("PATRIOT parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


if __name__ == "__main__":
    main()
