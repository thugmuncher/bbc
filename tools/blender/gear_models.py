"""Builds every gear model (helmets, masks, vests, backpacks, clothing layers)
around the blocky R15 body, renders preview sheets, and exports:

  assets/models/GearModels.fbx      -> import in Studio (see README)
  src/shared/GearMeshData.luau       -> where each piece sits on the body

Run with Blender's Python (headless works):
  blender -b -P tools/blender/gear_models.py -- [--no-render]
  or: python -c "import bpy" available ->  python tools/blender/gear_models.py

Conventions
-----------
All positions below are written in ROBLOX space: x right, y up, z BACK
(the character faces -z), 1 unit = 1 stud. They are converted to Blender
space (z up, character facing +y) when geometry is made; the FBX exporter's
default axes (forward -Z, up Y) turn it back into Roblox space.

Each exported mesh is centred on its own bounding box (that's how Studio
imports MeshParts). Items are lists of pieces: a mesh, the body part it's
welded to, a colour role, and its offset from that body part's centre.

Roles (coloured in GearService):
  Skin   camo / colour of the item     Plain  patrol two-tone panels
  Dark   webbing, straps, padding      Metal  buckles, frames, mounts
  Glass  visors                        Lens   night vision lenses
  Fur    parka fur                     Rubber gas mask
  Leather boots                        Sole   sneakers
  Bedroll sleeping mats
"""

import math
import os
import sys

import bpy  # noqa: E402  (bpy must be imported before bmesh)
import bmesh
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_FBX = os.path.join(ROOT, "assets", "models", "GearModels.fbx")
OUT_LUAU = os.path.join(ROOT, "src", "shared", "GearMeshData.luau")
RENDER_DIR = os.environ.get("GEAR_RENDER_DIR", os.path.join(ROOT, "assets", "models", "previews"))
CAMO_DIR = os.path.join(ROOT, "assets", "camo")
UV_STUDS = 2.5  # one repeat of a camo texture covers this many studs

# Blocky R15 body at scale 1 (sizes x, y, z) and rest-pose centres.
PARTS = {
    "Head": ((1.2, 1.2, 1.2), (0, 5.31, 0)),
    "UpperTorso": ((2, 1.6, 1), (0, 3.91, 0)),
    "LowerTorso": ((2, 0.4, 1), (0, 2.91, 0)),
    "LeftUpperArm": ((1, 1.17, 1), (-1.5, 4.125, 0)),
    "LeftLowerArm": ((1, 1.05, 1), (-1.5, 3.015, 0)),
    "LeftHand": ((1, 0.3, 1), (-1.5, 2.34, 0)),
    "RightUpperArm": ((1, 1.17, 1), (1.5, 4.125, 0)),
    "RightLowerArm": ((1, 1.05, 1), (1.5, 3.015, 0)),
    "RightHand": ((1, 0.3, 1), (1.5, 2.34, 0)),
    "LeftUpperLeg": ((1, 1.22, 1), (-0.5, 2.1, 0)),
    "LeftLowerLeg": ((1, 1.19, 1), (-0.5, 0.895, 0)),
    "LeftFoot": ((1, 0.3, 1), (-0.5, 0.15, 0)),
    "RightUpperLeg": ((1, 1.22, 1), (0.5, 2.1, 0)),
    "RightLowerLeg": ((1, 1.19, 1), (0.5, 0.895, 0)),
    "RightFoot": ((1, 0.3, 1), (0.5, 0.15, 0)),
}


# --------------------------------------------------------------------------
# Space helpers
# --------------------------------------------------------------------------

def r2b(v):
    x, y, z = v
    return Vector((x, -z, y))


def b2r(v):
    return (v.x, v.z, -v.y)


def rot_b(rot):
    """Roblox YXZ euler (degrees) -> Blender rotation matrix (4x4).
    Matches CFrame.fromEulerAnglesYXZ(rx, ry, rz) in Luau."""
    rx, ry, rz = (math.radians(a) for a in rot)
    return Matrix.Rotation(ry, 4, "Z") @ Matrix.Rotation(rx, 4, "X") @ Matrix.Rotation(-rz, 4, "Y")


def rot_r(rot):
    """Same rotation as a 3x3 matrix acting on Roblox-space vectors."""
    rx, ry, rz = (math.radians(a) for a in rot)
    return Matrix.Rotation(ry, 3, "Y") @ Matrix.Rotation(rx, 3, "X") @ Matrix.Rotation(rz, 3, "Z")


def place(at=(0, 0, 0), rot=(0, 0, 0)):
    return Matrix.Translation(r2b(at)) @ rot_b(rot)


# --------------------------------------------------------------------------
# Mesh builder: primitives are added to one bmesh, all in Roblox space.
# --------------------------------------------------------------------------

class MB:
    def __init__(self):
        self.bm = bmesh.new()

    def _finish(self, verts, at, rot, bevel, angle=50):
        bm = self.bm
        bmesh.ops.transform(bm, matrix=place(at, rot), verts=verts)
        if bevel > 0:
            edges = set()
            for v in verts:
                for e in v.link_edges:
                    if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(angle):
                        edges.add(e)
            if edges:
                bmesh.ops.bevel(bm, geom=list(edges), offset=bevel, segments=2, affect="EDGES",
                                profile=0.5, clamp_overlap=True)

    def box(self, size, at=(0, 0, 0), rot=(0, 0, 0), bevel=0.03):
        w, h, d = size
        bevel = min(bevel, min(size) * 0.45)
        r = bmesh.ops.create_cube(self.bm, size=1.0, matrix=Matrix.Diagonal((w, d, h, 1)))
        self._finish(r["verts"], at, rot, bevel)
        return self

    def cyl(self, r, length, axis="y", at=(0, 0, 0), rot=(0, 0, 0), r2=None, segs=20, bevel=0.0):
        m = Matrix.Identity(4)
        if axis == "x":
            m = Matrix.Rotation(math.radians(90), 4, "Y")
        elif axis == "z":  # roblox z = blender y
            m = Matrix.Rotation(math.radians(90), 4, "X")
        res = bmesh.ops.create_cone(self.bm, cap_ends=True, segments=segs, radius1=r,
                                    radius2=r if r2 is None else r2, depth=length, matrix=m)
        self._finish(res["verts"], at, rot, bevel, angle=40)
        return self

    def dome(self, radii, at=(0, 0, 0), rot=(0, 0, 0), cut=-0.1, segs=(28, 16)):
        """Ellipsoid with everything below local y = cut removed and the hole
        closed. radii = (rx, ry, rz). cut is in the dome's own units (studs)."""
        bm = self.bm
        rx, ry, rz = radii
        res = bmesh.ops.create_uvsphere(bm, u_segments=segs[0], v_segments=segs[1], radius=1.0,
                                        matrix=Matrix.Diagonal((rx, rz, ry, 1)))
        verts = res["verts"]
        below = [v for v in verts if v.co.z < cut - 1e-4]
        # snap the ring just above the cut onto the cut plane for a clean rim
        bmesh.ops.delete(bm, geom=below, context="VERTS")
        verts = [v for v in verts if v.is_valid]
        lowest = min(v.co.z for v in verts)
        for v in verts:
            if abs(v.co.z - lowest) < 1e-4:
                v.co.z = cut
        boundary = [e for v in verts for e in v.link_edges if e.is_boundary]
        if boundary:
            bmesh.ops.holes_fill(bm, edges=list(set(boundary)), sides=0)
        self._finish(verts, at, rot, 0)
        return self

    def arc(self, radius, a0, a1, height, thick=0.06, at=(0, 0, 0), rot=(0, 0, 0), segs=None, rz=None):
        """Curved panel around the y axis. Angles in degrees, 0 = front (-z),
        90 = +x. rz lets the arc be elliptical (depth radius)."""
        bm = self.bm
        rz = radius if rz is None else rz
        n = segs or max(4, int(abs(a1 - a0) / 9))
        rows = []
        for i in range(n + 1):
            a = math.radians(a0 + (a1 - a0) * i / n)
            ring = []
            for (rr, rrz) in ((radius, rz), (radius + thick, rz + thick)):
                for y in (-height / 2, height / 2):
                    ring.append(bm.verts.new(r2b((rr * math.sin(a), y, -rrz * math.cos(a)))))
            rows.append(ring)  # [inner-bottom, inner-top, outer-bottom, outer-top]
        faces = []
        for i in range(n):
            a, b = rows[i], rows[i + 1]
            faces.append(bm.faces.new((a[0], b[0], b[1], a[1])))  # inner
            faces.append(bm.faces.new((a[2], a[3], b[3], b[2])))  # outer
            faces.append(bm.faces.new((a[1], b[1], b[3], a[3])))  # top
            faces.append(bm.faces.new((a[0], a[2], b[2], b[0])))  # bottom
        full = abs(abs(a1 - a0) - 360) < 1e-3
        if not full:
            for ring, flip in ((rows[0], False), (rows[-1], True)):
                q = (ring[0], ring[1], ring[3], ring[2])
                faces.append(bm.faces.new(q[::-1] if flip else q))
        verts = [v for r in rows for v in r]
        if full:
            bmesh.ops.remove_doubles(bm, verts=verts, dist=1e-4)
            verts = [v for v in verts if v.is_valid]
        bmesh.ops.recalc_face_normals(bm, faces=[f for f in faces if f.is_valid])
        self._finish(verts, at, rot, 0)
        return self


# --------------------------------------------------------------------------
# Mesh library
# --------------------------------------------------------------------------

MESHES = {}  # name -> function returning MB


def mesh(name):
    def deco(fn):
        MESHES[name] = fn
        return fn
    return deco


def shell(size, bevel=0.07):
    return MB().box(size, bevel=bevel)


# Clothing shells (slightly bigger than the body part they cover)
@mesh("ShellTorso")
def _():
    return shell((2.08, 1.64, 1.08), 0.07)


@mesh("ShellTorsoJacket")
def _():
    return shell((2.14, 1.68, 1.14), 0.09)


@mesh("ShellTorsoBulky")
def _():
    mb = shell((2.2, 1.7, 1.2), 0.12)
    for y in (-0.45, 0.0, 0.42):  # quilted parka ridges
        mb.box((2.22, 0.06, 1.22), at=(0, y, 0), bevel=0.025)
    return mb


@mesh("ShellArmU")
def _():
    return shell((1.07, 1.2, 1.07), 0.06)


@mesh("ShellArmUBulky")
def _():
    return shell((1.14, 1.22, 1.14), 0.1)


@mesh("ShellArmL")
def _():
    return shell((1.06, 1.0, 1.06), 0.06).box((1.1, 0.16, 1.1), at=(0, -0.44, 0), bevel=0.04)


@mesh("ShellArmLBulky")
def _():
    return shell((1.12, 1.0, 1.12), 0.09).box((1.08, 0.14, 1.08), at=(0, -0.48, 0), bevel=0.04)


@mesh("SleeveShort")
def _():
    return shell((1.08, 0.6, 1.08), 0.06).box((1.12, 0.1, 1.12), at=(0, -0.27, 0), bevel=0.03)


@mesh("ShellHip")
def _():
    return shell((2.08, 0.5, 1.08), 0.05)


@mesh("ShellLegU")
def _():
    return shell((1.04, 1.25, 1.06), 0.06)


@mesh("ShellLegUBaggy")
def _():
    return shell((1.08, 1.25, 1.12), 0.09)


@mesh("ShellLegL")
def _():
    return shell((1.04, 1.1, 1.05), 0.06).box((1.08, 0.14, 1.09), at=(0, -0.48, 0), bevel=0.04)


@mesh("ShellLegLBaggy")
def _():
    # bloused into the boots: wider at the knee, gathered at the ankle
    return shell((1.09, 0.9, 1.11), 0.09).box((1.02, 0.25, 1.03), at=(0, -0.5, 0), bevel=0.06)


# Clothing details
@mesh("PocketCargo")
def _():
    return MB().box((0.1, 0.42, 0.46), bevel=0.03).box((0.13, 0.13, 0.49), at=(0.015, 0.19, 0), bevel=0.03)


@mesh("PocketChest")
def _():
    return MB().box((0.46, 0.42, 0.07), bevel=0.025).box((0.49, 0.13, 0.1), at=(0, 0.18, -0.015), bevel=0.03)


@mesh("Zipper")
def _():
    return MB().box((0.07, 1.58, 0.04), bevel=0.015)


@mesh("ButtonStrip")
def _():
    mb = MB().box((0.12, 1.55, 0.03), bevel=0.01)
    for i in range(5):
        mb.cyl(0.035, 0.04, "z", at=(0, -0.6 + i * 0.3, -0.03), segs=10)
    return mb


@mesh("Collar")
def _():
    mb = MB()
    mb.box((1.42, 0.26, 0.1), at=(0, 0, 0.68), bevel=0.04)
    for s in (-1, 1):
        mb.box((0.1, 0.26, 1.3), at=(s * 0.68, 0, 0), bevel=0.04)
        mb.box((0.36, 0.24, 0.1), at=(s * 0.48, -0.01, -0.68), rot=(0, s * 12, 0), bevel=0.04)
    return mb


@mesh("FurCollar")
def _():
    mb = MB()
    mb.box((1.6, 0.32, 0.22), at=(0, 0, 0.72), bevel=0.09)
    for s in (-1, 1):
        mb.box((0.22, 0.32, 1.5), at=(s * 0.74, 0, 0), bevel=0.09)
        mb.box((0.5, 0.3, 0.22), at=(s * 0.5, -0.02, -0.72), rot=(0, s * 10, 0), bevel=0.09)
    return mb


@mesh("Hood")
def _():
    return MB().box((1.3, 0.55, 0.42), bevel=0.18).box((1.0, 0.3, 0.3), at=(0, 0.25, 0.05), bevel=0.12)


@mesh("HoodBig")
def _():
    return MB().box((1.45, 0.62, 0.5), bevel=0.22).box((1.15, 0.35, 0.36), at=(0, 0.28, 0.06), bevel=0.14)


@mesh("KangarooPocket")
def _():
    return MB().box((1.1, 0.42, 0.06), bevel=0.03)


@mesh("ParkaHem")
def _():
    return shell((2.24, 0.62, 1.26), 0.12)


@mesh("CoatTail")
def _():
    # U-shaped coat tail around one thigh (open on the inner side). Built for
    # the LEFT leg (outer side = -x); the right leg uses it turned 180 deg.
    mb = MB()
    mb.box((1.1, 1.05, 0.07), at=(0, 0, -0.6), bevel=0.025)
    mb.box((1.1, 1.05, 0.07), at=(0, 0, 0.6), bevel=0.025)
    mb.box((0.07, 1.05, 1.27), at=(-0.57, 0, 0), bevel=0.025)
    return mb


@mesh("Belt")
def _():
    return shell((2.12, 0.15, 1.12), 0.03)


@mesh("Buckle")
def _():
    return MB().box((0.26, 0.15, 0.05), bevel=0.015)


@mesh("KneePad")
def _():
    return MB().box((0.78, 0.5, 0.16), bevel=0.07).box((1.07, 0.09, 1.07), at=(0, 0, 0.05), bevel=0.02)


@mesh("ThighPlate")
def _():
    return MB().box((0.78, 0.62, 0.09), bevel=0.04)


@mesh("KneePatch")
def _():
    return MB().box((1.0, 0.46, 0.05), bevel=0.02)


@mesh("ShoulderPatch")
def _():
    return shell((1.1, 0.36, 1.1), 0.05)


@mesh("ArmPatch")
def _():
    return MB().box((0.03, 0.32, 0.42), bevel=0.01)


@mesh("Boot")
def _():
    mb = MB()
    mb.box((1.07, 0.11, 1.26), at=(0, -0.1, -0.08), bevel=0.03)  # sole
    mb.box((1.04, 0.55, 1.03), at=(0, 0.2, 0.02), bevel=0.07)  # shaft
    mb.box((1.04, 0.3, 0.42), at=(0, -0.0, -0.45), bevel=0.12)  # toe
    for i in range(3):
        mb.box((0.5, 0.025, 0.03), at=(0, 0.05 + i * 0.12, -0.53), bevel=0.0)  # laces
    return mb


@mesh("Sneaker")
def _():
    mb = MB()
    mb.box((1.06, 0.12, 1.2), at=(0, -0.1, -0.06), bevel=0.04)
    mb.box((1.03, 0.3, 1.02), at=(0, 0.08, 0.02), bevel=0.08)
    mb.box((1.03, 0.22, 0.4), at=(0, -0.02, -0.42), bevel=0.1)
    return mb


# Vests
@mesh("Plate")
def _():
    return MB().box((1.6, 1.15, 0.22), bevel=0.07)


@mesh("MolleRows")
def _():
    mb = MB()
    for i in range(4):
        mb.box((1.5, 0.045, 0.025), at=(0, -0.36 + i * 0.22, 0), bevel=0.0)
    return mb


@mesh("Cummerbund")
def _():
    return MB().box((1.95, 0.5, 0.12), bevel=0.04)


@mesh("VestStrap")
def _():
    return MB().box((0.36, 0.12, 1.55), bevel=0.04)


@mesh("ShoulderPad")
def _():
    return MB().box((0.5, 0.14, 0.62), bevel=0.06)


@mesh("MagPouch")
def _():
    mb = MB().box((0.34, 0.44, 0.22), bevel=0.04)
    mb.box((0.36, 0.13, 0.25), at=(0, 0.2, -0.01), bevel=0.04)
    mb.box((0.1, 0.12, 0.03), at=(0, 0.12, -0.13), bevel=0.0)
    return mb


@mesh("SmallPouch")
def _():
    return MB().box((0.3, 0.3, 0.18), bevel=0.04).box((0.32, 0.1, 0.2), at=(0, 0.12, -0.01), bevel=0.03)


@mesh("AdminPouch")
def _():
    return MB().box((0.62, 0.36, 0.1), bevel=0.03).box((0.64, 0.1, 0.12), at=(0, 0.15, -0.01), bevel=0.03)


@mesh("RadioPouch")
def _():
    return MB().box((0.32, 0.6, 0.26), bevel=0.05).cyl(0.025, 0.9, "y", at=(0.08, 0.7, 0), segs=8)


@mesh("GrenadePouch")
def _():
    return MB().cyl(0.14, 0.32, "y", segs=14, bevel=0.03).box((0.3, 0.08, 0.3), at=(0, 0.17, 0), bevel=0.03)


@mesh("ThroatGuard")
def _():
    return MB().arc(0.68, -42, 42, 0.3, thick=0.1)


@mesh("GroinFlap")
def _():
    return MB().box((0.72, 0.42, 0.1), bevel=0.05)


@mesh("DragHandle")
def _():
    return MB().box((0.4, 0.06, 0.04), at=(0, 0.1, 0)).box((0.06, 0.2, 0.04), at=(-0.17, 0, 0)).box((0.06, 0.2, 0.04), at=(0.17, 0, 0))


@mesh("RigPanel")
def _():
    return MB().box((1.55, 0.78, 0.12), bevel=0.04)


@mesh("XStraps")
def _():
    mb = MB()
    for s in (-1, 1):
        mb.box((0.26, 1.7, 0.06), rot=(0, 0, s * 32), bevel=0.02)
    return mb


@mesh("VestPanel")
def _():
    return MB().box((1.78, 1.32, 0.12), bevel=0.05)


@mesh("SoftVest")
def _():
    # stab / civilian vest: front and back panels joined over the shoulders
    mb = MB()
    mb.box((1.86, 1.36, 0.1), at=(0, -0.05, -0.64), bevel=0.05)
    mb.box((1.86, 1.36, 0.1), at=(0, -0.05, 0.64), bevel=0.05)
    for s in (-1, 1):
        mb.box((0.36, 0.1, 1.38), at=(s * 0.78, 0.86, 0), bevel=0.04)
    return mb


@mesh("VelcroStraps")
def _():
    mb = MB()
    for y in (-0.35, -0.12):
        mb.box((1.7, 0.1, 0.04), at=(0, y, 0), bevel=0.01)
    return mb


@mesh("Badge")
def _():
    return MB().box((0.22, 0.26, 0.03), bevel=0.01)


# Helmets and headwear (Head centre is the origin; head is a 1.2 cylinder-ish)
@mesh("HelmetMil")
def _():
    mb = MB().dome((0.8, 0.74, 0.84), at=(0, 0.1, 0.03), cut=-0.18)
    mb.arc(0.8, 55, 305, 0.3, thick=0.06, at=(0, -0.17, 0.03), rz=0.84)  # neck / ear skirt
    return mb


@mesh("HelmetBand")
def _():
    return MB().arc(0.82, 0, 360, 0.07, thick=0.025, at=(0, 0.14, 0.03), rz=0.86, segs=40)


@mesh("ChinStrap")
def _():
    mb = MB()
    for s in (-1, 1):
        mb.box((0.04, 0.62, 0.08), at=(s * 0.62, -0.28, -0.08), rot=(14, 0, 0), bevel=0.0)
    mb.box((1.2, 0.04, 0.08), at=(0, -0.6, -0.22), bevel=0.0)
    return mb


@mesh("HelmetFast")
def _():
    return MB().dome((0.76, 0.72, 0.8), at=(0, 0.12, 0.03), cut=-0.12)


@mesh("HelmetRails")
def _():
    mb = MB()
    for s in (-1, 1):
        mb.box((0.08, 0.14, 0.78), at=(s * 0.73, 0.03, 0.03), rot=(0, 0, s * -8), bevel=0.02)
    return mb


@mesh("Shroud")
def _():
    return MB().box((0.32, 0.17, 0.07), bevel=0.02)


@mesh("Counterweight")
def _():
    return MB().box((0.52, 0.3, 0.14), bevel=0.05)


@mesh("HelmetRiot")
def _():
    return MB().dome((0.84, 0.78, 0.88), at=(0, 0.08, 0.04), cut=-0.22)


@mesh("RiotVisor")
def _():
    return MB().arc(0.9, -78, 78, 0.78, thick=0.03, rz=0.94)


@mesh("NeckGuard")
def _():
    return MB().arc(0.84, 115, 245, 0.42, thick=0.1, rz=0.86)


@mesh("HelmetAltyn")
def _():
    mb = MB().dome((0.86, 0.8, 0.9), at=(0, 0.1, 0.04), cut=-0.25)
    for s in (-1, 1):
        mb.box((0.14, 0.52, 0.55), at=(s * 0.84, -0.28, 0.06), bevel=0.06)  # ear covers
    return mb


@mesh("AltynVisor")
def _():
    return MB().arc(0.95, -68, 68, 0.88, thick=0.11, rz=0.97)


@mesh("AltynSlit")
def _():
    return MB().arc(1.07, -42, 42, 0.12, thick=0.01, rz=1.09)


@mesh("Bolt")
def _():
    return MB().cyl(0.05, 0.06, "x", segs=10)


@mesh("NVGBody")
def _():
    mb = MB()
    for s in (-1, 1):
        mb.cyl(0.1, 0.34, "z", at=(s * 0.17, 0, 0), segs=16, bevel=0.015)
    mb.box((0.32, 0.15, 0.18), at=(0, 0.04, 0.04), bevel=0.03)
    mb.box((0.08, 0.32, 0.06), at=(0, 0.2, 0.1), bevel=0.01)  # arm up to the mount
    return mb


@mesh("NVGLens")
def _():
    mb = MB()
    for s in (-1, 1):
        mb.cyl(0.085, 0.03, "z", at=(s * 0.17, 0, 0), segs=16)
    return mb


@mesh("Beanie")
def _():
    mb = MB().dome((0.66, 0.6, 0.68), at=(0, 0.22, 0.02), cut=-0.16)
    mb.arc(0.66, 0, 360, 0.22, thick=0.06, at=(0, 0.04, 0.02), rz=0.68, segs=36)
    return mb


@mesh("ShemaghWrap")
def _():
    mb = MB().dome((0.67, 0.6, 0.69), at=(0, 0.2, 0.03), cut=-0.14)
    mb.box((0.55, 0.72, 0.1), at=(0, -0.38, 0.68), bevel=0.04)  # tail down the back
    mb.arc(0.65, -100, 100, 0.36, thick=0.08, at=(0, -0.34, 0), rz=0.67)  # face wrap
    return mb


# Masks
@mesh("GasMaskFace")
def _():
    return MB().box((0.92, 0.86, 0.32), bevel=0.14)


@mesh("GasMaskLenses")
def _():
    mb = MB()
    for s in (-1, 1):
        mb.cyl(0.16, 0.06, "z", at=(s * 0.22, 0, 0), segs=18)
    return mb


@mesh("GasMaskFilter")
def _():
    return MB().cyl(0.2, 0.3, "z", segs=18, bevel=0.03).cyl(0.12, 0.1, "z", at=(0, 0, 0.18), segs=14)


@mesh("MaskStraps")
def _():
    mb = MB()
    for y in (0.15, -0.2):
        mb.arc(0.63, 70, 290, 0.07, thick=0.02, at=(0, y, 0), rz=0.63)
    return mb


@mesh("BandanaFace")
def _():
    mb = MB().arc(0.64, -105, 105, 0.48, thick=0.05, rz=0.65)
    mb.box((0.42, 0.42, 0.05), at=(0, -0.3, -0.67), rot=(0, 0, 45), bevel=0.02)  # front tip
    mb.box((0.22, 0.16, 0.14), at=(0, 0.1, 0.67), bevel=0.05)  # knot
    return mb


@mesh("SkiMask")
def _():
    mb = MB().dome((0.65, 0.62, 0.66), at=(0, 0.1, 0), cut=0.1)  # above the eyes
    mb.arc(0.64, 0, 360, 0.52, thick=0.04, at=(0, -0.34, 0), segs=36)  # mouth + chin
    mb.arc(0.64, 60, 300, 0.24, thick=0.04, at=(0, 0.06, 0))  # sides + back at eye level
    return mb


# Backpacks (UpperTorso; their inner face sits at z = 0.56, front straps at -0.56)
@mesh("PackStrap")
def _():
    mb = MB()
    mb.box((0.26, 1.3, 0.07), at=(0, -0.05, 0), bevel=0.02)
    mb.box((0.34, 0.1, 0.24), at=(0, -0.62, 0.0), bevel=0.02)  # buckle
    return mb


@mesh("PackStrapTop")
def _():
    return MB().box((0.28, 0.08, 1.2), bevel=0.02)


@mesh("SchoolBag")
def _():
    mb = MB().box((1.3, 1.45, 0.5), bevel=0.18)
    mb.box((1.0, 0.6, 0.16), at=(0, -0.3, 0.3), bevel=0.08)
    return mb


@mesh("Duffle")
def _():
    mb = MB().cyl(0.42, 1.9, "x", segs=24, bevel=0.05)
    for s in (-1, 1):
        mb.cyl(0.44, 0.06, "x", at=(s * 0.92, 0, 0), segs=24)
    return mb


@mesh("DuffleStrap")
def _():
    return MB().box((0.18, 2.3, 0.06), bevel=0.02)


@mesh("HikingBody")
def _():
    mb = MB().box((1.3, 1.9, 0.7), bevel=0.2)
    mb.box((1.34, 0.3, 0.74), at=(0, 1.0, 0.02), bevel=0.12)  # lid
    return mb


@mesh("Bedroll")
def _():
    mb = MB().cyl(0.22, 1.5, "x", segs=20, bevel=0.03)
    for s in (-1, 1):
        mb.cyl(0.235, 0.06, "x", at=(s * 0.45, 0, 0), segs=20)
    return mb


@mesh("CompressionStraps")
def _():
    mb = MB()
    for s in (-1, 1):
        mb.box((0.1, 1.6, 0.04), at=(s * 0.35, 0, 0), bevel=0.0)
    return mb


@mesh("TortillaBag")
def _():
    mb = MB().box((1.5, 1.2, 0.55), bevel=0.26)
    mb.box((1.1, 0.6, 0.2), at=(0, -0.15, 0.32), bevel=0.1)
    return mb


@mesh("ALICEMain")
def _():
    mb = MB().box((1.55, 1.45, 0.75), bevel=0.14)
    mb.box((1.5, 0.45, 0.82), at=(0, 0.66, 0.03), bevel=0.12)  # lid flap
    return mb


@mesh("ALICEPocket")
def _():
    return MB().box((0.45, 0.6, 0.28), bevel=0.07).box((0.47, 0.16, 0.3), at=(0, 0.25, 0.0), bevel=0.05)


@mesh("ALICEFrame")
def _():
    mb = MB()
    for s in (-1, 1):
        mb.cyl(0.04, 1.9, "y", at=(s * 0.62, 0, 0), segs=10)
    mb.cyl(0.04, 1.3, "x", at=(0, -0.9, 0), segs=10)
    mb.cyl(0.04, 1.3, "x", at=(0, 0.3, 0), segs=10)
    return mb


@mesh("RucksackMain")
def _():
    mb = MB().box((1.85, 2.4, 0.95), bevel=0.2)
    mb.box((1.9, 0.4, 1.0), at=(0, 1.26, 0.01), bevel=0.15)  # lid
    mb.box((1.3, 0.9, 0.25), at=(0, -0.6, 0.57), bevel=0.1)  # front pocket
    return mb


@mesh("SidePocket")
def _():
    return MB().box((0.32, 1.0, 0.6), bevel=0.1)


# --------------------------------------------------------------------------
# Items: lists of pieces
# --------------------------------------------------------------------------

def P(m, part, role="Skin", at=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), side=None):
    return {"m": m, "p": part, "r": role, "at": at, "rot": rot, "s": scale, "side": side}


def both(m, base, role="Skin", at=(0, 0, 0), rot=(0, 0, 0), mirror_x=True, turn=False, scale=(1, 1, 1)):
    """Same piece on Left and Right body parts (base = 'UpperArm' etc.)."""
    x, y, z = at
    out = []
    for s, name in ((-1, "Left"), (1, "Right")):
        r = rot
        if turn and s == 1:
            r = (rot[0], rot[1] + 180, rot[2])
        out.append(P(m, name + base, role, (x * s if mirror_x else x, y, z), r, scale))
    return out


def sym(m, part, role="Skin", at=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    """Two copies on the same body part, mirrored across x."""
    x, y, z = at
    return [P(m, part, role, (-x, y, z), rot, scale), P(m, part, role, (x, y, z), (rot[0], -rot[1], -rot[2]), scale)]


def sleeves(kind="long", role_u="Skin", role_l="Skin"):
    if kind == "short":
        return both("SleeveShort", "UpperArm", role_u, (0, 0.29, 0))
    if kind == "bulky":
        return both("ShellArmUBulky", "UpperArm", role_u) + both("ShellArmLBulky", "LowerArm", role_l)
    return both("ShellArmU", "UpperArm", role_u) + both("ShellArmL", "LowerArm", role_l)


def legs(baggy=False, role_u="Skin", role_l="Skin", hip_role="Skin"):
    u = "ShellLegUBaggy" if baggy else "ShellLegU"
    l = "ShellLegLBaggy" if baggy else "ShellLegL"
    return ([P("ShellHip", "LowerTorso", hip_role, (0, 0.03, 0))]
            + both(u, "UpperLeg", role_u, (0.02, 0, 0)) + both(l, "LowerLeg", role_l, (0.02, 0.02, 0)))


def boots():
    return both("Boot", "Foot", "Leather", (0, 0.06, -0.02))


def sneakers():
    return both("Sneaker", "Foot", "Sole", (0, 0.02, -0.02))


def belt():
    return [P("Belt", "LowerTorso", "Dark", (0, 0.12, 0)), P("Buckle", "LowerTorso", "Metal", (0, 0.12, -0.575))]


def cargo_pockets(role="Skin"):
    return both("PocketCargo", "UpperLeg", role, (0.58, -0.2, 0), turn=True, mirror_x=True)


FRONT_N, FRONT_J, FRONT_B = -0.54, -0.57, -0.6  # shirt front surfaces

ITEMS = {}

# Tops
ITEMS["TShirt"] = [P("ShellTorso", "UpperTorso")] + sleeves("short")
ITEMS["Hoodie"] = ([P("ShellTorso", "UpperTorso"), P("Hood", "UpperTorso", at=(0, 0.92, 0.72)),
                    P("KangarooPocket", "UpperTorso", at=(0, -0.45, -0.57))] + sleeves())
ITEMS["Jacket"] = ([P("ShellTorsoJacket", "UpperTorso"), P("Collar", "UpperTorso", at=(0, 0.9, 0)),
                    P("Zipper", "UpperTorso", "Metal", (0, 0, -0.585))]
                   + [P("PocketChest", "UpperTorso", at=(s * 0.55, -0.45, -0.6)) for s in (-1, 1)] + sleeves("bulky"))
ITEMS["Parka"] = ([P("ShellTorsoBulky", "UpperTorso"), P("FurCollar", "UpperTorso", "Fur", (0, 0.92, 0)),
                   P("HoodBig", "UpperTorso", at=(0, 0.98, 0.78)), P("ParkaHem", "LowerTorso", at=(0, -0.12, 0)),
                   P("Zipper", "UpperTorso", "Dark", (0, 0, -0.615))]
                  + [P("PocketChest", "UpperTorso", at=(s * 0.55, -0.42, -0.63)) for s in (-1, 1)] + sleeves("bulky"))
ITEMS["Raincoat"] = ([P("ShellTorsoJacket", "UpperTorso"), P("Hood", "UpperTorso", at=(0, 0.93, 0.74)),
                      P("ButtonStrip", "UpperTorso", "Dark", (0, 0, -0.585))]
                     + both("CoatTail", "UpperLeg", at=(0, -0.05, 0), turn=True, mirror_x=False) + sleeves("bulky"))
ITEMS["ThiefTop"] = [P("ShellTorso", "UpperTorso"), P("Hood", "UpperTorso", at=(0, 0.92, 0.72))] + sleeves()
ITEMS["KevlarCoat"] = ([P("ShellTorsoJacket", "UpperTorso"), P("Collar", "UpperTorso", at=(0, 0.9, 0)),
                        P("ButtonStrip", "UpperTorso", "Metal", (0.3, 0, -0.585))]
                       + both("CoatTail", "UpperLeg", at=(0, -0.08, 0), turn=True, mirror_x=False, scale=(1, 1.12, 1))
                       + sleeves("bulky"))
ITEMS["TacticalShirt"] = ([P("ShellTorso", "UpperTorso"), P("Collar", "UpperTorso", at=(0, 0.88, 0)),
                           P("Zipper", "UpperTorso", "Dark", (0, 0.45, -0.555), scale=(1, 0.4, 1))]
                          + [P("PocketChest", "UpperTorso", at=(s * 0.5, 0.15, -0.575), rot=(0, 0, s * -8)) for s in (-1, 1)]
                          + both("ArmPatch", "UpperArm", "Dark", (0.55, 0.15, 0)) + sleeves())
ITEMS["MilitaryShirt"] = ([P("ShellTorso", "UpperTorso"), P("Collar", "UpperTorso", at=(0, 0.88, 0)),
                           P("ButtonStrip", "UpperTorso", at=(0, 0, -0.55))]
                          + [P("PocketChest", "UpperTorso", at=(s * 0.52, 0.2, -0.575)) for s in (-1, 1)] + sleeves())
ITEMS["AssaultJacket"] = ([P("ShellTorsoJacket", "UpperTorso"), P("Collar", "UpperTorso", at=(0, 0.9, 0)),
                           P("Zipper", "UpperTorso", "Dark", (0, 0, -0.585))]
                          + [P("PocketChest", "UpperTorso", at=(s * 0.52, y, -0.6)) for s in (-1, 1) for y in (0.22, -0.42)]
                          + both("ShoulderPatch", "UpperArm", at=(0, 0.4, 0)) + both("ArmPatch", "UpperArm", "Dark", (0.585, 0.1, 0))
                          + sleeves("bulky"))
# Patrol: plain panels on the body and upper arms, camo on the forearms,
# shoulders and pockets (two-tone like the reference)
ITEMS["PatrolJacket"] = ([P("ShellTorsoJacket", "UpperTorso", "Plain"), P("Collar", "UpperTorso", "Plain", (0, 0.9, 0)),
                          P("Zipper", "UpperTorso", "Dark", (0, 0, -0.585))]
                         + [P("PocketChest", "UpperTorso", "Skin", (s * 0.52, y, -0.6)) for s in (-1, 1) for y in (0.22, -0.42)]
                         + both("ShoulderPatch", "UpperArm", "Skin", (0, 0.4, 0)) + sleeves("bulky", "Plain", "Skin"))

# Bottoms
ITEMS["Jeans"] = legs() + belt() + sneakers()
ITEMS["CargoPants"] = legs(True) + belt() + cargo_pockets() + boots()
ITEMS["SnowPants"] = legs(True) + boots() + both("KneePatch", "UpperLeg", at=(0, -0.42, -0.575))
ITEMS["ThiefPants"] = legs() + boots()
ITEMS["KevlarPants"] = (legs(True) + belt() + boots() + both("KneePad", "LowerLeg", "Dark", (0, 0.4, -0.5))
                        + both("ThighPlate", "UpperLeg", "Dark", (0, 0.05, -0.6)))
ITEMS["MilitaryPants"] = (legs(True) + belt() + cargo_pockets() + boots()
                          + both("KneePatch", "UpperLeg", at=(0, -0.42, -0.585)))
ITEMS["PatrolPants"] = (legs(True, "Plain", "Skin", "Plain") + cargo_pockets("Skin") + boots()
                        + both("KneePatch", "UpperLeg", "Skin", (0, -0.4, -0.585)))

# Vests (inner face clears the bulkiest shirt: z = -0.62 front, 0.62 back)
def plate_carrier():
    return ([P("Plate", "UpperTorso", at=(0, 0.05, -0.73), side="front"), P("Plate", "UpperTorso", at=(0, 0.05, 0.73), side="back"),
             P("MolleRows", "UpperTorso", "Dark", (0, 0.0, -0.85), side="front"),
             P("MolleRows", "UpperTorso", "Dark", (0, 0.0, 0.85), side="back"),
             P("Cummerbund", "UpperTorso", at=(0, -0.55, -0.68), side="front"),
             P("DragHandle", "UpperTorso", "Dark", (0, 0.58, 0.86), side="back")]
            + sym("VestStrap", "UpperTorso", at=(0.78, 0.9, 0)))


ITEMS["TacticalVest"] = ([P("RigPanel", "UpperTorso", at=(0, -0.22, -0.69), side="front"),
                          P("XStraps", "UpperTorso", at=(0, 0, 0.64), side="back")]
                         + [P("MagPouch", "UpperTorso", at=(x, -0.18, -0.86), side="front") for x in (-0.54, -0.18, 0.18, 0.54)]
                         + [P("SmallPouch", "UpperTorso", at=(x, 0.32, -0.74), side="front") for x in (-0.5, 0.5)]
                         + sym("VestStrap", "UpperTorso", at=(0.78, 0.9, 0)))
ITEMS["AssaultVest"] = ([P("VestPanel", "UpperTorso", at=(0, -0.04, -0.68), side="front"),
                         P("VestPanel", "UpperTorso", at=(0, -0.04, 0.68), side="back"),
                         P("AdminPouch", "UpperTorso", at=(0, 0.38, -0.8), side="front")]
                        + [P("MagPouch", "UpperTorso", at=(x, y, -0.85), side="front") for x in (-0.6, -0.2, 0.2, 0.6) for y in (-0.42, 0.0)]
                        + [P("SmallPouch", "UpperTorso", at=(x, -0.3, 0.83), side="back") for x in (-0.5, 0.5)]
                        + sym("VestStrap", "UpperTorso", at=(0.78, 0.9, 0)))
ITEMS["StabVest"] = [P("SoftVest", "UpperTorso"), P("VelcroStraps", "UpperTorso", "Dark", (0, 0, -0.71), side="front"),
                     P("Badge", "UpperTorso", "Metal", (-0.45, 0.3, -0.705), side="front")]
ITEMS["CivilianVest"] = [P("SoftVest", "UpperTorso", scale=(0.96, 0.92, 0.97)),
                         P("VelcroStraps", "UpperTorso", "Dark", (0, -0.05, -0.68), side="front")]
ITEMS["MilitaryVest"] = (plate_carrier()
                         + [P("MagPouch", "UpperTorso", at=(x, -0.2, -0.96), side="front") for x in (-0.42, 0, 0.42)]
                         + [P("AdminPouch", "UpperTorso", at=(0, 0.36, -0.9), side="front")])
ITEMS["SpecOpsVest"] = (plate_carrier()
                        + [P("MagPouch", "UpperTorso", at=(x, -0.2, -0.96), side="front") for x in (-0.42, 0, 0.42)]
                        + [P("GrenadePouch", "UpperTorso", at=(x, 0.3, -0.98), side="front") for x in (-0.55, 0.55)]
                        + [P("RadioPouch", "UpperTorso", at=(0.55, 0.15, 0.98), side="back"),
                           P("ThroatGuard", "UpperTorso", at=(0, 0.9, 0.0)),
                           P("GroinFlap", "LowerTorso", at=(0, -0.3, -0.66))]
                        + sym("ShoulderPad", "UpperTorso", at=(0.78, 0.99, 0)))

# Headwear
ITEMS["Beanie"] = [P("Beanie", "Head")]
ITEMS["Shemagh"] = [P("ShemaghWrap", "Head")]
ITEMS["MilitaryHelmet"] = [P("HelmetMil", "Head"), P("HelmetBand", "Head", "Dark"), P("ChinStrap", "Head", "Dark")]
ITEMS["TacticalHelmet"] = [P("HelmetFast", "Head"), P("HelmetRails", "Head", "Dark"),
                           P("Shroud", "Head", "Metal", (0, 0.44, -0.75), (-20, 0, 0)), P("ChinStrap", "Head", "Dark")]
ITEMS["SpecOpsHelmet"] = (ITEMS["TacticalHelmet"] + [P("Counterweight", "Head", at=(0, 0.08, 0.83))])
ITEMS["RiotHelmet"] = [P("HelmetRiot", "Head"), P("RiotVisor", "Head", "Glass", (0, -0.06, 0)),
                       P("NeckGuard", "Head", "Dark", (0, -0.42, 0))] + [P("Bolt", "Head", "Metal", (s * 0.88, 0.28, 0)) for s in (-1, 1)]
ITEMS["AssaultHelmet"] = [P("HelmetAltyn", "Head"), P("AltynVisor", "Head", at=(0, -0.12, 0)),
                          P("AltynSlit", "Head", "Glass", (0, 0.1, 0))] + [P("Bolt", "Head", "Metal", (s * 0.93, 0.26, 0.02)) for s in (-1, 1)]
# Night vision: flipped down in front of the eyes, or up on the helmet
ITEMS["NVG_Down"] = [P("NVGBody", "Head", "Metal", (0, 0.12, -0.9)), P("NVGLens", "Head", "Lens", (0, 0.12, -1.08))]
ITEMS["NVG_Up"] = [P("NVGBody", "Head", "Metal", (0, 0.66, -0.72), (80, 0, 0)),
                   P("NVGLens", "Head", "Lens", (0, 0.84, -0.69), (80, 0, 0))]

# Masks
ITEMS["GasMask"] = [P("GasMaskFace", "Head", "Rubber", (0, -0.15, -0.68)), P("GasMaskLenses", "Head", "Glass", (0, 0.08, -0.85)),
                    P("GasMaskFilter", "Head", "Metal", (0.22, -0.38, -0.92), (0, -25, 0)), P("MaskStraps", "Head", "Dark")]
ITEMS["Bandana"] = [P("BandanaFace", "Head", at=(0, -0.3, 0))]
ITEMS["SkiMask"] = [P("SkiMask", "Head")]

# Backpacks (pieces marked side="back"/"front" get pushed out over vests)
def straps():
    return (sym("PackStrap", "UpperTorso", "Dark", (0.62, 0.0, -0.6))
            + sym("PackStrapTop", "UpperTorso", "Dark", (0.62, 0.86, 0)))


def strapped(pieces):
    for p in pieces:
        if p["p"] == "UpperTorso" and p["side"] is None:
            p["side"] = "front" if p["at"][2] < -0.3 else ("back" if p["at"][2] > 0.3 else None)
    return pieces


ITEMS["SchoolBag"] = strapped([P("SchoolBag", "UpperTorso", at=(0, 0.0, 0.83))] + straps())
ITEMS["DuffleBag"] = strapped([P("Duffle", "UpperTorso", at=(0, -0.1, 1.0), rot=(0, 0, -10)),
                               P("DuffleStrap", "UpperTorso", "Dark", (0, 0.05, -0.6), (0, 0, 38)),
                               P("DuffleStrap", "UpperTorso", "Dark", (0, 0.05, 0.6), (0, 0, -38))])
ITEMS["HikingBag"] = strapped([P("HikingBody", "UpperTorso", at=(0, 0.12, 0.92)),
                               P("Bedroll", "UpperTorso", "Bedroll", (0, -0.95, 1.0)),
                               P("CompressionStraps", "UpperTorso", "Dark", (0, 0.1, 1.28))] + straps())
ITEMS["AssaultBag"] = strapped([P("TortillaBag", "UpperTorso", at=(0, 0.0, 0.85)),
                                P("MolleRows", "UpperTorso", "Dark", (0, 0.1, 1.13), scale=(0.9, 1, 1))] + straps())
ITEMS["ALICEPack"] = strapped([P("ALICEMain", "UpperTorso", at=(0, 0.0, 0.98)),
                               P("ALICEFrame", "UpperTorso", "Metal", (0, -0.1, 0.6))]
                              + [P("ALICEPocket", "UpperTorso", at=(x, -0.32, 1.43)) for x in (-0.52, 0, 0.52)] + straps())
ITEMS["Rucksack"] = strapped([P("RucksackMain", "UpperTorso", at=(0, 0.22, 1.05)),
                              P("Bedroll", "UpperTorso", "Bedroll", (0, 1.82, 1.02), scale=(1.15, 1.1, 1.1)),
                              P("CompressionStraps", "UpperTorso", "Dark", (0, 0.1, 1.54), scale=(1.4, 1.2, 1))]
                             + [P("SidePocket", "UpperTorso", at=(s * 1.08, -0.25, 1.05)) for s in (-1, 1)] + straps())


# --------------------------------------------------------------------------
# Build, measure, preview, export
# --------------------------------------------------------------------------

def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def uv_cube(me):
    """World-scale box projection so tiling camo has the same size everywhere."""
    bm = bmesh.new()
    bm.from_mesh(me)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for loop in f.loops:
            c = loop.vert.co
            if ax == 0:
                u, v = c.y, c.z
            elif ax == 1:
                u, v = c.x, c.z
            else:
                u, v = c.x, c.y
            loop[uv].uv = (u / UV_STUDS, v / UV_STUDS)
    bm.to_mesh(me)
    bm.free()


def build_meshes(col):
    info = {}
    for name, fn in MESHES.items():
        mb = fn()
        bm = mb.bm
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        xs = [v.co for v in bm.verts]
        lo = Vector((min(c.x for c in xs), min(c.y for c in xs), min(c.z for c in xs)))
        hi = Vector((max(c.x for c in xs), max(c.y for c in xs), max(c.z for c in xs)))
        centre = (lo + hi) / 2
        bmesh.ops.translate(bm, vec=-centre, verts=bm.verts)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        # smooth curved surfaces (domes, tubes, bevels), keep hard edges sharp
        sharp = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(38)]
        bmesh.ops.split_edges(bm, edges=sharp)
        for f in bm.faces:
            f.smooth = True
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        uv_cube(me)
        obj = bpy.data.objects.new(name, me)
        col.objects.link(obj)
        size = hi - lo
        tris = sum(len(p.vertices) - 2 for p in me.polygons)
        info[name] = {"obj": obj, "centre": b2r(centre), "size": (size.x, size.z, size.y), "tris": tris}
    return info


def resolve(items, info):
    """Final offsets: the piece's 'at' is where the mesh's ORIGINAL origin
    goes; the exported mesh is recentred, so add the rotated centre."""
    out = {}
    for item, pieces in items.items():
        res = []
        for p in pieces:
            c = Vector(info[p["m"]]["centre"])
            sx, sy, sz = p["s"]
            c = Vector((c.x * sx, c.y * sy, c.z * sz))
            off = Vector(p["at"]) + rot_r(p["rot"]) @ c
            size = info[p["m"]]["size"]
            res.append({"m": p["m"], "p": p["p"], "r": p["r"], "o": tuple(off), "a": p["rot"],
                        "s": (size[0] * sx, size[1] * sy, size[2] * sz), "side": p["side"]})
        out[item] = res
    return out


def write_luau(resolved, info):
    def v3(t):
        return "{%s}" % ", ".join("%.3f" % (x + 0.0) for x in t)

    lines = [
        "--!strict",
        "-- GENERATED by tools/blender/gear_models.py -- do not edit by hand.",
        "-- Where every gear piece sits on the blocky R15 body.",
        "-- Each piece: m = mesh name (a MeshPart in ReplicatedStorage.GearModels),",
        "-- p = body part, r = colour role, o = offset from the part centre (studs),",
        "-- a = rotation (degrees, YXZ), s = size, side = pushed out over vests.",
        "",
        "export type Piece = { m: string, p: string, r: string, o: { number }, a: { number }, s: { number }, side: string? }",
        "",
        "local M = {}",
        "",
        "M.RefSizes = {",
    ]
    for part, (size, _) in PARTS.items():
        lines.append("\t%s = %s," % (part, v3(size)))
    lines.append("}")
    lines.append("")
    lines.append("M.Items = {")
    for item, pieces in resolved.items():
        lines.append("\t%s = {" % item)
        for p in pieces:
            side = (', side = "%s"' % p["side"]) if p["side"] else ""
            lines.append('\t\t{ m = "%s", p = "%s", r = "%s", o = %s, a = %s, s = %s%s },'
                         % (p["m"], p["p"], p["r"], v3(p["o"]), v3(p["a"]), v3(p["s"]), side))
        lines.append("\t},")
    lines.append("} :: { [string]: { Piece } }")
    lines.append("")
    # how far each shirt / vest reaches out front and back (backpacks and
    # their straps get pushed out by this)
    lines.append("M.Depth = {")
    for item, pieces in resolved.items():
        front, back = 0.0, 0.0
        for p in pieces:
            if p["p"] != "UpperTorso":
                continue
            r = rot_r(p["a"])
            hz = abs((r @ Vector((p["s"][0], 0, 0))).z) + abs((r @ Vector((0, p["s"][1], 0))).z) + abs((r @ Vector((0, 0, p["s"][2]))).z)
            front = max(front, -(p["o"][2] - hz / 2))
            back = max(back, p["o"][2] + hz / 2)
        if front > 0.5 or back > 0.5:
            lines.append("\t%s = { front = %.3f, back = %.3f }," % (item, front, back))
    lines.append("} :: { [string]: { front: number, back: number } }")
    lines.append("")
    lines.append("return M")
    with open(OUT_LUAU, "w") as f:
        f.write("\n".join(lines) + "\n")


# ---- preview -------------------------------------------------------------

ROLE_COLORS = {
    "Dark": (0.04, 0.045, 0.035), "Metal": (0.06, 0.065, 0.06), "Glass": (0.45, 0.6, 0.7),
    "Lens": (0.05, 0.25, 0.1), "Fur": (0.55, 0.47, 0.35), "Rubber": (0.02, 0.02, 0.02),
    "Leather": (0.05, 0.03, 0.02), "Sole": (0.7, 0.7, 0.68), "Bedroll": (0.12, 0.15, 0.08),
    "Body": (0.55, 0.55, 0.55),
}


def material(name, color=None, image=None, alpha=1.0):
    key = name
    if key in bpy.data.materials:
        return bpy.data.materials[key]
    m = bpy.data.materials.new(key)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    if image:
        tex = m.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(image)
        m.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if color:
        bsdf.inputs["Base Color"].default_value = (*color, 1)
        m.diffuse_color = (*color, alpha)
    bsdf.inputs["Roughness"].default_value = 0.8
    if alpha < 1:
        bsdf.inputs["Alpha"].default_value = alpha
    return m


def srgb(c):
    return tuple(((x / 255) ** 2.2) for x in c)


def mannequin(col, offset):
    objs = []
    body = material("Body", ROLE_COLORS["Body"])
    for part, (size, pos) in PARTS.items():
        mb = MB()
        if part == "Head":
            mb.cyl(0.6, 1.2, "y", segs=24, bevel=0.22)
        else:
            mb.box(size, bevel=0.04)
        me = bpy.data.meshes.new("body_" + part)
        mb.bm.to_mesh(me)
        mb.bm.free()
        o = bpy.data.objects.new("body_" + part, me)
        o.matrix_world = Matrix.Translation(r2b(Vector(pos) + Vector(offset)))
        o.data.materials.append(body)
        col.objects.link(o)
        objs.append(o)
    return objs


def dress(col, info, resolved, outfit, offset, skins):
    made = []
    for item in outfit:
        skin = skins.get(item)
        for p in resolved[item]:
            src = info[p["m"]]["obj"]
            o = bpy.data.objects.new(item + "_" + p["m"], src.data.copy())
            size, pos = PARTS[p["p"]]
            world = Vector(pos) + Vector(offset) + Vector(p["o"])
            o.matrix_world = Matrix.Translation(r2b(world)) @ rot_b(p["a"])
            base = info[p["m"]]["size"]
            o.scale = (p["s"][0] / base[0] if base[0] else 1, p["s"][2] / base[2] if base[2] else 1,
                       p["s"][1] / base[1] if base[1] else 1)
            role = p["r"]
            if role in ("Skin", "Plain"):
                if role == "Plain" and skin and skin[2]:
                    mat = material("plain_" + skin[0], srgb(skin[2]))
                elif skin and skin[1]:
                    mat = material("camo_" + skin[0], srgb(skin[3]), os.path.join(CAMO_DIR, skin[0] + ".png"))
                else:
                    c = skin[3] if skin else (110, 110, 100)
                    mat = material("solid_%d_%d_%d" % tuple(c), srgb(c))
            else:
                mat = material("role_" + role, ROLE_COLORS[role], alpha=0.5 if role == "Glass" else 1.0)
            o.data.materials.clear()
            o.data.materials.append(mat)
            col.objects.link(o)
            made.append(o)
    return made


SK = {  # preview skins: (name, has texture, plain colour, base colour)
    "Desert": ("DesertCamo", True, None, (190, 166, 122)),
    "SnowW": ("SnowWoodland", True, None, (140, 142, 136)),
    "Snow": ("SnowCamo", True, None, (222, 226, 230)),
    "OakG": ("OakGreen", True, (112, 116, 82), (70, 100, 60)),
    "OakB": ("OakBrown", True, (122, 112, 88), (110, 96, 74)),
    "Olive": ("Olive", False, None, (92, 98, 60)),
    "Black": ("Black", False, None, (28, 28, 30)),
    "Navy": ("Navy", False, None, (30, 40, 70)),
    "Red": ("Red", False, None, (150, 34, 34)),
    "Blue": ("Blue", False, None, (42, 76, 150)),
    "Jeans": ("Jeans", False, None, (60, 80, 120)),
    "Tan": ("Tan", False, None, (176, 150, 108)),
    "Gray": ("Gray", False, None, (110, 112, 116)),
    "JBW": ("JetBlackWhite", True, None, (16, 16, 18)),
    "Purple": ("Purple", False, None, (96, 52, 130)),
    "Cargo": ("Cargo", False, None, (150, 135, 100)),
    "Green": ("Green", False, None, (46, 110, 58)),
    "Khaki": ("Khaki", False, None, (160, 146, 108)),
    "White": ("White", False, None, (225, 225, 222)),
}

OUTFITS = [
    ("Military (desert)", ["MilitaryShirt", "MilitaryPants", "MilitaryVest", "MilitaryHelmet", "ALICEPack"],
     {"MilitaryShirt": SK["Desert"], "MilitaryPants": SK["Desert"], "MilitaryVest": SK["Desert"],
      "MilitaryHelmet": SK["Desert"], "ALICEPack": SK["Olive"]}),
    ("Spec ops (snow)", ["TacticalShirt", "PatrolPants", "SpecOpsVest", "SpecOpsHelmet", "NVG_Down", "Rucksack", "Bandana"],
     {"TacticalShirt": SK["SnowW"], "PatrolPants": SK["OakG"], "SpecOpsVest": SK["SnowW"],
      "SpecOpsHelmet": SK["SnowW"], "Rucksack": SK["Olive"], "Bandana": SK["Olive"]}),
    ("Patrol", ["PatrolJacket", "PatrolPants", "TacticalVest", "AssaultHelmet", "AssaultBag"],
     {"PatrolJacket": SK["OakB"], "PatrolPants": SK["OakB"], "TacticalVest": SK["JBW"],
      "AssaultHelmet": SK["Olive"], "AssaultBag": SK["Olive"]}),
    ("Civilian", ["Hoodie", "Jeans", "SchoolBag", "Beanie"],
     {"Hoodie": SK["Red"], "Jeans": SK["Jeans"], "SchoolBag": SK["Black"], "Beanie": SK["Gray"]}),
    ("Police", ["Jacket", "CargoPants", "StabVest", "RiotHelmet", "DuffleBag"],
     {"Jacket": SK["Navy"], "CargoPants": SK["Black"], "StabVest": SK["Navy"], "RiotHelmet": SK["Black"],
      "DuffleBag": SK["Black"]}),
    ("Militia", ["KevlarCoat", "KevlarPants", "SkiMask", "TacticalHelmet", "HikingBag"],
     {"KevlarCoat": SK["Black"], "KevlarPants": SK["Black"], "SkiMask": SK["Black"],
      "TacticalHelmet": SK["Tan"], "HikingBag": SK["Green"]}),
    ("Winter", ["Parka", "SnowPants", "CivilianVest", "Shemagh", "GasMask"],
     {"Parka": SK["Purple"], "SnowPants": SK["White"], "CivilianVest": SK["Gray"], "Shemagh": SK["Khaki"]}),
    ("Thief / assault", ["ThiefTop", "ThiefPants", "AssaultVest", "TacticalHelmet", "NVG_Up"],
     {"ThiefTop": SK["Black"], "ThiefPants": SK["Black"], "AssaultVest": SK["Olive"], "TacticalHelmet": SK["Black"]}),
]


def render_previews(info, resolved):
    os.makedirs(RENDER_DIR, exist_ok=True)
    scene = bpy.context.scene
    # Cycles on the CPU: works headless with no GPU.
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 3
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.22, 0.24, 0.27, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9
    scene.world = world
    for name, rot, energy in (("key", (50, 0, 30), 3.2), ("fill", (60, 0, -140), 1.2)):
        light = bpy.data.objects.new(name, bpy.data.lights.new(name, "SUN"))
        light.data.energy = energy
        light.rotation_euler = tuple(math.radians(a) for a in rot)
        scene.collection.objects.link(light)
    scene.render.resolution_x, scene.render.resolution_y = 1800, 900
    prev = bpy.data.collections.new("Preview")
    scene.collection.children.link(prev)
    spacing = 5.5
    groups = []
    for i, (title, outfit, skins) in enumerate(OUTFITS):
        offset = (i * spacing, 0, 0)
        groups.append(mannequin(prev, offset) + dress(prev, info, resolved, outfit, offset, skins))
    for o in info.values():
        o["obj"].hide_render = True  # the export copies all sit at the origin
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.type = "ORTHO"

    def shoot(pos, target, ortho, w, h, path):
        cam.location = r2b(pos)
        cam.rotation_euler = (r2b(target) - cam.location).to_track_quat("-Z", "Y").to_euler()
        cam.data.ortho_scale = ortho
        scene.render.resolution_x, scene.render.resolution_y = w, h
        scene.render.filepath = os.path.join(RENDER_DIR, path)
        bpy.ops.render.render(write_still=True)

    n = len(OUTFITS) // 2
    dist = 40
    for half in (0, 1):
        cx = (half * n + (n - 1) / 2) * spacing
        for vname, yaw, pitch in (("front", 0, 0), ("back", 180, 0), ("threequarter", 35, 12)):
            a, p = math.radians(yaw), math.radians(pitch)
            pos = (cx + dist * math.sin(a) * math.cos(p), 3.0 + dist * math.sin(p), -dist * math.cos(a) * math.cos(p))
            shoot(pos, (cx, 3.0, 0), n * spacing + 0.5, 1800, 900, "%s_%d.png" % (vname, half))
    for j in range(len(OUTFITS)):
        for k, g in enumerate(groups):
            for o in g:
                o.hide_render = k != j
        ox = j * spacing
        shoot((ox + dist, 3.0, 0), (ox, 3.0, 0), 7.5, 600, 800, "side_%d.png" % j)
    for o in info.values():
        o["obj"].hide_render = False
    # tidy: remove preview so it isn't exported
    for o in list(prev.objects):
        bpy.data.objects.remove(o, do_unlink=True)


def export_fbx(col):
    os.makedirs(os.path.dirname(OUT_FBX), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in col.objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = col.objects[0]
    bpy.ops.export_scene.fbx(filepath=OUT_FBX, use_selection=True, apply_unit_scale=True,
                             axis_forward="-Z", axis_up="Y", mesh_smooth_type="OFF",
                             bake_space_transform=True, use_mesh_modifiers=True, add_leaf_bones=False)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    reset_scene()
    col = bpy.data.collections.new("GearModels")
    bpy.context.scene.collection.children.link(col)
    info = build_meshes(col)
    resolved = resolve(ITEMS, info)
    write_luau(resolved, info)
    if "--no-render" not in args:
        render_previews(info, resolved)
    export_fbx(col)
    total = sum(v["tris"] for v in info.values())
    worst = max(info.items(), key=lambda kv: kv[1]["tris"])
    print("meshes:", len(info), "items:", len(resolved), "total tris:", total,
          "largest:", worst[0], worst[1]["tris"])


if __name__ == "__main__":
    main()
