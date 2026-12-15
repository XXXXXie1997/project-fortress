"""Adult human scale in 1/40-cell voxels. Keep the original rig and foot anchors."""
from collections import defaultdict
from random import Random

import voxel_mesh as mesh

SOOT, IRON, SLATE = "20262a", "373d3f", "535d62"
GUNMETAL, COLD, PALE = "56636a", "71817e", "b7b39a"
HIDE, EDGE, WALNUT = "573e32", "956a49", "392d29"
WHEAT, WAX, CLAY = "bf954f", "8d6439", "714933"
DUST, MOSS, PINE, FATIGUE = "757663", "565d50", "374338", "454e45"
RUST, WINE, BRICK = "974531", "532e2a", "76382c"


class Volume:
    def __init__(self):
        self.cells = {}
        self.random = Random(5108)

    def rect(self, x, y, z, w, h, d, paint, bevel=0):
        # Half-open unit boxes, with optional cuts on the four vertical corners.
        for i in range(w):
            for j in range(d):
                if min(i,w-1-i) + min(j,d-1-j) < bevel:
                    continue
                for k in range(h):
                    if paint is None:
                        self.cells.pop((x+i,y+k,z+j), None)
                    else:
                        self.cells[x+i,y+k,z+j] = paint

    def layers(self, courses):
        for y, h, w, z, d, cut, c in courses:
            self.rect(-(w//2), y, z, w, h, d, c, cut)

    def chip(self, surface, lighter, rate=.055):
        for pos, shade in self.cells.items():
            if shade == surface and self.random.random() < rate:
                self.cells[pos] = lighter

    def quad(self, axis, sign, plane, u, v, width, height, color):
        first = len(mesh.v)
        rgb = tuple(int(color[k:k+2],16)/255. for k in (0,2,4)) + (1.,)
        for a,b in ((u,v),(u+width,v),(u+width,v+height),(u,v+height)):
            point = [0,0,0]
            point[axis] = plane
            point[(axis+1)%3] = a
            point[(axis+2)%3] = b
            x,y,z = point
            mesh.v.append((x/40., -z/40., y/40.))
            mesh.colors.append(rgb)
        mesh.f.append(tuple(first+i for i in ((0,1,2,3) if sign > 0 else (3,2,1,0))))

    def lower_joint(self, height, name):
        # Segments share a cut plane. Give each lower part its own local pivot.
        joint = Volume()
        for (x,y,z), color in list(self.cells.items()):
            if y<height:
                joint.cells[x,y-height,z] = color
                del self.cells[x,y,z]
        joint.finish(name)

    def finish(self, name):
        # Cull internal faces and greedily merge adjacent coplanar regions by pigment.
        slices = defaultdict(dict)
        for cell,color in self.cells.items():
            for axis in range(3):
                for sign in (-1,1):
                    neighbour = list(cell)
                    neighbour[axis] += sign
                    if tuple(neighbour) in self.cells:
                        continue
                    plane = cell[axis]+int(sign>0)
                    slices[axis,sign,plane][cell[(axis+1)%3],cell[(axis+2)%3]] = color
        for (axis,sign,plane), face in slices.items():
            for u,v in sorted(face):
                if (u,v) not in face:
                    continue
                c = face[u,v]
                width = height = 1
                while face.get((u+width,v)) == c:
                    width += 1
                while all(face.get((u+i,v+height))==c for i in range(width)):
                    height += 1
                self.quad(axis,sign,plane,u,v,width,height,c)
                for i in range(width):
                    for j in range(height):
                        del face[u+i,v+j]
        print("VOLUME", name, len(self.cells), "cells", len(mesh.f), "quads")
        mesh.finish(name)
        self.cells.clear()


def field_kit(warden=False):
    model = Volume()
    b = model.rect
    name = "Warden" if warden else "Hiker"
    canvas, seam, flap, shoulder = (("3d6566","253e43","537874","77928a") if warden
                                      else (MOSS,PINE,"69705c","85866e"))
    # The split lower hem, waist, torso and raised collar all taper separately.
    model.layers([
        (19,2,14,-5,10,2,seam), (21,3,14,-5,10,2,canvas),
        (24,4,12,-5,10,2,seam), (28,4,12,-5,10,2,canvas),
        (32,6,14,-5,10,2,canvas), (38,4,14,-5,10,2,flap),
        (42,2,14,-4,8,2,shoulder), (44,1,10,-4,8,1,seam),
        (45,2,8,-3,6,2,SOOT)])
    b(-1,19,2,2,3,4,None)
    b(-1,19,-6,2,3,4,None)
    for x in (-7,5):
        b(x,24,-4,2,4,8,WALNUT)
        b(x,25,-3,2,2,7,HIDE)
    b(-6,25,4,12,2,2,HIDE)
    b(-2,25,6,4,2,1,EDGE)
    b(-1,25,6,2,1,1,IRON)
    for y in range(28,43):
        b(-1,y,5,2,1,1,seam)
        if y%2: b(0,y,5,1,1,1,DUST)
    for x in (-6,4):
        b(x,27,4,2,16,2,WALNUT)
        b(x,41,-5,2,3,10,HIDE)
        b(x,31,6,2,9,1,HIDE)
        b(x,37,6,2,2,1,EDGE)
        b(x,37,7,2,1,1,PALE)
        b(x,30,6,2,2,1,IRON)
    # Lopsided utility pockets with lids, webbing and metal fasteners.
    for x,y,w,h in ((-7,23,4,5),(3,24,4,4),(-6,32,5,4),(1,31,3,4)):
        b(x,y,5,w,h,2,HIDE if y<28 else seam)
        b(x,y+h-2,6,w,2,2,EDGE if y<28 else flap)
        b(x+w//2,y+h-2,7,1,1,1,WALNUT)
    b(5,28,5,2,4,2,SLATE)
    b(5,29,7,2,1,1,WHEAT)
    # Neck wrap stays below the filter. An uneven tail breaks the silhouette.
    scarf, fold = (COLD,SLATE) if warden else (RUST,BRICK)
    b(-6,41,-5,12,4,11,fold,2)
    b(-5,43,-5,10,3,11,scarf,2)
    for i in range(4):
        b(-5+i*2,42-i//2,5,3,2,2,scarf)
    b(-5,38,6,3,4,2,fold)
    b(-6,35,7,2,5,1,scarf)
    b(-5,37,7,1,1,1,WINE)
    # Field pack with rolled canvas, spine, buckles, faded identification stencil.
    b(-5,27,-10,10,13,6,CLAY if not warden else seam,1)
    b(-5,29,-11,10,9,3,WAX if not warden else canvas,1)
    b(-5,37,-11,10,3,6,"9d7c4e" if not warden else flap,1)
    b(-4,33,-12,8,4,1,HIDE if not warden else seam)
    b(-4,29,-12,8,3,1,EDGE if not warden else flap)
    for x in (-4,3):
        b(x,27,-12,1,13,2,WALNUT)
        b(x,31,-13,1,2,1,PALE)
        b(x,37,-12,1,3,1,HIDE)
    b(-6,40,-10,12,3,5,FATIGUE)
    b(-5,43,-9,10,1,3,DUST)
    for x in (-4,3): b(x,40,-10,1,4,5,WALNUT)
    for x in (-6,5):
        b(x,28,-9,1,6,4,seam)
        b(x,33,-9,1,2,4,flap)
    if warden:
        b(-3,34,-13,6,1,1,PALE)
        b(-1,32,-13,2,5,1,PALE)
    else:
        b(-5,34,-9,2,7,3,IRON)
        b(-5,41,-8,1,6,1,SOOT)
        b(-4,36,-10,1,2,1,WHEAT)
        for y, row in enumerate(("11011","11001","11010")):
            for i, ink in enumerate(row):
                if ink=="1": b(i-2,36-y,-13,1,1,1,"cbb683")
    model.chip(canvas,flap,.045)
    model.chip(flap,canvas,.068)
    model.chip(HIDE,"705142",.085)
    # Belt, pouches and split coat tails turn with the pelvis. The undershirt
    # overlaps the seam when the upper body leans or twists around the waist.
    model.lower_joint(28, name+"Hips")
    b(-5,26,-4,10,2,8,seam,1)
    model.finish(name+"Body")

    # Shoulder pad, wrinkled sleeve, elbow, wrist and clenched glove.
    model.layers([
        (0,2,4,-2,4,1,shoulder), (-3,3,6,-3,6,2,flap),
        (-4,1,6,-3,6,2,seam), (-6,2,6,-3,6,2,canvas),
        (-7,1,6,-3,6,2,PALE if warden else WHEAT),
        (-10,3,5,-2,5,1,canvas),(-11,1,4,-2,5,1,seam),
        (-13,2,5,-2,6,2,canvas),(-15,2,4,-1,5,1,flap),
        (-16,1,4,-1,5,1,HIDE),(-17,1,4,-1,5,1,WALNUT),
        (-20,3,4,0,5,1,SOOT)])
    b(-2,-12,-3,4,4,2,seam,1)
    b(-2,-19,4,4,2,1,IRON)
    b(-2,-18,2,1,1,2,"675544")
    model.chip(canvas,flap)
    model.lower_joint(-10,name+"Forearm")
    model.finish(name+"Arm")

    if not warden:
        model.layers([
            (-5,6,6,-3,6,1,FATIGUE),(-10,5,6,-3,7,2,"3b4542"),
            (-12,2,6,-3,6,1,PINE),(-14,2,6,-3,6,1,IRON),
            (-17,3,5,-3,6,1,FATIGUE),(-18,1,6,-3,6,2,PINE),
            (-20,2,5,-3,6,1,WALNUT),(-22,2,5,-3,7,1,HIDE),
            (-24,2,6,-3,10,1,"3c332d"),(-25,1,6,-3,10,1,SOOT)])
        b(-2,-14,2,4,5,2,"4d5047",1)
        b(-2,-13,3,4,3,1,"686855")
        b(-2,-9,3,4,2,1,SLATE)
        b(-2,-24,5,4,2,2,IRON)
        for y in (-19,-21): b(-2,y,3,4,1,1,"89735a")
        model.chip(FATIGUE,"50584e",.09)
        model.lower_joint(-20,"HikerBoot")
        model.lower_joint(-12,"HikerShin")
        model.finish("HikerLeg")

    if warden:
        model.layers([(0,2,6,-3,7,1,"796152"),(2,6,8,-4,8,2,"a48268"),
                      (7,2,10,-5,10,3,canvas),(9,2,8,-4,8,2,flap),
                      (11,1,6,-3,6,2,shoulder)])
        b(-3,4,4,6,1,1,WALNUT)
        b(-1,3,4,2,2,1,"b18b6d")
        b(-3,0,3,6,2,2,"564239")
        b(-4,1,-4,8,6,4,SOOT,1)
        b(-5,6,-5,10,2,10,seam,2)
        b(-4,7,4,8,1,2,canvas)
        model.chip(flap,canvas,.16)
    else:
        # Weathered hood with inset wraparound visor, half-mask and offset earpiece.
        model.layers([(-1,2,8,-4,7,2,CLAY),(1,3,10,-5,9,2,"815533"),
                      (4,5,10,-5,10,2,WAX),(9,2,10,-5,10,3,"a47b46"),
                      (11,1,8,-4,8,2,"ad8550"),(12,1,6,-3,6,2,"b58c53")])
        b(-4,1,2,8,7,4,SOOT,1)
        b(-5,5,3,10,3,3,"31393b",1)
        b(-4,5,6,8,3,1,"15242a")
        b(-3,6,6,6,1,1,"486265")
        b(-3,6,6,2,1,1,"97bfb2")
        b(2,6,6,1,1,1,"70a3a2")
        b(-4,8,4,8,1,3,CLAY)
        b(-4,9,4,8,1,2,"bf9854")
        b(-3,0,3,6,4,4,"323838",1)
        b(-2,1,6,4,2,2,IRON)
        b(-1,2,7,2,1,1,SOOT)
        for x in (-4,2):
            b(x,1,5,2,3,2,SLATE)
            b(x,2,6,2,1,1,SOOT)
        for x in (-5,4):
            b(x,1,2,1,4,2,HIDE)
            b(x,1,0,1,2,2,EDGE)
            b(x,6,-2,1,1,6,CLAY)
        b(-6,3,-1,2,4,3,"394546")
        b(-6,4,-1,1,2,1,PALE)
        b(-1,7,-5,2,5,1,"85633d")
        b(-1,12,-2,2,1,5,"ac814a")
        model.chip(WAX,"9a7246",.15)
        model.chip("a47b46","b28752",.12)
    model.finish(name+"Hood")
