"""Broken highway architecture. The playable boundaries come from the existing map."""
import json
from pathlib import Path
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from voxel_mesh import (root, box as b, finish, export, rng, pick, coal, cream, ice, orange,
                        yellow, teal, steel, glow, tin, ink, pine, red)

tar, dark, rust, wood, soil = "30363b","21292f","884831","78503a","59493c"
chalk, sand, block, zinc, grey = "c2b799","918575","62635a","4d5758","404849"
brick, iodine, glass, waste = "875541","c07a35","263e42","62584b"
digit = {"1":("010","110","010","010","111"),"2":("111","001","111","100","111"),
         "3":("111","001","111","001","111"),"0":("111","101","101","101","111")}


def roof_sign(code, x, y, z, scale=1.):
    for i,c in enumerate(code):
        for row,line in enumerate(digit[c]):
            for j,bit in enumerate(line):
                if bit=="1": b(x+(4*i+j)*scale,y,z+row*scale,scale,.11,scale,chalk)


def stack(x,y,z,s=1.):
    b(x,y,z,6*s,5*s,5*s,soil)
    b(x-.1,y+4.5*s,z-.1,6.2*s,s,5.2*s,wood)
    for i in (.5,4.8): b(x+i*s,y,z-.25*s,.7*s,5.66*s,5.5*s,grey)


def vent(x,y,z):
    b(x,y,z,12,2,10,tar)
    b(x+1,y+2,z+1,10,2,8,zinc)
    b(x+2,y+4,z+2,8,.23,6,dark)
    for i in range(5): b(x+2.4+i*1.6,y+4.23,z+2,.42,.22,6,block)


def mast(x,y,z):
    for side in (-3,2):
        b(x+side,y,z-1,1,19,2,grey)
        b(x+side,y+12,z-1,1,3,2,rust)
    for j in range(1,19,3):
        b(x-2,y+j,z-.5,4,.64,1,steel)
    b(x-1,y+12,z-1,2,13,2,tar)
    b(x-.5,y+24,z-.5,1,7,1,grey)
    b(x-1,y+30,z-1,2,1.7,2,"da5c32")
    for side in (-1,1):
        b(x+side*4-.5,y+16,z-3,1,7,2,cream)
        b(x-5,y+18,z-2,10,1,1,grey)


def interior(w,d,lo,hi,base,accent,theme):
    # Constrain furniture to the non-walkable walls and the low obstruction in each room.
    b(0,-.35,0,w,.55,d,tar)
    for i in range(0,d,4):
        b(.45,.2,i+.1,w-.9,.08,min(d-i,3.86),pick([soil,wood,"725841"]) if theme=="cottage" else pick([block,grey,zinc]))
    b(lo,.28,d-8,hi-lo,.055,8,grey)
    for x in range(lo+1,hi,3): b(x,.34,d-4,1.35,.09,3,accent)
    for x,z,dx,dz in [(0,0,w,4),(0,4,4,d-4),(w-4,4,4,d-8),
                     (4,d-4,lo-4,4),(hi,d-4,w-hi,4)]:
        b(x,0,z,dx,1.4,dz,grey)
    for i in range(42):
        b(rng.uniform(4,w-6),.31,rng.uniform(4,d-5),pick([1,2]),.11,pick([1,2]),pick([tar,sand,waste]))
    # Back and west walls remain upright in the cutaway.
    b(0,1.4,0,w,17,4,base)
    b(0,1.4,4,4,17,d-4,base)
    for y,h,c in ((1.5,4,grey),(5.5,1,accent),(17,2,tar)):
        b(0,y,-.14,w,h,4.36,c)
        b(-.14,y,4,4.36,h,d-4,c)
    for x in range(7,w-6,13):
        b(x,6.6,3.8,9,8,1,tar)
        b(x+.65,7.2,4.84,7.7,6.6,.13,glass)
        b(x+1,12,5,5,.6,.1,teal)
        b(x+4,7,5,.72,7,.28,grey)
    for z in range(7,d-6,13):
        b(3.95,4,z,1.1,11,8,grey)
        for y in range(5,15,3):
            b(5,y,z+.5,.35,2,7,tar)
            for j in range(3):
                b(5.4,y,z+1+j*2,.95,1.48,1.5,pick([ink,steel,teal,block,accent]))
    b(6,1.4,4,16,5,5,soil)
    b(5.6,6.4,4.1,16.8,.76,5.3,sand)
    for x in (7,13): b(x,7.2,5,4,3,2,tar)
    b(7.4,7.8,7,3.2,1.8,.23,teal)
    b(14,7.8,7,2.2,1.8,.23,brick)


def walls(w,d,lo,hi,base,accent,theme):
    for x,width in ((0,lo),(hi,w-hi)):
        b(x,1.4,d-4,width,17,4,base)
        for y,h,c in ((1.5,3.5,grey),(5,.75,accent),(15,1,accent),(17,1.5,tar)):
            b(x,y,d-4.2,width,h,4.5,c)
        for i in range(x+4,x+width-8,13):
            b(i,7,d,8.5,7,.8,tar)
            b(i+.5,7.6,d+.8,7.5,5.8,.12,glass)
            for a in (1,4.8):b(i+a,11,d+.94,3,1,.16,"435454")
            b(i+4,7,d+.9,.8,7,.2,grey)
            b(i-.5,6,d,9.5,1,1.56,sand)
            if i%3:
                for j in range(3): b(i+1+2.3*j,6.8,d+1.3,1.78,6.6+j%2,.62,pick([wood,soil,waste]))
        for i in range(x+1,x+width-1,12):b(i,0,d-2,2,18,3,grey)
        for _ in range(20):
            b(rng.uniform(x+1,x+width-4),rng.uniform(1,15),d,2.5,1,.27,pick([brick,waste,sand]))
    for x in (lo-2,hi):
        b(x,.3,d-4,2,17,5,tar)
        for i in range(5): b(x,1+i*2,d+1,2,1,.21,iodine)
    b(lo-1,15,d-3,hi-lo+2,4,4,tar)
    b(lo-3,16,d+1,hi-lo+6,1,5,accent)
    b(lo+4,14.7,d+1,8,.8,.5,glow)
    b(w-4,1.4,4,4,17,d-8,base)
    for z in range(4,d-5,9):
        b(w-2,1,z,2.5,17,1.5,grey)
        b(w,6,z+1,1,8,6,tar)
        for j in range(5):b(w+.7,6.5+j*1.42,z+1,.55,.84,6,zinc)
    for y,h,c in ((1.5,4,grey),(5.5,1,accent),(17,2,tar)):b(w-3.9,y,0,4.3,h,d,c)
    b(w-1,1,d-6,2,17,2,tar)
    b(w-.5,3,d-6.3,1.8,13,2,rust)

def covering(w,d,theme,accent,number):
    cottage = theme=="cottage"
    b(-1,18,-1,w+2,1.6,d+2,dark)
    for z in range(0,d,3):
        y=19.6+(min(z,d-z-1)*.36 if cottage else 0)
        c=pick([rust,wood,brick,"754533"] if cottage else [zinc,grey,"555c57","535955"])
        b(-1.3,19.5,z-1,w+2.6,y-19.4,min(3,d-z)+1,c)
        b(-1.3,y,z-1,w+2.6,.42,.46,tar if z%2 else c)
    for x in range(0,w,6):
        if not cottage:b(x,19.58,-1,.55,.58,d+2,tar)
        else:b(x,19.6,d-2,.75,.6,3,soil)
    if cottage:
        b(w*.62,20,11,5,13,5,brick)
        b(w*.62-.5,32,10.5,6,1,6,sand)
        b(w*.62+.5,33,11.5,4,.2,4,dark)
        for z in (10,14,18):b(w*.62,22+z*.11,z-4,4,.5,3,soil)
        for i in range(3):b(9,24.2+i,35-i*3,11,.4,2.92,tar)
        for x in (8,18):b(x,22,28,1,5,9,grey)
    else:
        for x in (-1,w-1):
            b(x,19,-1,2,3,d+2,grey)
            b(x,22,-1,2,.55,d+2,block)
        b(1,19,-1,w-2,3,2,accent)
        vent(6,20.2,7)
        vent(6,20.2,19)
        for z in (7,11):
            b(16,20.4,z,w-28,2,2,tar)
            b(16,22.4,z,w-28,.4,1.6,block)
        if theme=="station":mast(w-13,19.5,d*.45)
        else:
            for i in range(4):
                b(w-24+i*5,20,15,4,3,19,tar)
                b(w-24+i*5,23,15,4,.3,18,steel)
                for j in (17,23,29):b(w-24+i*5,23.3,j,4,.3,1.1,grey)
        b(5,20.22,d-19,22,.25,16,tar)
        roof_sign("0"+str(number),8,20.47,d-16,2)
        for i in range(25):
            b(rng.randrange(4,w-5),20.15,rng.randrange(3,d-3),2,.12,1,pick([waste,rust,tar]))
        for x in (5,w-7):
            b(x,19.9,d-4,3,2,3,dark)
            b(x+.5,21.9,d-3.5,2,.8,2,accent)


def shells(region):
    data=json.loads((root/"data/maps/content"/(region+".json")).read_text(encoding="utf8"))
    for i,room in enumerate(data["rooms"]):
        name=room["id"]
        x,z,w,d=room["rect"]
        lo=(room["door"][0]-x)//6
        hi=lo+room["door"][2]//6
        assert room["door"][1]+room["door"][3]==z+d
        wall,paint={"supply":("787964",iodine),"cottage":("91745c",wood),
                    "station":("788582","38706b")}.get(name,(block,rust))
        interior(w//6,d//6,lo,hi,wall,paint,name)
        finish("Shell_"+name)
        walls(w//6,d//6,lo,hi,wall,paint,name)
        finish("Front_"+name)
        covering(w//6,d//6,name,paint,i+1)
        finish("Cover_"+name)


def terminals():
    # Ladder mast over a pair of heavy cabinets.
    b(-7,0,-4,14,.5,8,block)
    mast(-3,0,0)
    for x in (-1,3):
        b(x,0,-3,4,10,6,grey)
        b(x+.5,1,3,3,8,.5,teal)
        for y in range(3,8):b(x+1,y,3.5,2,.3,.1,coal)
        b(x+1,8,3.5,1.5,.5,.2,ice)
    finish("Relay")
    for quest in (False,True):
        paint=iodine if quest else rust
        b(-4,0,-3,8,7,6,grey)
        b(-3,1,-3.2,6,4.5,6.5,paint)
        b(-4,7,-3,8,.6,6,tar)
        b(-3.5,7.6,-2,7,4.5,3,ink)
        b(-3,8.3,1,6,3,.3,teal)
        for i in range(3):b(-2.5,8.7+i,1.3,2+i,.36,.1,ice if quest else glow)
        b(-4,10,-2,1,8,1,tar)
        b(-4.3,17,-2.3,1.6,1.4,1.6,glow)
        finish("Record" if quest else "Distress")
    b(-8,0,-1,16,15,2,tar)
    for x in range(-8,8,2):
        b(x+.1,.7,1,1.8,13,.5,zinc)
        b(x+.1,10,1.5,1.8,1,.2,iodine)
    b(-1,4,1,2,4,1,coal)
    b(-.66,6,2,1.3,1,.2,"e95b39")
    finish("Locked")
    for cache in (False,True):
        b(-4,0,-3,8,4,6,soil if not cache else teal)
        b(-4.25,4,-3.25,8.5,1,6.5,wood if not cache else grey)
        for x in (-3,2):b(x,.25,-3.5,1,5,7,tar)
        b(-1,3,3,2,1.5,.6,glow if cache else sand)
        b(-1.5,5,-.5,3,.3,1,glow if cache else cream)
        if cache:b(-.5,5,-1.5,1,.3,3,glow)
        finish("Strongbox" if cache else "Salvage")
    b(-3,0,-2,6,4,4,wood)
    b(-2,4,-2,4,.75,4,sand)
    for x in (-2,1):b(x,.2,-2.3,1,4.68,4.6,soil)
    b(-.5,2,2,1,1,1,yellow)
    finish("Satchel")
    # Weathered canvas lean-to and fold-away bed.
    for x in (-8,7):
        for z in (-4,5):b(x,0,z,1,11,1,tar)
    for i in range(-5,6):
        b(-9.6,13-abs(i)*.68,i*1.5,19.2,1,1.6,pick(["525b48","434c3f","626354"]))
    b(-8,0,-5,16,10,1,teal)
    b(-7,1,-4,10,1,5,soil)
    b(-6,2,-4,8,1.7,5,"807353")
    b(-6,3.7,-4,2,1,5,sand)
    stack(3,0,-3,.82)
    b(6,7,5,2,2,2,glow)
    finish("Camp")
    # Painted pickup square and twin flares.
    for side in (-1,1):
        for edge in (-1,1):
            b(8*side-(6 if side>0 else 0),.35,8*edge,6,.15,1,cream)
            b(8*side,.35,8*edge-(6 if edge>0 else 0),1,.15,6,cream)
        b(8*side-1,0,-8,2,9,2,grey)
        b(8*side-1,6,-8,2,1,2,yellow)
        b(8*side-1,9,-8,2,2.5,2,ice)
    for i in range(5):
        b(-2+i,.32,i-4,2,.2,1,teal)
        b(-2+i,.32,4-i,2,.2,1,teal)
    finish("Evac")


if __name__ == "__main__":
    shells("suburbs")
    terminals()
    export("relay_expedition","expedition")
