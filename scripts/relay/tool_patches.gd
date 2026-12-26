extends RefCounted
## A floor fan respects the collision walls even while roof cutaways hide them.
## Rebuild only on landing or a change to the doors. No per-frame ray fan.
const Tools=preload("res://scripts/world/maps/field_tools.gd")
const Slices:=96
var patches:={}

func sync(stage):
	var seen:={}
	var gates:int=stage.geometry.doors.size()*2+int(is_instance_valid(stage.geometry.shutter))
	for zone:Dictionary in Tools.active_zones(stage.arena):
		if zone.left>Tools.Lifetime[zone.kind]:continue
		var at:=Vector2(zone.at[0],zone.at[1])
		var key:=[zone.kind,at,gates]
		if not patches.has(key):
			var node:=build(stage,at,zone.kind)
			stage.add_child(node)
			patches[key]=node
		var patch:MeshInstance3D=patches[key]
		var fade:=clampf(float(zone.left)/.45,0.,1.)
		patch.transparency=1.-maxf(seen.get(key,0.),fade)
		seen[key]=1.-patch.transparency
	for key in patches.keys():
		if seen.has(key):continue
		patches[key].queue_free()
		patches.erase(key)

func build(stage,at:Vector2,kind:String)->MeshInstance3D:
	var radius:float=Tools.Radius[kind]
	var light:=kind=="light_stick"
	var space:PhysicsDirectSpaceState2D=stage.arena.get_world_2d().direct_space_state
	var verts:=PackedVector3Array()
	var colors:=PackedColorArray()
	var uvs:=PackedVector2Array()
	var indices:=PackedInt32Array()
	var center:Vector3=stage.flat(at)+Vector3.UP*.083
	var bands:=[0.,.09,.32,.68,1.] if light else [0.,1.]
	var tones:=[Color("ccffceec"),Color("6bffcca6"),Color("4de9ae63"),Color("36c8a432"),Color("31775c00")]
	var query:=PhysicsRayQueryParameters2D.create(at,at,1)
	for i in Slices:
		var direction:=Vector2.from_angle(i*TAU/Slices)
		var edge:Vector2=stage.projection.logical_vector_to_world(direction*radius)
		query.to=at+edge
		var hit:=space.intersect_ray(query)
		var limit:=1. if hit.is_empty() else maxf(0.,at.distance_to(hit.position)-1.)/edge.length()
		for j in bands.size():
			var d:float=minf(limit,bands[j])
			var vertex:Vector3=stage.flat(at+edge*d)
			vertex.y=center.y
			verts.append(vertex)
			if light:
				var tint:Color=tones[j]
				if not hit.is_empty() and d==limit and j==4:tint.a=0.
				colors.append(tint)
			else:uvs.append(direction*d)
			if j==0:continue
			var a:=i*bands.size()+j
			var b:=((i+1)%Slices)*bands.size()+j
			indices.append_array(PackedInt32Array([a-1,a,b,b,b-1,a-1]))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	if light:arrays[Mesh.ARRAY_COLOR]=colors
	else:arrays[Mesh.ARRAY_TEX_UV]=uvs
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not light:
		var glue:=ShaderMaterial.new()
		glue.shader=preload("res://scripts/relay/glue.gdshader")
		node.material_override=glue
	else:
		var mat:=StandardMaterial3D.new()
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo=true
		mat.vertex_color_is_srgb=true
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
		node.material_override=mat
		var rod:=MeshInstance3D.new()
		var body:=BoxMesh.new()
		body.size=Vector3(.52,.072,.085)
		rod.mesh=body
		var tube:=StandardMaterial3D.new()
		tube.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		tube.albedo_color=Color("eaffd7")
		rod.material_override=tube
		rod.position=center+Vector3.UP*.048
		rod.rotation.y=.3
		rod.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(rod)
	return node
