"""Köprü (sabit yer hedefi "bridge", 2.0 YER-3) görünüm modelini kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/bridge_model.py -- assets/models/ground/bridge.glb

Ölçüler metredir; köprü x boyunca uzanır, kök (y = 0) kıyı yüksekliğidir (oyun kökü kıyıya koyar,
ground_target_view.gd › span_gap). Görsel boyut 40 → üç açıklık 3 x 16,4 m, ayaklar x = ±8,2, kenar ayakları ±25,6.
Gerçek karayolu köprülerindeki gibi:
- iki şeritli asfalt yol (kenar çizgileri, kesikli orta çizgi), iki yanda bordürlü kaldırım, alçak beton korkuluk
  duvarı üstünde çelik korkuluk, aydınlatma direkleri, açıklık uçlarında genleşme derzi;
- dış açıklıklar: öngerilmeli beton kirişler (dört I kiriş, uç ve ara diyaframlar) üstünde beton döşeme;
- orta açıklık: çelik Warren kafes (iki yan kafes: üst ve alt başlık, dikmeler, çaprazlar; üstte rüzgâr bağları,
  uçlarda portal çerçeve), döşeme enine kirişler üstünde;
- nehir ayakları: kazık başlığı üstünde iki yuvarlak kolon ve çekiç başlık; kenar ayakları: kıyıya gömülü beton
  duvar ve kanat duvarları, yaklaşım döşemesi.

Gruplar (oyunda hasar sırası, target_models.gd › BRIDGE_PARTS): SpanM (2), SpanW (3), SpanE (4); hepsi "sag"
(bir ucundan nehre iner). Ayaklar ve kenar ayakları sabittir.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402
from structure_kit import solid, box, cbox, prism_x, bar  # noqa: E402

from mathutils import Vector  # noqa: E402

SPANS = [("SpanW", -24.6, -8.2, False), ("SpanM", -8.2, 8.2, True), ("SpanE", 8.2, 24.6, False)]
ROAD = 1.25          # asfalt üstü (kıyıdan)
HALF_W = 4.3         # tabliye yarı genişliği
LANE_W = 3.25        # şerit (yol yarı genişliği = LANE_W)
TRUSS_H = 6.0
ABUT_X = 25.6

COLORS = {
    "concrete": (0.56, 0.55, 0.52, 1.0),
    "asphalt": (0.14, 0.14, 0.15, 1.0),
    "marking": (0.85, 0.85, 0.8, 1.0),
    "truss": (0.33, 0.38, 0.36, 1.0),
    "steel": (0.32, 0.34, 0.33, 1.0),
    "rail": (0.62, 0.63, 0.6, 1.0),
    "lamp": (0.85, 0.85, 0.8, 1.0),
    "dark": (0.06, 0.06, 0.06, 1.0),
}
model_kit.COLORS.update(COLORS)
model_kit.AO_DISTANCE = 2.5


def build_road(name, x0, x1, root):
    """Yol, kaldırım, korkuluk ve çizgiler (açıklık grubunun parçası)."""
    box(name + "Asphalt", (x0, ROAD - 0.1, -LANE_W), (x1, ROAD, LANE_W), "asphalt", root)
    for s in (-1, 1):
        z_in, z_out = s * LANE_W, s * HALF_W
        box("%sWalk%d" % (name, s + 1), (x0, ROAD - 0.1, min(z_in, z_out)), (x1, ROAD + 0.2, max(z_in, z_out)), "concrete", root)
        box("%sCurb%d" % (name, s + 1), (x0, ROAD + 0.2, min(z_in, z_in + s * 0.2)), (x1, ROAD + 0.25, max(z_in, z_in + s * 0.2)), "concrete", root)
        zp = s * (HALF_W - 0.15)
        box("%sParapet%d" % (name, s + 1), (x0, ROAD + 0.2, zp - 0.15), (x1, ROAD + 0.75, zp + 0.15), "concrete", root)
        n = max(1, int((x1 - x0) / 2.0))
        for i in range(n + 1):
            x = x0 + 0.1 + (x1 - x0 - 0.2) * i / n
            bar("%sPost%d_%d" % (name, s + 1, i), (x, ROAD + 0.75, zp), (x, ROAD + 1.15, zp), 0.035, "rail", root)
        for h in (0.95, 1.15):
            bar("%sRail%d_%d" % (name, s + 1, int(h * 100)), (x0 + 0.05, ROAD + h, zp), (x1 - 0.05, ROAD + h, zp), 0.035, "rail", root)
        box("%sEdgeLine%d" % (name, s + 1), (x0, ROAD, s * (LANE_W - 0.35) - 0.08), (x1, ROAD + 0.01, s * (LANE_W - 0.35) + 0.08), "marking", root)
    x = x0 + 1.0
    i = 0
    while x + 3.0 <= x1:   # kesikli orta çizgi (3 m çizgi, 5 m boşluk)
        box("%sCentre%d" % (name, i), (x, ROAD, -0.08), (x + 3.0, ROAD + 0.01, 0.08), "marking", root)
        x += 8.0
        i += 1
    for k, xe in enumerate((x0 + 0.06, x1 - 0.06)):   # genleşme derzi
        box("%sJoint%d" % (name, k), (xe - 0.05, ROAD, -LANE_W), (xe + 0.05, ROAD + 0.012, LANE_W), "steel", root)


def build_girder_span(name, x0, x1, root):
    deck_lo = ROAD - 0.35
    box(name + "Deck", (x0 + 0.03, deck_lo, -HALF_W), (x1 - 0.03, ROAD - 0.1, HALF_W), "concrete", root)
    for k, z in enumerate((-3.0, -1.0, 1.0, 3.0)):   # I kirişler: alt başlık, gövde, üst başlık
        box("%sGirderWeb%d" % (name, k), (x0 + 0.2, deck_lo - 1.0, z - 0.1), (x1 - 0.2, deck_lo, z + 0.1), "concrete", root)
        box("%sGirderFlange%d" % (name, k), (x0 + 0.2, deck_lo - 1.25, z - 0.35), (x1 - 0.2, deck_lo - 1.0, z + 0.35), "concrete", root)
    for k, x in enumerate((x0 + 0.4, (x0 + x1) / 2, x1 - 0.4)):   # diyaframlar
        box("%sDiaphragm%d" % (name, k), (x - 0.15, deck_lo - 0.9, -3.0), (x + 0.15, deck_lo, 3.0), "concrete", root)
    build_road(name, x0, x1, root)
    for k, (x, s) in enumerate((((x0 + x1) / 2 - 4.0, -1), ((x0 + x1) / 2 + 4.0, 1))):
        lamp_post("%sLamp%d" % (name, k), x, s, root)
    marker(name + "Axis", ((x0 + x1) / 2, ROAD, 0), root)


def lamp_post(name, x, s, root):
    foot = Vector((x, ROAD + 0.2, s * (HALF_W - 0.5)))
    tube(name + "Pole", [(foot, 0.08), (foot + Vector((0, 7.0, 0)), 0.05)], "steel", root, sides=8)
    bar(name + "Arm", foot + Vector((0, 7.0, 0)), foot + Vector((0, 7.2, -s * 1.4)), 0.04, "steel", root)
    cbox(name + "Head", foot + Vector((0, 7.15, -s * 1.55)), (0.6, 0.18, 0.3), "lamp", root)


def build_truss_span(name, x0, x1, root):
    deck_lo = ROAD - 0.35
    box(name + "Deck", (x0 + 0.03, deck_lo, -HALF_W), (x1 - 0.03, ROAD - 0.1, HALF_W), "concrete", root)
    zt = HALF_W + 0.35   # kafes düzlemi (kaldırımın dışında)
    bays = 6
    step = (x1 - x0) / bays
    y_lo, y_hi = deck_lo - 0.3, deck_lo - 0.3 + TRUSS_H
    for s in (-1, 1):
        z = s * zt
        bar("%sBottomChord%d" % (name, s + 1), (x0 + 0.1, y_lo, z), (x1 - 0.1, y_lo, z), 0.22, "truss", root)
        bar("%sTopChord%d" % (name, s + 1), (x0 + step, y_hi, z), (x1 - step, y_hi, z), 0.22, "truss", root)
        bar("%sEndPost%d_0" % (name, s + 1), (x0 + 0.1, y_lo, z), (x0 + step, y_hi, z), 0.22, "truss", root)
        bar("%sEndPost%d_1" % (name, s + 1), (x1 - 0.1, y_lo, z), (x1 - step, y_hi, z), 0.22, "truss", root)
        for i in range(1, bays):
            x = x0 + i * step
            bar("%sVertical%d_%d" % (name, s + 1, i), (x, y_lo, z), (x, y_hi, z), 0.12, "truss", root)
        for i in range(1, bays - 1):   # Warren çaprazları
            xa, xb = x0 + i * step, x0 + (i + 1) * step
            if i % 2:
                bar("%sDiagonal%d_%d" % (name, s + 1, i), (xa, y_hi, z), (xb, y_lo, z), 0.14, "truss", root)
            else:
                bar("%sDiagonal%d_%d" % (name, s + 1, i), (xa, y_lo, z), (xb, y_hi, z), 0.14, "truss", root)
        for i in range(0, bays + 1):   # perçinli düğüm levhaları
            x = x0 + 0.1 + (x1 - x0 - 0.2) * i / bays
            cbox("%sGusset%d_%d" % (name, s + 1, i), (x, y_lo, z), (0.7, 0.6, 0.08), "truss", root)
    for i in range(0, bays + 1):   # enine döşeme kirişleri (alt başlıklar arasında)
        x = x0 + 0.1 + (x1 - x0 - 0.2) * i / bays
        bar("%sFloorBeam%d" % (name, i), (x, y_lo, -zt), (x, y_lo, zt), 0.16, "truss", root)
    for i in range(1, bays):   # üst rüzgâr bağları ve çaprazlar
        x = x0 + i * step
        bar("%sStrut%d" % (name, i), (x, y_hi, -zt), (x, y_hi, zt), 0.1, "truss", root)
        if 1 <= i < bays - 1:
            bar("%sWind%d" % (name, i), (x, y_hi, -zt), (x + step, y_hi, zt), 0.06, "truss", root)
    for k, x in enumerate((x0 + step, x1 - step)):   # portal çerçeve (köşe dirsekleri)
        for s in (-1, 1):
            bar("%sKnee%d_%d" % (name, k, s + 1), (x, y_hi - 1.2, s * zt), (x, y_hi, s * (zt - 1.2)), 0.08, "truss", root)
    build_road(name, x0, x1, root)
    marker(name + "Axis", ((x0 + x1) / 2, ROAD, 0), root)


def build_piers(root):
    for k, x in enumerate((-8.2, 8.2)):
        cap_lo = ROAD - 0.35 - 1.25 - 0.9
        box("PierCap%d" % k, (x - 0.9, cap_lo, -HALF_W - 0.6), (x + 0.9, cap_lo + 0.9, HALF_W + 0.6), "concrete", root)
        for side in (-1, 1):   # kafes açıklığının mesnet kaideleri (alt başlık daha yüksekte)
            cbox("PierPedestal%d_%d" % (k, side + 1), (x - math.copysign(0.45, x), cap_lo + 1.4, side * (HALF_W + 0.35)), (0.6, 1.0, 0.6), "concrete", root)
        solid("PierHammer%d" % k, [(x + dx, cap_lo, z) for dx in (-0.8, 0.8) for z in (-2.2, 2.2)]
              + [(x + dx, cap_lo - 1.2, z) for dx in (-0.7, 0.7) for z in (-1.6, 1.6)], "concrete", root)
        for s in (-1, 1):
            cylinder("PierColumn%d_%d" % (k, s + 1), (x, -18.0, s * 1.6), (x, cap_lo - 1.1, s * 1.6), 0.75, "concrete", root, sides=20)
        box("PierFooting%d" % k, (x - 1.6, -19.0, -3.2), (x + 1.6, -17.6, 3.2), "concrete", root)
        for s in (-1, 1):   # mesnetler
            for z in (-3.0, -1.0, 1.0, 3.0):
                cbox("PierBearing%d_%d_%d" % (k, s + 1, int(z)), (x + s * 0.45, cap_lo + 0.95, z), (0.4, 0.1, 0.4), "dark", root)


def build_abutments(root):
    for k, s in enumerate((-1, 1)):
        xf = s * 24.6
        xb = s * (ABUT_X + 1.0)
        x_lo, x_hi = min(xf, xb), max(xf, xb)
        box("AbutWall%d" % k, (x_lo, -12.0, -HALF_W - 0.3), (x_hi, ROAD - 0.1, HALF_W + 0.3), "concrete", root)
        box("AbutSeat%d" % k, (min(xf, xf - s * 0.6), ROAD - 2.0, -HALF_W), (max(xf, xf - s * 0.6), ROAD - 1.6, HALF_W), "concrete", root)
        for side in (-1, 1):   # kanat duvarları (kıyıya doğru açılır, alçalır)
            z = side * (HALF_W + 0.3)
            solid("AbutWing%d_%d" % (k, side + 1), [(xb, -12.0, z), (xb, ROAD + 0.75, z), (xb, -12.0, z + side * 0.4), (xb, ROAD + 0.75, z + side * 0.4),
                                                    (xb + s * 6.0, -12.0, z + side * 2.4), (xb + s * 6.0, -1.0, z + side * 2.4),
                                                    (xb + s * 6.0, -12.0, z + side * 2.8), (xb + s * 6.0, -1.0, z + side * 2.8)], "concrete", root)
        # Yaklaşım: kenar ayağın üstünde ve arkasında yol, kaldırım, korkuluk (sabit)
        x0, x1 = (x_lo, x_hi + 6.0) if s > 0 else (x_lo - 6.0, x_hi)
        box("ApproachSlab%d" % k, (x0, ROAD - 0.6, -HALF_W), (x1, ROAD - 0.1, HALF_W), "concrete", root)
        build_road("Approach%d" % k, x0, x1, root)


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    root = empty("Bridge")
    marker("BridgeOrigin", (0, 0, 0), root)
    for name, x0, x1, truss in SPANS:
        (build_truss_span if truss else build_girder_span)(name, x0, x1, root)
    build_piers(root)
    build_abutments(root)
    bake_ao()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("BRIDGE parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


main()
