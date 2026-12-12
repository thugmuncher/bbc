"""Black DayZ-style plate carrier for a blocky Roblox R15 character.

Run:  python3 build_plate_carrier.py [--no-render]
Units: 1 Blender unit = 1 stud. Character faces -Y, Z is up.
Torso reference (UpperTorso + LowerTorso): x -1..1, y -0.5..0.5, z 0..2.
"""
import sys, os, math
import bpy, bmesh
from mathutils import Vector

OUT = os.path.dirname(os.path.abspath(__file__))
RENDER = "--no-render" not in sys.argv

# linear vertex-colour tones (all near black)
FABRIC = (0.030, 0.031, 0.033)
WEBBING = (0.016, 0.016, 0.017)
VELCRO = (0.050, 0.050, 0.052)
PLASTIC = (0.010, 0.010, 0.010)
PAD = (0.022, 0.023, 0.025)

X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
FRONT = dict(U=X, V=Z, N=-Y)
BACK = dict(U=-X, V=Z, N=Y)
RIGHT = dict(U=Y, V=Z, N=X)


# ---------------------------------------------------------------- helpers
def offset_poly(pts, a):
    """Inward offset of a 2D polygon (any winding) by distance a."""
    n = len(pts)
    area = sum(pts[i][0] * pts[(i + 1) % n][1] - pts[(i + 1) % n][0] * pts[i][1] for i in range(n))
    s = 1.0 if area > 0 else -1.0
    out = []
    for i in range(n):
        p0, p1, p2 = pts[i - 1], pts[i], pts[(i + 1) % n]
        e1 = Vector((p1[0] - p0[0], p1[1] - p0[1])).normalized()
        e2 = Vector((p2[0] - p1[0], p2[1] - p1[1])).normalized()
        n1 = Vector((-e1.y, e1.x)) * s
        n2 = Vector((-e2.y, e2.x)) * s
        m = (n1 + n2) / max(1.0 + n1.dot(n2), 0.3)
        out.append((p1[0] + m.x * a, p1[1] + m.y * a))
    # collapse edges that inverted (offset larger than a corner radius)
    for _ in range(4):
        for i in range(n):
            j = (i + 1) % n
            o = Vector((pts[j][0] - pts[i][0], pts[j][1] - pts[i][1]))
            d = Vector((out[j][0] - out[i][0], out[j][1] - out[i][1]))
            if o.dot(d) < 0:
                mid = ((out[i][0] + out[j][0]) / 2, (out[i][1] + out[j][1]) / 2)
                out[i] = out[j] = mid
    return out


def mirror_half(half):
    """half: right-side points from bottom centre (x=0) to top centre (x=0)."""
    left = [(-x, z) for x, z in reversed(half[1:-1])]
    return half + left


def rrect(w, h, r, seg=2, cx=0.0, cy=0.0):
    pts = []
    for (sx, sy, a0) in ((1, -1, -90), (1, 1, 0), (-1, 1, 90), (-1, -1, 180)):
        ox, oy = cx + sx * (w / 2 - r), cy + sy * (h / 2 - r)
        for k in range(seg + 1):
            a = math.radians(a0 + 90 * k / seg)
            pts.append((ox + r * math.cos(a), oy + r * math.sin(a)))
    return pts


def round_path(pts, r, seg=3):
    pts = [Vector(p) for p in pts]
    out = [pts[0]]
    for i in range(1, len(pts) - 1):
        p0, p1, p2 = pts[i - 1], pts[i], pts[i + 1]
        d1, d2 = (p0 - p1).normalized(), (p2 - p1).normalized()
        ang = d1.angle(d2)
        t = min(r / math.tan(ang / 2), (p0 - p1).length * 0.45, (p2 - p1).length * 0.45)
        a, b = p1 + d1 * t, p1 + d2 * t
        for k in range(seg + 1):
            u = k / seg
            out.append((1 - u) ** 2 * a + 2 * u * (1 - u) * p1 + u ** 2 * b)
    out.append(pts[-1])
    return out


class Builder:
    def __init__(self):
        self.verts, self.faces, self.cols, self.thr = [], [], [], []

    def add(self, piece, col, mirror=False, both=False):
        if both:
            self.add(piece, col)
            self.add(piece, col, mirror=True)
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
        s = 0.0
        for f in bm.faces:
            c = f.calc_center_median()
            s += f.calc_area() * f.normal.dot(Vector((c.x, c.y, 0)))
        if s < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        bm.verts.index_update()
        base = len(self.verts)
        self.verts += [v.co.copy() for v in bm.verts]
        for f in bm.faces:
            self.faces.append([base + v.index for v in f.verts])
            self.cols.append(col)
            self.thr.append(thr)
        bm.free()

    def build(self, name, origin):
        me = bpy.data.meshes.new(name)
        o = Vector(origin)
        me.from_pydata([v - o for v in self.verts], [], self.faces)
        ca = me.color_attributes.new("Col", 'FLOAT_COLOR', 'CORNER')
        for p in me.polygons:
            c = self.cols[p.index]
            for li in p.loop_indices:
                ca.data[li].color = (c[0], c[1], c[2], 1.0)
        ta = me.attributes.new("thr", 'FLOAT', 'FACE')
        for p in me.polygons:
            ta.data[p.index].value = self.thr[p.index]
        ob = bpy.data.objects.new(name, me)
        ob.location = o
        bpy.context.scene.collection.objects.link(ob)
        return ob


def slab(O, U, V, N, outline, depth, c=0.02, inset=0.0, puff=0.0):
    """Extrude a 2D outline (in U,V) out along N; chamfered rim, optional pillow. No back face."""
    O = Vector(O)
    rings = [(0.0, 0.0), (0.0, depth - c), (c, depth)]
    if inset > 0:
        rings.append((c + inset, depth + puff))
    verts, faces = [], []
    n = len(outline)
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
    """Strap swept along path. W = full width vector, t = thickness (outward)."""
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
        for j in range(k - 1 if not inner else k):
            a, b = i * k + j, i * k + (j + 1) % k
            faces.append([a, b, b + k, a + k])
    faces.append(list(range(k)))
    faces.append([(len(path) - 1) * k + j for j in range(k)])
    return verts, faces, 36.0


def molle_row(O, U, V, N, loops, pitch=0.135, h=0.10, d0=0.003, d1=0.015):
    """One row of PALS webbing: bulging loops between stitch lines. Open back."""
    O = Vector(O)
    xs = []
    L = loops * pitch
    for k in range(loops):
        x0 = -L / 2 + k * pitch
        xs += [(x0, d0), (x0 + 0.22 * pitch, d1), (x0 + 0.78 * pitch, d1)]
    xs.append((L / 2, d0))
    verts, faces = [], []
    for x, d in xs:
        b = O + U * x
        verts += [b + V * h / 2, b + V * h / 2 + N * d, b - V * h / 2 + N * d, b - V * h / 2]
    for i in range(len(xs) - 1):
        a, b = i * 4, i * 4 + 4
        for j in range(3):
            faces.append([a + j, b + j, b + j + 1, a + j + 1])
    faces.append([0, 1, 2, 3])
    e = (len(xs) - 1) * 4
    faces.append([e, e + 1, e + 2, e + 3])
    return verts, faces, 30.0


# ---------------------------------------------------------------- carrier
def build_carrier():
    B = Builder()

    # --- front plate bag (vest-style yoke with neck scoop)
    fh = [(0, 0.30), (0.62, 0.30), (0.72, 0.32), (0.78, 0.38), (0.80, 0.46), (0.80, 1.34),
          (0.95, 1.52), (0.95, 1.84), (0.93, 1.86), (0.58, 1.86), (0.55, 1.84),
          (0.40, 1.76), (0.20, 1.74), (0, 1.74)]
    B.add(slab((0, -0.5, 0), outline=mirror_half(fh), depth=0.14, c=0.03, inset=0.06, puff=0.015, **FRONT), FABRIC)

    # --- back plate bag
    bh = [(0, 0.26), (0.62, 0.26), (0.72, 0.28), (0.78, 0.34), (0.80, 0.42), (0.80, 1.40),
          (0.95, 1.56), (0.95, 1.84), (0.93, 1.86), (0.58, 1.86), (0.55, 1.85),
          (0.40, 1.79), (0.20, 1.78), (0, 1.78)]
    B.add(slab((0, 0.5, 0), outline=mirror_half(bh), depth=0.14, c=0.03, inset=0.06, puff=0.015, **BACK), FABRIC)

    # --- cummerbund (right side, mirrored)
    cz0, ch = 0.42, 0.63
    cpath = round_path([(0.50, -0.652, cz0), (0.80, -0.652, cz0), (1.006, -0.44, cz0),
                        (1.006, 0.44, cz0), (0.80, 0.585, cz0), (0.70, 0.585, cz0)], 0.06)
    B.add(ribbon(cpath, (0, 0, ch), 0.04, c=0.014), FABRIC, both=True)
    for zc in (0.52, 0.735, 0.95):
        B.add(molle_row((1.045, 0, zc), loops=6, d1=0.013, **RIGHT), WEBBING, both=True)

    # --- kangaroo flap over the cummerbund ends
    B.add(slab((0, -0.65, 0.72), outline=rrect(1.26, 0.72, 0.06), depth=0.055, c=0.02, inset=0.05, puff=0.008, **FRONT), FABRIC)
    for zc in (0.50, 0.70, 0.90):
        B.add(molle_row((0, -0.712, zc), loops=8, **FRONT), WEBBING)

    # --- upper front: one MOLLE row + velcro ID field
    B.add(molle_row((0, -0.654, 1.21), loops=10, **FRONT), WEBBING)
    B.add(slab((0, -0.654, 1.49), outline=rrect(1.0, 0.30, 0.025), depth=0.012, c=0.005, **FRONT), VELCRO)

    # --- back MOLLE field
    for k in range(6):
        B.add(molle_row((0, 0.654, 0.45 + 0.2 * k), loops=10, **BACK), WEBBING)

    # --- drag handle
    hp = round_path([(-0.30, 0.652, 1.60), (-0.23, 0.705, 1.60), (0.23, 0.705, 1.60), (0.30, 0.652, 1.60)], 0.04)
    B.add(ribbon(hp, (0, 0, 0.10), 0.022, c=0.007, inner=True), WEBBING)
    for sx in (-1, 1):
        B.add(slab((sx * 0.335, 0.654, 1.65), outline=rrect(0.13, 0.15, 0.015, seg=1), depth=0.016, c=0.006, **BACK), WEBBING)

    # --- shoulder straps + pads (right side, mirrored)
    yz = lambda p: Vector((0, p.y, p.z - 1.0))
    sx0, sw = 0.62, 0.30
    B.add(ribbon([(sx0, -0.658, 1.40), (sx0, -0.658, 1.60), (sx0, -0.658, 1.77)], (sw, 0, 0), 0.035, hint=yz), WEBBING, both=True)
    B.add(ribbon([(sx0, 0.658, 1.56), (sx0, 0.658, 1.77)], (sw, 0, 0), 0.035, hint=yz), WEBBING, both=True)
    ppath = round_path([(0.60, -0.660, 1.72), (0.60, -0.660, 1.85), (0.60, -0.52, 2.012),
                        (0.60, 0.52, 2.012), (0.60, 0.660, 1.85), (0.60, 0.660, 1.72)], 0.07)
    B.add(ribbon(ppath, (0.355, 0, 0), 0.075, c=0.025, inner=True, hint=yz), PAD, both=True)
    # elastic keeper bands across the pad top
    for y0 in (-0.24, 0.16):
        B.add(ribbon([(0.59, y0, 2.080), (0.59, y0 + 0.08, 2.080)], (0.375, 0, 0), 0.016, c=0.006, hint=yz), WEBBING, both=True)

    # --- side-release buckles on the front straps
    B.add(slab((0.77, -0.692, 1.55), outline=rrect(0.33, 0.15, 0.03), depth=0.04, c=0.012, **FRONT), PLASTIC, both=True)
    B.add(slab((0.77, -0.730, 1.55), outline=rrect(0.15, 0.09, 0.02, seg=1), depth=0.016, c=0.006, **FRONT), PLASTIC, both=True)

    return B.build("PlateCarrier", (0, 0, 1.2))


def pouch(B, O, frame, w, h, d, lid_h, strap=True):
    O = Vector(O)
    V, N = frame["V"], frame["N"]
    B.add(slab(O, outline=rrect(w, h, 0.04), depth=d, c=0.03, inset=0.04, puff=0.01, **frame), FABRIC)
    B.add(slab(O + V * (h / 2 - lid_h / 2 + 0.012), outline=rrect(w + 0.03, lid_h, 0.04), depth=d + 0.028, c=0.03, **frame), FABRIC)
    if strap:
        B.add(slab(O + V * (h / 2 - lid_h - 0.01) + N * (d + 0.006), outline=rrect(0.10, 0.13, 0.015, seg=1), depth=0.02, c=0.006, **frame), WEBBING)


def build_pouches():
    objs = []
    B = Builder()
    for x in (-0.39, 0.0, 0.39):
        pouch(B, (x, -0.708, 0.70), FRONT, 0.35, 0.60, 0.15, 0.24)
    objs.append(B.build("MagPouches", (0, -0.708, 0.70)))

    B = Builder()
    O = Vector((0, 0.662, 0.72))
    pouch(B, O, BACK, 1.00, 0.50, 0.20, 0.20, strap=False)
    for sx in (-0.26, 0.26):
        B.add(slab(O + X * sx + Z * 0.0 + Y * 0.20, outline=rrect(0.09, 0.44, 0.01, seg=1, cy=-0.04), depth=0.036, c=0.006, **BACK), WEBBING)
        B.add(slab(O + X * sx - Z * 0.02 + Y * 0.232, outline=rrect(0.15, 0.10, 0.02, seg=1), depth=0.022, c=0.008, **BACK), PLASTIC)
    objs.append(B.build("UtilityPouch", O))
    return objs


# ---------------------------------------------------------------- finishing
def finish(ob, mat):
    me = ob.data
    me.materials.append(mat)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    lay = bm.faces.layers.float["thr"]
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        if len(e.link_faces) == 2:
            t = min(f[lay] for f in e.link_faces)
            e.smooth = math.degrees(e.calc_face_angle()) <= t
    bm.to_mesh(me)
    bm.free()
    me.attributes.remove(me.attributes["thr"])
    bpy.context.view_layer.objects.active = ob
    for o in bpy.context.scene.objects:
        o.select_set(o is ob)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.01)
    bpy.ops.object.mode_set(mode='OBJECT')


def check(ob):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    tris = len(bm.faces)
    zero = sum(1 for f in bm.faces if f.calc_area() < 1e-8)
    loose = sum(1 for v in bm.verts if not v.link_faces)
    multi = sum(1 for e in bm.edges if len(e.link_faces) > 2)
    bb = [Vector(c) for c in ob.bound_box]
    size = Vector((max(c.x for c in bb) - min(c.x for c in bb), max(c.y for c in bb) - min(c.y for c in bb), max(c.z for c in bb) - min(c.z for c in bb)))
    bm.free()
    print(f"{ob.name:14s} tris={tris:5d} zero_area={zero} loose={loose} nonmanifold>2={multi} "
          f"size(studs) X={size.x:.2f} Y={size.y:.2f} Z={size.z:.2f} origin={tuple(round(v, 3) for v in ob.location)}")
    return tris


def make_material():
    mat = bpy.data.materials.new("Carrier_Black")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    col = nt.nodes.new("ShaderNodeVertexColor")
    col.layer_name = "Col"
    nt.links.new(col.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.82
    bsdf.inputs["Metallic"].default_value = 0.0
    return mat


def mannequin():
    mat = bpy.data.materials.new("Mannequin")
    mat.use_nodes = True
    mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.16, 0.15, 0.14, 1)
    mat.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.9
    parts = []
    for name, c, s in (("Torso", (0, 0, 1), (2, 1, 2)), ("ArmR", (1.5, 0, 1), (1, 1, 2)), ("ArmL", (-1.5, 0, 1), (1, 1, 2)),
                       ("LegR", (0.5, 0, -1), (1, 1, 2)), ("LegL", (-0.5, 0, -1), (1, 1, 2))):
        bpy.ops.mesh.primitive_cube_add(size=1, location=c)
        o = bpy.context.object
        o.scale = s
        o.name = "MQ_" + name
        parts.append(o)
    bpy.ops.mesh.primitive_cylinder_add(radius=0.6, depth=1.2, location=(0, 0, 2.6), vertices=32)
    h = bpy.context.object
    h.name = "MQ_Head"
    b = h.modifiers.new("b", 'BEVEL')
    b.width, b.segments = 0.18, 4
    for p in h.data.polygons:
        p.use_smooth = True
    parts.append(h)
    for o in parts:
        o.data.materials.append(mat)
    return parts


def setup_render():
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.samples = 40
    s.cycles.use_denoising = True
    s.render.resolution_x = s.render.resolution_y = 900
    s.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new("W")
    s.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.62, 0.64, 0.68, 1)
    bg.inputs[1].default_value = 1.0

    def light(name, kind, loc, energy, size=4):
        d = bpy.data.lights.new(name, kind)
        d.energy = energy
        if kind == 'AREA':
            d.size = size
        o = bpy.data.objects.new(name, d)
        o.location = loc
        s.collection.objects.link(o)
        c = o.constraints.new('TRACK_TO')
        c.target = bpy.data.objects["PlateCarrier"]
        return o
    light("Key", 'AREA', (4, -6, 6), 700)
    light("Fill", 'AREA', (-6, -3, 2), 300)
    light("Back", 'AREA', (-4, 7, 6), 700)
    light("Side", 'AREA', (7, 2, 2), 400)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    s.collection.objects.link(cam)
    s.camera = cam
    tgt = bpy.data.objects.new("CamTarget", None)
    s.collection.objects.link(tgt)
    c = cam.constraints.new('TRACK_TO')
    c.target = tgt
    return cam, tgt


def shot(cam, tgt, name, loc, look=(0, 0, 1.1), lens=70):
    cam.location = loc
    tgt.location = look
    cam.data.lens = lens
    bpy.context.scene.render.filepath = os.path.join(OUT, "renders", name + ".png")
    bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = make_material()
    carrier = build_carrier()
    pouches = build_pouches()
    gear = [carrier] + pouches
    total = 0
    for o in gear:
        finish(o, mat)
        total += check(o)
    print("TOTAL tris:", total)

    att = bpy.data.objects.new("BodyFrontAttachment_Att", None)
    att.empty_display_size = 0.2
    att.location = (0, -0.5, 1.2)
    bpy.context.scene.collection.objects.link(att)
    att.parent = carrier
    att.matrix_parent_inverse = carrier.matrix_world.inverted()

    # export (gear only)
    for o in bpy.context.scene.objects:
        o.select_set(o in gear or o is att)
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, "PlateCarrier_Black.fbx"), use_selection=True,
                             apply_scale_options='FBX_SCALE_ALL', axis_forward='-Z', axis_up='Y',
                             object_types={'MESH', 'EMPTY'}, bake_anim=False, add_leaf_bones=False,
                             mesh_smooth_type='FACE', colors_type='LINEAR', use_mesh_modifiers=True)

    mq = mannequin()
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "PlateCarrier_Black.blend"))

    if RENDER:
        cam, tgt = setup_render()
        only = [a for a in sys.argv if a.startswith("--only=")]
        only = only[0][7:].split(",") if only else None
        views = [
            ("01_front", (0, -9, 1.3), (0, 0, 1.1), 70),
            ("02_back", (0, 9, 1.3), (0, 0, 1.1), 70),
            ("03_side", (9, 0, 1.3), (0, 0, 1.1), 70),
            ("04_three_quarter_front", (5.5, -7, 3.2), (0, 0, 1.1), 70),
            ("05_three_quarter_back", (-5.5, 7, 3.2), (0, 0, 1.1), 70),
            ("06_gameplay_distance", (6, -14, 5), (0, 0, 0.6), 50),
            ("07_top", (0, -3.5, 9), (0, 0, 1.6), 70),
        ]
        for v in views:
            if only is None or v[0][:2] in only:
                shot(cam, tgt, *v)
        bpy.data.objects["MQ_ArmR"].hide_render = True
        if only is None or "10" in only:
            shot(cam, tgt, "10_side_no_arm", (9, -1.5, 1.6), (0, 0, 1.1), 70)
        bpy.data.objects["MQ_ArmR"].hide_render = False
        for p in pouches:
            p.hide_render = True
        for v in (("08_bare_front", (4.5, -7.5, 2.6), (0, 0, 1.1), 70), ("09_bare_back", (-4.5, 7.5, 2.6), (0, 0, 1.1), 70)):
            if only is None or v[0][:2] in only:
                shot(cam, tgt, *v)


if __name__ == "__main__":
    main()
