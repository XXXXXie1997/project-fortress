"""Voxel figures and energy equipment for the new field and compound presentation."""
from pathlib import Path
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from voxel_mesh import export
from relay_figures import Volume, field_kit, IRON, SOOT, HIDE, WINE, EDGE, SLATE, WALNUT

FLESH, SICK, BONE, HAIR = "837565", "60584b", "b4a586", "302e2f"
WOUND, SCAR, DRIED, LENS = "592b28", "ab503a", "422627", "f9b668"
COATS = {
    "Drifter": ("555d44", "747553", "373e33"),
    "Runner": ("843c2c", "b45436", "522a25"),
    "Bulwark": ("465157", "697880", "2d383c"),
    "Spore": ("604452", "8e525a", "442c37"),
    "Hulk": ("6a4339", "8b5a47", "492e29")
}


def blister(volume, x, y, z, radius):
    for k in range(-radius, radius+1):
        r = round(((radius+.1)**2-k*k)**.5)
        pigment = WINE if k<0 else "b85a41" if k<radius-1 else "e8a563"
        volume.rect(x-r, y+k, z-r, 2*r+1, 1, 2*r+1, pigment, round(.55*r))


def infected(role):
    m = Volume()
    b = m.rect
    coat, trim, fold = COATS[role]
    heavy = role in ("Bulwark", "Hulk")
    # Frayed hems and a canted upper spine. Heads pivot a little ahead of the sternum.
    m.layers([(21,4,14,-5,10,2,fold),(25,6,12,-5,9,2,coat),
              (31,5,14,-6,11,2,coat),(36,5,16,-6,13,3,coat),
              (41,3,16,-5,13,3,trim),(44,2,12,-3,11,3,coat),
              (45,3,8,0,9,2,SICK)])
    for i, x in enumerate(range(-6,6,2)):
        h = (5,2,4,1,3,6)[i] if role!="Runner" else 1
        b(x,23-h,2,2,h+1,3,coat if i%3 else trim)
        b(x,23-h,-5,2,h+1,3,fold)
    for i in range(5):
        b(-5+i,28+i*3,3+i//2,2,4,2,fold)
    b(-5,24,4,10,2,1,WALNUT)
    b(-3,24,5,3,2,1,EDGE)
    b(2,32,5,3,6,2,WOUND)
    b(3,36,6,2,5,1,DRIED)
    if role=="Drifter":
        # Worn button front and one sun-bleached sleeve badge.
        for x in (-7,4):
            b(x,36,4,3,3,3,fold,1)
            b(x,39,4,3,1,3,trim)
        for i in range(4):
            b(-6+i,42-i,6,3,2,2,fold)
            b(3-i,42-i,6,3,2,2,trim)
            b(-1,27+i*3,5,1,1,1,BONE)
        b(-6,33,-7,9,8,2,fold,1)
        for y in (34,37,38): b(-4,y,-8,6,1,1,coat)
    elif role=="Runner":
        # Split vest and a ridge of pale exposed spines over the shoulder blades.
        b(-4,32,4,6,10,3,fold,1)
        for i in range(5):
            b(-4,33+2*i,6,5-i//2,1,1,FLESH)
            b(-4,32+i*3,-8,9,1,4,trim,1)
            b(-2,33+i*3,-10-i//2,4,2,6,BONE,1)
        b(-7,39,-6,3,5,11,trim,1)
        b(4,39,-6,3,5,11,trim,1)
    elif role=="Bulwark":
        # Overlapping scuffed plates and chipped hazard stripes.
        b(-9,27,-8,18,16,17,fold,3)
        for i in range(4):
            b(-8,28+i*4,6,16,3,4,coat,1)
            b(-7,30+i*4,9,14,1,1,trim)
            b(-8,28+i*4,-9,16,3,4,coat,1)
        for x in (-7,5):
            b(x,29,9,2,13,1,fold)
            b(x,40,-8,2,5,16,fold)
            for y in (30,40): b(x,y,10,1,1,1,BONE)
        for i in range(3): b(1+i,32+i,10,2,1,1,"b36832")
    elif role=="Spore":
        for x,y,z,r in ((-3,34,-7,6),(4,41,-7,6),(-6,44,-5,5),
                        (-3,48,-6,4),(-8,39,2,3),(6,41,4,3),(-6,44,4,2)):
            blister(m,x,y,z,r)
        for x,y,z in ((-4,32,4),(2,34,6),(-7,39,-2)): blister(m,x,y,z,2)
    else:
        # The large mutant carries a broken fan of mineral scales down its back.
        b(-10,34,-8,20,10,17,coat,4)
        for x,y,z,r,h in ((-9,39,-6,3,13),(-4,42,-9,4,16),(2,43,-6,3,11),
                          (8,40,-5,4,14),(-1,34,-9,3,9),(-7,33,-6,3,8)):
            for i in range(h):
                w=max(1,r+1-i*r//h)
                c=fold if i<4 else "716053" if i<h*.78 else "998676"
                b(x-w+i//5*(1 if x>0 else -1),y+i,z-w-i//4,2*w,1,2*w,c,w-1)
        for i in range(5):
            b(-7+i,31+i*2,5+i//2,5,2,3,trim,1)
            b(3-i,31+i*2,5+i//2,4,1,3,SICK,1)
    m.chip(coat, trim, .084)
    m.chip(trim, fold, .075)
    m.finish(role+"Body")

    # Recessed sockets, irregular jaw, torn cheeks and low brow.
    m.layers([(-3,2,6,0,5,1,SICK),(-1,3,8,-3,9,2,FLESH),
              (2,5,10,-5,11,3,FLESH),(7,2,8,-4,9,2,SICK),
              (9,1,6,-3,6,2,SICK)])
    b(-5,1,-6,10,7,6,HAIR if role!="Runner" else WOUND,2)
    b(-4,2,5,8,2,1,HAIR)
    b(-3,3,5,2,1,1,LENS)
    b(2,2,5,1,1,1,"b78358")
    b(-1,1,5,2,2,2,FLESH)
    b(-3,-2,4,6,2,2,DRIED)
    b(-2,-1,5,3,1,1,BONE)
    b(1,-3,4,2,3,2,WOUND)
    b(3,0,4,1,3,2,SCAR)
    if role=="Bulwark":
        m.layers([(4,1,14,-7,15,4,fold),(5,3,12,-6,12,3,coat),
                  (8,2,10,-5,10,3,trim),(10,1,6,-3,6,1,trim)])
        b(-5,1,5,10,3,2,fold,1)
        b(-4,2,6,7,1,1,IRON)
        b(-4,2,6,2,1,1,LENS)
        b(-5,5,4,10,1,3,trim,1)
    elif role=="Spore":
        for x,y,z,r in ((2,7,1,3),(4,5,4,2),(-2,9,-2,2)): blister(m,x,y,z,r)
    elif role=="Hulk":
        b(-6,4,-5,12,5,11,"726053",3)
        b(-5,4,4,10,2,3,"907969",1)
        b(-4,-3,1,8,2,6,WOUND,1)
        for x in (-3,2): b(x,-2,6,1,3,1,BONE)
    elif role=="Runner":
        for i in range(4): b(i-2,6+i,-4,2,2,9,WOUND if i<3 else SCAR,1)
    else:
        b(-5,5,-5,10,3,8,HAIR,2)
        b(-4,8,-4,8,2,8,HAIR,2)
        b(-3,10,-3,6,1,4,"423c35",1)
        b(1,6,3,3,3,2,SICK)
    m.chip(FLESH,SICK,.15)
    m.finish(role+"Hood")

    # Longer reaching hands with exposed fingers. Sleeves end at different levels by role.
    m.layers([(0,2,6,-3,7,2,trim),(-6,6,6,-3,7,2,coat),(-8,2,6,-3,6,1,fold),
              (-10,2,5,-2,5,1,coat),(-13,3,4,-2,5,1,SICK),(-17,4,5,-2,6,2,FLESH),
              (-20,3,4,-1,5,1,SICK),(-23,3,4,0,5,1,WOUND)])
    b(-2,-12,-3,4,3,2,fold,1)
    b(-2,-17,3,2,4,1,WOUND)
    for x in range(-2,2): b(x,-25+(x%2),2,1,3,2,SCAR if x%2 else DRIED)
    if heavy:
        for y in (-5,-2,1):
            b(-4,y,-5,8,3,11,coat,2)
            b(-4,y+2,-5,8,1,11,trim if y!=1 else "a86337",2)
        b(-3,-19,-3,6,6,8,fold,2)
        b(-3,-17,-3,6,3,8,coat,2)
        if role=="Hulk":
            b(-4,-24,-3,8,7,9,coat,2)
            b(-3,-25,4,6,4,2,WOUND)
            for x in (-3,-1,1): b(x,-26,5,1,4,1,BONE)
    elif role=="Spore":
        blister(m,0,0,0,4)
    elif role=="Runner":
        b(-2,-12,2,3,10,1,WOUND)
    else:
        b(-3,-5,-3,6,1,7,"a39970",2)
    m.chip(coat,trim,.1)
    m.chip(FLESH,WOUND,.08)
    m.finish(role+"Arm")

    m.layers([(-7,8,6,-3,7,2,fold),(-10,3,6,-3,7,2,coat),
              (-13,3,5,-3,6,1,fold),(-16,3,5,-3,5,1,IRON),
              (-19,3,4,-3,5,1,IRON),(-22,3,5,-3,6,1,WALNUT),
              (-24,2,6,-3,9,2,WALNUT),(-25,1,6,-3,10,1,SOOT)])
    b(-2,-13,2,4,4,2,HIDE if not heavy else SLATE,1)
    b(-2,-22,3,4,2,1,HIDE)
    b(-2,-24,4,4,2,2,IRON)
    if heavy:
        b(-3,-20,-3,6,8,7,fold,2)
        b(-2,-19,3,4,6,2,coat,1)
        b(-3,-11,2,6,3,3,trim,1)
    else:
        b(-2,-17,1,3,4,2,SICK)
        b(-1,-16,2,2,3,1,WOUND)
    m.chip(fold,coat,.083)
    m.finish(role+"Leg")


field_kit(warden=True)
for role in COATS:
    infected(role)

# Small stylised props, parented to the same animated hand in all scenes.
prop = Volume()
b = prop.rect
for i,(length,accent) in enumerate(((22,"68ada8"),(18,"bf7640"),(28,"b6a889"))):
    end = (13,11,16)[i]
    b(-2,-2,-5,4,5,end+5,IRON,1)
    b(-2,2,-4,4,1,end+2,SLATE,1)
    b(-2,-2,-4,4,2,6,SOOT)
    b(-2,-2,3,4,1,end-4,HIDE)
    b(-2,-1,1,4,1,6,accent)
    for z in (1,6,end-2):
        b(-2,0,z,4,2,1,SOOT)
    b(-1,-1,end,2,3,length-end,SOOT)
    b(-2,-1,length-4,4,3,3,IRON,1)
    b(-1,1,length-4,2,1,2,SLATE)
    if i==1:
        b(-3,-3,4,6,3,7,IRON,1)
        b(-3,-1,5,6,1,4,accent)
    elif i==2:
        b(-1,3,-3,2,2,9,SOOT)
        b(-1,4,-2,2,1,5,IRON)
    prop.finish("Carry"+str(i))
for i,accent in enumerate((SLATE,"74cbbd","d8a058")):
    reach = 15+4*i
    b(-1,-1,-6,2,2,9,WALNUT)
    for z in (-5,-3,-1,1): b(-1,0,z,2,1,1,EDGE)
    b(-2,-3,2,4,6,2,IRON)
    b(-1,-1,4,2,4,reach-6,SLATE)
    b(-1,-1,reach-2,2,2,2,SLATE)
    b(-1,-1,4,2,1,reach-3,accent)
    prop.finish("Carry"+str(i+3))
prop.layers([(-5,1,4,-2,4,1,IRON),(-4,5,6,-3,6,2,SOOT),
             (1,2,6,-3,6,2,"74cbbd"),(3,1,6,-3,6,2,SLATE),
             (4,1,4,-2,4,1,"b6a889")])
b(-1,-3,2,2,3,1,"68ada8")
prop.finish("PowerCell")
b(-2,-2,-2,4,4,4,SOOT,1)
b(-1,-1,2,2,2,1,LENS)
prop.finish("Sensor")
export("relay_people","people")
