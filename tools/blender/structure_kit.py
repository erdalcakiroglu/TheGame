"""Sabit yer hedefleri (2.0 YER-3) için ortak Blender yardımcıları: kutu, dışbükey gövde, eğik levha, x ekseni
boyunca yükselen tümsek. model_kit'in üstüne kurulur (koordinatlar Godot düzeninde, metre).

Yapı modelleri tek bir kök boş nesnenin ("<Ad>") altında kurulur; "<Ad>Origin" kökün oyundaki yeridir. Oyun
(scripts/view3d/target_models.gd › _model_vehicle) parçaları ad önekiyle gruplara ayırır; her grubun dönme noktası
"<Grup>Axis" işaretçisidir. Grup dışındaki parçalar sabittir ("Hull").
"""
import math

import bmesh
from mathutils import Vector

from model_kit import finish, to_blender, loft, marker, empty, frame  # noqa: F401


def solid(name, points, mat, parent=None, sharp_deg=25.0):
    """Noktaların dışbükey zarfı."""
    bm = bmesh.new()
    verts = [bm.verts.new(to_blender(Vector(p))) for p in points]
    result = bmesh.ops.convex_hull(bm, input=verts)
    loose = list({v for v in result["geom_interior"] + result["geom_unused"] if isinstance(v, bmesh.types.BMVert)})
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(0.5), verts=bm.verts[:], edges=bm.edges[:])
    return finish(name, bm, mat, parent, sharp_deg)


def box(name, lo, hi, mat, parent=None):
    """Eksenlere paralel kutu: lo ve hi karşı köşeler."""
    lo, hi = Vector(lo), Vector(hi)
    return solid(name, [(x, y, z) for x in (lo.x, hi.x) for y in (lo.y, hi.y) for z in (lo.z, hi.z)], mat, parent)


def cbox(name, centre, size, mat, parent=None, yaw=0.0):
    """Merkezi ve boyu verilen kutu; yaw: dikey eksende dönüş (radyan)."""
    c, h = Vector(centre), Vector(size) / 2
    cs, sn = math.cos(yaw), math.sin(yaw)
    pts = []
    for dx in (-h.x, h.x):
        for dy in (-h.y, h.y):
            for dz in (-h.z, h.z):
                pts.append((c.x + dx * cs + dz * sn, c.y + dy, c.z - dx * sn + dz * cs))
    return solid(name, pts, mat, parent)


def slab(name, a, b, c, thick, mat, parent=None):
    """Üç köşesi verilen paralelkenar levha (a köşe, b ve c komşu köşeler); kalınlık normal yönünde."""
    a, b, c = Vector(a), Vector(b), Vector(c)
    d = b + c - a
    n = (b - a).cross(c - a).normalized() * thick
    if n.y < 0:
        n = -n
    return solid(name, [a, b, c, d, a + n, b + n, c + n, d + n], mat, parent)


def prism_x(name, x0, x1, profile, mat, parent=None):
    """x boyunca uzanan dışbükey prizma; profile: (z, y) noktaları."""
    return solid(name, [(x, y, z) for x in (x0, x1) for z, y in profile], mat, parent)


def prism_z(name, z0, z1, profile, mat, parent=None):
    """z boyunca uzanan dışbükey prizma; profile: (x, y) noktaları."""
    return solid(name, [(x, y, z) for z in (z0, z1) for x, y in profile], mat, parent)


def mound_x(name, rows, cz, base_y, mat, parent=None, n=24, power=3.0):
    """x boyunca toprak tümsek: rows (x, yarı genişlik, yükseklik); kesit düz tabanlı, tepesi yayvan süperelips."""
    rings = []
    for x, hw, h in rows:
        ring = []
        for j in range(n + 1):
            t = math.pi * j / n
            c, s = math.cos(t), math.sin(t)
            ring.append(Vector((x, base_y + abs(s) ** (2 / power) * h, cz + math.copysign(abs(c) ** (2 / power), c) * hw)))
        rings.append(ring)
    return loft(name, rings, mat, parent, sharp_deg=70.0)


def ladder(name, foot, top, width, step, mat, parent=None, normal=(1, 0, 0)):
    """Dik merdiven: iki dikme ve basamaklar (normal: merdivenin baktığı yön)."""
    foot, top = Vector(foot), Vector(top)
    side = Vector(normal).cross(Vector((0, 1, 0))).normalized() * (width / 2)
    for k, s in enumerate((-1, 1)):
        a, b = foot + side * s, top + side * s
        solid("%sRail%d" % (name, k), [a + Vector(d) for d in _bar(0.03)] + [b + Vector(d) for d in _bar(0.03)], mat, parent)
    count = int((top - foot).length / step)
    for i in range(1, count + 1):
        p = foot + (top - foot) * (i / (count + 1))
        solid("%sRung%d" % (name, i), [p - side + Vector(d) for d in _bar(0.015)] + [p + side + Vector(d) for d in _bar(0.015)], mat, parent)


def bar(name, a, b, r, mat, parent=None):
    """İki nokta arasında kare kesitli ince çubuk (kafes elemanı)."""
    a, b = Vector(a), Vector(b)
    return solid(name, [a + Vector(d) for d in _bar(r)] + [b + Vector(d) for d in _bar(r)], mat, parent)


def dish(name, centre, axis, radius, depth, mat, parent=None, sides=32, thick=0.04):
    """Çanak anten yansıtıcısı: centre ağız düzleminin ortası, axis baktığı yön; içi çukur (paraboloid kabuk)."""
    c, ax = Vector(centre), Vector(axis).normalized()
    first, second = frame(ax)
    rings = []
    profile = [(1.0, 0.0), (0.7, -depth * 0.49), (0.35, -depth * 0.88), (0.05, -depth)]   # ön yüz: ağızdan dibe
    back = [(0.05, -depth - thick), (0.5, -depth * 0.75 - thick), (1.0, -thick), (1.0, 0.0)]   # arka yüz ve ağız kenarı
    for share, off in profile + back:
        r = max(radius * share, 0.01)
        rings.append([c + ax * off + (first * math.cos(2 * math.pi * j / sides) + second * math.sin(2 * math.pi * j / sides)) * r
                      for j in range(sides)])
    return loft(name, rings, mat, parent, caps=(False, False), sharp_deg=70.0)


def _bar(r):
    return [(dx, dy, dz) for dx in (-r, r) for dy in (-r, r) for dz in (-r, r)]
