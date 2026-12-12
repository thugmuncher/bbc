"""Hats, helmets and night vision. All attach to Head (1.2 cylinder, centre z 2.6 in the authoring frame).
Run: python3 hats.py [--no-render]"""
import sys
from gearlib import *
import helmets_hq as HQ

FULL = list(range(0, 360, 15))
hy = lambda p: Vector((0, p.y, p.z - 2.6))


def rimf(front, side, back):
    def f(th):
        a = abs(((th + 180) % 360) - 180)
        if a <= 90:
            t = a / 90
            return front + (side - front) * t * t * (3 - 2 * t)
        t = (a - 90) / 90
        return side + (back - side) * t * t * (3 - 2 * t)
    return f


def shell(I, R, rim, flare=0.0, lip=.05, top=3.30, role="Skin"):
    def prof(th):
        zr = rim(th)
        return [(R - lip, zr), (R + flare, zr), (R + flare * .3, zr + (2.95 - zr) * .4), (R, 2.95), (R * .93, 3.10),
                (R * .74, top - .08), (R * .40, top - .015)]
    I.add(lathe(prof, FULL, closed=True, pole=top), role)


def chin_strap(I, rim, cup=True):
    for a0 in (82, -98):
        zr = rim(90)
        I.add(lathe([(.606, 2.10), (.626, 2.10), (.626, zr + .02), (.606, zr + .02)], arc(a0, a0 + 16, 8)), "Dark")
    I.add(lathe([(.606, 2.05), (.628, 2.05), (.628, 2.13), (.606, 2.13)], arc(-98, 98, 14)), "Dark")
    if cup:
        I.add(lathe([(.62, 2.03), (.65, 2.03), (.65, 2.15), (.62, 2.15)], arc(-20, 20, 10)), "Dark")


def band(I, r0, r1, z0, z1, thetas=FULL, closed=True, role="Dark"):
    I.add(lathe([(r0, z0), (r1, z0), (r1, z1), (r0, z1)], thetas, closed=closed), role)


def rails(I, R, z):
    for a0 in (58, -122):
        band(I, R - .01, R + .035, z, z + .10, arc(a0, a0 + 64, 16), closed=False)


def shroud(I, R, z=2.90):
    I.add(slab((0, -(R - .01), z), outline=rrect(.20, .17, .03, seg=1), depth=.045, c=.012, **FRONT), "Dark")


def beanie():
    I = Item("Beanie", "Hat", "Head")
    R = .632
    rim = rimf(2.74, 2.62, 2.56)
    def prof(th):
        zr = rim(th)
        return [(R - .03, zr), (R + .04, zr), (R + .04, zr + .16), (R, zr + .175), (R, 2.98), (R * .90, 3.12), (R * .66, 3.22), (R * .33, 3.268)]
    I.add(lathe(prof, FULL, closed=True, pole=3.28))
    return I


def shemagh():
    """Scarf wrapped over head and lower face; eyes left open."""
    I = Item("Shemagh", "Hat", "Head")
    R = .655
    rim = rimf(2.80, 2.03, 2.03)
    shell(I, R, rim, lip=.045, top=3.27)
    I.add(lathe([(R - .04, 2.0), (R + .03, 2.0), (R + .05, 2.26), (R + .03, 2.50), (R - .04, 2.52)], arc(-84, 84, 14)))  # face wrap
    I.add(lathe([(R - .01, 2.82), (R + .05, 2.83), (R + .065, 2.88), (R + .03, 2.935), (R - .01, 2.94)], FULL, closed=True))  # brow roll
    I.add(lathe([(R - .05, 2.0), (R + .07, 2.0), (R + .105, 2.08), (R + .06, 2.17), (R - .02, 2.18)], FULL, closed=True))  # neck roll
    I.add(slab((.30, R + .06, 2.26), outline=[(-.12, .16), (.12, .16), (.07, -.22), (-.02, -.26), (-.09, -.20)], depth=.04, c=.012, **BACK))  # tail
    return I


def nvg(name, down):
    I = Item(name, "Hat", "Head")
    band(I, .604, .626, 2.80, 2.89)
    p = round_path([(-.04, -.615, 2.86), (-.04, -.615, 3.13), (-.04, -.47, 3.215), (-.04, .47, 3.215), (-.04, .615, 3.13), (-.04, .615, 2.86)], .07)
    I.add(ribbon(p, (.08, 0, 0), .018, c=.006, hint=hy), "Dark")
    I.add(lathe([(.604, 2.89), (.622, 2.89), (.622, 3.14), (.604, 3.14)], arc(84, 96, 6)), "Dark")
    I.add(lathe([(.604, 2.89), (.622, 2.89), (.622, 3.14), (.604, 3.14)], arc(-96, -84, 6)), "Dark")
    I.add(slab((0, -.622, 2.86), outline=rrect(.22, .15, .03, seg=1), depth=.05, c=.012, **FRONT), "Dark")   # mount plate
    I.add(slab((0, .622, 2.84), outline=rrect(.28, .17, .03, seg=1), depth=.08, c=.02, **BACK), "Dark")      # battery pack
    if down:
        a, C = -Y, Vector((0, -.70, 2.66))
        I.add(slab((0, -.67, 2.78), outline=rrect(.08, .16, .01, seg=1), depth=.09, c=.01, **FRONT), "Dark")
        fr = FRONT
    else:
        a = Vector((0, -.26, .966)).normalized()
        C = Vector((0, -.745, 2.90))
        I.add(slab((0, -.67, 2.87), outline=rrect(.08, .10, .01, seg=1), depth=.09, c=.01, **FRONT), "Dark")
        fr = dict(U=X, V=a.cross(X), N=a)
    I.add(slab(C, outline=rrect(.44, .17, .03, seg=1), depth=.10, c=.02, **fr), "Dark")                     # bridge housing
    for sx in (-.125, .125):
        I.add(cyl(C + X * sx + a * .17, a, .088, .27, seg=8, c=.016), "Dark")
        I.add(cyl(C + X * sx + a * .308, a, .066, .012, seg=8, c=0), "Lens")
    return I


if __name__ == "__main__":
    items = [shemagh(), beanie(), HQ.riot(), HQ.tactical(), HQ.military(), HQ.assault(), HQ.specops(), nvg("NVG_Down", True), nvg("NVG_Up", False)]
    run("Hats", items, render="--no-render" not in sys.argv, look=(0, 0, 2.6), views=[("front", (-2.5, 4.3, 3.3)), ("side", (-5.0, .3, 2.8)), ("back", (2.6, -4.2, 3.4))], res=560, samples=40,
        skin=(0.045, 0.05, 0.04))
