"""Yer hedeflerinin çevresindeki askeri (2.0 YER-5) kurar ve .glb olarak kaydeder.

Kullanım (proje kökünden):
    blender -b --factory-startup -P tools/blender/soldier_model.py -- assets/models/ground/soldier.glb

Ölçüler metredir, koordinatlar Godot düzenindedir: asker -z'ye bakar, ayak tabanı y = 0, boy ~1,8 m. Oyun
(scripts/view3d/soldier_group.gd) iki ağ kullanır: gövde ("Body*": bacaklar hariç her şey) ve tek bacak ("Leg*",
kalça eklemi "LegHip" işaretçisinde; iki yana aynı ağ konur, yürürken kalçadan sallanır).

Gerçek bir piyade eri gibi (genel, işaretsiz): kamuflaj üniformalı gövde ve kollar, taktik yelek (şarjör, telsiz ve
yan cepler), kask (kenar, gece görüş bağlantısı, kılıf bandı), kemer, sırt çantası ve üstünde rulo, eldivenler;
tüfek alçak hazır tutuşta, namlu öne ve aşağı (dipçik, gövde, şarjör, el kundağı, namlu, nişangâh). Bacak: uyluk,
dizlik, baldır, bağcıklı bot.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model_kit import *  # noqa: E402,F401,F403
import model_kit  # noqa: E402
from structure_kit import solid, cbox  # noqa: E402

from mathutils import Vector  # noqa: E402

COLORS = {
    "uniform": (0.34, 0.37, 0.25, 1.0),
    "gear": (0.22, 0.24, 0.17, 1.0),
    "skin": (0.66, 0.5, 0.38, 1.0),
    "dark": (0.06, 0.06, 0.06, 1.0),
    "boot": (0.18, 0.14, 0.1, 1.0),
}
model_kit.COLORS.update(COLORS)
model_kit.AO_DISTANCE = 0.12
model_kit.AO_SAMPLES = 32

HIP = 0.86


def ring_loft(name, rows, mat, root, n=14):
    """y boyunca elips kesitler: rows (y, yarı genişlik, yarı derinlik, z kayması)."""
    rings = []
    for y, hw, hd, dz in rows:
        rings.append([Vector((math.cos(2 * math.pi * k / n) * hw, y, dz + math.sin(2 * math.pi * k / n) * hd)) for k in range(n)])
    return loft(name, rings, mat, root, sharp_deg=70.0)


def limb(name, pts, mat, root, sides=8):
    tube(name, [(Vector(p), r) for p, r in pts], mat, root, sides=sides)


def build_body(root):
    # Kalça ve kemer, gövde, boyun, baş
    ring_loft("BodyPelvis", [(HIP - 0.05, 0.15, 0.1, 0.0), (HIP + 0.06, 0.17, 0.11, 0.0), (HIP + 0.14, 0.165, 0.105, 0.0)], "uniform", root)
    ring_loft("BodyBelt", [(HIP + 0.09, 0.178, 0.118, 0.0), (HIP + 0.15, 0.175, 0.115, 0.0)], "gear", root)
    ring_loft("BodyTorso", [(HIP + 0.12, 0.16, 0.1, 0.0), (1.2, 0.17, 0.11, 0.0), (1.38, 0.19, 0.11, 0.0), (1.45, 0.15, 0.09, 0.0),
                            (1.48, 0.06, 0.05, 0.0)], "uniform", root)
    ring_loft("BodyVest", [(1.0, 0.18, 0.125, 0.0), (1.2, 0.185, 0.13, 0.0), (1.38, 0.19, 0.125, 0.0), (1.42, 0.15, 0.1, 0.0)], "gear", root)
    for k, x in enumerate((-0.1, 0.0, 0.1)):   # şarjör cepleri
        cbox("BodyPouch%d" % k, (x, 1.1, -0.15), (0.085, 0.15, 0.06), "gear", root)
    cbox("BodyRadio", (-0.12, 1.3, -0.14), (0.07, 0.12, 0.05), "gear", root)
    for sgn in (-1, 1):
        cbox("BodySidePouch%d" % (sgn + 1), (sgn * 0.19, 1.05, 0.0), (0.06, 0.13, 0.12), "gear", root)
    cylinder("BodyNeck", (0, 1.46, 0.0), (0, 1.55, 0.0), 0.055, "skin", root, sides=8)
    sphere("BodyHead", (0, 1.63, -0.01), 0.1, "skin", root, scale=(0.95, 1.1, 1.15), stacks=8, sides=12)
    # Kask: başın üstünde basık yarım küre, kenar, kılıf bandı, gece görüş bağlantısı
    rows = []
    for i in range(6):
        a = math.pi / 2 * i / 5
        rows.append((1.6 + 0.16 * math.sin(a), 0.145 * math.cos(a) + 0.001, 0.16 * math.cos(a) + 0.001, 0.005))
    ring_loft("BodyHelmet", [(1.585, 0.15, 0.165, 0.005)] + rows, "gear", root)
    ring_loft("BodyHelmetBand", [(1.64, 0.149, 0.164, 0.005), (1.67, 0.144, 0.159, 0.005)], "dark", root)
    cbox("BodyNvgMount", (0, 1.68, -0.165), (0.06, 0.06, 0.03), "dark", root)
    # Sırt çantası ve rulo
    cbox("BodyPack", (0, 1.2, 0.2), (0.3, 0.38, 0.15), "gear", root)
    cbox("BodyPackLid", (0, 1.38, 0.19), (0.28, 0.06, 0.17), "gear", root)
    cylinder("BodyBedroll", (-0.17, 1.44, 0.2), (0.17, 1.44, 0.2), 0.065, "uniform", root, sides=10)
    # Tüfek: alçak hazır tutuş (dipçik sağ omza yakın, namlu öne-aşağı)
    butt = Vector((0.12, 1.22, -0.12))
    muzzle = Vector((-0.06, 1.0, -0.86))
    axis = (muzzle - butt).normalized()
    side = axis.cross(Vector((0, 1, 0))).normalized()
    up = side.cross(axis).normalized()

    def at(t, u=0.0):
        return butt + axis * t + up * u

    tube("BodyRifleStock", [(at(0.0), 0.035), (at(0.22), 0.03)], "dark", root, sides=6)
    tube("BodyRifleReceiver", [(at(0.2, 0.01), 0.032), (at(0.46, 0.01), 0.032)], "dark", root, sides=6)
    tube("BodyRifleMag", [(at(0.36, -0.02), 0.022), (at(0.4, -0.17) - axis * 0.03, 0.02)], "dark", root, sides=6)
    tube("BodyRifleGuard", [(at(0.46, 0.005), 0.03), (at(0.66, 0.005), 0.028)], "gear", root, sides=6)
    tube("BodyRifleBarrel", [(at(0.66), 0.012), (at(0.79), 0.012)], "dark", root, sides=6)
    tube("BodyRifleSight", [(at(0.3, 0.05), 0.015), (at(0.38, 0.05), 0.015)], "dark", root, sides=6)
    # Kollar: omuz, dirsek, el (eldiven); sağ el kabzada, sol el el kundağında
    right_hand = at(0.33, -0.05)
    left_hand = at(0.56, -0.03)
    for sgn, hand in ((1, right_hand), (-1, left_hand)):
        shoulder = Vector((sgn * 0.21, 1.4, 0.0))
        elbow = Vector((sgn * 0.22, 1.16, -0.06)) if sgn > 0 else Vector((-0.2, 1.17, -0.18))
        limb("BodyUpperArm%d" % (sgn + 1), [(shoulder, 0.055), (elbow, 0.047)], "uniform", root)
        limb("BodyForearm%d" % (sgn + 1), [(elbow, 0.047), (hand, 0.04)], "uniform", root)
        sphere("BodyHand%d" % (sgn + 1), hand, 0.042, "gear", root, stacks=6, sides=8)
        sphere("BodyShoulder%d" % (sgn + 1), shoulder, 0.06, "uniform", root, stacks=6, sides=10)


def build_leg(root):
    """Tek bacak: kalça (0, HIP, 0) çevresinde; uyluk, dizlik, baldır, bot."""
    hip = Vector((0, HIP, 0))
    knee = Vector((0, HIP - 0.43, -0.02))
    ankle = Vector((0, 0.1, 0.0))
    limb("LegThigh", [(hip, 0.08), (hip.lerp(knee, 0.5), 0.072), (knee, 0.058)], "uniform", root)
    limb("LegShin", [(knee, 0.058), (knee.lerp(ankle, 0.4), 0.056), (ankle, 0.045)], "uniform", root)
    cbox("LegKneePad", knee + Vector((0, 0.0, -0.055)), (0.1, 0.12, 0.04), "gear", root)
    cbox("LegCargo", hip.lerp(knee, 0.55) + Vector((0.07, 0, 0)), (0.035, 0.14, 0.12), "uniform", root)
    solid("LegBoot", [(x, y, z) for x in (-0.055, 0.055) for y, z in ((0.0, 0.09), (0.0, -0.19), (0.09, -0.19), (0.16, 0.08), (0.16, -0.04),
                                                                      (0.0, 0.07))], "boot", root)
    cbox("LegSole", (0, 0.012, -0.05), (0.115, 0.025, 0.3), "dark", root)
    marker("LegHip", hip, root)


def main():
    out = sys.argv[sys.argv.index("--") + 1]
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    root = empty("Soldier")
    build_body(root)
    leg = empty("SoldierLeg")
    build_leg(leg)
    for obj in [o for o in bpy.data.objects if o.parent == leg]:
        obj.location.x += 1.0   # AO pişirmesinde gövdeye değmesin (oyun "LegHip"i çıkarır)
    bake_ao()
    for obj in [o for o in bpy.data.objects if o.parent == leg]:
        obj.location.x -= 1.0
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    print("SOLDIER parts:", len(meshes), "faces:", sum(len(o.data.polygons) for o in meshes))
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="ACTIVE")
    print("WROTE", out)


main()
