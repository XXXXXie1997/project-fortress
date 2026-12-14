"""Modular relief blocks for the relay district. Blender -b -P tools/art/relay_blocks.py"""
from pathlib import Path
import math
from random import Random
import bpy

root = Path(__file__).resolve().parents[2]
src = root / "assets/source/relay"
out = root / "assets/runtime/relay"
for folder in (src, out):
    folder.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
rng = Random(5707)
pick = rng.choice
v, f, colors = [], [], []
paint = bpy.data.materials.new("BlockPigment")
paint.use_nodes = True
nodes = paint.node_tree.nodes
pigment = nodes.new("ShaderNodeVertexColor")
pigment.layer_name = "pigment"
paint.node_tree.links.new(pigment.outputs[0], nodes.get("Principled BSDF").inputs[0])
nodes.get("Principled BSDF").inputs["Roughness"].default_value = .88
ink, coal, steel, tin, cream = "192634", "29363f", "546776", "717575", "b6a889"
ochre, yellow, orange, red = "ae5932", "b0864a", "ac562e", "792f21"
teal, pine, ice, glow = "34504b", "203a3d", "74cbbd", "edb56a"


def box(x,y,z,w,h,d,c):
    """Coordinates in eighths of one logical cell. Origin is the bottom, near-left corner."""
    i = len(v)
    rgb = tuple(int(c[k:k+2],16)/255 for k in (0,2,4)) + (1.,)
    colors.extend([rgb]*8)
    for u,t,s in ((0,0,0),(1,0,0),(1,1,0),(0,1,0),(0,0,1),(1,0,1),(1,1,1),(0,1,1)):
        v.append(((x+w*u)/8, -(z+d*s)/8, (y+h*t)/8))
    for face in ((0,1,2,3),(5,4,7,6),(0,3,7,4),(1,5,6,2),(3,2,6,7),(4,5,1,0)):
        f.append(tuple(i+a for a in face))


def finish(name):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(v,[],f)
    mesh.update()
    mesh.materials.append(paint)
    attr=mesh.color_attributes.new(name="pigment",type='BYTE_COLOR',domain='POINT')
    mesh.color_attributes.active_color=attr
    attr.data.foreach_set("color_srgb",[u for color in colors for u in color])
    uv=mesh.uv_layers.new(name="UVMap")
    for poly in mesh.polygons:
        for idx,pt in zip(poly.loop_indices,((0,0),(1,0),(1,1),(0,1))):
            uv.data[idx].uv=pt
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    print("PART",name,len(f))
    v.clear()
    f.clear()
    colors.clear()


def export():
    # The blend is a contact sheet. Runtime meshes are instantiated at their own origin.
    for i,obj in enumerate(bpy.context.scene.objects):
        obj.location=(i%5*10,i//5*10,0)
    bpy.ops.wm.save_as_mainfile(filepath=str(src/"relay.blend"))
    for obj in bpy.context.scene.objects:
        obj.location=(0,0,0)
    bpy.ops.export_scene.gltf(filepath=str(out/"blocks.glb"),export_format='GLB',
        export_yup=True,export_vertex_color='ACTIVE',export_materials='EXPORT',
        export_animations=False,export_cameras=False,export_lights=False)


def crate():
    box(-4,0,-4,8,6,8,"775032")
    for k in range(4):
        box(-3.8+k*1.9,6,-4,1.78,.4,8,pick(["906c44","9e7444","8c643b"]))
    for k in range(3):
        box(-4,k*1.75+.6,3.96,8,1.55,.18,"886639")
        box(4,k*1.75+.6,-4,.17,1.55,8,"966138")
    for i in [-3,2]:
        box(i,-.03,-4.18,1,6.7,8.5,coal)
    box(-1.3,3,4.19,2.6,2,.4,ink)
    box(-.8,3.6,4.61,1.6,.55,.2,ice)
    finish("Cache")


crate()

def cluster(x,y,z,r,tones,unit=2):
    # Scalloped square silhouettes with denser, darker lower branches.
    for i in range(-r,r+1):
        for j in range(-r,r+1):
            q=i*i+j*j
            if q>r*r+rng.uniform(-r,r+1):continue
            h=math.floor((r*r-q)**.5) if q<r*r else 0
            top=rng.choice([0,0,0,1])+h
            bottom=rng.choice([0,-1])-h//2
            shade=min(len(tones)-1,max(0,h+rng.choice([-1,0,0,1])))
            box(x+i*unit,y+bottom*unit,z+j*unit,unit,(top+1-bottom)*unit,unit,tones[shade])


for name,pal in [
    ("Birch",["443d34","625241","816740","997749","aa8b5b"]),
    ("Maple",["3a3434","533633","704139","874b34","a26641"]),
    ("Oak",["283b37","3b4941","536049","6c7253","85794c"])
]:
    bark="483439"
    box(-1.5,0,-1.5,3,20,3,bark)
    for x,z in [(0,-2),(1,1),(-2,0)]:
        box(x,0,z,2,3,2,"543e37")
    for x,z,y in [(-6,0,10),(1,4,13),(6,0,12),(-2,-4,14)]:
        box(min(x,0),y,min(z,0),abs(x)+1.5,2,abs(z)+1.5,bark)
        box(x,y,z,1.5,6,1.5,bark)
        cluster(x-1,y+5,z-1,3,pal,1.7)
    cluster(-2,22,-2,4,pal,1.9)
    finish(name)

for i,pal in enumerate([["19282c","273937","354942","44554a","5b6754"],
                        ["1b252c","27343a","334046","3e524f","55675a"]]):
    box(-1.35,0,-1.35,2.7,26,2.7,"4a3931")
    for k in range(5):
        r=5-k
        for x in range(-r,r+1):
            for z in range(-r,r+1):
                radius=math.hypot(x,z)
                if radius>r+rng.uniform(-.65,.7):continue
                h=r-round(radius)
                top=9+k*5+h*1.6+rng.choice([0,1,1,2])
                shade=min(4,max(0,round(k*.55+h*.64+rng.choice([0,0,1]))))
                box(x*1.7-.85,top-4,z*1.7-.85,1.7,5,1.7,pal[shade])
    box(-.83,30,-.83,1.65,5,1.65,pal[4])
    finish(["Fir","Spruce"][i])

for name,palette in [("Bush",["2b3432","404737","5d5e3d","757249"]),
                     ("Dry",["4b3a2b","5e422f","795539","967046"])]:
    cluster(-.65,1,-.65,3,palette,1.25)
    finish(name)
for i in range(3):
    for _ in range(9):
        box(rng.random()*4-2,0,rng.random()*3-1.5,.43,rng.uniform(.5,2.6),.44,
            pick([["605c42","756b45","494c31"],["856340","ac8b5c","866748"],
                  ["774329","89512e","9d7845"]][i]))
    finish(["Grass","Straw","Flowers"][i])

for name,pal in [("Moss",["4e5046","625e48","696245","545343","625e4c"]),
                 ("Mud",["5f564b","716553","625647","70624e","685845"]),
                 ("Grassland",["404539","42473d","474d45","49524c","474c45"]),
                 ("Road",["3f4447","393e44","3e464a","394248","3f4345"]),
                 ("Paving",["68675f","5e6361","696d67","6d6f67","60635e"])]:
    for x in range(0,16,4):
        for z in range(0,16,4):
            box(x,-1,z,4,1 if name in ["Road","Paving"] else rng.uniform(.82,1.08),4,pick(pal))
    for _ in range(22):
        x,z=rng.randrange(16),rng.randrange(16)
        box(x,.015,z,pick([.5,1.,1.5]),.08,.47,pick(pal))
    finish(name)

for name,color in [("Curb","878a7e"),("Edge","928e74"),("Dash","917244")]:
    if name=="Curb":
        for t in range(4):
            box(t*4,0,0,3.95,rng.uniform(.47,.76),1.8,pick([color,"797e7b","acaa90"]))
    elif name=="Dash":
        box(0,.12,0,10,.06,.62,color)
        box(0,.12,1.25,10,.06,.62,color)
    else:
        box(0,.11,0,16,.06,.53,color)
    finish(name)

# The front faces +Z. Back wall, front wall and roof can be hidden separately.
box(-24,-.15,-16,48,.5,32,"706456")
for i in range(16):
    box(-24,.35,-16+2*i,48,.15,1.92,pick(["88644c","8b6952","765548"]))
box(-24,0,-16,48,18,1.5,"b1a389")
box(-24,0,-16,1.5,32/2,32,"897e67")
box(-22,1,-14,44,5,4,pine)
for x in [-21,-13,-5,3,11]:
    box(x,6,-14,7.5,6,1.6,teal)
    box(x+.6,7,-12.35,5.8,4,.2,"172f42")
    box(x+1,9,-12.1,3,.25,.2,ice)
# An operations desk, folded charts, battery rack and floor mats survive the cutaway.
box(-18,.66,-5,13,3.3,5,"684633")
box(-18,3.93,-5,13.1,.46,5.1,"cf8e48")
box(-16,4.41,-4.6,4.8,.15,3.1,"f5d993")
box(-14,4.61,-3,.6,.12,1.1,red)
box(-10,4.4,-4,4,3,1,coal)
box(-9.7,4.85,-2.94,3.48,2.25,.22,ice)
box(-10,4.47,-2,3,.15,.9,"5a636c")
box(-12,.75,1,4,2,4,teal)
box(-12,2,5,4,3,.5,pine)
box(-4,.61,9,14,.15,4,"64474a")
for i in range(3):box(-3+i*4,.78,9,2,.08,4,"bd7641")
for x in [13,16,19]:
    box(x,.6,-8,2.5,6,3,"33616a")
    box(x,6,-8,2.5,.66,3,tin)
    box(x+.5,4.3,-4.95,1.5,.6,.17,ice)
for z in [-9,-3,3,9]:
    box(-22.2,5,z,1,7,5,coal)
    box(-21.1,5.4,z+.4,.12,6,4,teal)
    box(-20.9,9,z+1,.15,.6,2.5,ice)
for i in [-21,-5,11]:
    box(i,13,-14.3,11,1,1,coal)
    box(i+.5,13,-13.25,10,.66,.3,glow)
box(1,1,-11,6,4,3,red)
finish("StationCore")
for x,w in [(-24,13),(1,23)]:
    box(x,0,14.5,w,17,1.5,"978a72")
    box(x,0,16,w,4,.3,"404e47")
    for y in [4,5]:
        box(x,y,16,w,.75,.5,teal if y==4 else "656c5c")
box(-11,13,14.5,12,4,1.5,coal)
box(22.5,0,-16,1.5,17,32,"847f73")
box(24,0,-16,.4,5,32,pine)
for z in range(-16,16,4):
    box(24.5,0,z,.55,17,.48,steel)
box(24.6,5,-16,.6,.8,32,teal)
for x in [-24,-12,1,22]:
    box(x,0,16,2,18,1.3,coal)
    box(x+.48,0,17.3,.45,18,.2,steel)
for x in [-20,5,13]:
    box(x,6,16,7,7,1.1,ink)
    box(x-.3,5.8,16.5,7.6,.7,1.2,tin)
    for i in [0,1]:
        box(x+.45+3.25*i,6.7,17.15,2.8,5.8,.25,ice if i==0 else glow)
        box(x+.45+3.25*i,10,17.5,2.8,.4,.24,coal)
        box(x+.45+3.25*i,8,17.5,.5,2,.24,cream)
for z in [-12,-4,4]:
    box(25,7,z,.7,6,7,ink)
    box(25.75,7.6,z+.55,.14,4.8,5.8,"28373f")
    for k in range(4):box(26,8+k,z,.45,.42,7,steel)
for x in [-10,1]:
    box(x,0,17,1,13,1,yellow)
    for y in range(0,12,3):box(x,y,18,1,1,.3,ink)
box(-11,13,16,14,1,3,ink)
box(-9,13,19,10,.8,.4,glow)
box(-11,.06,16,14,.3,4,tin)
box(-11,.1,19,14,.4,.8,yellow)
box(-13,6,17.5,2.5,4,.7,ink)
box(-12.75,7.4,18.3,2,2,.3,ice)
# Boarded windows, streaked concrete, stripped paint, and a hand-set amber lamp.
wear=Random(4872)
for _ in range(76):
    x=wear.randrange(-23,22)
    y=wear.randrange(0,15)
    if -13<x<3 or -20<x<-13 or (x>4 and y>5):continue
    box(x,y,16.56,wear.uniform(.25,1.5),wear.uniform(.4,1.7),.11,
        wear.choice(["54554c","71513d","614738","817762","77654f"]))
for x in [-20,13]:
    box(x,6.62,17.6,6.92,5.6,.26,"263336")
    for h in [7,8.25,10.6]:
        box(x+wear.uniform(-.6,.1),h,18,wear.uniform(6.6,8),.92,.36,wear.choice(["624330","775136","856142"]))
    for k in range(6):
        box(x+k,11-k*.59,18.52,1.11,.87,.34,"5c3e2c")
for x in [-21,4,20]:
    for k in range(3):
        box(x+k*.36,14.42-k,16.78,.34,k+1.55,.24,"6b4938")
box(-16,11.4,17.27,1,3,1.22,coal)
box(-16.2,11,18,1.4,1.6,1,glow)
finish("StationFront")
box(-26,16,-18,52,2,36,ink)
box(-26,18,-18,52,1,36,orange)
box(-26,19,-18,52,1.7,36,"49352f")
for i in range(26):
    x=-26+i*2
    box(x,20.7,-18,1.8,pick([.45,.45,.61]),36,pick(["593b31","6d4335","674239","71473b"]))
for z in [-18,17]:
    box(-26,20.8,z,52,1.2,1,"9c5935")
box(-13,15,17,18,7,2,ink)
box(-12,15.5,19,16,6,.3,pine)
for u,bits in enumerate(["11110111","10110001","10110010","10110100","11110100"]):
    for j,b in enumerate(bits):
        if b=="1":box(-8+j,20-u,19.4,.95,.92,.35,glow)
# Solar cells, vent and roof signal light
for x in [-18,-4]:
    box(x,21.7,-9,12,1,16,ink)
    for i in range(3):
        for j in range(4):
            box(x+.25+3.9*i,22.75,-8.75+j*3.9,3.65,.22,3.55,pick(["233b44","324850","283f4f"]))
            box(x+.25+3.9*i,23,-7.12+j*3.9,3.65,.08,.14,"5a747a")
box(12,21,-11,9,4,10,steel)
box(11.7,25,-11.3,9.6,.6,10.6,tin)
for i in range(5):box(13,25.7,-10+i*1.75,7,.4,1,coal)
box(-22,21,9,1,13,1,steel)
for y in [27,31]:box(-25,y,9,7,.52,.65,tin)
box(-22.5,34,8.5,2,1.5,2,red)
# Broken cells, loose cables and patches of roof corrosion.
for i in range(10):
    box(-16+i*.66,23.28,-8+i*.83,.86,.24,1.2,"151f25")
for i in range(7):box(-14+i,23.29,-6+i*.37,1.18,.22,.34,"708582")
for i in range(55):
    x=wear.randrange(-25,24)
    z=wear.randrange(-17,16)
    if z<9 and -21<x<10:continue
    box(x,21.38,z,wear.uniform(.6,2.35),.13,wear.uniform(.3,2.17),wear.choice(["4e382b","392f2a","815037","4e4c41"]))
for x in range(-24,24,3):
    if x%4!=0:box(x,20.89,12,1,.85,4.8,"5b4034")
for i in range(5):box(12+i*1.5,22,7-i,1.45,.62,8,"434546")
box(19,21,10,2,10,2,"393638")
box(18.8,30,9.8,2.4,1,2.4,"6e4e3d")
finish("StationRoof")

# Weathered utility van
box(-10,1,-5,20,2,10,ink)
box(-11,3,-5,22,3,10,"643c2f")
box(-10,5,-5,16,6,10,"83785b")
box(-9,11,-4.8,14,1,9.6,cream)
box(-11,5,-5.25,22,1,10.5,"95502f")
for z in [-5.1,5.1]:
    for x in [-7,6]:
        box(x-1.5,0,z-.8,3,4,1.6,ink)
        box(x-2,.75,z-.8,4,2.5,1.6,ink)
        box(x-.8,1.2,z-1,.0+1.6,1.6,2,steel)
    for x in [-9,-4,1]:
        box(x,7,z-.24,4,3,.5,coal)
        box(x+.35,8,z-.29,3,.65,.59,"537483")
box(6,6,-4.4,.28,4.6,8.8,ink)
box(6.3,8,-3.6,.25,2,6,"446878")
box(11,2,-5,1,1,10,steel)
for z in [-4,2]:box(11,4,z,.35,1.3,2,glow)
box(11.1,3,-1.8,.4,1.7,3.6,ink)
box(10,4.3,-4.8,1.2,2,9.7,"815639")
box(-7,12,-3,7,1.7,6,"616860")
for x in [-6,-2]:box(x,12,-3.1,.6,2,6.2,coal)
for k in range(5):
    box(6.6,6.7+k*.73,-3.5+k*.88,.23,.81,.93,"151e21")
for i in range(36):
    x=wear.randrange(-10,10)
    box(x,wear.randrange(3,6),5.34,wear.uniform(.55,1.56),wear.uniform(.33,1.42),.16,wear.choice(["423731","80503a","50372c","716b55"]))
for x in [-9,-4]:
    box(x,7,5.55,3.48,2.64,.1,"17252c")
box(8,6,-3,3.9,.3,4,"603729")
box(7,6,1,2.9,.45,2,"48332c")
box(11.57,4,-4,.19,1.41,2.14,"383637")
finish("Van")

box(-.75,0,-.75,1.5,29,1.5,"684739")
box(-1,0,-1,2,7,2,steel)
for k in range(3):box(-1.05,k*2.15,-1.05,2.1,.9,2.1,yellow)
for y in [23,26]:
    box(-.5,y,-5,1,1,10,coal)
    for z in [-4.5,3.5]:box(-.5,y+1,z,1,1,1,tin)
box(.8,13,-1,2,5,4,coal)
box(-.5,20,.3,1,1,8,tin)
box(-1,19,6,2,1.2,4,ink)
box(-.8,18.7,6.5,1.6,.45,3.25,glow)
finish("Pole")
for x in range(-8,8,4):
    box(x,0,-1,3.78,8+pick([0,0,1]),2,pick(["6b5950","635653","755f52"]))
for y in [2,6]:
    box(-8,y,1,16,1,.5,"775340")
box(-8,0,-1.5,2,10,3,coal)
finish("Fence")
box(-8,0,-1.7,16,2,3.4,"73736c")
box(-7.7,2,-1,15.4,3.5,2,"928c76")
for x in range(-7,7,4):
    for i in range(3):box(x+i*.45,2+i,1,1.65,1,.1,orange)
finish("Barrier")
for x in [-4,3]:
    box(x,0,0,1,12,1,steel)
box(-6,7,-.2,12,7,1,cream)
box(-5.6,7.4,.85,11.2,6.2,.15,teal)
for i in range(3):
    box(i,10+i,1,1,1,.3,cream)
    box(i,10-i,1,1,1,.3,cream)
box(-3,10,1,7,1,.3,cream)
box(1,8.8,1.36,3,2,.51,"513e31")
box(2,11,1.31,2,.93,.5,"754932")
finish("Sign")

# Broken pine snags and roadside wreckage.
for i in range(3):
    box(-1+i*.38,7*i,-1,2.1-i*.44,7.5,2-i*.41,"41372e")
for i in range(5):
    for j in range(4):
        box((-1 if i%2 else 1)*j*1.18,7+i*2+j,(-1 if i>2 else 1)*j*.64,1.25,1.19,1.12,"423831")
finish("Snag")
for i in range(15):
    color=wear.choice(["363633","49473e","675748","706753","3b3c37","856346"])
    w=wear.uniform(.46,2.24)
    box(wear.uniform(-3.5,3.5),.07,wear.uniform(-2.8,2.8),w,w*.43,w*.79,color)
finish("Rubble")
for i in range(22):
    box(wear.uniform(-3.8,3.5),.18,wear.uniform(-2.2,2.2),wear.uniform(.36,1.5),.06,wear.uniform(.5,1.6),wear.choice(["282d2b","4e4a3b","745836","634828","454436"]))
finish("Leaves")
for k in range(12):
    x=wear.uniform(-4,4)
    z=wear.uniform(-3,3)
    box(x,.176+k*.002,z,wear.uniform(1.8,5),.04,wear.uniform(.8,3.4),wear.choice(["3f4c51","435354","28383b","36474c"]))
finish("Puddle")
for i in range(18):
    box(-8+i*.93,.172,i*.19+wear.uniform(-.37,.37),1.2,.063,.34,"232527")
    if i in [3,10]:
        for k in range(4):box(-8+i*.93+k*.63,.172,i*.19-k*.79,.83,.05,1.3,"232527")
finish("Crack")



# Field coat, weather hood, canvas pack. Limb origins at the shoulder and hip.
fabric="575c50"
olive="444c43"
seam="353d39"
leather="583f34"
rubber="22272a"
clay="934932"
strap="90734b"
cloth="956837"
brass="cf9a49"
box(-.65,-2.3,-.64,1.3,2.4,1.33,"3e4441")
box(-.68,-2.63,-.58,1.34,.67,1.34,"2d3435")
box(-.61,-4.39,-.58,1.22,1.84,1.33,"39403c")
box(-.7,-2.71,.54,1.4,.85,.36,"555747")
box(-.64,-4.77,-.56,1.28,1.1,1.41,leather)
box(-.73,-5,-.72,1.46,.64,2.02,rubber)
box(-.66,-4.65,.49,1.31,.43,.76,"3b302b")
for h in [-3.95,-4.27]:box(-.55,h,.79,1.11,.14,.12,"8a7557")
finish("HikerLeg")
box(-.58,-1.88,-.63,1.16,2.02,1.28,fabric)
box(-.64,-.75,-.76,1.28,.95,1.48,"777567")
box(-.57,-1.1,-.63,1.14,.35,1.38,"c49146")
box(-.51,-2.92,-.42,1.03,1.14,1.18,olive)
box(-.5,-3.58,-.19,1,1.06,1.16,leather)
box(-.5,-3.27,-.22,1.02,.31,1.17,seam)
box(-.51,-3.97,-.03,1.02,.85,1.13,rubber)
finish("HikerArm")
box(-1.52,3.53,-.96,3.04,1.43,1.98,"414940")
box(-1.54,4.93,-1,3.08,4.09,2.06,fabric)
box(-1.67,7.55,-1.04,3.34,1.47,2.16,"6b6c59")
box(-.11,4.56,1.06,.22,4.25,.12,seam)
box(-1.59,5.05,-1.13,3.18,.56,2.33,leather)
box(-.44,5.1,1.18,.89,.46,.21,strap)
for x in [-1.27,.8]:
    box(x,5.62,1.12,.48,3.5,.22,leather)
    box(x,7.07,1.35,.5,.51,.13,"a58a63")
for x in [-1.58,.52]:
    box(x,4.44,1,1.04,1.18,.57,leather)
    box(x-.06,5.24,1.36,1.16,.5,.28,"836849")
box(-1.47,5.48,-2.25,2.94,3.16,1.38,"62553f")
box(-1.6,7.9,-2.42,3.2,.84,1.73,"867653")
box(-1.17,5.79,-2.59,2.33,1.4,.49,"514934")
for x in [-1.19,.81]:
    box(x,5.72,-2.61,.37,2.98,.23,seam)
    box(x,6.51,-2.84,.4,.31,.25,brass)
box(-1.81,8.71,-2.24,3.62,.74,.87,"4e594e")
box(-1.38,8.57,-1.2,2.76,.72,2.55,clay)
box(-1.23,8.33,.53,2.34,.51,.99,"783d2f")
box(-1.49,7.59,1.28,.72,1.23,.37,clay)
finish("HikerBody")
# Hood has a deep visor shadow and a narrow eye slit. No cartoon facial features.
box(-1.32,.0,-1.31,2.64,2.16,2.47,"73512d")
box(-1.29,.87,-1.32,2.58,1.54,2.47,cloth)
box(-1.07,2.24,-1.14,2.14,.45,2.04,"b2854d")
box(-.76,2.64,-.93,1.52,.15,1.63,"c09b66")
box(-1.2,1.87,.91,2.41,.39,.72,"c7914e")
box(-1.08,.15,1.03,2.16,1.74,.24,"292c2b")
box(-1.15,1.06,1.18,2.3,.75,.27,"151d24")
for x in [-.96,.11]:
    box(x,1.24,1.48,.84,.39,.12,"3e6267")
    box(x+.11,1.48,1.61,.59,.12,.07,"95c9c0")
box(-.63,.37,1.21,1.26,.68,.53,"363e42")
box(-.47,.44,1.76,.93,.53,.21,"202a32")
for x in [-.91,.6]:box(x,.59,1.3,.34,.49,.5,"726855")
for x in [-1.36,1.12]:
    box(x,.34,.0,.24,1.16,.87,leather)
    box(x,.53,.2,.26,.61,.62,strap)
box(-1.21,-.05,-1.27,2.42,.43,2.59,clay)
finish("HikerHood")
export()
