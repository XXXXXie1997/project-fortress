extends RefCounted
## A floor fan respects the collision walls even while roof cutaways hide them.
## Rebuild only on landing or a change to the doors. No per-frame ray fan.
const Tools=preload("res://scripts/world/maps/field_tools.gd")
const Slices:=96
var patches:={}
const Strip=preload("res://scripts/world/enemies/resin_strip.gd")
const ResinMaterial=preload("res://scripts/relay/resin_trail.gdshader")

# Use a handful of tumbling voxel drops. Their trajectories converge on the exact
# saved footprint just as the wind-up ends. They have no colliders or independent timers.
func spray(stage,patch:MeshInstance3D,source,charge:float,reduced:bool):
	var showing:bool=is_instance_valid(source) and charge>=.68 and source.visible_to_player()
	var view:Dictionary=stage.people.views.get(source.get_instance_id(),{}) if showing else {}
	if not view.has("sac") or not view.fig.visible or not stage.geometry.scenery.visible_at(source.position):
		for drop in patch.get_children():drop.hide()
		return
	var mouth:Vector3=patch.to_local(view.sac.global_position+view.fig.global_basis.z*.26)
	var count:=2 if reduced else 9
	while patch.get_child_count()<count:
		var blob:=MeshInstance3D.new()
		blob.mesh=preload("res://scripts/relay/infected_parts.gd").drop()
		blob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		patch.add_child(blob)
	for i in patch.get_child_count():
		var drop:=patch.get_child(i)
		var t0:=.68+.022*float(i%4)
		var t:=clampf((charge-t0)/(1.-t0),0.,1.)
		drop.visible=i<count and t>0.
		if not drop.visible:continue
		var target:=Vector3((float(i*5%9)/8.-.5)*patch.mesh.size.x*.79,.04,sin(i*7.)*patch.mesh.size.y*.17)
		drop.position=mouth.lerp(target,t)+Vector3.UP*t*(1.-t)*(2.1+.4*(i%3))
		drop.rotation=Vector3(t*3.+i,t*6.,t*2.)
		drop.scale=Vector3.ONE*(1.1 if i%3==0 else .64)

func resin(stage,seen:Dictionary,zone:Dictionary,charge:float,source=null):
	var center:=Strip.point(zone.at)
	var arena=stage.arena
	if not arena.clear_line(arena.player.position,center,1) or arena.perceived_brightness(center)<=.12:return
	if not stage.geometry.scenery.visible_at(center):return
	var a:=Strip.point(zone.strip_start)
	var b:=Strip.point(zone.strip_end)
	var key:=[zone.owner,a,b,zone.radius]
	if not patches.has(key):
		var plane:=PlaneMesh.new()
		var diameter:float=2.*zone.radius
		plane.size=Vector2(a.distance_to(b)+diameter,diameter)/stage.projection.logical_cell
		var material:=ShaderMaterial.new()
		material.shader=ResinMaterial
		# Draw the warning above additive pools of stick light on the same floor.
		material.render_priority=1
		material.set_shader_parameter("span",a.distance_to(b)/diameter)
		var node:=MeshInstance3D.new()
		node.mesh=plane
		node.material_override=material
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.position=stage.flat(center)+Vector3.UP*.089
		node.rotation.y=-a.direction_to(b).angle()
		stage.add_child(node)
		patches[key]=node
	var mat:ShaderMaterial=patches[key].material_override
	mat.set_shader_parameter("charge",charge)
	mat.set_shader_parameter("life",float(zone.get("left",0.)))
	var reduced:bool=arena.player.handling!=null and arena.player.handling.impacts.fx.reduced
	mat.set_shader_parameter("reduced",reduced)
	spray(stage,patches[key],source,charge,reduced)
	seen[key]=true

func sync(stage):
	var seen:={}
	var gates:int=stage.geometry.doors.size()*2+int(is_instance_valid(stage.geometry.shutter))
	for enemy in stage.arena.targets:
		if not is_instance_valid(enemy) or enemy.kind!="spitter" or enemy.is_queued_for_deletion():continue
		var r:Dictionary=enemy.record()
		if r.has("resin") and r.vitals.hp>0. and r.attack_left>0.:
			resin(stage,seen,r.resin,1.-r.attack_left/enemy.spec.windup,enemy)
	for zone:Dictionary in Tools.active_zones(stage.arena):
		if zone.has("strip_start"):
			resin(stage,seen,zone,1.)
			continue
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
