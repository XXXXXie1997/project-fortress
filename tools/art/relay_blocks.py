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
ink, coal, steel, tin, cream = "192634", "29363f", "546776", "859397", "f0dfb6"
ochre, yellow, orange, red = "ae5932", "ffbb43", "ec7234", "ae3930"
teal, pine, ice, glow = "287b80", "16515e", "72f4ec", "fff1a0"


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
        box(-3.8+k*1.9,6,-4,1.78,.4,8,pick(["be8447","d59955","c28b4f"]))
    for k in range(3):
        box(-4,k*1.75+.6,3.96,8,1.55,.18,"bb844b")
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
    ("Birch",["67502b","a55b25","df8225","f5af2e","ffd556"]),
    ("Maple",["683537","9c3e26","ca552e","ed7730","ffa442"]),
    ("Oak",["204545","315b48","548252","81a351","b2bf58"])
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

for i,pal in enumerate([["123b40","1a524d","2a6860","408468","709b6c"],
                        ["183442","21505a","366673","498484","74a79a"]]):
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

for name,palette in [("Bush",["254b40","486840","719147","8ea750"]),
                     ("Dry",["75532c","9a662d","cb893c","eab652"])]:
    cluster(-.65,1,-.65,3,palette,1.25)
    finish(name)
for i in range(3):
    for _ in range(9):
        box(rng.random()*4-2,0,rng.random()*3-1.5,.43,rng.uniform(.5,2.6),.44,
            pick([["708245","93954d","536d41"],["c28b42","d7b552","a87542"],
                  ["d96339","f79a43","ffcb56"]][i]))
    finish(["Grass","Straw","Flowers"][i])

for name,pal in [("Moss",["556748","65784d","73824f","5b704b","64734d"]),
                 ("Mud",["937353","957b5e","806c52","866f53","927859"]),
                 ("Grassland",["396364","426d65","4e7567","537c69","456963"]),
                 ("Road",["49505a","434a56","474e58","464e56","454b53"]),
                 ("Paving",["858783","798383","838981","888a81","818884"])]:
    for x in range(0,16,4):
        for z in range(0,16,4):
            box(x,-1,z,4,1 if name in ["Road","Paving"] else rng.uniform(.82,1.08),4,pick(pal))
    for _ in range(22):
        x,z=rng.randrange(16),rng.randrange(16)
        box(x,.015,z,pick([.5,1.,1.5]),.08,.47,pick(pal))
    finish(name)

for name,color in [("Curb","878a7e"),("Edge","dad0a9"),("Dash","e9b758")]:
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
    box(x,0,14.5,w,17,1.5,"d1b996")
    box(x,0,16,w,4,.3,"36777a")
    for y in [4,5]:
        box(x,y,16,w,.75,.5,teal if y==4 else "8bc0af")
box(-11,13,14.5,12,4,1.5,coal)
box(22.5,0,-16,1.5,17,32,"b3a58b")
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
    box(25.75,7.6,z+.55,.14,4.8,5.8,"416873")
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
finish("StationFront")
box(-26,16,-18,52,2,36,ink)
box(-26,18,-18,52,1,36,orange)
box(-26,19,-18,52,1.7,36,"a34032")
for i in range(26):
    x=-26+i*2
    box(x,20.7,-18,1.8,pick([.45,.45,.61]),36,pick(["ce5231","ce5734","bf4530","df6739"]))
for z in [-18,17]:
    box(-26,20.8,z,52,1.2,1,"ed854b")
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
            box(x+.25+3.9*i,22.75,-8.75+j*3.9,3.65,.22,3.55,pick(["2d5875","355680","355f83"]))
            box(x+.25+3.9*i,23,-7.12+j*3.9,3.65,.08,.14,"7592ab")
box(12,21,-11,9,4,10,steel)
box(11.7,25,-11.3,9.6,.6,10.6,tin)
for i in range(5):box(13,25.7,-10+i*1.75,7,.4,1,coal)
box(-22,21,9,1,13,1,steel)
for y in [27,31]:box(-25,y,9,7,.52,.65,tin)
box(-22.5,34,8.5,2,1.5,2,red)
finish("StationRoof")

# Weathered utility van
box(-10,1,-5,20,2,10,ink)
box(-11,3,-5,22,3,10,"bc5230")
box(-10,5,-5,16,6,10,"deb263")
box(-9,11,-4.8,14,1,9.6,cream)
box(-11,5,-5.25,22,1,10.5,"f89931")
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
box(10,4.3,-4.8,1.2,2,9.7,"e28a38")
box(-7,12,-3,7,1.7,6,"616860")
for x in [-6,-2]:box(x,12,-3.1,.6,2,6.2,coal)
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
    box(-8,y,1,16,1,.5,"a57756")
box(-8,0,-1.5,2,10,3,coal)
finish("Fence")
box(-8,0,-1.7,16,2,3.4,"a39b83")
box(-7.7,2,-1,15.4,3.5,2,"dad1ae")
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
finish("Sign")

# Matching 3D stand-in for comparison at the same camera height.
# Each part's origin coincides with the leg, shoulder or neck pivot.
boot="51363a"
coat="365064"
edge="192939"
hood="ef7229"
box(-.59,-1.9,-.56,1.18,1.94,1.19,coat)
box(-.67,-2.18,-.68,1.34,.97,1.66,edge)
box(-.67,-1.91,.68,1.34,.57,.38,boot)
finish("HikerLeg")
box(-.55,-1.56,-.57,1.10,1.82,1.14,teal)
box(-.58,-1.64,-.56,1.16,.44,1.25,hood)
box(-.5,-2.27,-.48,1,.64,1.18,edge)
finish("HikerArm")
box(-1.64,1.94,-1,3.28,2.56,2,coat)
box(-1.56,2.94,.2,3.12,1.62,1,teal)
box(-.2,2,1,.4,2.3,.24,hood)
box(-1.66,2.34,-1.03,3.32,.4,2.26,edge)
box(-.48,2.3,1.24,.96,.44,.14,ochre)
box(-1.1,3.35,1.21,.6,.48,.11,ice)
box(-1.42,2.07,-1.95,2.84,2.58,1.1,"724535")
box(-1.33,3.62,-2.06,2.66,.7,.25,"c68446")
box(-.67,2.4,-2.06,1.34,.9,.23,edge)
box(-.4,2.75,-2.18,.8,.31,.18,ice)
box(-1.73,4.1,-1.35,3.46,.6,3,"a23724")
box(-1.72,4.48,-1.35,3.44,.49,3.1,orange)
finish("HikerBody")
box(-2.2,.24,-2,4.4,4.03,3.65,"b74121")
box(-2.12,.82,-2.15,4.24,3.44,3.94,hood)
box(-1.83,4.17,-1.8,3.66,.58,3.1,"ff9231")
box(-1.43,4.68,-1.38,2.86,.29,2.55,"ffb640")
box(-1.9,.14,1,3.8,2.69,.96,boot)
box(-1.62,.16,1.45,3.24,2.31,.59,"ffb379")
box(-1.24,.0,1.16,2.48,.26,.74,"da8353")
for i in [-1,1]:
    box(i*.92-.22,.79,2,.44,.89,.21,"241d30")
    box(i*.92-.16,1.46,2.22,.19,.21,.07,cream)
    box(i*1.36-.23,.56,2.03,.46,.26,.08,"dd6c48")
    box(i*2.16-.27,1.68,-1,.54,1.4,2,edge)
    box(i*2.35-.24,1.9,-.54,.48,.85,1.2,steel)
box(-2.22,2.3,-2.22,4.44,.59,4.2,edge)
box(-1.94,2.21,1.72,3.88,1.53,.59,edge)
for x in [-1.65,.19]:
    box(x,2.5,2.33,1.48,.94,.21,"29758b")
    box(x+.19,2.97,2.55,1.12,.39,.06,"72dcd9")
    box(x+.37,2.97,2.61,.29,.34,.05,"e9ffff")
finish("HikerHood")
export()
