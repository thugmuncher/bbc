"""The six backpacks (second design pass: rounded soft volumes, more straps and pockets).
Modelled against a bare back: front face 0.56 studs behind the torso centre.
`<Bag>_Straps` (shoulder straps, chest strap, hip belt) is a separate mesh so the game can keep it on the body
when it pushes the bag out over a vest.  Run: python3 backpacks.py [--no-render]"""
import sys
from gearlib import *

Y0 = 0.56


def straps(I, x0=.62, w=.24, chest=True, belt=False):
    p = round_path([(x0, .585, 1.45), (x0, .585, 1.90), (x0, .50, 2.012), (x0, -.48, 2.012), (x0, -.506, 1.93), (x0, -.506, 1.10)], .05)
    I.add(ribbon(p, (w, 0, 0), .03, hint=yz), "Dark", "Straps", both=True)
    I.add(slab((x0 + w / 2, -.534, 1.30), outline=rrect(w + .04, .09, .02, seg=1), depth=.02, c=.007, **FRONT), "Dark", "Straps", both=True)
    if chest:
        I.add(ribbon([(-x0, -.506, 1.42), (x0, -.506, 1.42)], (0, 0, .07), .02, c=.006), "Dark", "Straps")
        I.add(slab((0, -.524, 1.455), outline=rrect(.14, .10, .02, seg=1), depth=.022, c=.008, **FRONT), "Dark", "Straps")
    if belt:
        p = round_path([(.80, .59, .40), (1.008, .50, .40), (1.008, -.50, .40), (.92, -.508, .40), (0, -.508, .40)], .05)
        I.add(ribbon(p, (0, 0, .14), .026, c=.008), "Dark", "Straps", both=True)
        I.add(slab((0, -.532, .47), outline=rrect(.22, .17, .03, seg=1), depth=.03, c=.01, **FRONT), "Dark", "Straps")


def handle(I, y, z, w=.15):
    p = round_path([(-w, y, z - .02), (-w + .03, y, z + .10), (w - .03, y, z + .10), (w, y, z - .02)], .03)
    I.add(ribbon(p, (0, .07, 0), .025, c=.008, inner=True, hint=up), "Dark")


def body(I, zc, w, h, r, d, rnd=.14, seg=2):
    I.add(soft((0, Y0, zc), outline=rrect(w, h, r, seg=seg), depth=d, r=rnd, **BACK))
    return Y0 + d


def lid(I, yc, z, w, dy, depth, r=.14, rnd=.10):
    I.add(soft((0, yc, z), outline=rrect(w, dy, r), depth=depth, r=rnd, **TOP))


def pocket(I, x, y, z, w, h, d, r=.10, rnd=.06, role="Skin"):
    I.add(soft((x, y - .02, z), outline=rrect(w, h, r), depth=d + .02, r=rnd, steps=2, flat=.03, **BACK), role)
    return y + d


def side_pocket(I, x, yc, z, dy, h, d):
    I.add(soft((x - .02, yc, z), outline=rrect(dy, h, .10), depth=d + .02, r=.07, steps=2, flat=.03, **RIGHT), both=True)


def patch(I, x, y, z, w, h, d=.014, role="Dark"):
    I.add(slab((x, y - .004, z), outline=rrect(w, h, .012, seg=1), depth=d + .004, c=.005, **BACK), role)


def buckle(I, x, y, z, w=.13, h=.09):
    I.add(slab((x, y - .004, z), outline=rrect(w, h, .02, seg=1), depth=.03, c=.009, **BACK), "Dark")


def vstrap(I, x, y, z, h, b=True):
    patch(I, x, y, z, .07, h, .018)
    if b:
        buckle(I, x, y + .012, z - h * .15)


def side_strap(I, x, yc, z, dy=.40):
    I.add(slab((x - .004, yc, z), outline=rrect(dy, .06, .01, seg=1), depth=.022, c=.006, **RIGHT), "Dark", both=True)
    I.add(slab((x + .012, yc + .05, z), outline=rrect(.10, .10, .02, seg=1), depth=.026, c=.008, **RIGHT), "Dark", both=True)


def bedroll(I, y, z, r=.19, L=1.45, role="Bedroll"):
    I.add(cyl((0, y, z), X, r, L, seg=10, c=.035), role)
    for x in (-.42, .42):
        I.add(cyl((x, y, z), X, r + .012, .07, seg=10, c=0, caps=False), "Dark")


def school():
    """Small rounded day pack: front pocket, zips with pulls, side bottle sleeves."""
    I = Item("SchoolBag", "Backpack")
    yo = body(I, 1.12, 1.30, 1.44, .36, .46, rnd=.17, seg=3)
    yp = pocket(I, 0, yo, .82, .94, .70, .13, r=.20)
    patch(I, 0, yo, 1.46, .86, .045)
    patch(I, .46, yo + .01, 1.43, .05, .11)          # zip pull
    patch(I, 0, yp, 1.03, .64, .04)
    patch(I, .35, yp + .01, 1.00, .045, .10)
    patch(I, 0, yp, .70, .30, .12, .010)             # label
    I.add(slab((.63, Y0 + .23, .68), outline=rrect(.32, .42, .05, seg=1), depth=.05, c=.02, **RIGHT), "Dark", both=True)  # bottle sleeves
    handle(I, .60, 1.84)
    straps(I, chest=False)
    return I


def duffle():
    """Barrel duffle slung across the back: wrap handles, end grips, side pocket."""
    I = Item("DuffleBag", "Backpack")
    C = Vector((0, Y0 + .40, .72))
    I.add(cyl(C, X, .40, 1.9, seg=12, c=.11))
    for x in (-.52, .52):
        I.add(cyl((x, C.y, C.z), X, .412, .10, seg=12, c=0, caps=False), "Dark")
    I.add(slab((0, C.y, C.z + .395), outline=rrect(1.5, .05, .01, seg=1), depth=.014, c=.005, **TOP), "Dark")  # zip
    p = round_path([(-.52, C.y - .035, 1.10), (-.34, C.y - .035, 1.27), (.34, C.y - .035, 1.27), (.52, C.y - .035, 1.10)], .05)
    I.add(ribbon(p, (0, .07, 0), .025, c=.008, inner=True, hint=up), "Dark")
    I.add(soft((0, C.y + .34, .70), outline=rrect(.86, .34, .08), depth=.11, r=.05, steps=2, flat=.03, **BACK))  # side pocket
    patch(I, 0, C.y + .45, .80, .66, .035)
    I.add(slab((.95, C.y, C.z), outline=rrect(.07, .30, .01, seg=1), depth=.03, c=.008, **RIGHT), "Dark", both=True)  # end grips
    d = Vector((-1.70, 0, -1.40)).normalized()
    W = Vector((-d.z, 0, d.x)) * .20
    a = Vector((.86, -.506, 1.97)) - W / 2
    I.add(ribbon([a, a + d * 2.15], W, .028), "Dark", "Straps")
    I.add(ribbon([(.64, -.52, 2.012), (.64, .52, 2.012)], (.22, 0, 0), .028, hint=yz), "Dark", "Straps")
    d2 = Vector((-.22, 0, -.92)).normalized()
    W2 = Vector((-d2.z, 0, d2.x)) * .20
    b = Vector((.75, .506, 1.99)) - W2 / 2
    I.add(ribbon([b, b + d2 * 1.0], W2, .028), "Dark", "Straps")
    I.add(soft((-.02, -.506, 1.25), outline=rrect(.34, .22, .04), depth=.05, r=.03, steps=1, flat=.02,
               U=Vector((-d.z, 0, d.x)), V=-d, N=-Y), "Dark", "Straps")  # shoulder pad on the sling
    return I


def hiking():
    """Tall mountain pack: floating lid, stuff pocket, side pockets, bedroll below, hip belt."""
    I = Item("HikingBag", "Backpack")
    yo = body(I, 1.14, 1.44, 1.46, .24, .60)
    lid(I, Y0 + .38, 1.72, 1.50, .68, .31)
    side_pocket(I, .72, Y0 + .30, .84, .42, .74, .14)
    yp = pocket(I, 0, yo, .94, .98, .80, .13)
    patch(I, 0, yp, 1.20, .70, .04)
    bedroll(I, Y0 + .30, .20)
    for x in (-.30, .30):
        vstrap(I, x, yo, 1.52, .44)
    side_strap(I, .72, Y0 + .30, 1.36)
    I.add(slab((0, Y0 + .38, 2.03), outline=rrect(.9, .05, .01, seg=1), depth=.012, c=.005, **TOP), "Dark")  # lid zip
    handle(I, .64, 2.02)
    straps(I, belt=True)
    return I


def assault():
    """Compact three-tier assault pack with webbing, compression straps and a patch panel."""
    I = Item("AssaultBag", "Backpack")
    yo = body(I, 1.15, 1.26, 1.46, .20, .42, rnd=.12)
    yu = pocket(I, 0, yo, 1.54, .98, .44, .11)
    yl = pocket(I, 0, yo, .90, 1.04, .70, .17)
    for z in (.70, .88, 1.06):
        I.add(strip((0, yl, z), L=.80, **BACK), "Dark")
    patch(I, 0, yu, 1.55, .58, .20)
    patch(I, 0, yl, 1.19, .80, .035)
    for z in (.78, 1.30):
        side_strap(I, .63, Y0 + .21, z, dy=.36)
    for z in (1.02, 1.54):
        I.add(strip((.632, Y0 + .21, z), L=.30, d=.012, **RIGHT), "Dark", both=True)
    I.add(cyl((.50, yo - .05, 1.66), Vector((0, 1, .5)), .03, .22, seg=6, c=.008), "Dark")  # hydration port / tube stub
    handle(I, .62, 1.88)
    straps(I)
    return I


def alice():
    """Frame pack: boxy sack on a metal frame, three flap pockets, strapped lid, bedroll on top."""
    I = Item("ALICEPack", "Backpack")
    yo = body(I, 1.02, 1.48, 1.24, .12, .60, rnd=.10)
    lid(I, Y0 + .37, 1.50, 1.56, .74, .23, r=.10, rnd=.08)
    for x in (-.49, 0, .49):
        yp = pocket(I, x, yo, .68, .44, .50, .16, r=.06, rnd=.05)
        I.add(slab((x, yp - .08, .86), outline=rrect(.47, .19, .04, seg=1), depth=.095, c=.03, **BACK))  # pocket flap
        patch(I, x, yp + .012, .79, .07, .13, .018)
    for x in (-.36, .36):
        vstrap(I, x, yo, 1.28, .60)
    for x in (-.80, .80):
        I.add(cyl((x, Y0 + .05, 1.03), Z, .03, 1.58, seg=6, c=0), "Metal")
    for z in (.27, 1.79):
        I.add(cyl((0, Y0 + .05, z), X, .03, 1.66, seg=6, c=0), "Metal")
    I.add(soft((0, Y0 + .0, .33), outline=rrect(1.2, .26, .08), depth=.07, r=.04, steps=1, flat=.02, **BACK), "Dark")  # kidney pad
    bedroll(I, Y0 + .38, 1.95, r=.20, L=1.5)
    straps(I, belt=True)
    return I


def rucksack():
    """Large field rucksack: big side pockets, long front pocket, cinched lid, rolled tarp under the lid straps."""
    I = Item("Rucksack", "Backpack")
    yo = body(I, 1.04, 1.56, 1.58, .30, .70, rnd=.20)
    lid(I, Y0 + .43, 1.70, 1.60, .78, .31, r=.16)
    side_pocket(I, .78, Y0 + .38, .86, .52, .94, .20)
    yp = pocket(I, 0, yo, .80, 1.06, .80, .17, r=.12)
    for x in (-.34, .34):
        vstrap(I, x, yo, 1.50, .50)
        vstrap(I, x, yp, .80, .76, b=False)
    patch(I, 0, yp, .52, .98, .07, .02)
    buckle(I, 0, yp + .016, .52, .16, .11)
    side_strap(I, .78, Y0 + .38, 1.46, dy=.50)
    I.add(cyl((0, yo + .05, 1.52), X, .11, 1.1, seg=8, c=.03), "Bedroll")  # rolled tarp
    handle(I, .68, 2.01)
    straps(I, w=.28, belt=True)
    return I


if __name__ == "__main__":
    run("Backpacks", [school(), duffle(), hiking(), assault(), alice(), rucksack()], render="--no-render" not in sys.argv)
