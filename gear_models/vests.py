"""The six vests. Run: python3 vests.py [--no-render]"""
import sys, math
from gearlib import *


def panel_outline(hw, yoke, z0, neck):
    return mirror_half([(0, z0), (hw - .18, z0), (hw - .08, z0 + .02), (hw - .02, z0 + .08), (hw, z0 + .16), (hw, 1.36),
                        (yoke, 1.52), (yoke, 1.84), (yoke - .02, 1.86), (.58, 1.86), (.55, 1.84), (.40, neck + .02), (.20, neck), (0, neck)])


def shoulders(I, depth, x0, w, t, role, zlow=1.72, inner=False, c=0.012):
    y1 = 0.5 + depth + 0.018
    p = round_path([(x0, -y1, zlow), (x0, -y1, 1.86), (x0, -.52, 2.012), (x0, .52, 2.012), (x0, y1, 1.86), (x0, y1, zlow)], 0.07)
    I.add(ribbon(p, (w, 0, 0), t, c=c, inner=inner, hint=yz), role, both=True)


def carrier(I, depth=.14, hw=.80, yoke=.95, z0=.30, pads=.075, neck=1.74):
    I.add(slab((0, -.5, 0), outline=panel_outline(hw, yoke, z0, neck), depth=depth, c=.03, inset=.06, puff=.015, **FRONT))
    I.add(slab((0, .5, 0), outline=panel_outline(hw, yoke, z0 - .03, neck + .04), depth=depth, c=.03, inset=.06, puff=.015, **BACK))
    shoulders(I, depth, 0.60, 0.355, pads, "Skin", inner=True, c=min(.025, pads / 3))
    y1 = 0.5 + depth + 0.018
    I.add(ribbon([(.62, -y1, 1.40), (.62, -y1, 1.74)], (.30, 0, 0), .035, hint=yz), "Dark", both=True)
    I.add(ribbon([(.62, y1, 1.56), (.62, y1, 1.74)], (.30, 0, 0), .035, hint=yz), "Dark", both=True)
    I.add(slab((.77, -y1 - .033, 1.55), outline=rrect(.33, .13, .03, seg=1), depth=.035, c=.012, **FRONT), "Dark", both=True)
    return 0.5 + depth + 0.014  # |y| of the panel face


def cummerbund(I, yf, hw, z0, h, x_end, t=.04, role="Skin"):
    p = round_path([(x_end, -yf + .002, z0), (hw, -yf + .002, z0), (1.006, -.45, z0), (1.006, .45, z0), (hw, .59, z0), (hw - .1, .59, z0)], .06)
    I.add(ribbon(p, (0, 0, h), t, c=min(.014, t / 3)), role, both=True)


def rows(I, frame, y, zs, L, x=0.0):
    for z in zs:
        I.add(strip((x, y, z), L=L, **frame), "Dark")


def side_rows(I, zs, x=1.047, L=.80):
    for z in zs:
        I.add(strip((x, 0, z), L=L, d=.012, **RIGHT), "Dark", both=True)


def pouch(I, O, frame, w, h, d, lid_h, tab=True, role="Skin"):
    O = Vector(O)
    V, N = frame["V"], frame["N"]
    I.add(slab(O, outline=rrect(w, h, .04, seg=1), depth=d, c=.03, **frame), role)
    I.add(slab(O + V * (h / 2 - lid_h / 2 + .012), outline=rrect(w + .03, lid_h, .04, seg=1), depth=d + .028, c=.03, **frame), role)
    if tab:
        I.add(slab(O + V * (h / 2 - lid_h - .01) + N * (d + .006), outline=rrect(.10, .12, .012, seg=1), depth=.02, c=.006, **frame), "Dark")


def drag_handle(I, yb, z=1.60):
    hp = round_path([(-.30, yb - .002, z), (-.23, yb + .05, z), (.23, yb + .05, z), (.30, yb - .002, z)], .04)
    I.add(ribbon(hp, (0, 0, .10), .022, c=.007, inner=True), "Dark")


def side_panel(I, z0, z1, ext, t=.035):
    I.add(slab((1.0, 0, 0), outline=[(-.5 - ext, z0), (.5 + ext, z0), (.5 + ext, z1), (-.5 - ext, z1)], depth=t, c=.012, **RIGHT), both=True)


def tactical():
    I = Item("TacticalVest", "Vest")
    yf = carrier(I, depth=.14)
    cummerbund(I, yf, .80, .42, .63, .50)
    side_rows(I, (.52, .735, .95))
    I.add(slab((0, -.65, .72), outline=rrect(1.26, .72, .06), depth=.055, c=.02, inset=.05, puff=.008, **FRONT))
    rows(I, FRONT, -yf, (1.21,), 1.35)
    I.add(slab((0, -yf, 1.49), outline=rrect(1.0, .30, .025, seg=1), depth=.012, c=.005, **FRONT), "Dark")
    for x in (-.39, 0, .39):
        pouch(I, (x, -.708, .70), FRONT, .35, .60, .15, .24)
    rows(I, BACK, yf, (1.05, 1.25, 1.45), 1.35)
    pouch(I, (0, yf + .008, .70), BACK, 1.0, .50, .20, .20)
    drag_handle(I, yf)
    return I


def military():
    I = Item("MilitaryVest", "Vest")
    yf = carrier(I, depth=.17, hw=.86, yoke=.96, z0=.22, pads=.09, neck=1.78)
    cummerbund(I, yf, .86, .36, .74, .60, t=.045)
    side_rows(I, (.50, .73, .96), x=1.052)
    rows(I, FRONT, -yf, (1.05,), 1.08)
    rows(I, FRONT, -yf, (1.25, 1.45), 1.48)
    I.add(slab((0, -yf, 1.62), outline=rrect(.90, .14, .02, seg=1), depth=.012, c=.005, **FRONT), "Dark")
    for x in (-.40, 0, .40):
        pouch(I, (x, -yf - .012, .66), FRONT, .37, .62, .17, .25)
    rows(I, BACK, yf, (1.05, 1.25, 1.45), 1.48)
    for x in (-.37, .37):
        pouch(I, (x, yf + .012, .70), BACK, .66, .54, .19, .22)
    drag_handle(I, yf)
    # chest holster (authoring -X = wearer's right... kept on the wearer's left chest, butt toward the right hand)
    a = math.radians(-18)
    fr = dict(U=Vector((math.cos(a), 0, math.sin(a))), V=Vector((-math.sin(a), 0, math.cos(a))), N=-Y)
    O = Vector((.06, -yf - .012, 1.33))
    body = [(x * 1.4, y * 1.4) for x, y in [(-.36, -.09), (.14, -.14), (.27, -.08), (.31, .08), (.27, .17), (.06, .17), (-.02, .07), (-.36, .05)]]
    I.add(slab(O, outline=body, depth=.13, c=.035, **fr), "Dark")
    I.add(slab(O + fr["U"] * .20 + fr["V"] * .02, outline=rrect(.10, .50, .01, seg=1), depth=.15, c=.008, **fr), "Dark")
    return I


def assault():
    """Load-bearing vest: thin shell, V neck, zip, rows of big pouches."""
    I = Item("AssaultVest", "Vest")
    d = .06
    fh = [(.03, .30), (.97, .30), (.97, 1.30), (.93, 1.45), (.93, 1.84), (.91, 1.86), (.60, 1.86), (.57, 1.84), (.03, 1.30)]
    I.add(slab((0, -.5, 0), outline=fh, depth=d, c=.02, **FRONT), both=True)
    bh = mirror_half([(0, .30), (.97, .30), (.97, 1.30), (.93, 1.45), (.93, 1.84), (.91, 1.86), (.60, 1.86), (.57, 1.85), (.40, 1.80), (0, 1.78)])
    I.add(slab((0, .5, 0), outline=bh, depth=d, c=.02, inset=.06, puff=.008, **BACK))
    side_panel(I, .30, 1.26, d - .005)
    shoulders(I, d - .03, .59, .34, .04, "Skin", zlow=1.76)
    I.add(slab((0, -.5, .80), outline=rrect(.07, 1.0, .01, seg=1), depth=d + .008, c=.006, **FRONT), "Dark")  # zip
    yf = .5 + d
    for x in (-.71, -.27, .27, .71):
        pouch(I, (x, -yf, .63), FRONT, .40, .54, .16, .20)
    for x in (-.52, .52):
        pouch(I, (x, -yf, 1.12), FRONT, .60, .30, .09, .12)
    pouch(I, (0, yf + .008, .72), BACK, 1.5, .62, .13, .20)
    rows(I, BACK, yf + .008, (1.20, 1.40), 1.35)
    drag_handle(I, yf + .008, 1.58)
    I.add(ribbon(round_path([(-.9, -yf, .34), (.9, -yf, .34)], .01), (0, 0, .07), .02), "Dark")  # hem strap, front
    return I


def stab():
    """Slim police stab vest: smooth panels, velcro shoulder and side straps."""
    I = Item("StabVest", "Vest")
    d = .08
    def half(neck):
        return mirror_half([(0, .34), (.80, .34), (.90, .38), (.92, .48), (.92, 1.36), (.84, 1.50), (.84, 1.84), (.82, 1.86), (.58, 1.86),
                            (.55, 1.84), (.42, neck + .06), (.22, neck + .01), (0, neck)])
    I.add(slab((0, -.5, 0), outline=half(1.65), depth=d, c=.035, inset=.07, puff=.012, **FRONT))
    I.add(slab((0, .5, 0), outline=half(1.79), depth=d, c=.035, inset=.07, puff=.012, **BACK))
    shoulders(I, d - .012, .60, .24, .03, "Dark", zlow=1.60)
    yf = .5 + d + .010
    for z in (.52, .98):
        p = round_path([(.50, -yf, z), (.92, -yf, z), (1.006, -.50, z), (1.006, .50, z), (.92, yf, z), (.50, yf, z)], .05)
        I.add(ribbon(p, (0, 0, .15), .028, c=.009), "Dark", both=True)
    I.add(slab((0, -yf, 1.42), outline=rrect(.72, .15, .02, seg=1), depth=.012, c=.005, **FRONT), "Dark")
    I.add(slab((0, yf, 1.40), outline=rrect(1.15, .22, .02, seg=1), depth=.012, c=.005, **BACK), "Dark")
    I.add(slab((-.52, -yf, 1.42), outline=rrect(.16, .30, .03, seg=1), depth=.07, c=.02, **FRONT), "Dark")  # radio holder
    return I


def civilian():
    """Thin utility/hunting vest: open zip front, four patch pockets."""
    I = Item("CivilianVest", "Vest")
    d = .045
    fh = [(.02, .30), (.97, .30), (.97, 1.25), (.92, 1.42), (.92, 1.84), (.90, 1.86), (.60, 1.86), (.57, 1.84), (.02, 1.15)]
    I.add(slab((0, -.5, 0), outline=fh, depth=d, c=.015, **FRONT), both=True)
    bh = mirror_half([(0, .30), (.97, .30), (.97, 1.25), (.92, 1.42), (.92, 1.84), (.90, 1.86), (.60, 1.86), (.57, 1.85), (.40, 1.80), (0, 1.78)])
    I.add(slab((0, .5, 0), outline=bh, depth=d, c=.015, **BACK))
    side_panel(I, .30, 1.22, d - .005, t=.03)
    shoulders(I, d - .03, .58, .34, .032, "Skin", zlow=1.78)
    I.add(slab((0, -.5, .725), outline=rrect(.05, .85, .01, seg=1), depth=d + .006, c=.005, **FRONT), "Dark")
    yf = .5 + d
    for x in (-.50, .50):
        pouch(I, (x, -yf, .62), FRONT, .64, .46, .05, .15)
        pouch(I, (x + (.04 if x > 0 else -.04), -yf, 1.20), FRONT, .46, .27, .035, .10)
    pouch(I, (0, yf, .68), BACK, 1.5, .52, .04, .13, tab=False)
    I.add(slab((0, yf, 1.52), outline=rrect(1.7, .42, .03, seg=1), depth=.014, c=.006, **BACK))  # back yoke
    return I


def specops():
    """Slick low-profile carrier: open-top mag placard, strap cummerbund, radio with antenna."""
    I = Item("SpecOpsVest", "Vest")
    yf = carrier(I, depth=.12, hw=.74, yoke=.92, z0=.34, pads=.045, neck=1.72)
    for z in (.46, .68, .90):
        p = round_path([(.50, -yf + .002, z), (.74, -yf + .002, z), (1.006, -.42, z), (1.006, .42, z), (.74, .58, z), (.66, .58, z)], .06)
        I.add(ribbon(p, (0, 0, .11), .03, c=.009), "Dark", both=True)
    I.add(slab((0, -yf, .70), outline=rrect(1.22, .64, .05, seg=1), depth=.03, c=.012, **FRONT))
    for x in (-.435, -.145, .145, .435):
        I.add(slab((x, -yf - .03, .66), outline=rrect(.26, .44, .03, seg=1), depth=.11, c=.025, **FRONT))
        I.add(slab((x, -yf - .045, .925), outline=rrect(.17, .17, .02, seg=1), depth=.075, c=.012, **FRONT), "Dark")  # magazine tops
    I.add(slab((0, -yf, 1.36), outline=rrect(.96, .30, .04, seg=1), depth=.06, c=.02, inset=.03, puff=.006, **FRONT))
    I.add(slab((0, -yf - .066, 1.38), outline=rrect(.60, .14, .015, seg=1), depth=.010, c=.004, **FRONT), "Dark")
    I.add(slab((0, yf, .95), outline=rrect(1.15, 1.05, .08), depth=.09, c=.03, inset=.05, puff=.01, **BACK))
    rows(I, BACK, yf + .10, (.65, .85, 1.05), .95)
    I.add(slab((.50, yf, 1.52), outline=rrect(.26, .44, .03, seg=1), depth=.13, c=.03, **BACK))  # radio pouch
    I.add(cyl((-.50, yf + .065, 2.02), Z, .016, .70, seg=6, c=0), "Dark")  # antenna
    I.add(cyl((-.50, yf + .065, 1.76), Z, .045, .08, seg=6, c=.01), "Dark")
    drag_handle(I, yf + .0, 1.64)
    return I


if __name__ == "__main__":
    run("Vests", [tactical(), military(), assault(), stab(), civilian(), specops()], render="--no-render" not in sys.argv)
