"""Shared tools for the gear models (blocky R15, 1 unit = 1 stud).

Authoring frame: character front = -Y, up = +Z, torso spans x -1..1, y -0.5..0.5, z 0..2
(LowerTorso z 0..0.4, UpperTorso z 0.4..2.0). On build every mesh is turned 180 degrees about Z so that
the FBX (Y up, -Z forward) lands in Roblox part space: X = character right, Y = up, -Z = front.
"""
import os, math, json
import bpy, bmesh
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
FRONT = dict(U=X, V=Z, N=-Y)
BACK = dict(U=-X, V=Z, N=Y)
RIGHT = dict(U=Y, V=Z, N=X)
TOP = dict(U=X, V=Y, N=Z)
PART_CENTRE = {"UpperTorso": Vector((0, 0, 1.2)), "LowerTorso": Vector((0, 0, 0.2)), "Head": Vector((0, 0, 2.6))}
UV_REPEAT = 2.5
MAX_TRIS = 1500
ROLE_COLOR = {"Skin": (0.16, 0.19, 0.11), "Plain": (0.25, 0.25, 0.22), "Dark": (0.012, 0.012, 0.014),
              "Metal": (0.35, 0.36, 0.38), "Bedroll": (0.42, 0.33, 0.2), "Leather": (0.12, 0.06, 0.03),
              "Glass": (0.1, 0.2, 0.25), "Lens": (0.1, 0.5, 0.2), "Rubber": (0.03, 0.03, 0.03), "Fur": (0.5, 0.45, 0.4),
              "Sole": (0.05, 0.05, 0.05)}
yz = lambda p: Vector((0, p.y, p.z - 1.0))
up = lambda p: Vector((0, 0, 1))


def offset_poly(pts, a):
    n = len(pts)
    area = sum(pts[i][0] * pts[(i + 1) % n][1] - pts[(i + 1) % n][0] * pts[i][1] for i in range(n))
    s = 1.0 if area > 0 else -1.0
    out = []
    for i in range(n):
        p0, p1, p2 = pts[i - 1], pts[i], pts[(i + 1) % n]
        e1 = Vector((p1[0] - p0[0], p1[1] - p0[1])).normalized()
        e2 = Vector((p2[0] - p1[0], p2[1] - p1[1])).normalized()
        n1, n2 = Vector((-e1.y, e1.x)) * s, Vector((-e2.y, e2.x)) * s
        m = (n1 + n2) / max(1.0 + n1.dot(n2), 0.3)
        out.append((p1[0] + m.x * a, p1[1] + m.y * a))
    for _ in range(4):
        for i in range(n):
            j = (i + 1) % n
            o = Vector((pts[j][0] - pts[i][0], pts[j][1] - pts[i][1]))
            d = Vector((out[j][0] - out[i][0], out[j][1] - out[i][1]))
            if o.dot(d) < 0:
                out[i] = out[j] = ((out[i][0] + out[j][0]) / 2, (out[i][1] + out[j][1]) / 2)
    return out


def mirror_half(half):
    return half + [(-x, z) for x, z in reversed(half[1:-1])]


def rrect(w, h, r, seg=2, cx=0.0, cy=0.0):
    pts = []
    for (sx, sy, a0) in ((1, -1, -90), (1, 1, 0), (-1, 1, 90), (-1, -1, 180)):
        ox, oy = cx + sx * (w / 2 - r), cy + sy * (h / 2 - r)
        for k in range(seg + 1):
            a = math.radians(a0 + 90 * k / seg)
            pts.append((ox + r * math.cos(a), oy + r * math.sin(a)))
    return pts


def round_path(pts, r, seg=2):
    pts = [Vector(p) for p in pts]
    out = [pts[0]]
    for i in range(1, len(pts) - 1):
        p0, p1, p2 = pts[i - 1], pts[i], pts[i + 1]
        d1, d2 = (p0 - p1).normalized(), (p2 - p1).normalized()
        t = min(r / math.tan(d1.angle(d2) / 2), (p0 - p1).length * 0.45, (p2 - p1).length * 0.45)
        a, b = p1 + d1 * t, p1 + d2 * t
        for k in range(seg + 1):
            u = k / seg
            out.append((1 - u) ** 2 * a + 2 * u * (1 - u) * p1 + u ** 2 * b)
    out.append(pts[-1])
    return out


# ------------------------------------------------------------ piece generators -> (verts, faces, sharp_angle)
def slab(O, U, V, N, outline, depth, c=0.02, inset=0.0, puff=0.0):
    O = Vector(O)
    rings = [(0.0, 0.0), (0.0, depth - c), (c, depth)]
    if inset > 0:
        rings.append((c + inset, depth + puff))
    verts, faces, n = [], [], len(outline)
    for off, d in rings:
        poly = offset_poly(outline, off) if off > 0 else outline
        verts += [O + U * p[0] + V * p[1] + N * d for p in poly]
    for r in range(len(rings) - 1):
        for i in range(n):
            j = (i + 1) % n
            faces.append([r * n + i, r * n + j, (r + 1) * n + j, (r + 1) * n + i])
    last = (len(rings) - 1) * n
    faces.append([last + i for i in range(n)])
    return verts, faces, 10.0


def ribbon(path, W, t, c=0.012, inner=False, hint=None):
    path = [Vector(p) for p in path]
    W = Vector(W)
    wl = W.length
    prof = [(0, 0), (0, t - c), (c / wl, t), (1 - c / wl, t), (1, t - c), (1, 0)]
    verts, faces = [], []
    for i, p in enumerate(path):
        a, b = path[max(i - 1, 0)], path[min(i + 1, len(path) - 1)]
        n = (b - a).normalized().cross(W).normalized()
        h = hint(p) if hint else Vector((p.x, p.y, 0))
        if n.dot(h) < 0:
            n = -n
        verts += [p + W * u + n * v for u, v in prof]
    k = len(prof)
    for i in range(len(path) - 1):
        for j in range(k if inner else k - 1):
            a, b = i * k + j, i * k + (j + 1) % k
            faces.append([a, b, b + k, a + k])
    faces.append(list(range(k)))
    faces.append([(len(path) - 1) * k + j for j in range(k)])
    return verts, faces, 36.0


def strip(O, U, V, N, L, h=0.10, d=0.014):
    """Plain webbing row (MOLLE at game distance): front, top, bottom, ends. 10 tris."""
    O = Vector(O)
    v = []
    for sx in (-1, 1):
        b = O + U * (sx * L / 2)
        v += [b + V * h / 2, b + V * h / 2 + N * d, b - V * h / 2 + N * d, b - V * h / 2]
    f = [[0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [0, 1, 2, 3], [4, 5, 6, 7]]
    return v, f, 10.0


def cyl(C, axis, r, L, seg=10, c=0.03, caps=True):
    C, a = Vector(C), Vector(axis).normalized()
    p = a.orthogonal().normalized()
    q = a.cross(p)
    rings = [(-L / 2, r - c), (-L / 2 + c, r), (L / 2 - c, r), (L / 2, r - c)] if c > 0 else [(-L / 2, r), (L / 2, r)]
    verts, faces = [], []
    for s, rr in rings:
        verts += [C + a * s + (p * math.cos(2 * math.pi * k / seg) + q * math.sin(2 * math.pi * k / seg)) * rr for k in range(seg)]
    for i in range(len(rings) - 1):
        for k in range(seg):
            j = (k + 1) % seg
            faces.append([i * seg + k, i * seg + j, (i + 1) * seg + j, (i + 1) * seg + k])
    if caps:
        faces.append(list(range(seg)))
        faces.append([(len(rings) - 1) * seg + k for k in range(seg)])
    return verts, faces, 40.0


def soft(O, U, V, N, outline, depth, r=0.12, steps=3, flat=0.04):
    """Rounded soft-goods volume: outline pushed out along N with a quarter-round shoulder."""
    O = Vector(O)
    rings = [(0.0, 0.0), (0.0, depth - r)]
    for k in range(1, steps + 1):
        a = math.radians(90 * k / steps)
        rings.append((r * (1 - math.cos(a)), depth - r + r * math.sin(a)))
    rings.append((r + flat, depth))
    verts, faces, n = [], [], len(outline)
    for off, d in rings:
        poly = offset_poly(outline, off) if off > 0 else outline
        verts += [O + U * p[0] + V * p[1] + N * d for p in poly]
    for q in range(len(rings) - 1):
        for i in range(n):
            j = (i + 1) % n
            faces.append([q * n + i, q * n + j, (q + 1) * n + j, (q + 1) * n + i])
    last = (len(rings) - 1) * n
    faces.append([last + i for i in range(n)])
    return verts, faces, 50.0


def arc(a0, a1, step):
    n = max(1, round((a1 - a0) / step))
    return [a0 + (a1 - a0) * i / n for i in range(n + 1)]


def lathe(fn, thetas, closed=False, pole=None, sy=1.0, caps=False):
    """Revolve a profile [(r, z), ...] (may vary with angle) about the Z axis. Angle 0 = front (-Y), in degrees.
    sy stretches front-to-back; caps closes both ends of an open arc."""
    verts, faces, m = [], [], len(thetas)
    for th in thetas:
        prof = fn(th) if callable(fn) else fn
        n = len(prof)
        s, c = math.sin(math.radians(th)), math.cos(math.radians(th))
        verts += [Vector((r * s, -r * c * sy, z)) for r, z in prof]
    for i in range(m if closed else m - 1):
        j = (i + 1) % m
        for k in range(n - 1):
            faces.append([i * n + k, j * n + k, j * n + k + 1, i * n + k + 1])
        if pole is not None:
            faces.append([i * n + n - 1, j * n + n - 1, m * n])
    if pole is not None:
        verts.append(Vector((0, 0, pole)))
    if caps and not closed:
        faces.append(list(range(n)))
        faces.append([(m - 1) * n + k for k in range(n)])
    return verts, faces, 42.0


def tube(path, r, seg=6):
    """Round tube along a polyline (cables, boom mics)."""
    path = [Vector(p) for p in path]
    verts, faces = [], []
    for i, p in enumerate(path):
        t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        u = Z.cross(t)
        u = u.normalized() if u.length > 1e-4 else X.copy()
        v = t.cross(u)
        verts += [p + (u * math.cos(2 * math.pi * k / seg) + v * math.sin(2 * math.pi * k / seg)) * r for k in range(seg)]
    for i in range(len(path) - 1):
        for k in range(seg):
            j = (k + 1) % seg
            faces.append([i * seg + k, i * seg + j, (i + 1) * seg + j, (i + 1) * seg + k])
    faces.append(list(range(seg)))
    faces.append([(len(path) - 1) * seg + k for k in range(seg)])
    return verts, faces, 70.0


def cyl_strip(pts, w, r, t, sy=1.0):
    """Flat strap lying on a cylinder of radius r. pts = [(angle_deg, z), ...]; w = width, t = thickness."""
    fine = [pts[0]]
    for (a0, z0), (a1, z1) in zip(pts, pts[1:]):   # resample so the strap hugs the curve
        n = max(1, math.ceil(abs(a1 - a0) / 9))
        fine += [(a0 + (a1 - a0) * k / n, z0 + (z1 - z0) * k / n) for k in range(1, n + 1)]
    P = [Vector((math.radians(a) * r, z)) for a, z in fine]
    verts, faces = [], []
    def at(q, rr):
        a = q.x / r
        return Vector((rr * math.sin(a), -rr * math.cos(a) * sy, q.y))
    for i, p in enumerate(P):
        d = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        n = Vector((-d.y, d.x)) * (w / 2)
        verts += [at(p + n, r), at(p + n, r + t), at(p - n, r + t), at(p - n, r)]
    for i in range(len(P) - 1):
        a, b = i * 4, i * 4 + 4
        for j in range(3):
            faces.append([a + j, b + j, b + j + 1, a + j + 1])
    faces.append([0, 1, 2, 3])
    e = (len(P) - 1) * 4
    faces.append([e, e + 1, e + 2, e + 3])
    return verts, faces, 30.0


def frame_at(theta):
    """Slab frame facing outward from the Z axis at an angle (0 = front)."""
    s, c = math.sin(math.radians(theta)), math.cos(math.radians(theta))
    return dict(U=Vector((c, s, 0)), V=Z.copy(), N=Vector((s, -c, 0)))


# ------------------------------------------------------------ item builder
class Item:
    def __init__(self, name, kind, attach="UpperTorso"):
        self.name, self.kind, self.attach = name, kind, attach
        self.parts = {}  # key -> dict(role, verts, faces, thr)

    def add(self, piece, role="Skin", mesh=None, mirror=False, both=False):
        if both:
            self.add(piece, role, mesh)
            self.add(piece, role, mesh, mirror=True)
            return
        verts, faces, thr = piece
        verts = [Vector(v) for v in verts]
        if mirror:
            verts = [Vector((-v.x, v.y, v.z)) for v in verts]
        bm = bmesh.new()
        bv = [bm.verts.new(v) for v in verts]
        for f in faces:
            bm.faces.new([bv[i] for i in f])
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-5)
        bm.normal_update()
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.normal_update()
        s = sum(f.calc_area() * f.normal.dot(Vector((f.calc_center_median().x, f.calc_center_median().y, 0))) for f in bm.faces)
        if s < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        bm.verts.index_update()
        P = self.parts.setdefault(mesh or role, dict(role=role, verts=[], faces=[], thr=[]))
        base = len(P["verts"])
        P["verts"] += [v.co.copy() for v in bm.verts]
        for f in bm.faces:
            P["faces"].append([base + v.index for v in f.verts])
            P["thr"].append(thr)
        bm.free()

    def build(self, mats):
        """Creates one object per colour zone. Returns (objects, manifest rows)."""
        col = bpy.data.collections.new(self.name)
        bpy.context.scene.collection.children.link(col)
        pc = PART_CENTRE[self.attach]
        objs, rows = [], []
        for key, P in self.parts.items():
            name = f"{self.name}_{key}"
            me = bpy.data.meshes.new(name)
            rot = [Vector((-v.x, -v.y, v.z)) for v in P["verts"]]  # face Roblox front
            me.from_pydata([v - pc for v in rot], [], P["faces"])
            bm = bmesh.new()
            bm.from_mesh(me)
            lay = bm.faces.layers.float.new("thr")
            bm.faces.ensure_lookup_table()
            for f in bm.faces:
                f[lay] = P["thr"][f.index]
                f.smooth = True
            bmesh.ops.triangulate(bm, faces=bm.faces)
            for e in bm.edges:
                if len(e.link_faces) == 2:
                    e.smooth = math.degrees(e.calc_face_angle()) <= min(f[lay] for f in e.link_faces)
            uv = bm.loops.layers.uv.new("UVMap")
            for f in bm.faces:  # box projection at world scale: one repeat = 2.5 studs
                n = f.normal
                ax = max(range(3), key=lambda i: abs(n[i]))
                i, j = [(1, 2), (0, 2), (0, 1)][ax]
                for l in f.loops:
                    w = l.vert.co + pc
                    l[uv].uv = (w[i] / UV_REPEAT, w[j] / UV_REPEAT)
            bm.faces.layers.float.remove(lay)
            zero = sum(1 for f in bm.faces if f.calc_area() < 1e-9)
            multi = sum(1 for e in bm.edges if len(e.link_faces) > 2)
            tris = len(bm.faces)
            bm.to_mesh(me)
            bm.free()
            me.materials.append(mats[P["role"]])
            ob = bpy.data.objects.new(name, me)
            ob.location = pc
            ob["role"], ob["attach"], ob["item"] = P["role"], self.attach, self.name
            col.objects.link(ob)
            lo = Vector((min(v.co[i] for v in me.vertices) for i in range(3)))
            hi = Vector((max(v.co[i] for v in me.vertices) for i in range(3)))
            ctr, size = (lo + hi) / 2, hi - lo
            rb = lambda v: [round(v.x, 3), round(v.z, 3), round(-v.y, 3)]
            rows.append(dict(item=self.name, kind=self.kind, mesh=name, role=P["role"], attach=self.attach, tris=tris,
                             offset=rb(ctr), size=[round(size.x, 3), round(size.z, 3), round(size.y, 3)],
                             ok=(zero == 0 and multi == 0 and tris <= MAX_TRIS)))
            objs.append(ob)
        return objs, rows


def role_materials():
    mats = {}
    for role, c in ROLE_COLOR.items():
        m = bpy.data.materials.new(role)
        m.diffuse_color = (*c, 1)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*c, 1)
        b.inputs["Roughness"].default_value = 0.4 if role == "Metal" else 0.85
        b.inputs["Metallic"].default_value = 1.0 if role == "Metal" else 0.0
        mats[role] = m
    return mats


def mannequin():
    mat = bpy.data.materials.new("Mannequin")
    mat.use_nodes = True
    mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.17, 0.16, 0.15, 1)
    col = bpy.data.collections.new("ReferenceBody")
    bpy.context.scene.collection.children.link(col)
    boxes = [("Torso", (0, 0, 1), (2, 1, 2)), ("ArmR", (1.5, 0, 0.74), (1, 1, 2.52)), ("ArmL", (-1.5, 0, 0.74), (1, 1, 2.52)),
             ("LegR", (0.5, 0, -1.355), (1, 1, 2.71)), ("LegL", (-0.5, 0, -1.355), (1, 1, 2.71))]
    out = []
    for name, c, s in boxes:
        me = bpy.data.meshes.new("MQ_" + name)
        h = [x / 2 for x in s]
        me.from_pydata([(c[0] + sx * h[0], c[1] + sy * h[1], c[2] + sz * h[2]) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)], [],
                       [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)])
        o = bpy.data.objects.new("MQ_" + name, me)
        out.append(o)
    me = bpy.data.meshes.new("MQ_Head")
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=24, radius1=0.6, radius2=0.6, depth=1.2)
    bmesh.ops.translate(bm, verts=bm.verts, vec=(0, 0, 2.6))
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.set_sharp_from_angle(angle=1.0)
    out.append(bpy.data.objects.new("MQ_Head", me))
    dark = bpy.data.materials.new("MQ_Eyes")
    dark.use_nodes = True
    dark.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.01, 0.01, 0.01, 1)
    for sx in (-1, 1):
        em = bpy.data.meshes.new("MQ_Eye")
        c, h = (sx * 0.2, 0.585, 2.66), (0.05, 0.02, 0.09)
        em.from_pydata([(c[0] + a * h[0], c[1] + b * h[1], c[2] + d * h[2]) for a in (-1, 1) for b in (-1, 1) for d in (-1, 1)], [],
                       [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)])
        em.materials.append(dark)
        eo = bpy.data.objects.new("MQ_Eye", em)
        col.objects.link(eo)
    for o in out:
        o.data.materials.append(mat)
        col.objects.link(o)
    return out


def setup_render(res=640, samples=24):
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.samples = samples
    s.cycles.use_denoising = True
    s.render.resolution_x = s.render.resolution_y = res
    s.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new("W")
    s.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.64, 0.68, 1)
    tgt = bpy.data.objects.new("CamTarget", None)
    s.collection.objects.link(tgt)
    for name, loc, e in (("Key", (-4, 6, 6), 700), ("Fill", (6, 3, 2), 300), ("Back", (4, -7, 6), 700), ("Side", (-7, -2, 2), 400)):
        d = bpy.data.lights.new(name, 'AREA')
        d.energy, d.size = e, 4
        o = bpy.data.objects.new(name, d)
        o.location = loc
        s.collection.objects.link(o)
        o.constraints.new('TRACK_TO').target = tgt
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    cam.data.lens = 70
    s.collection.objects.link(cam)
    s.camera = cam
    cam.constraints.new('TRACK_TO').target = tgt
    return cam, tgt


def run(kind, items, render=True, look=(0, 0, 1.1), views=None, res=640, samples=24, skin=None):
    """items: list of Item. Builds, checks, exports <kind>.fbx/.blend/.json and renders a contact sheet."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = role_materials()
    if skin:
        mats['Skin'].node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (*skin, 1)
    built, rows = [], []
    for it in items:
        objs, r = it.build(mats)
        built.append((it.name, objs))
        rows += r
        tot = sum(x["tris"] for x in r)
        print(f"{it.name:14s} total {tot:5d}  " + "  ".join(f"{x['mesh'].split('_', 1)[1]}={x['tris']}{'' if x['ok'] else ' !!'}" for x in r))
    assert all(x["ok"] for x in rows), "a mesh failed its checks"
    out = os.path.join(HERE, "out")
    os.makedirs(os.path.join(out, "renders"), exist_ok=True)
    json.dump(rows, open(os.path.join(out, kind + ".json"), "w"), indent=1)
    for o in bpy.context.scene.objects:
        o.select_set(o.type == 'MESH')
    bpy.ops.export_scene.fbx(filepath=os.path.join(out, kind + ".fbx"), use_selection=True, apply_scale_options='FBX_SCALE_ALL',
                             axis_forward='-Z', axis_up='Y', object_types={'MESH'}, bake_anim=False, add_leaf_bones=False,
                             use_mesh_modifiers=True, use_custom_props=True)
    mannequin()
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, kind + ".blend"))
    if not render:
        return rows
    from PIL import Image
    cam, tgt = setup_render(res, samples)
    tgt.location = look
    views = views or [("front", (-5.5, 7.5, 3.2)), ("back", (5.5, -7.5, 3.2))]
    sheet = Image.new("RGB", (res * len(views), res * len(items)))
    for i, (name, objs) in enumerate(built):
        for n2, o2 in built:
            for o in o2:
                o.hide_render = n2 != name
        for j, (vn, loc) in enumerate(views):
            cam.location = loc
            p = os.path.join(out, "renders", f"{name}_{vn}.png")
            bpy.context.scene.render.filepath = p
            bpy.ops.render.render(write_still=True)
            sheet.paste(Image.open(p).convert("RGB"), (res * j, res * i))
    sheet.save(os.path.join(out, "renders", kind + "_sheet.png"))
    return rows
