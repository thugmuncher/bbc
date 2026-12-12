"""Optics, grips, muzzles, tactical units, melee and the other held items.
Attachments: origin at the mount point, h = 0 is the rail surface (optics/tactical sit above it, grips hang below it),
muzzle devices start at f = 0 on the bore axis."""
from weaponlib import *


def clamp(M, part, f0, f1, w=22, h=9):
    M.add(box(f0, f1, 0, h, w, 2.0), part, "Dark")
    for f in (f0 + 7, f1 - 7):
        M.add(knob(f, h * .5, w / 2, w / 2 + 6, 3.6, seg=6, c=0.8), part)


def lens(M, part, f, rad, h, r=0.0, role="Glass"):
    M.add(rod(f - 0.6, f + 0.6, rad, h=h, r=r, seg=10, c=0), part, role)


def single(name, kind="Attachment"):
    M = Model(name, kind)
    M.origin(name, 0, 0)
    return M


# ------------------------------------------------------------------ optics
def combat_optic():
    M, N = single("CombatOptic"), "CombatOptic"
    clamp(M, N, -20, 20, w=22, h=10)
    M.add(box(-12, 12, 10, 16, 16, 2.0), N)
    M.add(lathe_y([(-25, 14), (-23, 16.5), (23, 16.5), (25, 14)], h=30, seg=12), N)
    M.add(post(0, 44, 52, 7.5, seg=8, c=1.5), N)                         # brightness dial
    M.add(knob(4, 30, 15, 22, 5.5, seg=8, c=1.2), N)                     # windage cap
    for f in (-24.6, 24.6):
        lens(M, N + "_Glass", f, 13.2, 30)
    return M


def holographic():
    M, N = single("Holographic"), "Holographic"
    M.add(box(-46, 46, 0, 22, 44, 3.5), N, "Dark")
    M.add(box(-46, -4, 22, 36, 40, 3.0), N)                               # battery housing
    M.add(knob(-25, 29, -24, 24, 6.5, seg=8, c=1.2), N)                   # battery caps
    for r in (-21.5, 21.5):
        M.add(plate([(2, 22), (44, 22), (44, 58), (34, 64), (10, 64), (2, 52)], 4.5, 1.2, r=r), N)   # hood walls
    M.add(plate([(8, 60), (36, 60), (34, 65), (10, 65)], 47, 1.5), N)     # hood roof
    for r in (-10, 0, 10):
        M.add(brick(-48.5, -46, 6, 12, 6, r=r), N)                        # rear buttons
    for f in (-30, 28):
        M.add(knob(f, 6, 22, 28, 4.2, seg=6, c=0.8), N)                   # mount bolts
    M.add(brick(21, 23, 23, 59, 38), N + "_Glass", "Glass")
    return M


def acog_body(M, N):
    clamp(M, N, -40, 40, w=22, h=10)
    M.add(plate([(-34, 10), (34, 10), (26, 24), (-26, 24)], 16, 2.0), N)
    M.add(lathe_y([(-74, 14), (-72, 17.5), (-46, 17.5), (-38, 13.5), (20, 13.5), (34, 19.5), (70, 19.5), (73, 17)], h=36, seg=12), N)
    M.add(plate([(-10, 48), (44, 54), (44, 58), (-10, 52)], 9, 2.0), N)   # fibre-optic housing
    M.add(post(-6, 49, 56, 7, seg=8, c=1.2), N)                           # elevation cap
    M.add(knob(-6, 36, 13, 21, 7, seg=8, c=1.2), N)                       # windage cap
    lens(M, N + "_Glass", -73.6, 15.5, 36)
    lens(M, N + "_Glass", 72.6, 17.5, 36)


def acog():
    M = single("ACOG")
    acog_body(M, "ACOG")
    return M


def acog_hybrid():
    M, N = single("ACOGHybrid"), "ACOGHybrid"
    acog_body(M, N)
    M.add(box(30, 62, 56, 61, 22, 1.5), N)                                # piggy-back mount
    M.add(box(30, 42, 61, 70, 22, 1.5), N)
    for r in (-10, 10):
        M.add(plate([(42, 61), (62, 61), (62, 78), (56, 82), (46, 82), (42, 76)], 2.6, 0.8, r=r), N)
    M.add(plate([(45, 79), (57, 79), (56, 82.5), (46, 82.5)], 22.6, 1.0), N)
    M.add(brick(53, 54.4, 61.5, 79, 18), N + "_Glass", "Glass")
    return M


def pso1():
    M, N = single("PSO1"), "PSO1"
    M.add(box(-45, 55, 0, 12, 20, 2.0), N, "Dark")                        # rail clamp
    M.add(plate([(-40, 12), (50, 12), (40, 34), (-30, 34)], 12, 2.0, r=-8), N)   # offset mount arm
    M.add(knob(5, 6, -20, -10, 6, seg=8, c=1.2), N)                       # clamp lever
    M.add(lathe_y([(-96, 15), (-94, 18.5), (-62, 18.5), (-52, 13.5), (42, 13.5), (56, 21), (118, 21), (121, 19)], h=50, seg=12), N)
    M.add(post(-6, 62, 76, 9.5, seg=8, c=1.5), N)                         # elevation drum
    M.add(knob(-6, 50, 12, 28, 9.5, seg=8, c=1.5), N)                     # windage drum
    M.add(box(-40, -14, 30, 40, 14, 2.0, r=-6), N)                        # reticle lamp housing
    M.add(lathe_y([(-128, 18), (-124, 20.5), (-98, 19.5), (-94, 17)], h=50, seg=12), N + "_Rubber", "Rubber")   # eyecup
    lens(M, N + "_Glass", -95.4, 15.5, 50)
    lens(M, N + "_Glass", 120.6, 19, 50)
    return M


def blue_steel():
    M, N = single("BlueSteel"), "BlueSteel"
    M.add(box(-78, 78, 0, 8, 22, 2.0), N, "Dark")                         # one-piece base
    for f in (-58, 58):
        M.add(plate([(f - 8, 8), (f + 8, 8), (f + 8, 30), (f - 8, 30)], 16, 2.0), N)
        M.add(lathe_y([(f - 8, 17), (f - 6, 19.5), (f + 6, 19.5), (f + 8, 17)], h=44, seg=12), N)   # rings
        M.add(knob(f, 14, 11, 17, 3.6, seg=6, c=0.8), N)
    M.add(lathe_y([(-172, 20), (-170, 23), (-122, 23), (-106, 15.5), (104, 15.5), (128, 27), (196, 27), (199, 25)], h=44, seg=14), N)
    M.add(lathe_y([(-126, 23.5), (-124, 25), (-112, 25), (-110, 20)], h=44, seg=14), N)             # zoom ring
    M.add(box(-16, 16, 30, 58, 34, 4.0), N)                               # turret saddle
    M.add(post(0, 58, 80, 12, seg=10, c=2.0), N)                          # elevation turret
    M.add(knob(0, 44, 17, 38, 12, seg=10, c=2.0), N)                      # windage turret
    M.add(knob(0, 44, -34, -17, 13, seg=10, c=2.0), N)                    # parallax
    M.add(lathe_y([(196, 27.5), (198, 29), (236, 29), (238, 27)], h=44, seg=14), N)                 # sunshade
    lens(M, N + "_Glass", -171.4, 20.5, 44)
    lens(M, N + "_Glass", 200, 25, 44)
    return M


# ------------------------------------------------------------------ grips (hang below the rail, h < 0)
def vertical_grip():
    M, N = single("VerticalGrip"), "VerticalGrip"
    M.add(box(-16, 16, -10, 0, 25, 2.5), N, "Dark")
    M.add(knob(0, -5, 12.5, 18, 4, seg=6, c=0.8), N)
    M.add(cyl(P(0, -56, 0), Z, 13, 92, seg=10, c=3.0), N)
    for h in (-34, -52, -70, -88):
        M.add(cyl(P(0, h, 0), Z, 14.6, 7, seg=10, c=1.5), N)
    M.add(cyl(P(0, -103, 0), Z, 14.5, 6, seg=10, c=2.0), N)
    return M


def horizontal_grip():
    M, N = single("HorizontalGrip"), "HorizontalGrip"
    M.add(plate([(-58, 0), (58, 0), (58, -9), (22, -34), (-26, -38), (-58, -15)], 26, 5.0), N, "Dark")
    for f in (-40, -22, -4, 14):
        M.add(plate([(f, -8), (f + 7, -8), (f + 9, -30), (f + 2, -31)], 27.6, 5.0), N)
    M.add(knob(40, -5, 13, 18.5, 4, seg=6, c=0.8), N)
    return M


def mobility_grip():
    M, N = single("MobilityGrip"), "MobilityGrip"
    M.add(box(-15, 15, -10, 0, 25, 2.5), N, "Dark")
    M.add(plate([(-13, -8), (13, -8), (11, -14), (7, -58), (-13, -63), (-18, -57), (-12, -14)], 25, 7.0), N)
    for h in (-24, -36, -48):
        M.add(brick(-16, 9, h - 2, h, 26.4), N)
    M.add(knob(0, -5, 12.5, 18, 4, seg=6, c=0.8), N)
    return M


# ------------------------------------------------------------------ muzzle devices (start at f = 0 on the bore)
def suppressor():
    M, N = single("Suppressor"), "Suppressor"
    M.add(lathe_y([(0, 9.5), (3, 12.5), (14, 12.5), (18, 16), (152, 16), (158, 13.5), (160, 7)], seg=12), N, "Dark")
    for f in (30, 38, 46):
        M.add(lathe_y([(f, 16), (f + 1, 16.9), (f + 4, 16.9), (f + 5, 16)], seg=12), N)
    M.add(rod(159.6, 160.6, 5.5, seg=8, c=0), N + "_Bore", "Rubber")
    return M


def specialized_suppressor():
    M, N = single("SpecializedSuppressor"), "SpecializedSuppressor"
    M.add(lathe_y([(0, 12), (2, 14.5), (20, 14.5), (22, 12)], seg=6), N, "Dark")                    # hex mount collar
    M.add(lathe_y([(20, 13), (26, 20), (222, 20), (228, 17), (230, 9)], seg=14), N)
    for k in range(6):
        f = 44 + k * 28
        M.add(lathe_y([(f, 20), (f + 1.5, 21.3), (f + 14, 21.3), (f + 15.5, 20)], seg=14), N)       # heat-shield bands
    for k in range(6):
        a = math.radians(60 * k)
        M.add(rod(228.5, 231, 2.6, h=13 * math.sin(a), r=13 * math.cos(a), seg=6, c=0), N + "_Bore", "Rubber")   # front vents
    M.add(rod(229.6, 230.8, 6, seg=8, c=0), N + "_Bore", "Rubber")
    return M


# ------------------------------------------------------------------ tactical units (sit on the rail, h > 0)
def laser():
    M, N = single("Laser"), "Laser"
    clamp(M, N, -18, 18, w=22, h=8)
    M.add(box(-24, 24, 8, 30, 27, 3.0), N)
    M.add(rod(22, 30, 7, h=19, seg=8, c=1.0), N)
    M.add(post(-6, 30, 34, 4.5, seg=6, c=0.8), N)
    M.add(knob(-6, 19, 13.5, 17, 4.5, seg=6, c=0.8), N)
    M.add(box(-30, -24, 12, 26, 16, 1.5), N + "_Rubber", "Rubber")                                 # rear switch
    lens(M, N + "_Lens", 30.2, 4.6, 19, role="Lens")
    return M


def tactical_light():
    M, N = single("TacticalLight"), "TacticalLight"
    clamp(M, N, -16, 16, w=22, h=8)
    M.add(lathe_y([(-56, 9), (-54, 12), (12, 12), (20, 16), (48, 17.5), (52, 15.5)], h=22, seg=12), N)
    for f in (-40, -30, -20, -10):
        M.add(lathe_y([(f, 12), (f + 1, 13), (f + 4, 13), (f + 5, 12)], h=22, seg=12), N)
    M.add(lathe_y([(-64, 7), (-62, 9.5), (-56, 9.5)], h=22, seg=8), N + "_Rubber", "Rubber")       # tail switch
    lens(M, N + "_Glass", 52.4, 14, 22)
    return M


def laser_light():
    M, N = single("LaserLight"), "LaserLight"
    clamp(M, N, -20, 20, w=22, h=8)
    M.add(box(-32, 30, 8, 42, 36, 4.0), N)
    M.add(lathe_y([(28, 15), (32, 17), (50, 17), (53, 15)], h=24, r=-3, seg=12), N)                # light bezel
    M.add(rod(28, 38, 5.5, h=35, r=12, seg=8, c=1.0), N)                                           # laser emitter
    M.add(post(-10, 42, 46, 4.2, seg=6, c=0.8), N)
    M.add(knob(-10, 30, 18, 21.5, 4.2, seg=6, c=0.8), N)
    for r in (-10, 10):
        M.add(box(-38, -32, 14, 34, 12, 1.5, r=r), N + "_Rubber", "Rubber")                        # paddle switches
    lens(M, N + "_Glass", 53.4, 13.5, 24, r=-3)
    lens(M, N + "_Lens", 38.2, 3.6, 35, r=12, role="Lens")
    return M


# ------------------------------------------------------------------ melee
def knife():
    M = Model("Knife", "Melee")
    B = "Body"
    M.add(plate([(60, -12), (70, -17), (215, -17), (236, -4), (172, 14), (60, 14)], 5, 2.3), B, "Metal")   # blade
    M.add(plate([(96, 2), (168, 2), (164, 7), (96, 7)], 5.6, 0.4), B)                               # fuller
    for k in range(6):
        M.add(brick(66 + k * 6, 69 + k * 6, 10, 14.6, 5.4), B)                                      # spine serrations
    M.add(plate([(51, -25), (60, -23), (60, 21), (51, 23)], 15, 2.5), B)                            # guard
    M.add(plate([(-75, -12), (-63, -15), (-63, 15), (-75, 12)], 21, 5.0), B)                        # pommel
    D = "Body_Dark"
    M.add(plate([(-63, -13), (-20, -15), (51, -13), (51, 13), (-20, 14), (-63, 13)], 23, 7.5), D, "Dark")
    for k in range(5):
        f = -50 + k * 21
        M.add(plate([(f, -14.5), (f + 7, -14.5), (f + 7, 14.5), (f, 14.5)], 24.6, 8.0), D)          # grip rings
    M.origin(B, -5, 0)
    M.att("Handle_Att", -5, 0)
    return M


def axe():
    """Fire axe. Handle runs along h, the cutting edge faces forward."""
    M = Model("Axe", "Melee")
    W = "Body"
    M.add(plate([(-12, -600), (14, -600), (19, -560), (13, -300), (12, 172), (-12, 172), (-12, -300), (-17, -560)], 23, 7.5), W, "Wood")
    for h in (-560, -520, -480):
        M.add(plate([(-18, h), (20, h), (20, h + 14), (-18, h + 14)], 25, 8.0), "Body_Rubber", "Rubber")   # grip wrap
    H = "Body_Metal"
    M.add(plate([(-30, 100), (30, 97), (30, 174), (-30, 168)], 42, 5.0), H, "Paint")               # eye
    M.add(plate([(24, 98), (140, 76), (154, 134), (140, 192), (24, 173)], 17, 7.5), H)             # blade
    M.add(plate([(-25, 106), (-150, 131), (-150, 137), (-25, 162)], 15, 6.5), H)                   # pick
    M.add(plate([(128, 78), (141, 75), (156, 134), (141, 193), (128, 190), (142, 134)], 3.2, 1.4), "Body_Edge", "Metal")   # bare cutting edge
    M.origin(W, 0, -400)
    M.att("Handle_Att", 0, -400)
    return M


# ------------------------------------------------------------------ other held / thrown
def frag_grenade():
    M, N = single("FragGrenade", "Other"), "FragGrenade"
    prof = [(1, -37), (16, -34), (26, -24), (31, -8), (31, 8), (26, 22), (17, 32), (11, 36)]
    verts, faces, thr = G.lathe(prof, [k * 30 for k in range(12)], closed=True)
    M.add((verts, faces + [[k * len(prof) for k in range(12)], [k * len(prof) + len(prof) - 1 for k in range(12)]], thr), N, "Skin")
    for z in (-12, 0, 12):                                                                          # body grooves
        vv, ff, tt = G.lathe([(31.2, z - 1.5), (32.4, z - 1), (32.4, z + 1), (31.2, z + 1.5)], [k * 30 for k in range(12)], closed=True)
        M.add((vv, ff, tt), N)
    F = N + "_Metal"
    M.add(cyl(Vector((0, 0, 44)), Z, 10, 18, seg=8, c=2.0), F, "Metal")                             # fuse
    M.add(cyl(Vector((0, 0, 56)), Z, 7, 8, seg=8, c=1.5), F)
    M.add(plate([(-8, 56), (10, 60), (25, 44), (33, -6), (29, -8), (20, 40), (6, 55)], 15, 1.2), F)   # safety lever
    M.add(tube([P(-10 - 9 * math.cos(a), 56, 9 * math.sin(a)) for a in [k * math.pi / 5 for k in range(11)]], 1.3, seg=4), F)   # pull ring
    M.origin(N, 0, 0)
    return M


def flashlight():
    M, N = single("Flashlight", "Other"), "Flashlight"
    M.add(lathe_y([(-70, 10), (-68, 12.5), (30, 12.5), (40, 17.5), (64, 18.5), (68, 16.5)], seg=12), N, "Dark")
    for f in (-50, -38, -26, -14):
        M.add(lathe_y([(f, 12.5), (f + 1, 13.6), (f + 6, 13.6), (f + 7, 12.5)], seg=12), N)
    M.add(lathe_y([(-78, 7), (-76, 10), (-70, 10)], seg=8), N + "_Rubber", "Rubber")
    M.add(plate([(-60, 12), (-58, 16), (10, 16), (14, 13.5), (10, 14.5), (-56, 14.5)], 9, 0.8), N + "_Metal", "Metal")   # pocket clip
    M.add(post(18, 12, 15, 4, seg=6, c=0.8), N + "_Rubber")
    lens(M, N + "_Glass", 68.4, 15, 0)
    return M


def night_vision():
    """Helmet-mounted. `NightVision` (mount) fixes to the Spec Ops helmet's front plate at its origin;
    `Goggles` pivots about its origin (the hinge) to flip up."""
    M = Model("NightVision", "Other")
    N = "NightVision"
    M.add(box(0, 10, -22, 22, 32, 2.5), N, "Dark")                                                  # mount plate
    M.add(plate([(8, -8), (30, -2), (34, -10), (30, -18), (10, -22)], 20, 3.0), N)                  # arm
    M.add(knob(26, -10, -14, 14, 5.5, seg=8, c=1.2), N)                                             # hinge pin
    M.origin(N, 0, 0)
    Gg = "Goggles"
    M.add(plate([(20, -14), (34, -14), (38, -58), (22, -62)], 16, 3.0), Gg, "Dark")                 # drop arm
    M.add(box(18, 62, -92, -60, 62, 5.0), Gg)                                                       # bridge housing
    M.add(knob(40, -62, -8, 8, 6, seg=8, c=1.2), Gg)
    for r in (-35, 35):
        M.add(lathe_y([(4, 20), (8, 24), (60, 24), (70, 27), (96, 27), (100, 24.5)], h=-78, r=r, seg=12), Gg)   # tubes
        M.add(lathe_y([(-8, 18), (-4, 22.5), (4, 22.5)], h=-78, r=r, seg=12), "Goggles_Rubber", "Rubber")       # eyecups
        M.add(lathe_y([(62, 27.5), (64, 29), (74, 29), (76, 27.5)], h=-78, r=r, seg=12), Gg)                    # focus rings
        lens(M, "Goggles_Lens", 100.4, 21.5, -78, r=r, role="Lens")
    M.add(post(40, -60, -52, 5, seg=6, c=1.0), Gg)                                                  # power knob
    M.origin(Gg, 26, -10)
    M.att("Hinge_Att", 26, -10)
    return M


def binoculars():
    M, N = single("Binoculars", "Other"), "Binoculars"
    for r in (-33, 33):
        M.add(lathe_y([(-62, 15), (-60, 18), (-30, 18), (-18, 21), (20, 23), (34, 28), (72, 28), (75, 26)], r=r, seg=12), N, "Dark")
        M.add(lathe_y([(-76, 16), (-72, 19.5), (-60, 19), (-58, 17)], r=r, seg=12), N + "_Rubber", "Rubber")   # eyecups
        M.add(lathe_y([(40, 28.5), (42, 30), (68, 30), (70, 28.5)], r=r, seg=12), N + "_Rubber")                # armour bands
        lens(M, N + "_Glass", -61.4, 14, 0, r=r)
        lens(M, N + "_Glass", 75.4, 24, 0, r=r)
    M.add(rod(-40, 30, 9, h=2, seg=8, c=1.5), N)                                                    # hinge
    M.add(box(-30, 20, -4, 8, 40, 3.0), N)                                                          # bridge
    M.add(knob(-34, 12, -9, 9, 11, seg=10, c=1.5), N)                                               # focus wheel
    return M


def all_attachments():
    return [combat_optic(), holographic(), acog(), acog_hybrid(), pso1(), blue_steel(), vertical_grip(), horizontal_grip(),
            mobility_grip(), suppressor(), specialized_suppressor(), laser(), tactical_light(), laser_light(),
            knife(), axe(), frag_grenade(), flashlight(), night_vision(), binoculars()]


if __name__ == "__main__":
    import guns
    rows, shots = run(guns.all_guns() + all_attachments(), render="--no-render" not in sys.argv, res=560)
