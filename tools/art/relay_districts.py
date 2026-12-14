"""Block-built freight depot and evacuation district. Use Blender -b -P to rebuild."""
from pathlib import Path
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from relay_expedition import (b, pick, rng, root, json, finish, export, digit, roof_sign,
    mast, vent, interior, walls, tar, dark, grey, zinc, steel, block, soil, wood, sand,
    chalk, brick, rust, teal, pine, yellow, glow, iodine, glass, red, waste, cream)

digit.update({"4":("101","101","111","001","001"),"5":("111","100","111","001","111")})
olive, oxide, cream_tile, blue = "525844","a14731","9d9988","496470"
colors = {
    "barracks": ("697057",olive), "vault": ("767770",iodine), "workshop": (brick,oxide),
    "clinic": (cream_tile,oxide), "market": ("8b7452",teal), "apartments": ("936554",soil),
    "garage": (block,blue), "radio": ("657774","407777"),
}


def cross(x,y,z,front=False):
    for u,v,w,h in [(4,0,4,12),(0,4,12,4)]:
        if front:
            b(x+u,y+v,z,w,h,.62,oxide)
        else:
            b(x+u,y,z+v,w,.55,h,oxide)


def tank(x,y,z):
    for u in (-6,5):
        for v in (-6,5):
            b(x+u,y,z+v,1,9,1,tar)
    for offset,ht,col in [(6,1,tar),(7,12,rust),(9,1,dark),(16,1,grey),(19,1,sand),(20,.6,soil)]:
        b(x-7,y+offset,z-5,14,ht,10,col)
        for side in (-7,5):b(x-5,y+offset,z+side,10,ht,2,col)
    b(x-4,y+20.6,z-4,4,1,4,tar)
    for i in range(10):b(x-2,y+2*i,z+7,4,.5,.86,zinc)
    for u in (-2,2):b(x+u,y,z+7,.5,21,1,grey)


def flue(x,z,h):
    b(x-4,19.8,z-4,8,6,8,grey)
    b(x-3,25,z-3,6,h,6,brick)
    for dy,col in [(7,tar),(h-11,chalk),(h-7,oxide),(h-2,dark)]:
        b(x-3.2,25+dy,z-3.2,6.4,2,6.4,col)
    b(x-2,25+h,z-2,4,.15,4,dark)


def windows(x,y,z,w,d,rows,col):
    """Upper storeys with exposed shafts, corbels and shutters."""
    for level in range(rows):
        yy=y+level*15
        b(x,yy,z,w,14,d,col)
        b(x-.45,yy+14,z-.45,w+.9,1,d+.9,grey)
        for i in range(3,w-8,12):
            b(x+i,yy+2,z+d,8,10,.45,tar)
            b(x+i+.6,yy+2.6,z+d+.46,6.8,8.72,.35,pick([dark,glass,pine]))
            b(x+i+3.7,yy+2.4,z+d+.85,.58,9,.4,grey)
            b(x+i-.8,yy+1.35,z+d,9.6,.79,1.6,block)
            if rng.random()<.32:
                for j in range(3):b(x+i,yy+4+j*2,z+d+1.25,8,.95,.35,pick([wood,soil]))
            elif rng.random()<.42:
                b(x+i-1,yy+1,z+d,10,1,4,grey)
                b(x+i-1,yy+2,z+d+3,10,3,.7,tar)
                b(x+i,yy+3.5,z+d+3.7,6,.66,.16,rust)
        for j in range(3,d-8,12):
            b(x+w,yy+2,z+j,.69,10,8,tar)
            b(x+w+.69,yy+2.6,z+j+.8,.32,8.9,6.4,glass)
            b(x+w+1,yy+8,z+j,.16,.7,8,block)
            if rng.random()<.38:
                b(x+w+1,yy+1,z+j,2.8,3.3,5,sand)
                for k in range(3):b(x+w+3.8,yy+1.2+k,z+j+.3,.2,.6,3.7,grey)


def roof(w,d,name,accent,no):
    b(-1.2,18,-1,w+2.4,1.9,d+2,tar)
    for z in range(0,d,4):
        b(-1,19.9,z,w+2,.28,3.94,pick([grey,"535855","515651","4c5250"]))
    for x in (-1,w-1):
        b(x,19,-1,2,3,d+2,block)
        b(x,22,-1,2,.46,d+2,sand)
    b(1,19,-1,w-2,3,2,accent)
    for i in range(53):
        b(rng.randint(2,w-4),20.2,rng.randint(1,d-3),pick([1,2,3]),.15,1,pick([tar,soil,grey,waste]))
    if name in ("barracks","workshop","garage"):
        # Stepped north-light monitors along the long axis.
        for i in range(5,d-19,19):
            for j in range(5):
                y=20.2+j*1.24
                c=pick([olive,"636853","596052"] if name=="barracks" else [zinc,block,"57595a"])
                b(5,y-1.3,i+3*j,w-10,1.8,3.3,c)
                b(5,y+.5,i+3*j,w-10,.39,.53,grey)
            b(5,20,i+15,w-10,5.68,1,glass)
            for x in range(5,w-5,8):b(x,20,i+15,.58,5.68,1.17,grey)
        if name=="workshop":
            for i in (12,22):flue(i,11,24 if i==12 else 19)
        else:
            for x in range(9,w-15,17):vent(x,20.4,d-14)
    elif name=="apartments":
        windows(0,20,0,w,d,2,"845846")
        tank(14,50,14)
        vent(w-31,50,15)
        for j in range(12,68,13):
            b(w-13,50,j,6,2,6,tar)
            b(w-12.5,52,j+.5,5,1,5,zinc)
        for x in (w-2,w-9):
            b(x,10,d+1,1,44,1,grey)
        for i in range(18):b(w-8,10+2.5*i,d+1,6,.68,.68,rust)
    elif name=="radio":
        for u in (7,21,35):vent(u,20.3,7)
        for u in (0,5):
            b(12,20.4,21+u,52,2,2,grey)
            b(61+u,20.4,22,2,2,23,sand)
        for u in (52,68):
            for v in (37,53):b(u,20,v,3,22,3,tar)
        for i in range(9):
            for u in (0,1):
                b(53+u*16,20+i*2.6,38+i*1.9,1,3.5,2.1,brick)
                b(53+i*1.9,20+i*2.6,38+u*16,2.1,3.5,1,brick)
        b(50,41,35,23,1.6,23,grey)
        mast(61,42,46)
        mast(12,20,36)
    elif name=="clinic":
        b(16,20.4,12,41,.62,41,cream_tile)
        for i in (14,26):b(16+i,21.1,19,4,.18,26,cream)
        for u,v,dx,dz in [(0,9,28,10),(9,0,10,28)]:
            b(23+u,21.35,19+v,dx,.62,dz,oxide)
        for z in (6,18,30,42):vent(w-23,20.42,z)
        b(w-28,20.3,8,2,1.7,40,zinc)
    elif name=="vault":
        for x in range(6,w-8,12):
            b(x,20.2,3,5,2,d-6,block)
            b(x,22.2,4,5,.36,d-8,sand)
        for z in (11,26,41):
            b(8,22.6,z,w-12,2,7,tar)
            for x in range(10,w-8,5):b(x,24.6,z+1,4,.32,5,steel)
        for x in (4,w-5):
            b(x,22,d-5,1,8,1,tar)
            b(x-.5,30,d-5.5,2,2,2,"df6236")
    else:
        tank(w-14,20,16)
        for x in (7,28,49):
            b(x,20.25,6,16,3,d-29,tar)
            for z in range(7,d-30,6):
                b(x+.5,23.25,z,15,.61,5.5,"486469")
                b(x+7,23.86,z,1,.3,5.5,zinc)
    level=50 if name=="apartments" else (22.7 if name=="vault" else 20.6)
    left=w//2-11 if name=="barracks" else 6
    b(left,level,d-19,22,.65,16,tar)
    roof_sign("0"+str(no),left+4,level+.65,d-16,2)

def facade(w,d,lo,hi,name,accent):
    if name=="market":
        for edge,width in [(2,lo-4),(hi+2,w-hi-4)]:
            for i in range(0,width-1,4):
                for j in range(4):
                    b(edge+i,15.5-j,d+1+j*2,min(4,width-i),1.3,2.15,teal if i%8 else sand)
            for i in (edge,edge+width-1):b(i,.35,d+7,1,12,1,grey)
    if name in ("workshop","garage","vault"):
        for x,width in ((3,lo-6),(hi+3,w-hi-6)):
            b(x,1,d+2,width,13,1,tar)
            for j in range(8):
                b(x+.6,1+j*1.58,d+3,width-1.2,1.4,.51,accent if j==5 else zinc)
            b(x+2,4,d+3.5,5,1.4,.35,sand)
    if name=="clinic":
        b(lo,13,d+4,16,16,2,tar)
        b(lo+1,14,d+6,14,14,.42,cream_tile)
        cross(lo+2,15,d+6.5,True)
    if name in ("radio","barracks","vault"):
        for z in range(9,d-9,21):
            b(w+.6,3,z,2,14,12,grey)
            for j in range(5):
                b(w+2.7,4+j*2.5,z+1,1,1.6,10,block if name=="vault" else accent)
    if name in ("barracks","apartments"):
        for x in (7,w-23):
            b(x,14,d+1,16,1,4,olive if name=="barracks" else rust)
            for j in range(4):
                b(x+j*4,2,d+2,3.5,9,.6,soil)
                for k in range(4):b(x+j*4+.8,3+k*2,d+2.6,2,.5,.12,wood)


def fittings(w,d,name):
    # Details hug the permanent walls. No free-standing furniture in the paths.
    if name=="clinic":
        b(24,2,4,w-32,12,1.6,cream_tile)
        b(24,6,5.6,w-32,2,.25,teal)
        cross(28,2,5.9,True)
        for i in range(46,w-9,8):
            b(i,4,6,6,8,.4,sand)
            b(i+.5,5,6.4,5,6,.28,chalk)
            b(i+4,7,6.68,1,.69,.12,tar)
    if name=="radio":
        for i in range(27,w-10,9):
            b(i,2,4,8,14,2,grey)
            for j in range(6):
                b(i+.5,3+j*2,6,7,1.6,.52,dark)
                b(i+1,3.5+j*2,6.55,pick([1,3,4]),.47,.31,pick([teal,glow,steel]))
    if name in ("barracks","vault","apartments"):
        for i in range(28,w-11,7):
            b(i,.36,4,6.8,15,2,olive if name!="apartments" else wood)
            b(i+1,6,6,1,2,.49,tar)
            for j in range(3):b(i+1,11+j,6.01,4,.6,.24,tar)
    if name in ("garage","workshop","market"):
        for i in range(25,w-12,13):
            b(i,.32,4,12,14,1.43,soil)
            for j in (3,7,11):
                b(i,j,5.5,12,.72,1.4,grey)
                for k in range(3):b(i+1+k*3,j+.72,5.6,2,pick([1.5,2.6,3]),1,pick([teal,red,brick,sand]))
    for edge in (8,w-10):
        b(edge,.31,11,.81,.15,d-20,block if name=="apartments" else sand)


def district(region):
    data=json.loads((root/"data/maps/content"/(region+".json")).read_text(encoding="utf8"))
    for i,r in enumerate(data["rooms"]):
        name=r["id"]
        x,z,w,d=r["rect"]
        dx,dz,dw,dh=r["door"]
        assert dz+dh==z+d and all(n%6==0 for n in (w,d,dx-x,dw))
        w,d,lo,hi=w//6,d//6,(dx-x)//6,(dx+dw-x)//6
        wall,accent=colors[name]
        interior(w,d,lo,hi,wall,accent,name)
        fittings(w,d,name)
        finish("Shell_"+name)
        walls(w,d,lo,hi,wall,accent,name)
        facade(w,d,lo,hi,name,accent)
        finish("Front_"+name)
        roof(w,d,name,accent,i+1)
        finish("Cover_"+name)


def skyline():
    # Background shells stand beyond the navigation region.
    for i in range(2):
        n=3+i*2
        windows(-28,0,-24,56,48,n,brick if i==0 else block)
        for j in range(4):
            b(-28+14*j,15*n,-24,14,6 if j%2 else 2,3,zinc)
        if i==0:tank(-13,n*15,10)
        else:mast(8,n*15,3)
        finish("Tenement"+str(i))
    b(-8,0,-1.6,16,8,3.2,block)
    b(-8,8,-1.8,16,.75,3.6,sand)
    b(-8,0,-2,2,11,4,grey)
    for i in (9,10.5):b(-6,i,-.38,14,.41,.58,tar)
    b(-5,4,1.6,4,2,.12,pick([iodine,rust]))
    finish("DepotWall")
    for i in (-1,1):
        for j in (-1,1):b(i*7-1,0,j*7-1,2,22,2,tar)
        b(-8,6,7*i-1,16,1,2,grey)
    b(-10,21,-10,20,2,20,tar)
    b(-8,23,-8,16,8,16,olive)
    b(-8.1,26,-8.1,16.2,3,16.2,glass)
    b(-10,31,-10,20,1,20,grey)
    for i in range(11):b(-6,2*i,7,4,.7,.5,steel)
    b(5,31,5,1,9,1,zinc)
    b(4.5,40,4.5,2,2,2,oxide)
    b(-4,19,6,8,2,3,glow)
    finish("SentryBox")
    for i in range(6):
        for j in range(3):b(-8+i*2.7+j*.57,.3,-1.5+j,1.4,.08,1,iodine)
    finish("Hatch")
    b(-8,.2,-1.65,16,4,3.3,soil)
    b(-8,4.2,-1.7,16,.75,3.4,steel)
    for i in range(5):b(-7+i*3,1,1.65,2.55,2.6,.27,grey)
    b(-7,5,-.6,4,.52,1.84,cream)
    b(3,5,-.6,3,1.3,2,teal)
    finish("Counter")
    for x in range(-8,8,4):
        b(x,0,-2,3.79,2.1,4,block)
        b(x,2.1,-1.45,3.79,2,3.3,rust)
        b(x,4.1,-1.2,3.79,.84,2.7,block)
    finish("Divider")


district("armory")
district("city")
skyline()
export("relay_districts","districts")
