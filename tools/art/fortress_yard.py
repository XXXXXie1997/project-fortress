"""Reclaimed civil-defense compound. Mesh units and surface pigment match the relay."""
from pathlib import Path
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from voxel_mesh import (box, finish, export, rng, pick, ink, coal, steel, tin, cream,
                        ochre, yellow, orange, red, teal, pine, ice, glow)

rng.seed(17077)
rust, rust2, bone, soot, oil, concrete = "864830","a16446","c3b18b","262727","333a3b","6d6b5c"
rusts=[rust2,rust,"854b33","644233","735348","735646"]
plates=[steel,"52616a","57636a","5c6a6a","47575c","495452"]
sand=["797866","88826b","67675a","696a60","666457","727265"]
brass=["ad8142","bb9048","796137","aa7a3e"]

def post(x,z,h):
    box(x-.55,0,z-.55,1.1,h,1.1,oil)
    box(x-.65,0,z-.65,1.3,1.4,1.3,soot)
    for y in [1.6,h-2]:
        box(x-.61,y,z-.61,1.22,.55,1.22,pick(rusts))


def stripes(x,y,z,n):
    for k in range(n):
        for j in range(3):
            box(x+k*1.6+j*.22,y+j*.37,z,.79,.39,.15,pick(brass))


def vents(x,y,z,n):
    box(x-.2,y-.2,z,n*.68+.4,2.7,.4,ink)
    for i in range(n):
        box(x+i*.68,y,z+.4,.34,2.3,.22,pick(plates))


def rungs(x,y,z,count):
    for k in range(count):
        box(x,y+k*1.32,z,2.25,.21,.38,pick(rusts))
    for dx in [-.25,2.25]:
        box(x+dx,y-.4,z,.26,count*1.32,.42,coal)


def pad():
    box(-7.94,-.08,-7.94,15.88,.54,15.88,oil)
    for i in range(8):
        box(-7.85+i*1.97,.44,-7.74,1.94,.25,15.5,pick(sand))
    for corner in [-7.8,6.2]:
        box(corner,.7,7.33,1.6,.23,.53,yellow)


def hut(wall,top):
    pad()
    box(-7,.69,-6.9,14,9.4,12.8,wall)
    box(-7.18,.71,-7,14.38,1.6,13.22,pine)
    for x in [-6.6,6.6]:
        post(x,5.94,10.56)
    for i in range(10):
        box(7.04,2.32,-6.88+i*1.25,.27,7.82,.32,pick([tin,concrete,coal]))
    for j in range(24):
        box(7.06,rng.uniform(2.4,9.2),rng.uniform(-5,4),.11,rng.uniform(.15,.85),.3,pick(rusts))
    for j in [2.5,8.7]:
        box(7.29,j,-6.9,.29,.5,13.2,coal)
    box(-7.5,9.9,-7.35,15.2,.58,14.5,ink)
    for k in range(12):
        x=-7.5+k*1.25
        box(x,10.46,-7.32,1.24,.4,14.4,pick(top))
        box(x,10.83,-7.32,.15,.23,14.4,pick(top))
        if k%3==0:
            box(x,10.88,rng.uniform(-6,2),.94,.08,rng.uniform(.5,2.7),pick(rusts))
    for z in [-6.6,4.65]:
        box(-7.4,11,z,14.9,.34,.36,oil)
    box(7.33,1.5,-6.43,.55,8.8,.57,rust)
    box(-7.48,9.,6.21,14.92,.84,.49,oil)
    box(6.2,6.2,6.46,.92,1.55,.34,soot)
    box(6.38,6.54,6.85,.6,.95,.22,glow)


def console(x):
    box(x,1,6,4.4,5.7,1.93,oil)
    box(x+.34,3.3,7.91,3.73,2.98,.16,ink)
    box(x+.58,3.7,8.06,3.24,2.22,.08,teal)
    box(x+.74,5.26,8.15,2.39,.32,.08,ice)
    box(x+.74,4.7,8.15,1.67,.23,.08,ice)
    box(x-.02,3.08,7.84,4.48,.35,.63,tin)
    box(x+.4,1.36,7.9,3.6,1.35,.18,coal)


def antenna(x,z,y,n):
    box(x,y,z,.42,n,.42,oil)
    for k in range(3):
        box(x-1.1+k*.2,y+n-2-k*1.44,z-.13,2.6-k*.4,.26,.28,steel)
    box(x-.13,y+n,z-.13,.7,.71,.7,"f17240")


# Warehouse. Corrugated roller door, fiber bus and twin battery terminals.
hut("757367",plates)
box(-5.74,1.1,5.98,8.25,7.6,.6,soot)
for i in range(11):
    box(-5.5,1.3+i*.62,6.5,7.72,.53,.2,pick(plates))
box(-5.68,8.3,6.6,7.9,.5,.4,ice)
stripes(-5.5,.72,6.83,5)
for x in [2.8,4.55]:
    box(x,.7,6,1.5,6.8,1.5,coal)
    for y in [1.6,2.9,4.2,5.5]:
        box(x+.21,y,7.5,1.1,.68,.33,ice)
for x in [-5.84,.36]:
    box(x,11.1,-5.4,5.5,.83,7.45,coal)
    for i in range(3):
        for j in range(4):
            box(x+.22+i*1.73,12,-5.2+j*1.77,1.55,.11,1.54,pick(["334659","2a3f4d","415866"]))
finish("Depot")

# Survey desk with patched receiver dish.
hut("5c726e",plates)
console(-5.4)
vents(.77,3.1,6,6)
rungs(2.8,1.3,6.61,8)
box(-3,11,-3.2,4,4.5,3.2,coal)
for i,w in enumerate([4,6,8,9,9,8,6,4]):
    box(-1-w*.5,13+i*.88,-5+i*.8,w,1.27,1.19,pick(["878c83","abab95","c0b7a4"]))
box(-1.25,15.,-1.3,.55,1.3,4.27,coal)
box(-1.57,14.77,2.96,1.16,1.3,.9,ochre)
antenna(5,-4,11.,6)
finish("Lab")

# Surviving high-frequency relay. Amber fabric, warning lamps and antenna cage.
hut("866047",rusts)
console(-2.7)
box(-5.33,1,6.3,1.29,6.36,.63,yellow)
box(-5.33,2.12,6.99,1.29,1.1,.23,soot)
box(-4,7.63,6.09,7.45,.73,.67,"ffcd7b")
rungs(2.76,1.35,6.1,8)
for x in [-2,1]:
    for z in [-3,0]:
        post(x,z,21.4)
for y in [11.4,15.6,20.4]:
    box(-2.76,y,-3.76,4.6,.43,4.6,pick(rusts))
for i in range(9):
    box(-2+i*.32,12.1+i*.87,.57,.42,1.25,.42,tin)
antenna(-.7,-1.7,21.,5.)
box(-1.35,21.12,-2.6,1.8,1.1,1.7,glow)
for i in range(6):
    box(4.2,4+i*.77,6.63,1.34,.48,.16,pick(brass))
finish("Radio")

# Repair shop, split green doors, parts bench, square extractor vent.
hut("726b5a",plates)
for x in [-5.7,-1.53]:
    box(x,.97,6,4.04,7,.55,teal)
    for i in range(3):
        box(x+.2+i*1.2,5.65,6.6,1.07,1.76,.14,pick([ice,pine,"7b978c"]))
    box(x+.35,1.26,6.57,3.1,3.3,.22,pine)
box(-1.6,2.7,6.4,7.3,.68,1.5,ochre)
vents(2.23,3.6,6.38,5)
box(-4,11.1,-3.7,7,2.1,6.5,oil)
for i in range(9):
    box(-3.5+i*.68,13.24,-3.34,.41,.25,5.7,tin)
post(5,-5,16)
finish("Shop")

# Raised textile awning, shutter counter and crates.
hut("806446",sand)
box(-5.8,3.,6,11.6,4.5,.26,ink)
for i in range(11):
    box(-5.7+i,3.1,6.33,.8,rng.uniform(.6,2.46),.64,pick([rust,cream,teal,ochre,steel]))
box(-6,2.65,5.99,12,.6,1.98,"8e6840")
for i in range(12):
    col=pick(["874234","8b4433","a45232"]) if i%2==0 else pick(sand)
    box(-6+i,7.3,5.75,1,1,2.66,col)
    box(-6+i,6.8,8.32,1,1,.2,col)
finish("Market")

# Power unit. Three chimneys, wrapped conductors, chipped fuel housings.
pad()
box(-7,.77,-6.5,14,6.86,12.6,coal)
for x,h in [(-5.6,18.1),(-1.7,15.6),(2.14,12.7)]:
    box(x,7.5,-5.47,3.1,2.5,3.1,pick(plates))
    box(x+.4,10,-5.13,2.25,h-10,2.25,pick(rusts))
    for y in [10.25,h-1.28,h]:
        box(x+.21,y,-5.34,2.61,.67,2.64,oil)
    box(x+.52,h+.68,-5,2,.07,1.96,ink)
for i in range(6):
    box(-6+i*1.97,7.6,-1,1.16,2.3,5.9,pick(plates))
    box(-6+i*1.97,3.2,6.,1.16,4.69,.89,pick(rusts))
    box(-6+i*1.97,1.7,6.91,1.16,1.38,.16,pick(brass))
for i in range(3):
    box(6.7,1.58,-4+i*3.2,1.2,6.32,2.8,pick(rusts))
    box(7.91,5.37,-3.68+i*3.2,.14,1.3,1.97,coal)
box(-7,1.73,5.66,4.44,5.8,1.98,steel)
vents(-6.71,2.3,7.5,5)
box(-6.4,6.15,7.68,3,.45,.24,glow)
finish("Plant")

pad()
for i in range(4):
    box(-7.4+i*3.7,.82,-7.4,3.4,.77,14.8,"473428")
    for j in range(8):
        box(-7.1+i*3.7,1.48,-7.1+j*1.82,2.83,.45,1.48,pick(["664735","76563e","553829"]))
for z in [-7.8,7.29]:
    box(-7.8,.7,z,15.6,1.25,.58,"70553a")
finish("Beds")
for crop,pal in [("Grain",brass),("Leaf",["46512c","5b783a","52663b"])]:
    for i in range(4):
        for j in range(6):
            x=-6.36+i*3.8
            z=-6.21+j*2.3
            h=rng.uniform(2,4.3)
            box(x,1.83,z,.47,h,.45,"55602d")
            box(x-.47,1.4+h,z-.2,1.52,1.26,1.23,pick(pal))
            box(x+.34,h,z+.41,1.1,.79,.7,"657346")
    finish(crop)
pad()
for i,w in enumerate([13.,10.,9.,7.]):
    box(-w/2,1+i*1.31,-w/2,w,1.5,w,pick(plates))
for side in [-6.7,4.25]:
    box(side,2,-3.8,2.33,6.6,7.6,oil)
    stripes(side,6.74,3.8,1)
finish("Defense")
box(-3.7,-1.38,-3.1,7.4,3.64,6.6,steel)
box(-3.2,1.92,-2.9,5.8,.9,4.7,coal)
box(-1.2,-.1,2.3,2.4,1.34,5.82,oil)
box(-1.4,-.33,7.1,2.8,1.8,1.46,rust)
box(-2.8,.94,3.54,1.6,.68,.29,glow)
finish("Sentinel")
for i in range(47):
    box(rng.uniform(-7,4.9),0,rng.uniform(-7,5),rng.uniform(.7,3.2),rng.uniform(.6,4.8),rng.uniform(1,3.6),pick([oil,soot,coal,rust,"504b42"]))
for i in range(5):
    box(rng.uniform(-6,6),1,rng.uniform(-6,6),.52,rng.uniform(3.6,7.8),.73,oil)
finish("Ruin")

# One reinforced section, centered on the physical wall axis.
box(-8,-.6,-2.5,16,3.7,5,"504e45")
for k in range(8):
    box(-8+k*2,3,-1.74,1.98,rng.uniform(6.6,7.5),3.48,pick(sand))
for z in [-1.92,1.57]:
    for y in [3,8.66]:
        box(-8,y,z,16,.57,.44,pick(rusts))
for k in range(12):
    box(rng.uniform(-7.7,6.6),rng.uniform(3.6,7.6),1.76,.59,rng.uniform(.65,2.36),.14,pick(rusts))
box(-8,10.3,-1.92,16,.83,3.84,"544c42")
for x in [-7.42,0]:
    box(x-.63,.02,-2.27,1.26,12.2,4.54,coal)
    box(x-.78,10.36,-2.49,1.56,1.2,4.98,pick(rusts))
    box(x-.18,11.5,-.18,.36,4,.36,oil)
for y in [12.45,14.32]:
    box(-8,y,0,16,.21,.16,oil)
    for k in range(6):
        box(k*2.66-7.33,y-.34,-.08,.15,.96,.29,oil)
finish("Rampart")
# Gate pylons have no crossbar at head height. Dark strips cue no charge.
for z in [-11,11]:
    box(-2.4,0,z-1.73,4.8,15.45,3.46,coal)
    box(-2.7,0,z-2,5.4,3.46,4,oil)
    box(-2.8,13,z-2,5.6,1.2,4,rust)
    for x in [-2.59,2.33]:
        box(x,4,z-1.31,.34,8.6,2.7,steel)
        for k in range(4):
            box(x-.09,4.3+k*2.2,z-1.43,.56,.7,2.89,pick(brass))
    box(-1.17,15.52,z-1.21,2.34,1.2,2.41,ochre)
    box(-.79,16.7,z-.73,1.6,1.18,1.46,glow)
    box(-.95,17.9,z-.84,1.9,.35,1.68,coal)
box(-1.46,.09,-10,2.92,.26,20,coal)
for i in range(9):
    box(-1.03,.36,-9+i*2.18,2.06,.13,.91,"af8852")
finish("Gate")
# At the gate a collapsed view of the two columns leaves feet and visitors readable.
for z in [-11,11]:
    box(-2.7,0,z-2,5.4,2.08,4,oil)
    box(-2.51,2.1,z-1.83,5.02,.65,3.66,rust)
    box(-2,2.78,z-1.4,4,.33,2.8,steel)
    for x in [-1.73,.51]:
        box(x,3.12,z-.96,1.22,.18,1.92,ochre)
box(-1.46,.09,-10,2.92,.26,20,coal)
for i in range(9):
    box(-1.03,.36,-9+i*2.18,2.06,.13,.91,"af8852")
finish("GateFoot")
for z in [-9.3,9.3]:
    box(-1.83,1,z-.24,3.66,11.5,.48,ice)
finish("GateLive")
# Broken concrete courts, flattened trackways and lane stencils.
for i in range(5):
    color=pick(["555954","5a5d57","60605a","5c6059","595953"])
    box(-7.999,-.76,-7.999,16,.73,16,"414442")
    box(-7.91,-.54,-7.91,15.82,.54,15.82,color)
    for k in range(26):
        box(rng.uniform(-7.4,6.4),.02,rng.uniform(-7.4,6.4),rng.uniform(.22,1.25),.055,rng.uniform(.21,.67),pick(["534f47","494f4b","63655c","717064"]))
    for j in range(4):
        box(rng.uniform(-7.,5.6),.02,pick([-7.87,7.2]),rng.uniform(.44,1.56),.08,.59,"434644")
    finish("Court"+str(i))
box(-4,.09,-2.4,8,.21,4.8,oil)
for k in range(10):
    box(-3.86+k*.78,.29,-2.33,.39,.18,4.53,"696554")
finish("Drain")
for col in [-4.65,4.65]:
    for i in range(13):
        box(-7.89+i*1.22,.163,col,.94,.054,rng.uniform(1.3,2.14),pick(["343c3d","343737","3b4141"]))
finish("Track")
for z in [-1,1]:
    for i in range(7):
        box(3.7-i*.7,.22,i*.62*z,2.6,.068,.69,pick(sand+[cream]))
finish("Chevron")
for k,rows in enumerate([["11111","11011","11011","11011","11011","11011","11111"],["11111","11111","00011","00110","01100","01100","01100"]]):
    for j,row in enumerate(rows):
        for i,ch in enumerate(row):
            if ch=="1":
                box(-7.6+i*1.35+k*8.4,.15,-4.7+j*1.36,1.35,.046,1.36,pick(["969079","8c886c","aaa381","827c6b"]))
finish("Stencil")
# Apron lamp and cable support. Anchored on the physical perimeter.
post(0,0,28)
box(-1,7,-1,2,4,2,pick(rusts))
for k in range(3):
    box(-.83,1.5+k*1.77,-.83,1.66,.72,1.66,yellow)
box(-4,26,-.54,9,.84,1.05,steel)
for x in [-3.45,3.45]:
    box(x,26.81,-.36,.67,1.58,.74,coal)
box(-.45,23.53,-.4,.91,.83,6.6,coal)
box(-1.36,22.66,4.7,2.72,.96,3.1,coal)
box(-1.12,22.35,4.9,2.24,.44,2.74,"ffe9ac")
box(-1.56,14,-.8,3.12,5,2.1,oil)
box(-1.37,14.2,1.31,2.74,4.6,.22,teal)
box(-1.17,17,1.59,2.22,.37,.07,cream)
finish("Flood")
# Shipping container outside the perimeter.
box(-11,0,-4.45,22,8.74,8.9,rust)
for i in range(15):
    x=-10.7+i*1.43
    box(x,0,4.5,.98,8.6,.27,pick(rusts))
    box(x,8.77,-4.4,.96,.24,8.8,pick(rusts))
for z in [-3.9,-.26,3.4]:
    box(11,0,z,.44,8.8,.44,oil)
for y in [.16,8.18]:
    box(-11.2,y,-4.7,22.4,.63,9.6,oil)
box(-9,5.4,4.85,4.2,1.3,.08,cream)
finish("Freight")
export("yard","yard")
