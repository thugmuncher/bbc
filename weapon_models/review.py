"""Large review renders of chosen models: python3 review.py AKRifle AKMag"""
import sys
from weaponlib import *
import guns, attachments
names = sys.argv[1:]
V = (("right", Vector((1, 0, 0.06))), ("left", Vector((-1, 0, 0.06))), ("front34", Vector((0.7, 0.8, 0.45))), ("rear34", Vector((-0.75, -0.7, 0.5))),
     ("top", Vector((0.25, 0, 1))))
run([m for m in guns.all_guns() + attachments.all_attachments() if m.name in names], res=1500, views=V, samples=48, tag="review_")
