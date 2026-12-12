"""High-detail helmets. Each is split into colour-zone meshes that stay under the per-mesh budget:
Skin (shell), Dark (trim + hardware), Detail (rails / velcro / small parts, role Dark), ChinStrap (role Dark),
plus Headset or Glass where the helmet has them."""
from gearlib import *

SEG = [i * 7.5 for i in range(48)]
SEG24 = [i * 15 for i in range(24)]


def smooth(a, a0, a1, v0, v1):
    t = min(1, max(0, (a - a0) / (a1 - a0)))
    return v0 + (v1 - v0) * t * t * (3 - 2 * t)


def rim_cut(brow, ear, back, up=(48, 72), down=(112, 140)):
    def f(th):
        a = abs(((th + 180) % 360) - 180)
        return smooth(a, up[0], up[1], brow, ear) if a < (up[1] + down[0]) / 2 else smooth(a, down[0], down[1], ear, back)
    return f


class Helmet:
    def __init__(self, name, rim, R=.70, SY=1.10, ZEQ=2.86, H=.56, E=2.8, flare=0.0):
        self.I = Item(name, "Hat", "Head")
        self.rim, self.R, self.SY, self.ZEQ, self.H, self.E, self.flare = rim, R, SY, ZEQ, H, E, flare
        self.ZTOP = ZEQ + H

    def rad(self, z):
        r = self.R if z <= self.ZEQ else self.R * max(0.0, 1 - ((z - self.ZEQ) / self.H) ** self.E) ** (1 / self.E)
        if self.flare and z < 2.80:
            r += self.flare * min(1.0, (2.80 - z) / 0.30) ** 2
        return r

    def surf(self, th, z, off=0.0):
        r = self.rad(z) + off
        return Vector((r * math.sin(math.radians(th)), -r * math.cos(math.radians(th)) * self.SY, z))

    def add(self, *a, **k):
        self.I.add(*a, **k)

    # ---- core
    def shell(self):
        fr = [.16, .34, .52, .68, .81, .91, .965, .992]
        def prof(th):
            zr = self.rim(th)
            return [(.612, zr), (self.rad(zr), zr)] + [(self.rad(zr + (self.ZTOP - zr) * f), zr + (self.ZTOP - zr) * f) for f in fr]
        self.add(lathe(prof, SEG, closed=True, pole=self.ZTOP, sy=self.SY))

    def trim(self):
        def prof(th):
            zr = self.rim(th)
            r = self.rad(zr)
            return [(r - .04, zr - .014), (r + .022, zr - .014), (r + .03, zr + .026), (r, zr + .052)]
        self.add(lathe(prof, SEG, closed=True, sy=self.SY), "Dark")

    def patch(self, th0, th1, z0, z1, off=.009, nz=3, role="Dark", mesh="Detail", step=12):
        zs = [z0 + (z1 - z0) * k / nz for k in range(nz + 1)]
        prof = [(self.rad(z0) - .01, z0)] + [(self.rad(z) + off, z) for z in zs] + [(self.rad(z1) - .01, z1)]
        self.add(lathe(prof, arc(th0, th1, step), sy=self.SY, caps=True), role, mesh)

    def ring(self, z0, z1, off=.012, role="Dark", mesh=None, thetas=SEG24, closed=True):
        prof = [(self.rad(z0) - .01, z0), (self.rad(z0) + off, z0), (self.rad(z1) + off, z1), (self.rad(z1) - .01, z1)]
        self.add(lathe(prof, thetas, closed=closed, sy=self.SY, caps=not closed), role, mesh)

    def bolts(self, places, r=.024):
        for a, z in places:
            self.add(cyl(self.surf(a, z, .006), frame_at(a)["N"], r, .016, seg=8, c=.005), "Dark", both=True)

    # ---- accessories
    def rails(self, z0=2.99, a0=56, a1=122):
        rad, z1 = self.rad, z0 + .125
        rail = [(rad(z0) - .01, z0), (rad(z0) + .034, z0 + .006), (rad(z0) + .05, z0 + .028), (rad(z1) + .05, z1 - .028),
                (rad(z1) + .034, z1 - .006), (rad(z1) - .01, z1)]
        self.add(lathe(rail, arc(a0, a1, 8.25), sy=self.SY, caps=True), "Dark", "Detail", both=True)
        zs = z0 + .045
        slot = [(rad(zs) + .045, zs), (rad(zs) + .062, zs + .005), (rad(zs) + .062, zs + .035), (rad(zs) + .045, zs + .04)]
        for a in (a0 + 8, a0 + 26, a0 + 44):
            self.add(lathe(slot, arc(a, a + 12, 6), sy=self.SY, caps=True), "Dark", "Detail", both=True)
        for a in (a0 + 3, a1 - 3):
            self.add(cyl(self.surf(a, z0 + .062, .05), frame_at(a)["N"], .017, .016, seg=6, c=.004), "Dark", "Detail", both=True)
        zr = self.rim(a0 + 4)
        self.add(lathe([(rad(zr) - .01, zr), (rad(zr) + .04, zr + .005), (rad(z0) + .04, z0 + .01), (rad(z0) - .01, z0 + .01)],
                       arc(a0, a0 + 10, 5), sy=self.SY, caps=True), "Dark", "Detail", both=True)

    def shroud(self, z=2.935, bungee=True):
        ys = -(self.rad(z + .10) * self.SY) + .004
        self.add(slab((0, ys, z), outline=[(-.12, -.10), (.12, -.10), (.135, -.04), (.135, .07), (.09, .11), (-.09, .11), (-.135, .07), (-.135, -.04)],
                      depth=.045, c=.014, **FRONT), "Dark")
        self.add(slab((0, ys - .045, z - .005), outline=rrect(.15, .12, .02, seg=1), depth=.012, c=.005, **FRONT), "Dark")
        self.add(slab((0, ys - .045, z - .095), outline=rrect(.10, .05, .012, seg=1), depth=.03, c=.008, **FRONT), "Dark")
        for sx in (-.105, .105):
            for dz in (-.065, .07):
                self.add(cyl((sx * (.85 if dz > 0 else 1), ys - .047, z + dz), Y, .013, .012, seg=6, c=.003), "Dark")
        if bungee:
            for sx in (-1, 1):
                self.add(tube([self.surf(sx * a, zz, .012) for a, zz in ((9, z + .095), (25, z + .135), (42, z + .135), (57, z + .115))], .011, seg=4), "Dark")

    def chin_strap(self, af=58, ar=124, cup=True, nape=True):
        CS = "ChinStrap"
        zf, zr = self.rim(af) + .03, self.rim(ar) - .07
        front = [(af, zf), (af - 8, zf - .45 * (zf - 2.085)), (32, 2.18), (14, 2.085)]
        rear = [(ar, zr), (100, (zr + 2.15) / 2 - .06), (58, 2.15), (14, 2.085)]
        for pts in (front, rear):
            self.add(cyl_strip(pts, .075, .606, .018), "Dark", CS, both=True)
        if cup:
            self.add(lathe([(.606, 2.025), (.648, 2.025), (.662, 2.085), (.648, 2.145), (.606, 2.145)], arc(-17, 17, 8.5), caps=True), "Dark", CS)
        else:
            self.add(cyl_strip([(-14, 2.085), (14, 2.085)], .075, .606, .018), "Dark", CS)
        self.add(slab(Vector(frame_at(36)["N"]) * .618 + Z * 2.20, outline=rrect(.11, .10, .02, seg=1), depth=.028, c=.008, **frame_at(36)), "Dark", CS)
        if nape:
            zb = self.rim(160)
            self.add(cyl_strip([(150, zb + .04), (164, 2.40)], .07, .606, .018), "Dark", CS, both=True)
            self.add(soft((0, .60, 2.36), outline=rrect(.44, .20, .07), depth=.05, r=.03, steps=2, flat=.02, **BACK), "Dark", CS)

    def headset(self):
        HS, cy = "Headset", .03
        A = lambda p, **k: self.add(p, "Dark", HS, **k)
        A(soft((.598, cy, 2.50), outline=rrect(.35, .47, .165, seg=3), depth=.055, r=.03, steps=1, flat=.02, **RIGHT), both=True)   # ear seal
        A(soft((.648, cy, 2.50), outline=rrect(.31, .43, .14, seg=3), depth=.155, r=.075, steps=3, flat=.02, **RIGHT), both=True)   # cup
        A(slab((.800, cy, 2.50), outline=rrect(.17, .27, .06), depth=.016, c=.007, **RIGHT), both=True)
        A(cyl((.745, cy - .185, 2.40), Y, .036, .07, seg=6, c=.012), both=True)
        A(cyl((.735, cy + .02, 2.725), Z, .046, .05, seg=6, c=.012), both=True)
        A(slab((.715, cy, 2.86), outline=rrect(.065, .33, .02, seg=1), depth=.045, c=.012, **RIGHT), both=True)
        A(cyl((.76, cy, 2.72), X, .05, .05, seg=6, c=.012), both=True)
        A(cyl((.765, cy, 3.02), X, .04, .04, seg=6, c=.01), both=True)
        A(tube(round_path([(.76, -.12, 2.40), (.78, -.36, 2.34), (.66, -.62, 2.32), (.42, -.75, 2.35)], .12, seg=3), .014, seg=6))
        A(cyl((.38, -.765, 2.355), Vector((-.24, -.13, .03)), .042, .11, seg=8, c=.018))
        A(tube(round_path([(-.72, .20, 2.36), (-.66, .40, 2.30), (-.40, .60, 2.28), (-.15, .64, 2.40), (-.10, .70, 2.62)], .10, seg=2), .012, seg=4))

    def face_arc(self, half, z0, z1, off, t=.03, role="Skin", mesh=None, step=11, bow=0.0):
        """Curved plate in front of the face (visors): outer face, top/bottom lips and end caps."""
        r = self.R + off
        zm = (z0 + z1) / 2
        prof = [(r, z0), (r + t, z0), (r + t + bow, zm), (r + t, z1), (r, z1)] if bow else [(r, z0), (r + t, z0), (r + t, z1), (r, z1)]
        self.add(lathe(prof, arc(-half, half, step), sy=self.SY, caps=True), role, mesh)

    def pivots(self, a, z, r=.08, off=.03):
        n = frame_at(a)["N"]
        self.add(cyl(self.surf(a, z, off), n, r, .05, seg=10, c=.014), "Dark", both=True)
        self.add(cyl(self.surf(a, z, off + .035), n, r * .4, .03, seg=6, c=.008), "Dark", both=True)


def specops():
    h = Helmet("SpecOpsHelmet", rim_cut(2.79, 2.93, 2.50))
    h.shell(); h.trim(); h.rails(); h.shroud()
    h.patch(66, 114, 3.135, 3.285); h.patch(-114, -66, 3.135, 3.285)
    h.patch(-24, 24, 3.10, 3.30, nz=4); h.patch(156, 204, 2.90, 3.24, nz=4)
    h.bolts([(44, 2.93), (136, 2.74)])
    yb = h.rad(2.70) * h.SY - .02
    h.add(soft((0, yb, 2.70), outline=rrect(.42, .25, .05), depth=.11, r=.05, steps=3, flat=.02, **BACK))
    h.add(slab((0, yb + .105, 2.765), outline=rrect(.44, .11, .03, seg=1), depth=.02, c=.008, **BACK))
    h.add(slab((0, yb + .123, 2.74), outline=rrect(.08, .07, .01, seg=1), depth=.012, c=.004, **BACK), "Dark")
    h.add(slab((.21, .30, 3.365), outline=rrect(.11, .16, .03), depth=.05, c=.015, **TOP), "Dark")
    h.add(soft((.21, .30, 3.41), outline=rrect(.075, .11, .03), depth=.03, r=.02, steps=2, flat=.008, **TOP), "Dark")
    lc = h.surf(-88, 3.052, .105)
    h.add(cyl(lc + Vector((0, -.02, 0)), Y, .042, .24, seg=10, c=.012), "Dark")
    h.add(cyl(lc + Vector((0, -.155, 0)), Y, .052, .05, seg=10, c=.010), "Dark")
    h.add(slab(h.surf(-88, 3.052, .045), outline=rrect(.10, .06, .01, seg=1), depth=.03, c=.006, **frame_at(-88)), "Dark")
    h.headset(); h.chin_strap()
    return h.I


def tactical():
    """Mid-cut helmet: rails, velcro, ballistic goggles parked on the brow, helmet-cover band."""
    h = Helmet("TacticalHelmet", rim_cut(2.78, 2.72, 2.50, up=(50, 70), down=(108, 138)), R=.70, SY=1.09, H=.55)
    h.shell(); h.trim(); h.rails(z0=2.97, a0=60, a1=120)
    h.patch(66, 114, 3.12, 3.27); h.patch(-114, -66, 3.12, 3.27)
    h.patch(-22, 22, 3.17, 3.33, nz=3); h.patch(156, 204, 2.66, 2.86)
    h.bolts([(46, 2.90), (134, 2.70)])
    # goggles
    G = "Goggles"
    z0, z1 = 2.87, 3.10
    fr = [(h.rad(z0) - .01, z0), (h.rad(z0) + .05, z0), (h.rad(z0) + .075, z0 + .03), (h.rad(z1) + .075, z1 - .03), (h.rad(z1) + .05, z1), (h.rad(z1) - .01, z1)]
    h.add(lathe(fr, arc(-46, 46, 9.2), sy=h.SY, caps=True), "Dark", G)
    lens = [(h.rad(z0) + .084, z0 + .04), (h.rad(2.985) + .100, 2.985), (h.rad(z1) + .084, z1 - .04)]
    for a0, a1 in ((-40, -4), (4, 40)):
        h.add(lathe(lens, arc(a0, a1, 9), sy=h.SY), "Glass")
    h.add(lathe([(h.rad(2.95) + .07, 2.93), (h.rad(2.95) + .10, 2.94), (h.rad(3.0) + .10, 3.03), (h.rad(3.0) + .07, 3.04)], arc(-4, 4, 4), sy=h.SY, caps=True), "Dark", G)
    h.ring(2.945, 3.02, off=.014, mesh=G, thetas=arc(46, 314, 13.4), closed=False)   # goggle strap round the back
    h.add(slab(h.surf(180, 2.98, .012), outline=rrect(.12, .10, .02, seg=1), depth=.02, c=.007, **BACK), "Dark", G)
    for a in (52, -52):
        h.add(slab(h.surf(a, 2.985, .012), outline=rrect(.08, .11, .02, seg=1), depth=.03, c=.008, **frame_at(a)), "Dark", G)
    # strobe + rear IR patch
    h.add(slab((-.20, .30, 3.345), outline=rrect(.10, .15, .03), depth=.05, c=.015, **TOP), "Dark")
    h.chin_strap(af=60, ar=122)
    return h.I


def military():
    """Full-cut ballistic helmet in a cloth cover: flared brim, cover band with cat-eyes, cover clips, field dressing."""
    h = Helmet("MilitaryHelmet", rim_cut(2.77, 2.47, 2.43, up=(38, 80), down=(100, 150)), R=.705, SY=1.09, H=.54, E=2.6, flare=.045)
    h.shell(); h.trim()
    h.ring(2.90, 2.985, off=.014, thetas=SEG)                                   # cover band
    for a in (165, 195):
        h.patch(a - 6, a + 6, 2.905, 2.98, off=.028, nz=1, step=6)              # cat-eyes
    for a in (0, 45, 90, 135, 180, 225, 270, 315):                              # cover clips at the rim
        zr = h.rim(a)
        h.patch(a - 4, a + 4, zr + .03, zr + .12, off=.016, nz=1, step=4)
    for a in (20, 100, 180, 260, 340):                                          # foliage loops under the band
        h.patch(a - 7, a + 7, 3.06, 3.10, off=.014, nz=1, step=7)
    h.patch(152, 208, 2.60, 2.74, nz=2)                                         # name tape
    h.add(slab((0, -(h.rad(2.88) * h.SY) + .004, 2.88), outline=rrect(.16, .12, .02, seg=1), depth=.03, c=.01, **FRONT), "Dark")  # NVG plate
    for sx in (-.05, .05):
        h.add(cyl((sx, -(h.rad(2.88) * h.SY) - .028, 2.88), Y, .013, .012, seg=6, c=.003), "Dark")
    d = frame_at(-96)                                                           # field dressing tucked in the band
    h.add(soft(h.surf(-96, 2.94, .012), outline=rrect(.26, .15, .04), depth=.07, r=.035, steps=2, flat=.015, **d))
    h.add(slab(h.surf(-96, 2.94, .075), outline=rrect(.05, .16, .01, seg=1), depth=.012, c=.004, **d), "Dark")
    h.bolts([(48, 2.72), (132, 2.66)])
    h.chin_strap(af=62, ar=120)
    return h.I


def assault():
    """Heavy steel assault helmet: armoured visor down with a glass slit, radio ear housings, neck curtain."""
    h = Helmet("AssaultHelmet", rim_cut(2.82, 2.46, 2.44, up=(40, 78), down=(100, 150)), R=.71, SY=1.07, H=.56, E=2.8)
    h.shell(); h.trim()
    V = "Visor"
    h.face_arc(66, 2.20, 2.585, .035, role="Skin", mesh=V)                      # lower plate
    h.face_arc(66, 2.735, 2.90, .035, role="Skin", mesh=V)                      # upper plate
    r = h.R + .035
    for a0, a1 in ((54, 66), (-66, -54)):                                       # side pillars
        h.add(lathe([(r, 2.585), (r + .03, 2.585), (r + .03, 2.735), (r, 2.735)], arc(a0, a1, 6), sy=h.SY, caps=True), "Skin", V)
    h.add(lathe([(r + .012, 2.585), (r + .012, 2.735)], arc(-54, 54, 9), sy=h.SY), "Glass")
    for z in (2.57, 2.725):                                                     # slit frame
        h.add(lathe([(r + .028, z), (r + .044, z), (r + .044, z + .028), (r + .028, z + .028)], arc(-56, 56, 9.33), sy=h.SY, caps=True), "Dark")
    for z in (2.28, 2.36, 2.44):                                                # breathing slots
        h.add(lathe([(r + .028, z), (r + .04, z), (r + .04, z + .035), (r + .028, z + .035)], arc(-26, 26, 13), sy=h.SY, caps=True), "Dark")
    for a in (-48, 48):                                                         # visor rivets
        for z in (2.25, 2.54, 2.86):
            h.add(cyl(Vector(((r + .03) * math.sin(math.radians(a)), -(r + .03) * math.cos(math.radians(a)) * h.SY, z)), frame_at(a)["N"], .016, .014, seg=6, c=.004), "Dark")
    h.pivots(80, 2.83, r=.085, off=.035)
    for a0, a1 in ((64, 84), (-84, -64)):                                       # visor arms
        h.add(lathe([(r - .005, 2.79), (r + .028, 2.79), (r + .028, 2.87), (r - .005, 2.87)], arc(a0, a1, 10), sy=h.SY, caps=True), "Dark")
    h.add(soft((h.R - .03, .04, 2.62), outline=rrect(.36, .38, .11), depth=.10, r=.05, steps=2, flat=.03, **RIGHT), both=True)   # radio ear housings
    h.add(cyl((h.R + .075, .04, 2.62), X, .06, .02, seg=8, c=.006), "Dark", both=True)
    h.add(lathe([(h.R - .03, 2.47), (h.R + .025, 2.47), (h.R + .07, 2.22), (h.R + .05, 2.13), (h.R - .0, 2.15)], arc(102, 258, 12), sy=h.SY, caps=True), "Dark", "Detail")  # neck curtain
    h.ring(2.95, 3.01, off=.012, mesh="Detail")                                 # helmet band
    h.patch(-20, 20, 3.10, 3.26, mesh="Detail"); h.patch(160, 200, 2.70, 2.90, mesh="Detail")
    h.bolts([(30, 3.0), (150, 2.80)], r=.02)
    h.add(tube(round_path([(-(h.R + .06), .10, 2.50), (-(h.R + .03), .34, 2.36), (-.50, .60, 2.26), (-.30, .66, 2.20)], .10, seg=2), .013, seg=4), "Dark", "Detail")  # radio lead
    h.chin_strap(af=62, ar=120, nape=False)
    return h.I


def riot():
    """Police riot helmet: full clear visor with frame and pivot knobs, padded ribbed neck guard, vents, badge plate."""
    h = Helmet("RiotHelmet", rim_cut(2.84, 2.50, 2.46, up=(40, 80), down=(100, 150)), R=.71, SY=1.08, H=.54, E=2.5)
    h.shell(); h.trim()
    h.face_arc(75, 2.12, 2.86, .045, t=.012, role="Glass", step=9.375, bow=.02)
    r = h.R + .045
    h.add(lathe([(r - .02, 2.84), (r + .05, 2.845), (r + .06, 2.90), (r + .04, 2.95), (r - .02, 2.95)], arc(-84, 84, 10.5), sy=h.SY, caps=True), "Dark")  # visor header
    h.add(lathe([(r - .005, 2.095), (r + .03, 2.095), (r + .03, 2.14), (r - .005, 2.14)], arc(-78, 78, 9.75), sy=h.SY, caps=True), "Dark")                # bottom edge
    for a0, a1 in ((72, 80), (-80, -72)):                                                                                                                  # side edges
        h.add(lathe([(r - .005, 2.14), (r + .03, 2.14), (r + .03, 2.84), (r - .005, 2.84)], arc(a0, a1, 8), sy=h.SY, caps=True), "Dark")
    h.pivots(86, 2.87, r=.09, off=.04)
    G = "Detail"
    h.add(lathe([(h.R - .04, 2.47), (h.R + .03, 2.50), (h.R + .12, 2.16), (h.R + .10, 2.08), (h.R + .0, 2.11)], arc(104, 256, 12.67), sy=h.SY, caps=True), "Dark", G)  # neck guard
    for k in range(3):                                                                                                                                      # padded ribs
        z = 2.40 - k * .10
        ro = h.R + .03 + (2.50 - z) * .265
        h.add(lathe([(ro, z - .03), (ro + .028, z - .02), (ro + .028, z + .012), (ro - .008, z + .022)], arc(110, 250, 14), sy=h.SY, caps=True), "Dark", G)
    for a in (74, 90, 106):                                                                                                                                 # vents
        h.patch(a - 5, a + 5, 3.03, 3.19, off=.014, nz=2, step=5, mesh=G)
        h.patch(-a - 5, -a + 5, 3.03, 3.19, off=.014, nz=2, step=5, mesh=G)
    h.add(slab((0, -(h.rad(3.12) * h.SY) + .006, 3.06), outline=[(-.10, -.07), (.10, -.07), (.10, .04), (0, .09), (-.10, .04)], depth=.03, c=.01, **FRONT), "Dark", G)  # badge plate
    h.patch(160, 200, 2.74, 2.94, mesh=G)
    h.bolts([(44, 3.0), (136, 2.72)], r=.02)
    h.chin_strap(af=62, ar=120, nape=False)
    return h.I
