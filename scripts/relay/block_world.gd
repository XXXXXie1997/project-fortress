extends Node3D
## Preview and runtime both use projected 2D world points. No 3D collision state.
const CELL = 48.0 * sqrt(2.0)
const EYE = Vector3(1.0,0.81649658,1.0)
const Atlas = preload("res://scripts/relay/pilot.gd")
const BLOCKS = preload("res://assets/runtime/relay/blocks.glb")
var projection := GridProjection.new()
var parts := {}
var batches := {}
var canopies := []
var lights := []
var camera := Camera3D.new()
var env := Environment.new()
var sun := DirectionalLight3D.new()
var hero:=preload("res://scripts/relay/hiker.gd").new()
var pixel:=Sprite3D.new()
var use_pixel:=false
var silhouette := Sprite3D.new()
var shadow := MeshInstance3D.new()
var sky := WorldEnvironment.new()
var roof:MeshInstance3D
var front:MeshInstance3D
var seed_gen := RandomNumberGenerator.new()
var phase := 0
var elapsed := 0.0
var actor_at := Vector2.ZERO


func _ready():
	seed_gen.seed=21243
	var library=BLOCKS.instantiate()
	for item in library.get_children():
		if item is MeshInstance3D:
			parts[item.name]=item.mesh
	library.free()
	light_rig()
	site()
	flush_batches()
	pixel.texture=Atlas.atlas()
	pixel.hframes=4
	pixel.vframes=4
	pixel.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	pixel.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pixel.alpha_cut=SpriteBase3D.ALPHA_CUT_DISCARD
	pixel.pixel_size=2./CELL
	pixel.offset=Vector2(0,16)
	pixel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pixel)
	add_child(hero)
	hero.build(parts)
	hero.rotation.y=PI*.29
	silhouette.texture=pixel.texture
	silhouette.hframes=4
	silhouette.vframes=4
	silhouette.billboard=pixel.billboard
	silhouette.texture_filter=pixel.texture_filter
	silhouette.pixel_size=pixel.pixel_size
	silhouette.offset=pixel.offset
	silhouette.no_depth_test=true
	silhouette.render_priority=65
	silhouette.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	silhouette.modulate=Color(1.,1.,1.,.83)
	add_child(silhouette)
	var foot=CylinderMesh.new()
	foot.top_radius=.30
	foot.bottom_radius=.30
	foot.height=.007
	foot.radial_segments=12
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color=Color(.034,.053,.091,.51)
	foot.material=mat
	shadow.mesh=foot
	shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	use_light(0)

func light_rig():
	add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=720./CELL
	camera.far=120.
	add_child(sun)
	sun.shadow_enabled=true
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance=82
	sun.shadow_bias=.025
	sun.shadow_normal_bias=.75
	sun.shadow_blur=.78
	env.background_mode=Environment.BG_COLOR
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ssao_enabled=true
	env.ssao_radius=.57
	env.ssao_intensity=2.2
	env.ssao_power=1.4
	env.ssao_detail=.5
	env.fog_enabled=true
	env.fog_mode=Environment.FOG_MODE_DEPTH
	env.fog_depth_begin=51
	env.fog_depth_end=73
	env.fog_density=.53
	env.glow_enabled=true
	env.glow_blend_mode=Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_intensity=.45
	env.glow_hdr_threshold=1.12
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	sky.environment=env
	add_child(sky)

func use_light(which:int):
	phase=which
	sun.rotation_degrees=[Vector3(-22,-60,0),Vector3(-34,-49,0),Vector3(-37,-25,0)][which]
	sun.light_color=Color(["ffd39d","e0e4da","a1c3e2"][which])
	sun.light_energy=[1.74,1.17,.38][which]
	env.ambient_light_color=Color(["94afc7","94aebe","8ca8c9"][which])
	env.ambient_light_energy=[.56,.69,.26][which]
	env.fog_light_color=Color(["dfac7f","93a8aa","355274"][which])
	env.adjustment_enabled=true
	env.adjustment_saturation=[.77,.70,.76][which]
	env.adjustment_contrast=1.035
	env.tonemap_exposure=[1.,.93,.98][which]
	for l in lights:
		l.light_energy=l.get_meta("strength")*[.33,.11,.76][which]

func lamp(pos:Vector3, color:String, strength:float, radius:float):
	var l=OmniLight3D.new()
	l.position=pos
	l.light_color=Color(color)
	l.omni_range=radius
	l.set_meta("strength",strength)
	l.omni_attenuation=1.1
	lights.append(l)
	add_child(l)

func batch(id:String, x:float,z:float, scale_factor:=1., angle:=0., height:=0.0):
	if not batches.has(id):batches[id]=[]
	batches[id].append(Transform3D(Basis(Vector3.UP,angle).scaled(Vector3.ONE*scale_factor),Vector3(x,height,z)))

func unique(id:String,x:float,z:float,s:=1.0) -> MeshInstance3D:
	var piece=MeshInstance3D.new()
	piece.mesh=parts[id]
	piece.position=Vector3(x,0,z)
	piece.scale=Vector3.ONE*s
	add_child(piece)
	return piece

func flush_batches():
	for key in batches:
		var node=MultiMeshInstance3D.new()
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=parts[key]
		mm.instance_count=batches[key].size()
		for i in mm.instance_count:mm.set_instance_transform(i,batches[key][i])
		node.multimesh=mm
		if key in ["Moss","Mud","Grassland","Paving","Road","Straw","Grass","Flowers"]:
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	batches.clear()

func rand(a:float,b:float)->float:
	return seed_gen.randf_range(a,b)

func cable(p:Vector3, q:Vector3):
	var wire=ImmediateMesh.new()
	var mesh=MeshInstance3D.new()
	mesh.mesh=wire
	var m=StandardMaterial3D.new()
	m.albedo_color=Color("202735")
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	wire.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,m)
	for i in 21:
		var t=i/20.
		var a=p.lerp(q,t)-Vector3.UP*sin(t*PI)*.51
		wire.surface_add_vertex(a)
		wire.surface_add_vertex(a+Vector3.UP*.043)
	wire.surface_end()
	add_child(mesh)

func site():
	# A service road, the relay building, and the treeline share a single depth buffer.
	for x in range(-24,24,2):
		for z in range(-24,24,2):
			var surface="Moss" if sin(x*.34)+cos(z*.43)>.24 else "Grassland"
			if z==2 or z==4:surface="Road"
			elif abs(x+1)<6 and z<2 and z>=-6:surface="Paving"
			elif z==0 or z==6:surface="Mud"
			batch(surface,x,z)
		batch("Curb",x,1.77)
		batch("Curb",x,6)
		batch("Dash",x,3.92)
		batch("Edge",x,2.39)
		batch("Edge",x,5.55)
	for i in 2200:
		var x=rand(-17,17)
		var z=rand(-17,17)
		if z>1.95 and z<5.86:continue
		if x>-4.6 and x<4.2 and z>-6.4 and z<1.52:continue
		batch(["Grass","Straw","Straw","Grass","Grass"][seed_gen.randi_range(0,4)],x,z,rand(.39,.89))
	for i in 105:
		var x=rand(-16,16)
		var z=rand(-16,16)
		if z>-.8 and z<7.6:continue
		if x>-6 and x<5 and z>-7.2 and z<10:continue
		var kind=["Fir","Spruce","Oak","Fir","Maple","Birch"][seed_gen.randi_range(0,5)]
		if x+z>2.5 or (x>-7 and x<7 and z>-8):continue
		batch("Snag" if i%4==0 else kind,x,z,rand(.63,1.48))
	for i in 105:
		var x=rand(-14,14)
		var z=rand(-14,14)
		if z>1.25 and z<6.52:continue
		if abs(x)<4.55 and z>-7.3 and z<9:continue
		batch("Bush" if rand(0.,1.)>.22 else "Dry",x,z,rand(.47,1.32))
	for i in range(-14,14,2):
		if i<-4 or i>2:batch("Fence",i,-1.7)
	for i in [-16.7,-6.4,3.9,14.2]:
		canopies.append(unique("Pole",i,1.5))
		lamp(Vector3(i,2.07,2.56),"ffb44d",4.,4.8)
		for z in [.98,1.98]:
			cable(Vector3(i,3.5,z),Vector3(i+10.3,3.5,z))
	for pos in [[-5.3,.2,"Snag",1.40],[-7.3,.55,"Fir",1.15],[5.9,-.2,"Oak",1.08],[7,-1.2,"Spruce",1.25],[5,-3.3,"Maple",1.1],[-1.7,7.45,"Fir",.94],[2.8,8.4,"Snag",1.24],[5.5,7.9,"Spruce",1.3]]:
		canopies.append(unique(pos[2],pos[0],pos[1],pos[3]))
	unique("StationCore",0,-3.6)
	front=unique("StationFront",0,-3.6)
	roof=unique("StationRoof",0,-3.6)
	lamp(Vector3(-.64,1.52,-.94),"ffd989",4.,3.85)
	lamp(Vector3(-1.4,1.37,-3.8),"ffc77b",4.,3.6)
	lamp(Vector3(2.5,1.8,-1.19),"5cecf2",2.4,3.1)
	var van=unique("Van",-4.15,3.18,1.08)
	van.rotation.y=-.13
	canopies.append(van)
	batch("Cache",1.31,-.63)
	batch("Cache",2.49,-.65)
	batch("Cache",2.42,-.6,.79,.06,.83)
	lamp(Vector3(1.59,.54,-.02),"4beeda",1.22,2.1)
	batch("Sign",-2.92,1.32)
	batch("Barrier",4.35,2.31,.94,-.28)
	batch("Barrier",6.45,3.58,.9,-.3)
	for i in range(14):
		batch("Straw",rand(-5.7,-3.7),rand(2.1,2.64),rand(.3,.9))
	for pos in [[-4.3,1.2],[-5.4,.8],[3.83,-1.1],[4.68,-1.34],[2.82,-1.3],[-3.43,-1.1]]:
		batch("Dry",pos[0],pos[1],.67)
	for i in 32:
		var x=rand(-14,14)
		var z=rand(2.1,5.9)
		if i%2==0:batch("Crack",x,z,rand(.4,1.1),rand(-.9,.9))
		if i%4==0:batch("Puddle",x,z,rand(.55,1.08))
	for i in 65:
		var x=rand(-12,12)
		var z=rand(1.53,2.61) if i%3==0 else rand(5.65,6.82)
		batch("Leaves",x,z,rand(.47,1.38))
		if i%4==0:batch("Rubble",x,z,rand(.36,1.04))
	for x in [-2.7,3.6,4.1,-4.9,6.8]:
		batch("Rubble",x,rand(-.9,.4),rand(.39,.97))
		batch("Leaves",x,rand(.48,1.49),.74)
		batch("Snag",x+rand(-.6,.6),rand(-7.4,-6.2),rand(1.,1.7))
	for i in [-9.,-2.,3.25,9.]:
		batch("Puddle",i,3.52,.9)
	for i in [-4.65,-3.93,-3.36]:
		batch("Rubble",i,4.23,.61)
		batch("Straw",i,4.06,.91)

func flat(p:Vector2)->Vector3:
	var logical=projection.world_to_logical(p)/projection.logical_cell
	return Vector3(logical.x,0.,logical.y)

func update_frame(player:Vector2,center:Vector2,motion:Vector2,delta:float):
	var target=flat(center)
	camera.position=target+EYE.normalized()*54.
	camera.look_at(target)
	actor_at=player
	var loc=flat(player)
	hero.position=loc+Vector3.UP*.027
	hero.visible=not use_pixel
	hero.aim(projection.world_to_logical(motion)-projection.world_to_logical(Vector2.ZERO),motion.length(),delta)
	pixel.position=hero.position
	pixel.visible=use_pixel
	shadow.position=loc+Vector3.UP*.04
	if motion.length_squared()>.01:
		elapsed+=delta
		pixel.frame_coords=Vector2i(int(elapsed*10.)%4,3 if motion.y<-.6 else (1 if motion.x<-.45 else (2 if motion.x>.45 else 0)))
	else:
		pixel.frame_coords=Vector2i(0,pixel.frame_coords.y)
	silhouette.frame=pixel.frame
	silhouette.position=hero.position
	silhouette.visible=pixel.visible
	var inside=abs(loc.x)<3.0 and loc.z< -1.44 and loc.z> -5.6
	front.visible=not inside
	roof.visible=not inside
	var behind=false
	for tree in canopies:
		var p=tree.position
		var diff=projection.logical_to_world(Vector2(p.x,p.z)*projection.logical_cell)-player
		var blocked=absf(diff.x)<86*tree.scale.x and diff.y>0 and diff.y<190*tree.scale.x
		if tree.mesh==parts["Pole"]:blocked=diff.x> -30 and diff.x<85 and diff.y>0 and diff.y<195
		if blocked:behind=true
		tree.transparency=.92 if blocked else 0.
	silhouette.visible=pixel.visible and behind
	hero.reveal(behind)
