"""Interchangeable parts for the compound and expedition actors, feet at the local origin."""
from pathlib import Path
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from voxel_mesh import box, finish, export, ink, coal, steel, tin, cream, teal, pine, ice, glow

boot, hide, canvas, ash, moss = "252727", "634831", "988366", "a7a790", "60654c"
blood, scar, cold, skin, hair = "6b3927", "bc5c3e", "627c7b", "948678", "342e2d"

# A patched blue-green work coat, an old medical pack, a wool hat.
box(-1.55,3.61,-1,3.1,5.32,2.13,pine)
box(-1.54,5.2,-1.14,3.08,3.74,2.35,teal)
box(-1.4,8.8,-1,2.8,.67,2.41,"788380")
box(-1.6,5.01,-1.12,3.2,.57,2.35,hide)
box(-1.29,5.43,-2.09,2.58,2.97,.95,canvas)
box(-1.4,7.79,-2.34,2.8,.66,1.16,cream)
box(-.91,6.32,-2.25,1.82,.41,.3,pine)
box(-.21,5.79,-2.31,.42,1.53,.31,pine)
for x in [-1.26,.86]:
    box(x,5.48,1.2,.4,3.47,.28,hide)
    box(x,6.69,1.49,.4,.47,.11,cream)
finish("WardenBody")
box(-1.03,0,-.92,2.06,2.17,2.02,"92745c")
box(-1.12,.31,-1.14,2.26,1.51,1.06,hair)
box(-1.03,.03,.72,2.06,.7,.56,"57463a")
box(-.26,.54,.97,.5,.51,.38,"b08c72")
box(-1.22,1.17,-1.25,2.44,1,2.54,pine)
box(-1.02,1.94,-1.05,2.04,.43,2.1,teal)
box(-1.3,1.09,-1.33,2.6,.5,2.87,"597673")
finish("WardenHood")
box(-.59,-2.2,-.52,1.18,2.43,1.16,teal)
box(-.63,-1.19,-.56,1.26,.49,1.28,cream)
box(-.53,-3.22,-.33,1.06,1.3,1.14,pine)
box(-.5,-3.91,-.11,1,.81,1.15,boot)
finish("WardenArm")

# Asymmetric silhouettes: exposed ribs of torn cloth, runner's rags,
# roadside armour, spore sacs, and a crown of shattered concrete.
for role,coat,trim in [
    ("Drifter",moss,"777658"), ("Runner",blood,"a3563d"),
    ("Bulwark","434e51","6b7a7c"), ("Spore","614d54","8a5050"),
    ("Hulk","63413b","775450")
]:
    for side in [-1,1]:
        box(side*.64-.64,3.71 if side<0 else 4.12,-.91,1.28,1.34,1.94,coat)
        box(side*1.24-.26,5.64,.85,.52,2.8,1.01,trim)
    box(-1.36,4.72,-.97,2.73,2.64,2.07,coat)
    box(-1.56,6.75,-.69,3.12,2.06,2.23,coat)
    box(-1.51,8.09,-.23,3.1,1.16,2.,trim)
    box(-1,8.32,1,2,1.1,1.,skin)
    box(-.71,6.8,1.32,1.19,1.09,.32,blood)
    if role=="Bulwark":
        box(-1.86,5.62,-1.3,3.72,3.52,3.21,coal)
        for h in [5.93,6.86,7.79]:
            box(-1.59,h,1.82,3.18,.74,.43,trim)
        for x in [-2.47,1.2]:
            box(x,7.66,-1.05,1.27,1.92,2.98,steel)
            box(x,8.86,-1.14,1.27,.29,3.16,"ab6336")
    elif role in ("Spore","Hulk"):
        for i,(x,y,z,s) in enumerate([(-2,7,-1.91,1.6),(-1.8,8,-1.22,2),(-.81,6,-2.5,2.17),(.35,8,-1.81,1.63),(1.1,7,-1.43,1.34)]):
            box(x,y,z,s,s,s,trim if i%2 else coat)
            if role=="Spore":
                box(x+.17,y+s,z+.12,s*.64,.34,s*.7,"cd8964")
            else:
                box(x+.3,y+.37,z+.14,s*.58,2.16+i*.38,s*.68,"847970")
    elif role=="Runner":
        for i in range(4):
            box(-1.13,8.1-i*.84,-1.01-i*.1,2.27,.33,.41,cream)
        box(-1.28,7.02,-2.61,.57,2.05,1.77,trim)
    else:
        box(-1.28,6.21,-1.15,1.2,2.49,.31,"565f4d")
        box(-.85,4.22,1,.68,1.16,.26,trim)
    finish(role+"Body")
    box(-1.02,-.32,-.77,2.04,2.12,2.22,skin)
    box(-1.03,.32,-.9,2.06,1.52,1.23,hair)
    box(-1.01,.59,1.35,2.02,.46,.25,boot)
    box(-.83,-.34,1.18,1.54,.57,.47,blood)
    box(-.84,-.47,1.55,1.23,.26,.18,scar)
    box(-.84,.64,1.58,.46,.23,.11,glow)
    if role=="Bulwark":
        box(-1.32,.8,-.96,2.64,1.23,2.62,steel)
        box(-1.47,.78,-1.05,2.94,.3,3.11,coal)
        box(-.82,1.88,-.78,1.64,.35,2.06,trim)
    else:
        box(-.84,1.6,-.81,1.68,.44,1.8,hair)
        box(.17,1.14,.74,.91,.75,.62,coat)
    finish(role+"Hood")
    box(-.57,-2.08,-.64,1.14,2.27,1.23,coat)
    box(-.62,-1.13,-.66,1.24,1.18,1.4,trim)
    box(-.41,-3.82,-.39,.82,2.01,1.07,skin)
    box(-.44,-4.65,-.34,.89,1.15,1.27,blood)
    box(-.4,-5.04,.26,.81,.55,.64,scar)
    finish(role+"Arm")
    box(-.63,-2.72,-.68,1.26,2.85,1.32,coat)
    box(-.59,-4.56,-.54,1.18,2.34,1.13,coal)
    box(-.65,-4.97,-.52,1.31,.79,1.97,boot)
    box(-.56,-2.79,.41,1.12,.81,.33,hide)
    finish(role+"Leg")

# Stylised inventory silhouettes; only the ordinary game simulation handles attacks.
for i,(length,accent) in enumerate([(4.47,ice),(3.61,"bf7640"),(5.57,cream)]):
    box(-.63,-.55,-1.,1.26,1.17,length*.69,coal)
    box(-.44,.53,-.8,.88,.33,length*.53,steel)
    box(-.64,-.28,.12,1.28,.36,length*.49,accent)
    box(-.4,-.32,length*.56-1,.8,.77,length*.45+.5,ink)
    box(-.53,-.39,length-.82,1.06,.89,.53,cold)
    if i==1:box(-.55,-.91,.65,1.1,.51,2.19,hide)
    if i==2:box(-.28,.81,-.55,.56,.55,1.84,coal)
    finish("Carry"+str(i))
for i,accent in enumerate([tin,ice,"d8a058"]):
    box(-.28,-.28,-1.2,.56,.56,1.78,hide)
    box(-.38,-.63,.41,.76,1.26,.38,boot)
    box(-.18,-.14,.64,.36,.66,2.03+i*.71,steel)
    box(-.19,-.32,.66,.38,.23,2.28+i*.71,accent)
    finish("Carry"+str(i+3))
box(-.49,-.91,-.53,.98,1.82,1.06,coal)
box(-.52,.11,-.56,1.04,.59,1.12,ice)
box(-.41,.8,-.41,.82,.27,.82,cream)
finish("PowerCell")
box(-.29,-.3,-.37,.58,.6,.74,teal)
box(-.23,-.2,.31,.46,.4,.24,glow)
finish("Sensor")
export("relay_people","people")
