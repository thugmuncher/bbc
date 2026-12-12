"""Weapon model tools. Authoring is in millimetres in gun space: f = forward (toward the muzzle), h = up,
r = to the shooter's right. On build everything is scaled to studs (1 stud = 0.28 m) and turned so the muzzle
points along Roblox -Z with Y up. One FBX per model."""
import os, sys, math, json
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "gear_models"))
import bpy, bmesh
from mathutils import Vector
import gearlib as G
from gearlib import slab, cyl, tube, rrect, round_path, offset_poly

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out")
MM = 1 / 280.0
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
RIGHT, UP, FWD = -X, Z, -Y
SIDE_R = dict(U=-Y, V=Z, N=-X)   # outline (f, h), extrudes to the right
SIDE_L = dict(U=Y, V=Z, N=X)     # outline (-f, h), extrudes to the left
COLORS = {"Metal": (0.16, 0.17, 0.18), "Dark": (0.018, 0.018, 0.02), "Wood": (0.23, 0.11, 0.045), "Glass": (0.15, 0.3, 0.4),
          "Lens": (0.1, 0.8, 0.25), "Rubber": (0.03, 0.03, 0.03), "Brass": (0.65, 0.48, 0.16), "Skin": (0.16, 0.19, 0.11),
          "Paint": (0.5, 0.03, 0.02)}


def P(f, h, r=0.0):
    return Vector((-r, -f, h))


def plate(outline, w, c=1.5, r=0.0):
    """Side profile [(f, h), ...] extruded to width w, centred r to the right. Closed, chamfered both sides."""
    a = slab(P(0, 0, r), outline=[(f, h) for f, h in outline], depth=w / 2, c=c, **SIDE_R)
    b = slab(P(0, 0, r), outline=[(-f, h) for f, h in outline], depth=w / 2, c=c, **SIDE_L)
    n = len(a[0])
    return a[0] + b[0], a[1] + [[i + n for i in f] for f in b[1]], 10.0


def brick(f0, f1, h0, h1, w, r=0.0):
    v = [P(f, h, r + s * w / 2) for f in (f0, f1) for h in (h0, h1) for s in (-1, 1)]
    return v, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], 10.0


def box(f0, f1, h0, h1, w, c=1.5, r=0.0):
    return plate([(f0, h0), (f1, h0), (f1, h1), (f0, h1)], w, c, r)


def rod(f0, f1, rad, h=0.0, r=0.0, seg=10, c=1.0):
    return cyl(P((f0 + f1) / 2, h, r), Y, rad, abs(f1 - f0), seg=seg, c=c)


def post(f, h0, h1, rad, r=0.0, seg=8, c=1.0):
    return cyl(P(f, (h0 + h1) / 2, r), Z, rad, abs(h1 - h0), seg=seg, c=c)


def knob(f, h, r0, r1, rad, seg=8, c=1.0):
    return cyl(P(f, h, (r0 + r1) / 2), X, rad, abs(r1 - r0), seg=seg, c=c)


def lathe_y(prof, h=0.0, r=0.0, seg=10):
    """Revolve [(f, radius), ...] about the bore (forward) axis."""
    verts, faces, n = [], [], len(prof)
    for f, rad in prof:
        verts += [P(f, h + rad * math.sin(2 * math.pi * k / seg), r + rad * math.cos(2 * math.pi * k / seg)) for k in range(seg)]
    for i in range(n - 1):
        for k in range(seg):
            j = (k + 1) % seg
            faces.append([i * seg + k, i * seg + j, (i + 1) * seg + j, (i + 1) * seg + k])
    faces.append(list(range(seg)))
    faces.append([(n - 1) * seg + k for k in range(seg)])
    return verts, faces, 40.0


def sect(w, lo, hi, rt, rb, n=3):
    """Rounded-rectangle cross-section [(x, y), ...]: x across (+-w/2), y from lo to hi; rt/rb = corner radius at hi/lo."""
    pts = []
    for cx, cy, rad, a0 in ((w / 2 - rb, lo + rb, rb, -90), (w / 2 - rt, hi - rt, rt, 0), (-(w / 2 - rt), hi - rt, rt, 90), (-(w / 2 - rb), lo + rb, rb, 180)):
        for k in range(n + 1):
            a = math.radians(a0 + 90 * k / n)
            pts.append((cx + rad * math.cos(a), cy + rad * math.sin(a)))
    return pts


def ring_f(f, pts):
    """Cross-section standing across the gun at station f: x = right, y = up."""
    return [P(f, y, x) for x, y in pts]


def ring_h(h, pts):
    """Cross-section lying flat at height h: x = right, y = forward."""
    return [P(y, h, x) for x, y in pts]


def loft(rings, thr=35.0, caps=True):
    """Skin a list of equal-length rings into one smooth body."""
    m = len(rings[0])
    verts = [v for ring in rings for v in ring]
    faces = []
    for i in range(len(rings) - 1):
        for k in range(m):
            j = (k + 1) % m
            faces.append([i * m + k, i * m + j, (i + 1) * m + j, (i + 1) * m + k])
    if caps:
        faces.append(list(range(m)))
        faces.append([(len(rings) - 1) * m + k for k in range(m)])
    return verts, faces, thr


def strap(path, t, w, r=0.0, c=0.6):
    """Bent sheet-metal strip: centre line [(f, h), ...], thickness t, width w."""
    a, b, n = [], [], len(path)
    for i, (x, y) in enumerate(path):
        p0, p1 = Vector(path[max(i - 1, 0)]), Vector(path[min(i + 1, n - 1)])
        d = (p1 - p0).normalized()
        a.append((x - d.y * t / 2, y + d.x * t / 2))
        b.append((x + d.y * t / 2, y - d.x * t / 2))
    return plate(a + b[::-1], w, c, r)


def arc_band(f0, f1, hc, ri, ro, a0, a1, n=10, r=0.0):
    """Part of a ring around the forward axis (sight hoods): centre height hc, radii ri..ro, angles in degrees (0 = right, 90 = up)."""
    verts, faces = [], []
    for k in range(n + 1):
        a = math.radians(a0 + (a1 - a0) * k / n)
        c, s = math.cos(a), math.sin(a)
        verts += [P(f0, hc + ri * s, r + ri * c), P(f0, hc + ro * s, r + ro * c), P(f1, hc + ro * s, r + ro * c), P(f1, hc + ri * s, r + ri * c)]
    for k in range(n):
        for j in range(4):
            p, q = k * 4 + j, k * 4 + (j + 1) % 4
            faces.append([p, q, q + 4, p + 4])
    faces.append([0, 1, 2, 3])
    faces.append([n * 4 + j for j in range(4)])
    return verts, faces, 30.0


def rail(M, part, f0, f1, h, w=21, down=False, r=0.0):
    s = -1 if down else 1
    M.add(brick(f0, f1, h, h + s * 3, 15.6, r), part)
    f = f0 + 2
    while f + 5.5 <= f1:
        M.add(brick(f, f + 5.5, h + s * 3, h + s * 6.5, w, r), part)
        f += 10


class Model:
    def __init__(self, name, kind):
        self.name, self.kind = name, kind
        self.parts, self.origins, self.atts = {}, {}, {}

    def add(self, piece, part, role=None, mirror=False, both=False):
        if both:
            self.add(piece, part, role)
            self.add(piece, part, role, mirror=True)
            return
        verts, faces, thr = piece
        verts = [Vector(v) for v in verts]
        if mirror:
            verts = [Vector((-v.x, v.y, v.z)) for v in verts]
        bm = bmesh.new()
        bv = [bm.verts.new(v) for v in verts]
        for f in faces:
            bm.faces.new([bv[i] for i in f])
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
        bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-4)
        bm.normal_update()
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.normal_update()
        cen = sum((v.co for v in bm.verts), Vector()) / max(1, len(bm.verts))
        if sum(f.calc_area() * f.normal.dot(f.calc_center_median() - cen) for f in bm.faces) < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        bm.verts.index_update()
        Pt = self.parts.setdefault(part, dict(role=role or "Metal", verts=[], faces=[], thr=[]))
        base = len(Pt["verts"])
        Pt["verts"] += [v.co.copy() for v in bm.verts]
        for f in bm.faces:
            Pt["faces"].append([base + v.index for v in f.verts])
            Pt["thr"].append(thr)
        bm.free()

    def origin(self, part, f, h, r=0.0):
        self.origins[part] = P(f, h, r)

    def att(self, name, f, h, r=0.0):
        self.atts[name] = P(f, h, r)

    def _origin_of(self, part):
        if part in self.origins:
            return self.origins[part]
        base = part.rsplit("_", 1)[0]
        return self.origins.get(base, next(iter(self.origins.values()), Vector()))

    def build(self, mats):
        rot = lambda v: Vector((-v.x, -v.y, v.z)) * MM
        root = rot(next(iter(self.origins.values()), Vector()))
        objs, rows = [], []
        for part, Pt in self.parts.items():
            o = rot(self._origin_of(part))
            me = bpy.data.meshes.new(part)
            me.from_pydata([rot(v) - o for v in Pt["verts"]], [], Pt["faces"])
            bm = bmesh.new()
            bm.from_mesh(me)
            lay = bm.faces.layers.float.new("thr")
            bm.faces.ensure_lookup_table()
            for f in bm.faces:
                f[lay] = Pt["thr"][f.index]
                f.smooth = True
            bmesh.ops.triangulate(bm, faces=bm.faces)
            for e in bm.edges:
                if len(e.link_faces) == 2:
                    e.smooth = math.degrees(e.calc_face_angle()) <= min(f[lay] for f in e.link_faces)
            uv = bm.loops.layers.uv.new("UVMap")
            for f in bm.faces:
                ax = max(range(3), key=lambda i: abs(f.normal[i]))
                i, j = [(1, 2), (0, 2), (0, 1)][ax]
                for l in f.loops:
                    w = l.vert.co + o
                    l[uv].uv = (w[i] / G.UV_REPEAT, w[j] / G.UV_REPEAT)
            bm.faces.layers.float.remove(lay)
            tris = len(bm.faces)
            zero = sum(1 for f in bm.faces if f.calc_area() < 1e-10)
            bm.to_mesh(me)
            bm.free()
            me.materials.append(mats[Pt["role"]])
            ob = bpy.data.objects.new(part, me)
            ob.location = o - root
            ob["role"] = Pt["role"]
            bpy.context.scene.collection.objects.link(ob)
            objs.append(ob)
            rb = lambda v: [round(v.x, 3), round(v.z, 3), round(-v.y, 3)]
            rows.append(dict(model=self.name, kind=self.kind, object=part, role=Pt["role"], tris=tris, position=rb(o - root), ok=zero == 0))
        for name, p in self.atts.items():
            e = bpy.data.objects.new(name, None)
            e.empty_display_size = 0.05
            e.location = rot(p) - root
            bpy.context.scene.collection.objects.link(e)
            objs.append(e)
            rb = lambda v: [round(v.x, 3), round(v.z, 3), round(-v.y, 3)]
            rows.append(dict(model=self.name, kind=self.kind, object=name, role="Attachment", tris=0, position=rb(e.location), ok=True))
        return objs, rows


def materials():
    mats = {}
    for role, c in COLORS.items():
        m = bpy.data.materials.new(role)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*c, 1)
        metal = role in ("Metal", "Brass")
        b.inputs["Metallic"].default_value = 0.85 if metal else 0.0
        b.inputs["Roughness"].default_value = 0.42 if metal else (0.25 if role in ("Glass", "Lens") else 0.6)
        mats[role] = m
    return mats


def run(models, render=True, res=700, views=None, samples=32, tag=""):
    os.makedirs(os.path.join(OUT, "renders"), exist_ok=True)
    allrows, shots = [], []
    for M in models:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        objs, rows = M.build(materials())
        allrows += rows
        tot = sum(x["tris"] for x in rows)
        print(f"{M.name:22s} {tot:5d}  " + " ".join(f"{x['object']}={x['tris']}" for x in rows if x["tris"]) + ("" if all(x["ok"] for x in rows) else "  !! bad faces"))
        for o in objs:
            o.select_set(True)
        bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, M.name + ".fbx"), use_selection=True, apply_scale_options='FBX_SCALE_ALL',
                                 axis_forward='-Z', axis_up='Y', object_types={'MESH', 'EMPTY'}, bake_anim=False, add_leaf_bones=False,
                                 use_custom_props=True)
        if not render:
            continue
        s = bpy.context.scene
        s.render.engine = 'CYCLES'
        s.cycles.samples = samples
        s.cycles.use_denoising = True
        s.render.resolution_x, s.render.resolution_y = res, int(res * 0.6)
        s.view_settings.view_transform = 'Standard'
        w = bpy.data.worlds.new("W")
        s.world = w
        w.use_nodes = True
        w.node_tree.nodes["Background"].inputs[0].default_value = (0.75, 0.77, 0.8, 1)
        w.node_tree.nodes["Background"].inputs[1].default_value = 0.8
        pts = [o.matrix_world @ v.co for o in objs if o.type == 'MESH' for v in o.data.vertices]
        lo = Vector((min(p[i] for p in pts) for i in range(3)))
        hi = Vector((max(p[i] for p in pts) for i in range(3)))
        c, size = (lo + hi) / 2, max((hi - lo).y, (hi - lo).z * 1.7, (hi - lo).x * 1.7)
        tgt = bpy.data.objects.new("T", None)
        tgt.location = c
        s.collection.objects.link(tgt)
        sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", 'SUN'))
        sun.data.energy, sun.data.angle = 3.5, 0.5
        sun.location = c + Vector((3, 1.5, 4))
        s.collection.objects.link(sun)
        sun.constraints.new('TRACK_TO').target = tgt
        cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
        cam.data.type = 'ORTHO'
        cam.data.ortho_scale = size * 1.25
        s.collection.objects.link(cam)
        s.camera = cam
        cam.constraints.new('TRACK_TO').target = tgt
        for vn, d in (views or (("side", Vector((1, 0.0, 0.08))), ("angle", Vector((0.75, 0.75, 0.5))))):
            cam.location = c + d.normalized() * 20
            p = os.path.join(OUT, "renders", f"{M.name}_{tag}{vn}.png")
            s.render.filepath = p
            bpy.ops.render.render(write_still=True)
            shots.append(p)
    json.dump(allrows, open(os.path.join(OUT, "weapons.json"), "w"), indent=1)
    return allrows, shots
