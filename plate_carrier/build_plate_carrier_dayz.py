"""Version 2: bulkier, closer to the DayZ plate carrier (full MOLLE front, pouch set, chest holster).
Run: python3 build_plate_carrier_dayz.py [--no-render]"""
import os, sys, math
import bpy
from mathutils import Vector
import build_plate_carrier as K
from build_plate_carrier import (Builder, slab, ribbon, molle_row, rrect, round_path, mirror_half, pouch,
                                 FRONT, BACK, RIGHT, FABRIC, WEBBING, VELCRO, PLASTIC, PAD, X, Y, Z)

D = 0.17  # plate bag thickness


def build_carrier():
    B = Builder()
    fh = [(0, 0.22), (0.70, 0.22), (0.80, 0.25), (0.85, 0.32), (0.86, 0.42), (0.86, 1.40), (0.96, 1.54),
          (0.96, 1.86), (0.94, 1.88), (0.60, 1.88), (0.57, 1.86), (0.42, 1.80), (0.20, 1.78), (0, 1.78)]
    B.add(slab((0, -0.5, 0), outline=mirror_half(fh), depth=D, c=0.03, inset=0.06, puff=0.015, **FRONT), FABRIC)
    bh = [(x, {0.22: 0.20, 0.25: 0.23, 0.32: 0.30, 0.42: 0.40, 1.80: 1.83, 1.78: 1.82}.get(z, z)) for x, z in fh]
    B.add(slab((0, 0.5, 0), outline=mirror_half(bh), depth=D, c=0.03, inset=0.06, puff=0.015, **BACK), FABRIC)

    # wide cummerbund, ends visible on the front
    cz0, ch = 0.36, 0.74
    cp = round_path([(0.60, -0.682, cz0), (0.86, -0.682, cz0), (1.006, -0.46, cz0), (1.006, 0.46, cz0),
                     (0.86, 0.60, cz0), (0.76, 0.60, cz0)], 0.06)
    B.add(ribbon(cp, (0, 0, ch), 0.045, c=0.016), FABRIC, both=True)
    for zc in (0.50, 0.73, 0.96):
        B.add(molle_row((1.050, 0, zc), loops=6, d1=0.013, **RIGHT), WEBBING, both=True)

    # full MOLLE front
    for zc in (0.45, 0.65, 0.85, 1.05):
        B.add(molle_row((0, -0.684, zc), loops=8, **FRONT), WEBBING)
    for zc in (1.25, 1.45):
        B.add(molle_row((0, -0.684, zc), loops=11, **FRONT), WEBBING)
    B.add(slab((0, -0.684, 1.62), outline=rrect(0.90, 0.14, 0.02, seg=1), depth=0.012, c=0.005, **FRONT), VELCRO)

    # full MOLLE back + drag handle
    for k in range(6):
        B.add(molle_row((0, 0.684, 0.45 + 0.2 * k), loops=11, **BACK), WEBBING)
    hp = round_path([(-0.30, 0.682, 1.60), (-0.23, 0.735, 1.60), (0.23, 0.735, 1.60), (0.30, 0.682, 1.60)], 0.04)
    B.add(ribbon(hp, (0, 0, 0.10), 0.022, c=0.007, inner=True), WEBBING)
    for sx in (-1, 1):
        B.add(slab((sx * 0.335, 0.684, 1.65), outline=rrect(0.13, 0.15, 0.015, seg=1), depth=0.016, c=0.006, **BACK), WEBBING)

    # thick shoulder pads and short straps
    yz = lambda p: Vector((0, p.y, p.z - 1.0))
    B.add(ribbon([(0.62, -0.688, 1.52), (0.62, -0.688, 1.66)], (0.32, 0, 0), 0.035, hint=yz), WEBBING, both=True)
    B.add(ribbon([(0.62, 0.688, 1.56), (0.62, 0.688, 1.70)], (0.32, 0, 0), 0.035, hint=yz), WEBBING, both=True)
    pp = round_path([(0.60, -0.69, 1.62), (0.60, -0.69, 1.86), (0.60, -0.52, 2.012), (0.60, 0.52, 2.012),
                     (0.60, 0.69, 1.86), (0.60, 0.69, 1.66)], 0.08)
    B.add(ribbon(pp, (0.37, 0, 0), 0.09, c=0.03, inner=True, hint=yz), PAD, both=True)
    for y0 in (-0.26, 0.18):
        B.add(ribbon([(0.59, y0, 2.095), (0.59, y0 + 0.08, 2.095)], (0.39, 0, 0), 0.016, c=0.006, hint=yz), WEBBING, both=True)
    B.add(slab((0.78, -0.722, 1.56), outline=rrect(0.30, 0.10, 0.025, seg=1), depth=0.03, c=0.01, **FRONT), PLASTIC, both=True)
    return B.build("PlateCarrier", (0, 0, 1.2))


def build_pouches():
    B = Builder()
    for x in (-0.40, 0.0, 0.40):
        pouch(B, (x, -0.699, 0.66), FRONT, 0.37, 0.62, 0.17, 0.25)
    for x in (-0.37, 0.37):
        pouch(B, (x, 0.699, 0.70), BACK, 0.66, 0.54, 0.19, 0.22)
    return B.build("Pouches", (0, 0, 0.68))


def build_holster():
    B = Builder()
    a = math.radians(-18)
    fr = dict(U=Vector((math.cos(a), 0, math.sin(a))), V=Vector((-math.sin(a), 0, math.cos(a))), N=-Y)
    O = Vector((0.06, -0.699, 1.33))
    k = 1.4
    body = [(x * k, y * k) for x, y in [(-0.36, -0.09), (0.14, -0.14), (0.27, -0.08), (0.31, 0.08), (0.27, 0.17),
                                        (0.06, 0.17), (-0.02, 0.07), (-0.36, 0.05)]]
    B.add(slab(O, outline=body, depth=0.13, c=0.035, inset=0.03, puff=0.008, **fr), FABRIC)
    # retention strap and snap
    sp = O + fr["U"] * 0.20 + fr["V"] * 0.02
    B.add(slab(sp, outline=rrect(0.10, 0.50, 0.01, seg=1), depth=0.15, c=0.008, **fr), WEBBING)
    B.add(slab(sp - Y * 0.15, outline=rrect(0.06, 0.06, 0.015, seg=1), depth=0.014, c=0.005, **fr), PLASTIC)
    # muzzle-end binding
    B.add(slab(O - fr["U"] * 0.46 - fr["V"] * 0.028, outline=rrect(0.07, 0.235, 0.01, seg=1), depth=0.138, c=0.008, **fr), WEBBING)
    return B.build("Holster", O)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = K.make_material()
    carrier, pouches, holster = build_carrier(), build_pouches(), build_holster()
    gear = [carrier, pouches, holster]
    total = 0
    for o in gear:
        K.finish(o, mat)
        total += K.check(o)
    print("TOTAL tris:", total)
    att = bpy.data.objects.new("BodyFrontAttachment_Att", None)
    att.location = (0, -0.5, 1.2)
    bpy.context.scene.collection.objects.link(att)
    att.parent = carrier
    att.matrix_parent_inverse = carrier.matrix_world.inverted()
    for o in bpy.context.scene.objects:
        o.select_set(o in gear or o is att)
    bpy.ops.export_scene.fbx(filepath=os.path.join(K.OUT, "PlateCarrier_DayZ.fbx"), use_selection=True,
                             apply_scale_options='FBX_SCALE_ALL', axis_forward='-Z', axis_up='Y',
                             object_types={'MESH', 'EMPTY'}, bake_anim=False, add_leaf_bones=False,
                             mesh_smooth_type='FACE', colors_type='LINEAR', use_mesh_modifiers=True)
    K.mannequin()
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(K.OUT, "PlateCarrier_DayZ.blend"))
    if "--no-render" in sys.argv:
        return
    cam, tgt = K.setup_render()
    v = [("front", (0, -9, 1.3)), ("back", (0, 9, 1.3)), ("q_front", (5.5, -7, 3.2)), ("q_back", (-5.5, 7, 3.2))]
    for n, loc in v:
        K.shot(cam, tgt, "dayz_" + n, loc)
    bpy.data.objects["MQ_ArmR"].hide_render = True
    K.shot(cam, tgt, "dayz_side_no_arm", (9, -1.5, 1.6))
    bpy.data.objects["MQ_ArmR"].hide_render = False
    K.shot(cam, tgt, "dayz_gameplay", (6, -14, 5), (0, 0, 0.6), 50)
    pouches.hide_render = holster.hide_render = True
    K.shot(cam, tgt, "dayz_bare_front", (4.5, -7.5, 2.6))
    K.shot(cam, tgt, "dayz_bare_back", (-4.5, 7.5, 2.6))


main()
