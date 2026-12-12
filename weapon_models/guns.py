"""The five guns and four magazines. Bore axis is h = 0; f = 0 is the rear of the receiver/slide."""
from weaponlib import *


def trigger_guard(M, f0, f1, top, bot, part="Body", w=12):
    M.add(plate([(f0, bot - 5), (f1 - 6, bot - 5), (f1, bot + 2), (f1, top), (f1 - 5, top), (f1 - 5, bot + 3), (f1 - 8, bot), (f0, bot)], w, 1.5), part)


# ------------------------------------------------------------------ magazines
def pistol_mag(M, part, alone=False):
    M.add(plate([(14, -28), (38, -28), (20, -118), (-4, -118)], 20, 1.5), part, "Metal")
    M.add(plate([(-8, -118), (24, -118), (23, -126), (-9, -126)], 27, 2.2), part)
    M.origin(part, 26, -28)
    if alone:
        M.add(rod(12, 40, 4.6, h=-25, seg=8, c=1.2), part + "_Round", "Brass")
        for k in range(5):
            M.add(brick(15 - k * 3.2, 17 - k * 3.2, -52 - k * 13, -49 - k * 13, 20.6), part)   # witness holes


def ak_mag(M, part, alone=False):
    """Curved 30-round magazine. The arc centre is ahead of the gun, so the magazine sweeps forward as it goes down."""
    C, F, Bk, a0, a1 = (497.3, -9.1), 269, 331, 184, 226

    def pt(R, t):
        return C[0] + R * math.cos(math.radians(t)), C[1] + R * math.sin(math.radians(t))

    def arcplate(Ra, Rb, t0, t1, w, c, n=10):
        ts = [t0 + (t1 - t0) * k / n for k in range(n + 1)]
        return plate([pt(Ra, t) for t in ts] + [pt(Rb, t) for t in ts[::-1]], w, c)

    M.add(arcplate(F, Bk, a0, a1, 25, 3.2), part, "Metal")                      # body
    M.add(arcplate(F + 7, F + 27, 191, 224.5, 27.2, 1.1), part)                  # long side ribs
    M.add(arcplate(Bk - 27, Bk - 7, 191, 224.5, 27.2, 1.1), part)
    M.add(arcplate(Bk - 2, Bk + 2.5, 187, 225, 9, 0.9, n=8), part)               # back spine
    M.add(arcplate(F - 2, F + 2, 196, 225, 9, 0.9, n=8), part)                   # front spine
    M.add(arcplate(F - 3.5, Bk + 3.5, a1, a1 + 1.6, 28.5, 1.2, n=1), part)       # floor plate
    M.add(arcplate(F - 6, F - 1, a1 - 1.2, a1 + 1.6, 12, 1.0, n=1), part)        # floor plate toe
    M.origin(part, 198, -38)
    if alone:
        M.add(arcplate(F + 3, Bk - 3, a0 - 2.6, a0, 21, 1.2, n=1), part)         # feed lips
        M.add(arcplate(F - 5, F + 1, a0 - 1, a0 + 2.5, 14, 1.0, n=1), part)      # front lug
        M.add(arcplate(Bk - 1, Bk + 6, a0 + 1, a0 + 4, 12, 1.0, n=1), part)      # rear lug
        M.add(rod(170, 226, 5.6, h=-21, seg=8, c=1.5), part + "_Round", "Brass")


def dmr_mag(M, part, alone=False):
    M.add(plate([(142, -52), (204, -52), (207, -108), (147, -111)], 24, 2.0), part, "Metal")
    M.add(plate([(143, -110), (210, -107), (210, -115), (144, -118)], 27, 2.0), part)
    for h in (-70, -86):
        M.add(brick(150, 200, h - 2, h, 25.2), part)
    M.origin(part, 173, -52)
    if alone:
        M.add(rod(144, 202, 5.9, h=-49, seg=8, c=1.5), part + "_Round", "Brass")


def sniper_mag(M, part, alone=False):
    M.add(plate([(132, -46), (200, -46), (200, -80), (134, -82)], 25, 2.0), part, "Metal")
    M.add(plate([(129, -80), (203, -78), (203, -86), (130, -88)], 28, 2.0), part)
    M.origin(part, 166, -46)
    if alone:
        M.add(rod(134, 198, 5.9, h=-43, seg=8, c=1.5), part + "_Round", "Brass")


# ------------------------------------------------------------------ guns
def pistol():
    M = Model("Pistol", "Gun")
    B = "Body"
    M.add(plate([(0, -8), (170, -8), (170, -22), (66, -24), (62, -30), (40, -114), (-22, -118), (-26, -110), (-6, -40), (-10, -22), (-8, -12)], 28, 3.0), B, "Dark")
    M.add(plate([(-1, -46), (50, -42), (36, -104), (-17, -108)], 29.8, 0.8), B)                 # grip panels
    for k in range(5):
        M.add(brick(3 - k * 3.6, 43 - k * 3.4, -52 - k * 11, -50 - k * 11, 30.8), B)            # grip ribs
    trigger_guard(M, 62, 116, -22, -58, B)
    for f0 in (124, 138, 152):
        M.add(brick(f0, f0 + 9, -27.5, -22, 20), B)                                              # accessory rail
    M.origin(B, 12, -72)
    BM = "Body_Metal"
    M.add(rod(176, 190, 6.6, seg=10, c=1.0), BM, "Metal")                                        # barrel muzzle
    M.add(plate([(84, -24), (92, -24), (90, -40), (86, -51), (82, -50), (84, -40)], 6, 1.2), BM)  # trigger
    M.add(brick(70, 98, -13, -9.5, 2.4, r=-15), BM)                                              # slide stop
    M.add(knob(58, -34, -16.5, 16.5, 3.2, seg=6, c=0.6), BM)                                     # mag release
    S = "Slide"
    M.add(plate([(0, -8), (186, -8), (186, 16), (182, 21), (4, 21), (0, 17)], 26, 2.6), S, "Metal")
    for k in range(6):
        M.add(brick(8 + k * 5.5, 11 + k * 5.5, -5, 17, 27.4), S)                                 # rear serrations
    for k in range(4):
        M.add(brick(150 + k * 5.5, 153 + k * 5.5, -5, 17, 27.4), S)                              # front serrations
    M.add(box(100, 140, 14, 21.8, 15, 1.0), S)                                                   # chamber hood
    M.add(brick(104, 136, 4, 15, 2.0, r=12.6), S)                                                # ejection port lip
    M.add(plate([(175, 21), (183, 21), (183, 25), (177, 26)], 3.6, 0.6), S)                      # front sight
    for r in (-5, 5):
        M.add(plate([(5, 21), (15, 21), (15, 26), (6, 26.5)], 4.6, 0.6, r=r), S)                 # rear sight
    M.add(brick(5, 15, 21, 23, 14), S)
    M.origin(S, 0, 0)
    pistol_mag(M, "Mag")
    M.att("Muzzle_Att", 190, 0); M.att("Optic_Att", 34, 21); M.att("Mag_Att", 26, -28)
    M.att("Handle_Att", 12, -72); M.att("Tactical_Att", 145, -27.5)
    return M


def shotgun():
    M = Model("Shotgun", "Gun")
    B = "Body"
    M.add(plate([(0, -30), (0, 10), (8, 17), (210, 17), (210, -34), (150, -41), (60, -41), (20, -37)], 38, 4.0), B, "Metal")
    M.add(rod(205, 690, 11.5, seg=12, c=1.5), B)                                                 # barrel
    M.add(rod(205, 640, 12.5, h=-27, seg=12, c=1.5), B)                                          # magazine tube
    M.add(lathe_y([(640, 13.8), (664, 13.8), (668, 9), (676, 9), (678, 7)], h=-27, seg=12), B)   # tube cap
    M.add(plate([(560, -42), (574, -42), (574, 13), (560, 13)], 30, 3.5), B)                     # barrel clamp
    M.add(post(684, 11, 15.5, 2.2, seg=6, c=0.6), B)                                             # bead
    trigger_guard(M, 38, 112, -41, -66, B, w=13)
    M.add(plate([(72, -42), (80, -42), (78, -56), (73, -62), (69, -61), (72, -54)], 6, 1.2), B)  # trigger
    M.add(knob(118, -30, -20, 20, 4, seg=6, c=0.8), B)                                           # safety
    rail(M, B, 30, 190, 17)
    M.origin(B, -42, -64)
    D = "Body_Dark"
    M.add(plate([(2, 8), (-70, 0), (-110, 4), (-330, -16), (-336, -20), (-336, -138), (-330, -142), (-150, -82), (-95, -66),
                 (-72, -80), (-42, -82), (-18, -60), (2, -34)], 40, 6.0), D, "Dark")             # stock
    M.add(brick(95, 165, -6, 10, 1.4, r=19.3), D)                                                # ejection port
    M.add(brick(70, 140, -42.2, -41, 22), D)                                                     # loading port
    M.add(plate([(-336, -18), (-352, -22), (-352, -138), (-336, -140)], 40, 4.0), "Body_Rubber", "Rubber")
    Pm = "Pump"
    M.add(lathe_y([(328, 17), (332, 20), (498, 20), (502, 17)], h=-27, seg=12), Pm, "Dark")
    for k in range(7):
        M.add(lathe_y([(340 + k * 22, 20), (342 + k * 22, 22.5), (352 + k * 22, 22.5), (354 + k * 22, 20)], h=-27, seg=12), Pm)
    for r in (-15.5, 15.5):
        M.add(brick(215, 335, -25, -18, 3, r=r), Pm)                                             # action bars
    rail(M, Pm, 370, 460, -47, down=True)
    M.add(brick(368, 462, -47, -44, 16), Pm)
    M.origin(Pm, 415, -27)
    M.att("Muzzle_Att", 690, 0); M.att("Optic_Att", 110, 23.5); M.att("Grip_Att", 415, -53.5); M.att("Mag_Att", 105, -41)
    M.att("Handle_Att", -42, -64); M.att("Tactical_Att", 600, -27, 15)
    return M


def slant_brake(f0, rad=7.6, R=10.8, seg=12):
    """Muzzle brake with a slanted mouth and a visible bore."""
    verts, faces = [], []
    cs = [(math.cos(2 * math.pi * k / seg), math.sin(2 * math.pi * k / seg)) for k in range(seg)]
    lip = lambda c, s: f0 + 23 - 6 * (0.94 * s + 0.34 * c)
    rings = [[P(f0, rad * s, rad * c) for c, s in cs], [P(f0 + 1.5, R * s, R * c) for c, s in cs], [P(lip(c, s) - 1, R * s, R * c) for c, s in cs],
             [P(lip(c, s), (R - 1) * s, (R - 1) * c) for c, s in cs], [P(lip(c, s), 5.2 * s, 5.2 * c) for c, s in cs], [P(f0 + 6, 5.2 * s, 5.2 * c) for c, s in cs]]
    return loft(rings, 40.0)


def ak():
    M = Model("AKRifle", "Gun")
    B, W, D, Bo = "Body", "Body_Wood", "Body_Dark", "Bolt"
    # ---- receiver
    M.add(plate([(0, -36), (0, 12), (262, 12), (262, -22), (250, -38), (238, -38), (232, -36)], 32, 2.2), B, "Metal")
    for f, h in ((9, 3), (9, -22), (243, 2), (256, 2), (249, -13), (150, -3), (96, -17), (118, -11), (137, -25)):
        M.add(knob(f, h, -16.9, 16.9, 2.7, seg=6, c=0.6), B)                                       # rivets and pins
    M.add(plate(round_path([(184, -24), (184, -11), (222, -11), (222, -24)], 5, 2), 33.8, 0.9), B)  # magazine guide panels
    M.add(box(232, 262, -2, 9, 34.4, 1.2), B)                                                      # front trunnion step
    # ---- dust cover
    cov = lambda f, hi, w: ring_f(f, sect(w, 12, hi, min(13.0, hi - 12.5), 0.3, 4))
    M.add(loft([cov(5, 25, 27), cov(9, 31.5, 29.5), cov(20, 36.5, 30), cov(231, 36.5, 30), cov(238, 34.5, 29.5)]), B)
    for f in (30, 48, 206, 221):
        M.add(loft([cov(f, 36.3, 30), cov(f + 1.3, 37.7, 32.4), cov(f + 4.7, 37.7, 32.4), cov(f + 6, 36.3, 30)], caps=False), B)   # cover ribs
    M.add(box(-3, 7, 16, 27, 10, 1.5), B)                                                          # cover catch
    rail(M, B, 66, 198, 34.6)                                                                      # optic rail
    # ---- rear sight
    M.add(plate([(236, 12), (238, 35), (246, 40.5), (266, 41), (322, 33), (322, 10), (262, 10)], 26, 2.6), B)
    M.add(plate([(318, 35.5), (318, 38.5), (250, 45.5), (250, 42.5)], 9, 0.6), B)                  # sight leaf
    M.add(box(280, 291, 38.4, 44.6, 15, 0.8), B)                                                   # range slider
    M.add(box(248, 252.5, 42.5, 49.5, 12, 0.6), B)                                                 # notch plate
    M.add(knob(314, 34, -14.5, 14.5, 2.4, seg=6, c=0.5), B)                                        # leaf pin
    # ---- barrel, gas system, front end
    M.add(lathe_y([(262, 10), (424, 10), (426, 8.3), (596, 8.3), (598, 7.6), (662, 7.6)], seg=12), B)
    M.add(rod(320, 462, 7, h=24, seg=10, c=0.8), B)                                                # gas tube
    fer = lambda f, k: ring_f(f, sect(30 + k, 12.5, 39.5 + k / 2, 14, 0.5, 4))
    M.add(loft([fer(322, 0), fer(323, 2), fer(331, 2), fer(332, 0)]), B)                           # handguard ferrules
    M.add(loft([fer(418, 0), fer(419, 2), fer(424, 2), fer(425, 0)]), B)
    M.add(box(420, 431, -32, 13, 41, 2.0), B)                                                      # handguard retainer
    M.add(plate([(423, -24), (428, -24), (440, -30), (440, -34), (423, -34)], 6, 1.0, r=18), B)    # retainer lever
    M.add(plate([(458, -10), (458, 31.5), (476, 31.5), (494, 13), (494, -10)], 20, 3.0), B)        # gas block
    M.add(plate([(470, -8), (470, -19.5), (488, -19.5), (488, -8)], 9, 1.5), B)                    # bayonet lug
    M.add(lathe_y([(598, 11), (599.5, 12.5), (624.5, 12.5), (626, 11)], seg=12), B)                # front sight base
    M.add(plate([(600, 6), (605, 37.5), (621, 37.5), (626, 6)], 9.5, 1.6), B)                      # front sight tower
    M.add(arc_band(606, 620, 47.5, 8.2, 10.6, 128, 412, n=11), B)                                  # sight hood
    M.add(post(613, 37, 49, 1.5, seg=6, c=0.4), B)                                                 # front post
    M.add(plate([(603, -8), (603, -18.5), (623, -18.5), (623, -8)], 8, 1.5), B)                    # rod lug
    M.add(slant_brake(662), B)
    M.add(rod(431, 652, 2.2, h=-14.5, seg=6, c=0.4), B)                                            # cleaning rod
    M.add(rod(652, 661, 3.5, h=-14.5, seg=6, c=0.8), B)
    # ---- controls
    M.add(strap([(100, -36), (100.5, -69), (107, -77), (151, -77), (160, -70), (166, -38)], 2.6, 14), B)   # trigger guard
    M.add(plate([(124, -37), (132, -37), (130, -51), (125, -61), (120.5, -60), (123.5, -51)], 6, 1.2), B)  # trigger
    M.add(plate([(158, -37), (167, -37), (169, -60), (164, -72), (158.5, -70), (161, -58)], 10, 1.2), B)   # magazine catch
    M.add(plate([(46, -2), (52, 6), (64, 8), (74, 2), (120, -9), (169, -13), (171, -22), (160, -24), (110, -17), (70, -14), (56, -14), (48, -10)],
                2.2, 0.5, r=17.3), B)                                                              # selector lever
    M.add(knob(60, -3, 16, 20, 4.6, seg=8, c=0.7), B)
    M.add(box(158, 169, -24.5, -19.5, 8, 0.8, r=20.5), B)                                          # selector finger tab
    # ---- stock hardware
    st = lambda f, w, lo, hi, g=0.0: ring_f(f, sect(w + g, lo - g / 2, hi + g / 2, 13, 11, 3))
    M.add(loft([st(-235.5, 36, -122, -10, 1.6), st(-241, 36, -122, -10, 1.6), st(-243.5, 36, -122, -10, -4)]), B)   # butt plate
    M.add(cyl(P(-244, -44), Y, 9, 2.4, seg=10, c=0.8), B)                                          # kit trapdoor
    M.add(tube([P(-176, -97, 0), P(-179, -109, 0), P(-153, -99.5, 0), P(-150, -87, 0)], 1.8, seg=5), B)   # rear sling loop
    M.add(tube([P(425.5, -22, -19), P(425.5, -22, -27), P(425.5, 2, -27), P(425.5, 2, -19)], 1.7, seg=5), B)   # front sling loop
    # ---- accessory mounts
    rail(M, B, 332, 392, -31.6, down=True)                                                         # grip rail
    M.add(brick(386, 418, -19, -5, 3, r=20.6), B)                                                  # side mount
    for f in (388, 398, 408):
        M.add(brick(f, f + 6, -21, -3, 2.6, r=23), B)
    M.origin(B, 80, -90)
    # ---- wood
    M.add(loft([st(6, 28, -32, 9), st(-4, 31, -35, 9.5), st(-30, 32.5, -44.7, 7.3), st(-80, 34, -63.5, 3.1), st(-160, 35.5, -93.5, -3.6),
                st(-236, 36, -122, -10)]), W, "Wood")                                              # stock
    hg = lambda f, w, lo: ring_f(f, sect(w, lo, 12.5, 2.5, 13, 3))
    M.add(loft([hg(264, 33, -24), hg(272, 38, -30), hg(300, 39, -31), (hg(335, 44, -32)), hg(385, 44, -32), hg(410, 39.5, -31), hg(421, 38, -30)]), W)   # lower handguard
    ug = lambda f, w, hi: ring_f(f, sect(w, 12, hi, 14, 0.5, 4))
    M.add(loft([ug(331, 30, 39), ug(337, 32.5, 41), ug(413, 32.5, 41), ug(419, 30, 39)]), W)       # upper handguard
    # ---- pistol grip
    gr = lambda h, fb, ff, w: ring_h(h, sect(w, fb, ff, 9, 12, 3))
    M.add(loft([gr(-33, 60, 100, 24), gr(-46, 58, 98, 26.5), gr(-62, 53, 93, 28), gr(-92, 42, 81, 29), gr(-122, 31, 70, 29), gr(-138, 26, 65, 28),
                gr(-143, 27, 63, 24)]), D, "Dark")
    M.add(plate([(59, -64), (87, -64), (64, -126), (37, -126)], 30.6, 0.8), D)                     # grip panels
    for k in range(6):
        h = -70 - k * 10
        M.add(brick(55.5 - (h + 64) * -0.37 - 6 + 9, 85 + (h + 64) * 0.37 - 3, h - 1.5, h + 1.5, 31.8), D)   # grip grooves
    M.add(post(44, -146, -141, 5, seg=8, c=0.8), D)                                                # grip screw
    # ---- bolt carrier and charging handle (right side)
    M.add(box(118, 236, 5, 21, 3.4, 0.8, r=15.6), Bo, "Metal")
    M.add(box(196, 232, 7, 19, 5, 1.0, r=17), Bo)
    M.add(knob(214, 13, 17, 39, 4.6, seg=8, c=1.3), Bo)
    M.origin(Bo, 200, 0)
    ak_mag(M, "Mag")
    M.att("Muzzle_Att", 684, 0); M.att("Optic_Att", 132, 41.1); M.att("Grip_Att", 362, -38.1); M.att("Mag_Att", 198, -38)
    M.att("Handle_Att", 80, -90); M.att("Tactical_Att", 402, -12, 24.3)
    return M


def marksman():
    M = Model("MarksmanRifle", "Gun")
    B = "Body"
    M.add(plate([(0, -22), (0, 14), (10, 26), (205, 26), (215, 20), (215, -22)], 34, 4.0), B, "Metal")       # upper
    M.add(plate([(0, -22), (215, -22), (215, -62), (205, -70), (140, -70), (136, -52), (60, -52), (40, -48), (0, -40)], 32, 3.0), B)   # lower
    M.add(rod(-232, 0, 14.5, seg=10, c=2.0), B)                                                              # buffer tube
    M.add(rod(215, 715, 9.5, seg=10, c=1.0), B)                                                              # barrel
    M.add(lathe_y([(715, 9.5), (718, 12.5), (752, 12.5), (760, 10.5), (760, 7)], seg=8), B)                  # muzzle brake
    for f0 in (724, 738):
        M.add(brick(f0, f0 + 8, -4, 4, 26), B)                                                               # brake ports
    M.add(brick(-8, 30, 14, 20, 40), B)                                                                      # charging handle
    M.add(plate([(30, -6), (58, 8), (76, 8), (76, -10)], 9, 2.0, r=17), B)                                   # brass deflector
    M.add(knob(22, -30, -19, 19, 5, seg=8, c=1.0), B)                                                        # selector
    trigger_guard(M, 52, 132, -52, -80, B, w=12)
    M.add(plate([(84, -52), (92, -52), (90, -64), (86, -73), (82, -72), (84, -64)], 6, 1.2), B)              # trigger
    rail(M, B, 6, 556, 26)
    M.origin(B, 16, -92)
    D = "Body_Dark"
    M.add(lathe_y([(215, 22), (219, 25), (556, 25), (560, 22)], seg=8), D, "Dark")                           # free-float handguard
    for f0 in (250, 330, 410, 490):                                                                          # lightening slots
        for r in (-23.8, 23.8):
            M.add(brick(f0, f0 + 50, -6, 6, 1.6, r=r), "Body", None)
    rail(M, D, 380, 530, -25, down=True)
    M.add(brick(430, 520, -6, 6, 5, r=25), D)                                                                # side rail
    M.add(plate([(18, -40), (52, -48), (46, -70), (22, -128), (-12, -132), (-16, -124), (6, -70)], 28, 6.0), D)   # pistol grip
    M.add(plate([(-60, 18), (-250, 18), (-262, 10), (-262, -95), (-252, -100), (-215, -100), (-170, -30), (-60, -24)], 36, 5.0), D)   # stock
    M.add(plate([(-92, 18), (-97, 31), (-218, 31), (-224, 18)], 28, 6.0), D)                                 # cheek riser
    M.add(brick(90, 160, -12, 8, 1.2, r=17.2), D)                                                            # ejection port
    M.add(plate([(-262, 12), (-274, 9), (-274, -95), (-262, -98)], 36, 4.0), "Body_Rubber", "Rubber")
    Bo = "Bolt"
    M.add(brick(96, 152, -8, 5, 1.2, r=18.0), Bo, "Metal")
    M.add(brick(100, 112, -4, 2, 2.4, r=18.4), Bo)
    M.origin(Bo, 120, 0)
    dmr_mag(M, "Mag")
    M.att("Muzzle_Att", 760, 0); M.att("Optic_Att", 110, 32.5); M.att("Grip_Att", 455, -31.5); M.att("Mag_Att", 173, -52)
    M.att("Handle_Att", 16, -92); M.att("Tactical_Att", 475, 0, 27.5)
    return M


def bolt_rifle():
    M = Model("BoltRifle", "Gun")
    B = "Body"
    M.add(rod(-30, 190, 17, seg=12, c=2.0), B, "Metal")                                                      # action
    M.add(lathe_y([(188, 13), (192, 15.5), (800, 11), (802, 9)], seg=12), B)                                 # heavy barrel
    M.add(lathe_y([(800, 11), (803, 13.5), (836, 13.5), (842, 11.5), (842, 8)], seg=8), B)                   # muzzle brake
    for f0 in (808, 822):
        M.add(brick(f0, f0 + 8, -4, 4, 28), B)
    rail(M, B, -24, 184, 16)
    trigger_guard(M, 54, 128, -46, -68, B, w=13)
    M.add(plate([(84, -46), (92, -46), (90, -56), (86, -63), (82, -62), (84, -55)], 6, 1.2), B)              # trigger
    M.add(brick(60, 130, 2, 12, 1.4, r=17.2), "Body_Dark", "Dark")                                           # ejection port
    for f in (330, -300):
        M.add(post(f, -52 if f > 0 else -112, -44 if f > 0 else -104, 3.2, seg=6, c=0.6), B)                 # sling studs
    M.origin(B, 2, -96)
    D = "Body_Dark"
    M.add(plate([(-330, 6), (-120, 6), (-95, -10), (-40, -12), (420, -12), (432, -18), (432, -38), (416, -45), (150, -46), (60, -50),
                 (40, -52), (22, -70), (-4, -130), (-40, -134), (-48, -126), (-40, -80), (-70, -62), (-110, -64), (-300, -110),
                 (-330, -112), (-336, -108), (-336, 2)], 44, 7.0), D)                                        # stock
    M.add(plate([(-300, 6), (-296, 25), (-142, 25), (-132, 6)], 30, 7.0), D)                                 # cheek piece
    for f in (-260, -180):
        M.add(knob(f, -4, -24, 24, 5, seg=6, c=1.0), D)                                                      # cheek-piece knobs
    M.add(plate([(-336, 4), (-350, 1), (-350, -108), (-336, -110)], 44, 5.0), "Body_Rubber", "Rubber")
    Bo = "Bolt"
    M.add(lathe_y([(-66, 8), (-62, 11), (-32, 11), (-30, 9)], seg=10), Bo, "Metal")                          # bolt shroud
    M.add(cyl(P(-18, -13, 32), Vector((-1, 0, -0.75)), 4.4, 46, seg=6, c=0.8), Bo)                           # handle arm
    M.add(cyl(P(-18, -31, 54), Vector((-1, 0, -0.75)), 10.5, 22, seg=8, c=4.0), Bo)                          # knob
    M.origin(Bo, -30, 0)
    sniper_mag(M, "Mag")
    M.att("Muzzle_Att", 842, 0); M.att("Optic_Att", 80, 22.5); M.att("Mag_Att", 166, -46); M.att("Handle_Att", 2, -96)
    return M


def mag_model(name, fn):
    M = Model(name, "Magazine")
    fn(M, name, alone=True)
    return M


def all_guns():
    return [pistol(), shotgun(), ak(), marksman(), bolt_rifle(),
            mag_model("PistolMag", pistol_mag), mag_model("AKMag", ak_mag), mag_model("DMRMag", dmr_mag), mag_model("SniperMag", sniper_mag)]


if __name__ == "__main__":
    run(all_guns(), render="--no-render" not in sys.argv)
