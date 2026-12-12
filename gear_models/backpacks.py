"""The six backpacks, modelled against a bare back (front face 0.56 studs behind the torso centre).
Shoulder straps are a separate `<Bag>_Straps` mesh so the game can leave them on the body when it pushes the bag out.
Run: python3 backpacks.py [--no-render]"""
import sys
from gearlib import *

Y0 = 0.56


def straps(I, x0=.62, w=.24, chest=True):
    p = round_path([(x0, .585, 1.45), (x0, .585, 1.90), (x0, .50, 2.012), (x0, -.48, 2.012), (x0, -.506, 1.93), (x0, -.506, 1.10)], .05)
    I.add(ribbon(p, (w, 0, 0), .03, hint=yz), "Dark", "Straps", both=True)
    if chest:
        I.add(ribbon([(-x0, -.506, 1.42), (x0, -.506, 1.42)], (0, 0, .07), .02, c=.006), "Dark", "Straps")


def handle(I, y, z, w=.15):
    p = round_path([(-w, y, z - .02), (-w + .03, y, z + .10), (w - .03, y, z + .10), (w, y, z - .02)], .03)
    I.add(ribbon(p, (0, .07, 0), .025, c=.008, inner=True, hint=up), "Dark")


def body(I, zc, w, h, r, d, c=.08, inset=.08, puff=.02, seg=2, role="Skin"):
    I.add(slab((0, Y0, zc), outline=rrect(w, h, r, seg=seg), depth=d, c=c, inset=inset, puff=puff, **BACK), role)
    return Y0 + d + puff  # y of the outer face


def lid(I, yc, z, w, dy, depth, r=.12):
    I.add(slab((0, yc, z), outline=rrect(w, dy, r, seg=2), depth=depth, c=.08, inset=.06, puff=.02, **TOP))


def pocket(I, x, y, z, w, h, d, r=.08, seg=1, role="Skin"):
    I.add(slab((x, y - .01, z), outline=rrect(w, h, r, seg=seg), depth=d + .01, c=.045, inset=.04, puff=.008, **BACK), role)
    return y + d + .008


def side_pocket(I, x, yc, z, dy, h, d):
    I.add(slab((x - .01, yc, z), outline=rrect(dy, h, .08, seg=1), depth=d, c=.05, **RIGHT), both=True)


def vstrap(I, x, y, z, h, buckle=True):
    I.add(slab((x, y, z), outline=rrect(.07, h, .01, seg=1), depth=.018, c=.006, **BACK), "Dark")
    if buckle:
        I.add(slab((x, y + .016, z - h * .15), outline=rrect(.13, .09, .02, seg=1), depth=.022, c=.008, **BACK), "Dark")


def bedroll(I, y, z, r=.19, L=1.45):
    I.add(cyl((0, y, z), X, r, L, seg=10, c=.03), "Bedroll")
    for x in (-.42, .42):
        I.add(cyl((x, y, z), X, r + .012, .07, seg=10, c=0, caps=False), "Dark")


def school():
    I = Item("SchoolBag", "Backpack")
    yo = body(I, 1.10, 1.35, 1.5, .32, .42, c=.10, inset=.10, puff=.03, seg=3)
    yp = pocket(I, 0, yo, .80, .95, .72, .12, r=.16, seg=2)
    I.add(slab((0, yo - .008, 1.42), outline=rrect(.9, .05, .01, seg=1), depth=.02, c=.006, **BACK), "Dark")
    I.add(slab((0, yp - .008, 1.02), outline=rrect(.66, .04, .01, seg=1), depth=.02, c=.006, **BACK), "Dark")
    handle(I, .60, 1.84)
    straps(I, chest=False)
    return I


def duffle():
    I = Item("DuffleBag", "Backpack")
    C = (0, Y0 + .38, .72)
    I.add(cyl(C, X, .38, 1.9, seg=12, c=.09))
    for x in (-.55, .55):
        I.add(cyl((x, C[1], C[2]), X, .392, .09, seg=12, c=0, caps=False), "Dark")
    I.add(slab((0, C[1], 1.095), outline=rrect(1.5, .05, .01, seg=1), depth=.014, c=.005, **TOP), "Dark")  # zip
    p = round_path([(-.55, C[1] - .035, 1.08), (-.36, C[1] - .035, 1.24), (.36, C[1] - .035, 1.24), (.55, C[1] - .035, 1.08)], .05)
    I.add(ribbon(p, (0, .07, 0), .025, c=.008, inner=True, hint=up), "Dark")
    # sling: across the chest, over the wearer's shoulder, down the back to the bag
    d = Vector((-1.70, 0, -1.40)).normalized()
    W = Vector((-d.z, 0, d.x)) * .20
    a = Vector((.86, -.506, 1.97)) - W / 2
    I.add(ribbon([a, a + d * 2.15], W, .028), "Dark", "Straps")
    I.add(ribbon([(.64, -.52, 2.012), (.64, .52, 2.012)], (.22, 0, 0), .028, hint=yz), "Dark", "Straps")
    d2 = Vector((-.22, 0, -.92)).normalized()
    W2 = Vector((-d2.z, 0, d2.x)) * .20
    b = Vector((.75, .506, 1.99)) - W2 / 2
    I.add(ribbon([b, b + d2 * 1.0], W2, .028), "Dark", "Straps")
    return I


def hiking():
    I = Item("HikingBag", "Backpack")
    yo = body(I, 1.12, 1.5, 1.46, .2, .58, c=.09)
    lid(I, Y0 + .36, 1.72, 1.56, .66, .30)
    side_pocket(I, .75, Y0 + .30, .82, .42, .75, .15)
    yp = pocket(I, 0, yo, .92, 1.0, .78, .13)
    bedroll(I, Y0 + .30, .19)
    for x in (-.30, .30):
        vstrap(I, x, yo - .004, 1.50, .46)
    handle(I, .64, 2.02)
    straps(I)
    return I


def assault():
    I = Item("AssaultBag", "Backpack")
    yo = body(I, 1.15, 1.3, 1.45, .14, .40, c=.07, inset=.07, puff=.015)
    yu = pocket(I, 0, yo, 1.52, 1.0, .46, .11)
    yl = pocket(I, 0, yo, .90, 1.05, .66, .16)
    for z in (.72, .90, 1.08):
        I.add(strip((0, yl, z), L=.85, **BACK), "Dark")
    I.add(slab((0, yu - .004, 1.52), outline=rrect(.6, .2, .02, seg=1), depth=.012, c=.005, **BACK), "Dark")
    for z in (.80, 1.30):
        I.add(slab((.65, Y0 + .20, z), outline=rrect(.36, .06, .01, seg=1), depth=.02, c=.006, **RIGHT), "Dark", both=True)
    handle(I, .62, 1.875)
    straps(I)
    return I


def alice():
    I = Item("ALICEPack", "Backpack")
    yo = body(I, 1.02, 1.5, 1.25, .1, .58, c=.06, inset=.07, puff=.02, seg=1)
    lid(I, Y0 + .35, 1.50, 1.58, .70, .22, r=.08)
    for x in (-.49, 0, .49):
        yp = pocket(I, x, yo, .68, .44, .50, .16, r=.05)
        I.add(slab((x, yp - .07, .86), outline=rrect(.47, .18, .04, seg=1), depth=.085, c=.03, **BACK))  # pocket flap
        I.add(slab((x, yp + .008, .80), outline=rrect(.07, .12, .01, seg=1), depth=.018, c=.006, **BACK), "Dark")
    for x in (-.36, .36):
        vstrap(I, x, yo - .004, 1.28, .62)
    for x in (-.80, .80):  # external frame
        I.add(cyl((x, Y0 + .05, 1.03), Z, .03, 1.58, seg=6, c=0), "Metal")
    for z in (.27, 1.79):
        I.add(cyl((0, Y0 + .05, z), X, .03, 1.66, seg=6, c=0), "Metal")
    bedroll(I, Y0 + .36, 1.93, r=.20, L=1.5)
    straps(I)
    return I


def rucksack():
    I = Item("Rucksack", "Backpack")
    yo = body(I, 1.05, 1.6, 1.6, .25, .68, c=.10, inset=.09, puff=.025)
    lid(I, Y0 + .40, 1.72, 1.64, .74, .30, r=.14)
    side_pocket(I, .80, Y0 + .36, .86, .50, .92, .20)
    yp = pocket(I, 0, yo, .82, 1.1, .78, .16, r=.1)
    for x in (-.34, .34):
        vstrap(I, x, yo - .004, 1.52, .52)
        vstrap(I, x, yp - .004, .80, .74, buckle=False)
    I.add(slab((0, yp - .004, .50), outline=rrect(1.0, .07, .01, seg=1), depth=.02, c=.006, **BACK), "Dark")
    handle(I, .66, 2.02)
    straps(I, w=.28)
    return I


if __name__ == "__main__":
    run("Backpacks", [school(), duffle(), hiking(), assault(), alice(), rucksack()], render="--no-render" not in sys.argv)
