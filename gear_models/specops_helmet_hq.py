"""High-detail SpecOps helmet (quality test): high-cut ballistic shell, rails, NVG shroud, velcro,
rail-mounted headset with boom mic, 4-point chin strap, rear counterweight, strobe, weapon light.
Run: python3 specops_helmet_hq.py [--no-render]"""
import sys
from gearlib import *

R, SY, ZEQ, H, ZTOP, E = .70, 1.10, 2.86, .56, 3.42, 2.8
SEG = [i * 7.5 for i in range(48)]


def rad(z):
    return R if z <= ZEQ else R * max(0.0, 1 - ((z - ZEQ) / H) ** E) ** (1 / E)


def smooth(a, a0, a1, v0, v1):
    t = min(1, max(0, (a - a0) / (a1 - a0)))
    return v0 + (v1 - v0) * t * t * (3 - 2 * t)


def rim(th):
    a = abs(((th + 180) % 360) - 180)
    if a < 80:
        return smooth(a, 48, 72, 2.79, 2.93)      # brow, rising into the ear cut
    return smooth(a, 112, 140, 2.93, 2.50)         # ear cut, dropping to the nape


def surf(th, z, off=0.0):
    r = rad(z) + off
    return Vector((r * math.sin(math.radians(th)), -r * math.cos(math.radians(th)) * SY, z))


def patch(I, th0, th1, z0, z1, off=.009, nz=3, role="Dark", mesh="Rails"):
    zs = [z0 + (z1 - z0) * k / nz for k in range(nz + 1)]
    prof = [(rad(z0) - .01, z0)] + [(rad(z) + off, z) for z in zs] + [(rad(z1) - .01, z1)]
    I.add(lathe(prof, arc(th0, th1, 12), sy=SY, caps=True), role, mesh)


def build():
    I = Item("SpecOpsHelmet", "Hat", "Head")
    # ---- shell
    fr = [.16, .34, .52, .68, .81, .91, .965, .992]
    def shell(th):
        zr = rim(th)
        return [(.612, zr), (rad(zr), zr)] + [(rad(zr + (ZTOP - zr) * f), zr + (ZTOP - zr) * f) for f in fr]
    I.add(lathe(shell, SEG, closed=True, pole=ZTOP, sy=SY))
    # ---- rubber edge trim following the rim
    def trim(th):
        zr = rim(th)
        r = rad(zr)
        return [(r - .04, zr - .014), (r + .022, zr - .014), (r + .03, zr + .026), (r, zr + .052)]
    I.add(lathe(trim, SEG, closed=True, sy=SY), "Dark")
    # ---- accessory rails
    z0, z1 = 2.99, 3.115
    rail = [(rad(z0) - .01, z0), (rad(z0) + .034, z0 + .006), (rad(z0) + .05, z0 + .028), (rad(z1) + .05, z1 - .028),
            (rad(z1) + .034, z1 - .006), (rad(z1) - .01, z1)]
    I.add(lathe(rail, arc(56, 122, 8.25), sy=SY, caps=True), "Dark", "Rails", both=True)
    slot = [(rad(3.03) + .045, 3.035), (rad(3.05) + .062, 3.04), (rad(3.06) + .062, 3.07), (rad(3.07) + .045, 3.075)]
    for a in (64, 82, 100):   # raised slot blocks
        I.add(lathe(slot, arc(a, a + 12, 6), sy=SY, caps=True), "Dark", "Rails", both=True)
    for a in (59, 119):       # rail bolts
        I.add(cyl(surf(a, 3.052, .05), frame_at(a)["N"], .017, .016, seg=6, c=.004), "Dark", "Rails", both=True)
    I.add(lathe([(rad(2.95) - .01, 2.93), (rad(2.95) + .04, 2.935), (rad(2.99) + .04, 3.0), (rad(2.99) - .01, 3.0)], arc(56, 66, 5), sy=SY, caps=True), "Dark", "Rails", both=True)
    # ---- NVG shroud
    ys = -(rad(3.04) * SY) + .004
    I.add(slab((0, ys, 2.935), outline=[(-.12, -.10), (.12, -.10), (.135, -.04), (.135, .07), (.09, .11), (-.09, .11), (-.135, .07), (-.135, -.04)],
               depth=.045, c=.014, **FRONT), "Dark")
    I.add(slab((0, ys - .045, 2.93), outline=rrect(.15, .12, .02, seg=1), depth=.012, c=.005, **FRONT), "Dark")
    I.add(slab((0, ys - .045, 2.84), outline=rrect(.10, .05, .012, seg=1), depth=.03, c=.008, **FRONT), "Dark")
    for sx in (-.105, .105):
        for dz in (-.065, .07):
            I.add(cyl((sx * (.85 if dz > 0 else 1), ys - .047, 2.935 + dz), Y, .013, .012, seg=6, c=.003), "Dark")
    for sx in (-1, 1):        # bungee retention cords from shroud to the rails
        I.add(tube([surf(sx * a, z, .012) for a, z in ((9, 3.03), (25, 3.07), (42, 3.07), (57, 3.05))], .011, seg=4), "Dark")
    # ---- velcro fields
    patch(I, 66, 114, 3.135, 3.285)                 # sides
    patch(I, -114, -66, 3.135, 3.285)
    patch(I, -24, 24, 3.10, 3.30, nz=4)             # front crown
    patch(I, 156, 204, 2.90, 3.24, nz=4)            # rear
    # ---- shell bolts
    for a, z in ((44, 2.93), (136, 2.74)):
        I.add(cyl(surf(a, z, .006), frame_at(a)["N"], .024, .016, seg=8, c=.005), "Dark", both=True)
    # ---- rear counterweight pouch + strobe + weapon light
    yb = rad(2.70) * SY - .02
    I.add(soft((0, yb, 2.70), outline=rrect(.42, .25, .05), depth=.11, r=.05, steps=3, flat=.02, **BACK))
    I.add(slab((0, yb + .105, 2.765), outline=rrect(.44, .11, .03, seg=1), depth=.02, c=.008, **BACK))   # pouch flap
    I.add(slab((0, yb + .123, 2.74), outline=rrect(.08, .07, .01, seg=1), depth=.012, c=.004, **BACK), "Dark")
    I.add(slab((.21, .30, 3.365), outline=rrect(.11, .16, .03), depth=.05, c=.015, **TOP), "Dark")
    I.add(soft((.21, .30, 3.41), outline=rrect(.075, .11, .03), depth=.03, r=.02, steps=2, flat=.008, **TOP), "Dark")
    lc = surf(-88, 3.052, .105)
    I.add(cyl(lc + Vector((0, -.02, 0)), Y, .042, .24, seg=10, c=.012), "Dark")
    I.add(cyl(lc + Vector((0, -.155, 0)), Y, .052, .05, seg=10, c=.010), "Dark")
    I.add(slab(surf(-88, 3.052, .045), outline=rrect(.10, .06, .01, seg=1), depth=.03, c=.006, **frame_at(-88)), "Dark")

    # ---- headset (own mesh)
    HS = "Headset"
    cy = .03
    I.add(soft((.598, cy, 2.50), outline=rrect(.35, .47, .165, seg=3), depth=.055, r=.03, steps=1, flat=.02, **RIGHT), "Dark", HS, both=True)   # ear seal
    I.add(soft((.648, cy, 2.50), outline=rrect(.31, .43, .14, seg=3), depth=.155, r=.075, steps=3, flat=.02, **RIGHT), "Dark", HS, both=True)   # cup
    I.add(slab((.800, cy, 2.50), outline=rrect(.17, .27, .06), depth=.016, c=.007, **RIGHT), "Dark", HS, both=True)                             # cup plate
    I.add(cyl((.745, cy - .185, 2.40), Y, .036, .07, seg=6, c=.012), "Dark", HS, both=True)                                                    # ambient mic
    I.add(cyl((.735, cy + .02, 2.725), Z, .046, .05, seg=6, c=.012), "Dark", HS, both=True)                                                    # battery cap
    I.add(slab((.715, cy, 2.86), outline=rrect(.065, .33, .02, seg=1), depth=.045, c=.012, **RIGHT), "Dark", HS, both=True)                     # rail arm
    I.add(cyl((.76, cy, 2.72), X, .05, .05, seg=6, c=.012), "Dark", HS, both=True)                                                             # arm pivot
    I.add(cyl((.765, cy, 3.02), X, .04, .04, seg=6, c=.01), "Dark", HS, both=True)                                                             # rail adapter
    boom = [(.76, -.12, 2.40), (.78, -.36, 2.34), (.66, -.62, 2.32), (.42, -.75, 2.35)]
    I.add(tube(round_path(boom, .12, seg=3), .014, seg=6), "Dark", HS)
    I.add(cyl((.38, -.765, 2.355), Vector((-.24, -.13, .03)), .042, .11, seg=8, c=.018), "Dark", HS)                                           # mic foam
    I.add(tube(round_path([(-.72, .20, 2.36), (-.66, .40, 2.30), (-.40, .60, 2.28), (-.15, .64, 2.40), (-.10, .70, 2.62)], .10, seg=2), .012, seg=4), "Dark", HS)  # cable

    # ---- chin strap (own mesh)
    CS = "ChinStrap"
    for pts in ([(58, 2.86), (50, 2.52), (32, 2.18), (14, 2.085)], [(124, 2.74), (100, 2.34), (58, 2.15), (14, 2.085)]):
        I.add(cyl_strip(pts, .075, .606, .018), "Dark", CS, both=True)
    I.add(lathe([(.606, 2.025), (.648, 2.025), (.662, 2.085), (.648, 2.145), (.606, 2.145)], arc(-17, 17, 8.5), caps=True), "Dark", CS)
    I.add(slab(Vector(frame_at(36)["N"]) * .618 + Z * 2.20, outline=rrect(.11, .10, .02, seg=1), depth=.028, c=.008, **frame_at(36)), "Dark", CS)
    I.add(cyl_strip([(150, 2.56), (164, 2.40)], .07, .606, .018), "Dark", CS, both=True)
    I.add(soft((0, .60, 2.36), outline=rrect(.44, .20, .07), depth=.05, r=.03, steps=2, flat=.02, **BACK), "Dark", CS)   # nape pad
    return I


if __name__ == "__main__":
    views = [("front34", (-2.5, 4.3, 3.3)), ("side", (-5.0, .3, 2.8)), ("back34", (2.6, -4.2, 3.4)), ("front", (0, 5.0, 2.6))]
    run("SpecOpsHelmet_HQ", [build()], render="--no-render" not in sys.argv, look=(0, 0, 2.72), views=views, res=900, samples=64,
        skin=(0.045, 0.05, 0.04))
