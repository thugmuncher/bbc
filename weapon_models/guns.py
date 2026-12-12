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
    C, R0, R1 = (541, -20), 313, 377
    a = [math.radians(185 + (222 - 185) * k / 7) for k in range(8)]
    front = [(C[0] + R0 * math.cos(t), C[1] + R0 * math.sin(t)) for t in a]
    back = [(C[0] + R1 * math.cos(t), C[1] + R1 * math.sin(t)) for t in a]
    M.add(plate(front + back[::-1], 26, 2.5), part, "Metal")
    for k in (2, 4, 6):                                                    # reinforcing ribs
        t = math.radians(185 + 37 * k / 7.5)
        p0 = (C[0] + (R0 - 1) * math.cos(t), C[1] + (R0 - 1) * math.sin(t))
        p1 = (C[0] + (R1 + 1) * math.cos(t), C[1] + (R1 + 1) * math.sin(t))
        d = Vector((-math.sin(t), math.cos(t))) * 3
        M.add(plate([(p0[0] - d.x, p0[1] - d.y), (p0[0] + d.x, p0[1] + d.y), (p1[0] + d.x, p1[1] + d.y), (p1[0] - d.x, p1[1] - d.y)], 28, 1.0), part)
    t = math.radians(222)
    e0 = (C[0] + (R0 - 3) * math.cos(t), C[1] + (R0 - 3) * math.sin(t))
    e1 = (C[0] + (R1 + 3) * math.cos(t), C[1] + (R1 + 3) * math.sin(t))
    d = Vector((-math.sin(t), math.cos(t))) * 7
    M.add(plate([e0, (e0[0] + d.x, e0[1] + d.y), (e1[0] + d.x, e1[1] + d.y), e1], 29, 2.0), part)     # floor plate
    M.origin(part, 197, -48)
    if alone:
        M.add(rod(168, 226, 5.6, h=-45, seg=8, c=1.5), part + "_Round", "Brass")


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


def ak():
    M = Model("AKRifle", "Gun")
    B = "Body"
    M.add(plate([(0, -44), (0, 6), (10, 10), (255, 10), (255, -40), (230, -48), (20, -48)], 34, 3.0), B, "Metal")
    M.add(plate([(4, 10), (8, 23), (30, 29), (215, 29), (240, 22), (250, 10)], 30, 6.0), B)       # dust cover
    for f0 in (60, 110, 160):
        M.add(plate([(f0, 12), (f0, 29.8), (f0 + 6, 29.8), (f0 + 6, 12)], 31.6, 6.5), B)          # cover ribs
    M.add(box(250, 300, 6, 30, 22, 2.5), B)                                                       # rear sight base
    M.add(plate([(262, 28), (330, 30), (330, 34), (262, 34)], 10, 1.0), B)                        # sight leaf
    M.add(brick(326, 331, 34, 40, 12), B)
    M.add(rod(255, 655, 8.5, seg=10, c=1.0), B)                                                   # barrel
    M.add(rod(300, 470, 8, h=20, seg=8, c=1.0), B)                                                # gas tube
    M.add(plate([(455, -10), (455, 30), (480, 30), (492, 10), (492, -10)], 18, 2.5), B)           # gas block
    M.add(box(418, 428, -34, 14, 32, 2.0), B)                                                     # handguard retainer
    M.add(plate([(590, -10), (590, 14), (597, 52), (605, 52), (612, 14), (612, -10)], 12, 2.0), B)  # front sight tower
    for r in (-7, 7):
        M.add(plate([(594, 44), (608, 44), (606, 62), (596, 62)], 2.4, 0.6, r=r), B)              # sight ears
    M.add(lathe_y([(655, 8.5), (657, 11.5), (676, 11.5), (684, 9), (684, 6)], seg=10), B)         # muzzle brake
    M.add(rod(428, 640, 2.6, h=-13, seg=5, c=0.5), B)                                             # cleaning rod
    trigger_guard(M, 78, 152, -48, -84, B, w=14)
    M.add(plate([(108, -50), (116, -50), (114, -64), (109, -72), (105, -71), (108, -62)], 6, 1.2), B)   # trigger
    M.add(plate([(150, -48), (162, -48), (160, -72), (153, -74)], 12, 1.5), B)                    # mag catch
    M.add(plate([(40, -6), (180, -12), (186, -22), (172, -25), (60, -15), (40, -17)], 2.4, 0.6, r=18), B)   # selector
    M.add(plate([(-236, -104), (-243, -104), (-243, -4), (-236, -4)], 34, 2.0), B)                # butt plate
    rail(M, B, 70, 200, 29.5)
    rail(M, B, 300, 400, -37, down=True)
    M.add(brick(320, 400, -26, -12, 4, r=21.5), B)                                                # side accessory rail
    M.origin(B, 46, -96)
    W = "Body_Wood"
    M.add(plate([(262, -36), (262, -4), (420, -6), (420, -30), (400, -37)], 40, 7.0), W, "Wood")  # lower handguard
    M.add(plate([(300, 8), (300, 27), (405, 27), (405, 8)], 27, 8.0), W)                          # upper handguard
    M.add(plate([(2, 6), (2, -40), (-40, -52), (-230, -104), (-236, -100), (-236, -8), (-228, -2), (-60, 2)], 34, 6.0), W)   # stock
    M.add(plate([(40, -48), (78, -48), (70, -70), (50, -135), (16, -140), (12, -132), (34, -70)], 28, 6.0), "Body_Dark", "Dark")   # pistol grip
    Bo = "Bolt"
    M.add(brick(140, 232, -5, 8.5, 2.6, r=17.4), Bo, "Metal")
    M.add(knob(218, 2, 17, 40, 5.2, seg=8, c=1.2), Bo)
    M.origin(Bo, 200, 0)
    ak_mag(M, "Mag")
    M.att("Muzzle_Att", 684, 0); M.att("Optic_Att", 135, 36); M.att("Grip_Att", 350, -43.5); M.att("Mag_Att", 197, -48)
    M.att("Handle_Att", 46, -96); M.att("Tactical_Att", 360, -19, 23.5)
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
