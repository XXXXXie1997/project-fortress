"""Shared Blender mesh and pigment library for the fixed-camera scenes."""
from pathlib import Path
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


def export(scene,asset):
    # The blend is a contact sheet. Runtime meshes are instantiated at their own origin.
    for i,obj in enumerate(bpy.context.scene.objects):
        obj.location=(i%5*10,i//5*10,0)
    bpy.ops.wm.save_as_mainfile(filepath=str(src/(scene+".blend")))
    for obj in bpy.context.scene.objects:
        obj.location=(0,0,0)
    bpy.ops.export_scene.gltf(filepath=str(out/(asset+".glb")),export_format='GLB',
        export_yup=True,export_vertex_color='ACTIVE',export_materials='EXPORT',
        export_animations=False,export_cameras=False,export_lights=False)
