"""Blender model betiklerinin ortak yardımcıları (geometri, çıkartma, AO pişirme).

Koordinatlar Godot düzenindedir (x sağ, y yukarı, burun -z, metre); to_blender ile çevrilir. Parçaların
dönüşümü birimdir, UV metredir. Malzeme renkleri çağıran betiğin COLORS.update(...) ile verdiği tablodan gelir.
Kullanan: tools/blender/anka3_model.py (tb2_model.py kendi kopyasını taşır).
"""
import math

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

RING = 40
COLORS = {}
AO_SAMPLES = 64
BURIED_AO = 0.7
AO_DISTANCE = 0.9

def to_blender(p):
    return (p[0], -p[2], p[1])


def catmull(p0, p1, p2, p3, t):
    return 0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3)


def smooth_rows(rows, per):
    """Tablo satırları arasını Catmull-Rom ile sıklaştırır; ilk sütun doğrusal."""
    out = []
    n = len(rows)
    for i in range(n - 1):
        for k in range(per):
            t = k / per
            row = []
            for c in range(len(rows[0])):
                p0, p1 = rows[max(i - 1, 0)][c], rows[i][c]
                p2, p3 = rows[i + 1][c], rows[min(i + 2, n - 1)][c]
                row.append(p1 + (p2 - p1) * t if c == 0 else catmull(p0, p1, p2, p3, t))
            out.append(tuple(row))
    out.append(tuple(rows[-1]))
    return out


# --- Malzeme ve nesne ---------------------------------------------------------------------------

_materials = {}


def material(name):
    if name not in _materials:
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf is not None:
            bsdf.inputs["Base Color"].default_value = COLORS[name]
        mat.diffuse_color = COLORS[name]
        _materials[name] = mat
    return _materials[name]


def finish(name, bm, mat, parent=None, sharp_deg=48.0, recalc=True):
    if recalc:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = True
    if hasattr(mesh, "set_sharp_from_angle"):
        mesh.set_sharp_from_angle(angle=math.radians(sharp_deg))
    mesh.materials.append(material(mat))
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
    return obj


def marker(name, at, parent=None):
    """Oyunun okuduğu nokta (menteşe ucu, teker merkezi): boş nesne, yalnızca konumu vardır."""
    obj = empty(name, parent)
    obj.location = to_blender(at)
    return obj


def empty(name, parent=None):
    obj = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
    return obj


def loft(name, rings, mat, parent=None, caps=(True, True), sharp_deg=48.0):
    """Kesit halkalarını birleştirir. UV: x = boy boyunca, y = çevre boyunca biriken uzunluk (metre)."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    n = len(rings[0])
    verts = [[bm.verts.new(to_blender(p)) for p in ring] for ring in rings]
    centres = [sum(ring, Vector()) / n for ring in rings]
    along = [0.0]
    for r in range(1, len(rings)):
        along.append(along[-1] + (centres[r] - centres[r - 1]).length)
    around = []
    for ring in rings:
        acc = [0.0]
        for j in range(n):
            acc.append(acc[-1] + (ring[(j + 1) % n] - ring[j]).length)
        around.append(acc)
    for r in range(len(rings) - 1):
        for j in range(n):
            j2 = (j + 1) % n
            face = bm.faces.new((verts[r][j], verts[r][j2], verts[r + 1][j2], verts[r + 1][j]))
            coords = [(along[r], around[r][j]), (along[r], around[r][j + 1]),
                      (along[r + 1], around[r + 1][j + 1]), (along[r + 1], around[r + 1][j])]
            for loop, c in zip(face.loops, coords):
                loop[uv].uv = c
    if caps[0]:
        bm.faces.new(verts[0])
    if caps[1]:
        bm.faces.new(list(reversed(verts[-1])))
    return finish(name, bm, mat, parent, sharp_deg)


def frame(axis):
    axis = axis.normalized()
    first = axis.cross(Vector((0, 1, 0)) if abs(axis.y) < 0.9 else Vector((1, 0, 0))).normalized()
    return first, axis.cross(first)


def tube_rings(points, sides=16, squash=1.0):
    """[[merkez, yarıçap], ...] boyunca yuvarlak kesitler; squash < 1 kesiti ikinci yönde basar."""
    rings = []
    for i, (centre, radius) in enumerate(points):
        a = points[max(i - 1, 0)][0]
        b = points[min(i + 1, len(points) - 1)][0]
        first, second = frame(b - a)
        ring = []
        for j in range(sides):
            ang = 2 * math.pi * j / sides
            ring.append(centre + (first * math.cos(ang) + second * math.sin(ang) * squash) * radius)
        rings.append(ring)
    return rings


def tube(name, points, mat, parent=None, sides=16, squash=1.0):
    return loft(name, tube_rings([(Vector(c), r) for c, r in points], sides, squash), mat, parent)


def cylinder(name, a, b, radius, mat, parent=None, sides=24, sharp_deg=40.0):
    a, b = Vector(a), Vector(b)
    return loft(name, tube_rings([(a, radius), (b, radius)], sides), mat, parent, sharp_deg=sharp_deg)


def sphere(name, centre, radius, mat, parent=None, scale=(1.0, 1.0, 1.0), stacks=18, sides=32):
    centre = Vector(centre)
    rings = []
    for i in range(1, stacks):
        polar = math.pi * i / stacks
        ring = []
        for j in range(sides):
            ang = 2 * math.pi * j / sides
            ring.append(centre + Vector((math.sin(polar) * math.cos(ang) * scale[0],
                                         math.sin(polar) * math.sin(ang) * scale[1],
                                         -math.cos(polar) * scale[2])) * radius)
        rings.append(ring)
    return loft(name, rings, mat, parent, sharp_deg=80.0)


def torus(name, centre, axis, major, minor, mat, parent=None, sides=28, tube_sides=12, flat=1.0):
    """axis çevresinde lastik. flat > 1: yanak yönünde basık kesit."""
    centre = Vector(centre)
    first, second = frame(Vector(axis))
    axis = Vector(axis).normalized()
    bm = bmesh.new()
    grid = []
    for i in range(sides):
        ang = 2 * math.pi * i / sides
        out = first * math.cos(ang) + second * math.sin(ang)
        row = []
        for j in range(tube_sides):
            b = 2 * math.pi * j / tube_sides
            p = centre + out * (major + minor * math.cos(b)) + axis * (minor * flat * math.sin(b))
            row.append(bm.verts.new(to_blender(p)))
        grid.append(row)
    for i in range(sides):
        for j in range(tube_sides):
            i2, j2 = (i + 1) % sides, (j + 1) % tube_sides
            bm.faces.new((grid[i][j], grid[i2][j], grid[i2][j2], grid[i][j2]))
    return finish(name, bm, mat, parent, 80.0)


def smoothstep(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def naca(x):
    """NACA kalınlık biçimi; en kalın yerde (veterin %30'u) 1."""
    x = min(max(x, 0.0), 1.0)
    return 10 * (0.2969 * math.sqrt(x) - 0.126 * x - 0.3516 * x * x + 0.2843 * x ** 3 - 0.1015 * x ** 4)


def airfoil(leading, chord, up, upper, lower, n=RING, drop=0.0, x0=0.0, x1=1.0):
    """Simetrik NACA biçimi; üst ve alt kalınlık ayrı (veterin payı olarak en kalın yer).
    drop: alt yüz veterin ortasından firar kenarına doğru bu kadar (m) aşağı iner (kaporta).
    x0, x1: profilin yalnızca bu veter aralığı (kumanda yüzeyi kesimi); uçlar düz yüzle kapanır."""
    half = n // 2
    ring = []
    for j in range(n):
        top = j <= half
        x = (1 - math.cos(math.pi * (j / half if top else (n - j) / half))) / 2
        x = x0 + (x1 - x0) * x
        thick = (upper if top else -lower) * naca(x) * chord.length
        if not top:
            thick -= drop * smoothstep(0.08, 0.7, x)
        ring.append(leading + chord * x + up * thick)
    return ring

def superellipse_ring(cx, cy, z, hw, top, bottom, n=RING, p_top=2.3, p_bottom=2.9):
    ring = []
    for j in range(n):
        ang = 2 * math.pi * j / n
        c, s = math.cos(ang), math.sin(ang)
        px = math.copysign(abs(c) ** (2 / (p_top if s >= 0 else p_bottom)), c) * hw
        py = math.copysign(abs(s) ** (2 / (p_top if s >= 0 else p_bottom)), s) * (top if s >= 0 else bottom)
        ring.append(Vector((cx + px, cy + py, z)))
    return ring

def wheel(name, parent, centre, radius, width, hub_mat="metal"):
    """Lastik, jant ve jant yüzünde koyu cıvatalar (dönüş görünsün diye). "Spin<ad>" dönme merkezidir."""
    centre = Vector(centre)
    torus(name + "Tire", centre, (1, 0, 0), radius - width * 0.42, width * 0.5, "rubber", parent, flat=1.0)
    cylinder(name + "Hub", centre - Vector((width * 0.46, 0, 0)), centre + Vector((width * 0.46, 0, 0)),
             radius * 0.58, hub_mat, parent)
    for face in (-1, 1):
        def on_hub(s, w, layer, face=face):
            return centre + Vector((face * (width * 0.46 + 0.002), w, s)), Vector((face, 0, 0))
        tris = []
        for k in range(5):
            ang = 2 * math.pi * k / 5
            tris += disc_tris(math.cos(ang) * radius * 0.33, math.sin(ang) * radius * 0.33, radius * 0.07, 10)
        decal(name + "Bolts" + ("A" if face < 0 else "B"), tris, on_hub, 0, "dark", parent)
    marker("Spin" + name, centre, parent)


def rect_tris(s0, s1, w0, w1, ns=8, nw=4):
    tris = []
    for i in range(ns):
        for j in range(nw):
            a = (s0 + (s1 - s0) * i / ns, w0 + (w1 - w0) * j / nw)
            b = (s0 + (s1 - s0) * (i + 1) / ns, w0 + (w1 - w0) * j / nw)
            c = (s0 + (s1 - s0) * (i + 1) / ns, w0 + (w1 - w0) * (j + 1) / nw)
            d = (s0 + (s1 - s0) * i / ns, w0 + (w1 - w0) * (j + 1) / nw)
            tris += [(a, b, c), (a, c, d)]
    return tris


def disc_tris(cs, cw, r, sides=28):
    pts = [(cs + r * math.cos(2 * math.pi * k / sides), cw + r * math.sin(2 * math.pi * k / sides)) for k in range(sides)]
    return [((cs, cw), pts[k], pts[(k + 1) % sides]) for k in range(sides)]


def star_tris(cs, cw, r, first=math.pi):
    """Beş köşeli yıldız; first: ilk ucun açısı (pi: -s yönü, bayrakta direğe doğru)."""
    pts = []
    for k in range(10):
        radius = r if k % 2 == 0 else r * 0.382
        ang = first + math.pi * k / 5
        pts.append((cs + radius * math.cos(ang), cw + radius * math.sin(ang)))
    return [((cs, cw), pts[k], pts[(k + 1) % 10]) for k in range(10)]


def decal(name, tris, mapping, layer, mat, parent=None):
    """2B üçgenleri mapping(s, w, katman) -> (nokta, dış normal) ile yüzeye oturtur; yüzler dışa bakar."""
    bm = bmesh.new()
    cache = {}
    for tri in tris:
        corners = []
        for s, w in tri:
            key = (round(s, 6), round(w, 6))
            if key not in cache:
                p, n = mapping(s, w, layer)
                cache[key] = (bm.verts.new(to_blender(p)), p, n)
            corners.append(cache[key])
        a, b, c = corners
        if (b[1] - a[1]).cross(c[1] - a[1]).dot(a[2]) < 0:
            b, c = c, b
        bm.faces.new((a[0], b[0], c[0]))
    return finish(name, bm, mat, parent, 180.0, recalc=False)


def turkish_flag(prefix, mapping, height):
    """Türk bayrağı (oranlar bayrak kanunundaki gibi, G = yükseklik); s = 0 direk tarafı."""
    g = height
    decal(prefix + "Field", rect_tris(0.0, 1.5 * g, -g / 2, g / 2), mapping, 0, "red")
    decal(prefix + "Moon", disc_tris(0.5 * g, 0.0, 0.25 * g), mapping, 1, "white")
    decal(prefix + "MoonCut", disc_tris(0.5625 * g, 0.0, 0.2 * g), mapping, 2, "red")
    decal(prefix + "Star", star_tris(1.021 * g, 0.0, 0.125 * g), mapping, 2, "white")


def bake_ao():
    """Ortam kapanması (AO) köşe rengine pişirilir (oyunda gövde boyası skin.gdshader › ao_strength ile kullanır)."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = AO_SAMPLES
    world = bpy.data.worlds.new("World")
    world.light_settings.distance = AO_DISTANCE
    scene.world = world
    meshes = [o for o in scene.objects if o.type == "MESH"]
    for obj in meshes:
        attr = obj.data.color_attributes.new("AO", "BYTE_COLOR", "POINT")
        obj.data.color_attributes.active_color = attr
        obj.data.color_attributes.render_color_index = obj.data.color_attributes.active_color_index
        obj.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.bake(type="AO", target="VERTEX_COLORS")
    # Başka parçanın içinde kalan noktalar tam karanlık çıkar ve görünen yüze leke olarak taşar: bunlar
    # orta tona çekilir. Sonra gölge yumuşatılır (en koyu %35).
    for obj in meshes:
        for item in obj.data.color_attributes["AO"].data:
            v = item.color[0]
            v = BURIED_AO if v < 0.12 else v
            v = 0.35 + 0.65 * v
            item.color = (v, v, v, 1.0)


def from_blender(v):
    return Vector((v[0], v[2], -v[1]))


def surface_tree(*objs):
    """Çıkartma oturtmak için parçaların yüzey ağacı (Blender koordinatı; dönüşümler birim)."""
    verts, polys = [], []
    for obj in objs:
        base = len(verts)
        verts += [v.co.copy() for v in obj.data.vertices]
        polys += [[base + i for i in poly.vertices] for poly in obj.data.polygons]
    return BVHTree.FromPolygons(verts, polys)


def projector(tree, origin, right, up, inward, lift=0.004, step=0.0015):
    """Eğri yüzeye çıkartma eşlemesi: (s, w) düzlem noktasından inward yönünde ışın atılır; ilk değdiği yüzey
    noktası, dış normal yönünde lift (+ katman başına step) kadar kaldırılır. decal(..., mapping) ile kullanılır."""
    origin, right, up, inward = (Vector(v) for v in (origin, right, up, inward))
    inward.normalize()

    def mapping(s, w, layer):
        p = origin + right * s + up * w - inward * 4.0
        hit, normal, _, _ = tree.ray_cast(Vector(to_blender(p)), Vector(to_blender(inward)))
        if hit is None:
            return p + inward * 4.0, -inward
        n = from_blender(normal).normalized()
        if n.dot(inward) > 0:
            n = -n
        return from_blender(hit) + n * (lift + step * layer), n
    return mapping
