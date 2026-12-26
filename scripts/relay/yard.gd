extends "res://scripts/relay/block_world.gd"
## All positions feed from the live arena and its diamond projection.
const Yard = preload("res://assets/runtime/relay/yard.glb")
const Perimeter = preload("res://scripts/base/base_geometry.gd")
const Models = {"warehouse":"Depot","generator":"Plant","quest":"Radio","technology":"Lab",
	"workstation":"Shop","trade":"Market","turret":"Defense","farm":"Beds","shield":"Gate"}
var arena
var models := {}
const Sample = preload("res://scripts/game/session/freight_sample.gd")
const Memories = preload("res://scripts/game/session/resident_memories.gd")
const Props = preload("res://scripts/relay/story_props.gd")
var walls := Node3D.new()
var screen: MeshInstance3D
var gate: MeshInstance3D
var headlamp:=OmniLight3D.new()
var bounds := []
var wall_lamps:=[]
var energy_lamp:OmniLight3D
var people=preload("res://scripts/relay/people.gd").new()
var power_level := -1
var flash:OmniLight3D
var flash_amount:=0.
var smoke_mesh:=BoxMesh.new()
var fades:=[]
var wire_segments:=[]

func _ready():
	super._ready()
	pixel.hide()
	silhouette.hide()
	people.setup(self)
	flash=OmniLight3D.new()
	flash.light_color=Color("ffd294")
	flash.omni_range=2.9
	flash.light_energy=0.
	add_child(flash)
	arena.presentation_sound.connect(pulse)
	var smoke_material:=StandardMaterial3D.new()
	smoke_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_material.albedo_color=Color("88867e58")
	smoke_mesh.material=smoke_material

func pulse(event:String, _point:Vector2, _spatial:bool, source:String):
	if source=="player" and event.begins_with("shot_"):
		flash.light_color=Color("8ce9f0") if event=="shot_arc" else Color("ffd294")
		flash_amount=.68 if event=="shot_echo" else 1.

func exhaust(parent:MeshInstance3D):
	for i in 7:
		var puff:=MeshInstance3D.new()
		puff.mesh=smoke_mesh
		puff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.set_meta("phase",i/7.)
		parent.add_child(puff)


func site():
	projection = arena.grid
	var library := Yard.instantiate()
	for part in library.get_children():
		if part is MeshInstance3D: parts[part.name] = part.mesh
	library.free()
	for x in range(-38,76,2):
		for z in range(-40,62,2):
			var inside := x>=-4 and x<28 and z>=-4 and z<18
			if z==8 or z==10:
				batch("Road",x,z)
				if z==8:
					batch("Track",x+1,10,1.,0.,.004)
					if x%4==0:batch("Dash",x,9.88)
					batch("Edge",x,8.26)
					batch("Edge",x,11.62)
			elif inside:
				batch("Court"+str(seed_gen.randi_range(0,4)),x+1,z+1)
			else:
				batch("Grassland" if sin(x*.33)+cos(z*.56)<.3 else "Moss",x,z)
	for x in range(2,24,4):
		batch("Drain",x+.3,7.72)
		batch("Drain",x+.3,12.21)
	for z in [2.51,4.51,6.51]:
		batch("Edge",6.18,z,1.,-PI*.5)
		batch("Edge",8.55,z,1.,-PI*.5)
		batch("Drain",16.85,z,.82,-PI*.5)
	for z in [7.33,6.52,5.71]:
		batch("Chevron",7.35,z,.76,PI*.5)
	for x in [21.,21.82,22.64]:
		batch("Chevron",x,9.8,.77)
	batch("Stencil",18.8,6.1,1.93)
	batch("Stencil",12.5,14.68,1.2,PI*.5)
	for i in 280:
		var x=rand(-5,36)
		var z=rand(-4,19)
		batch("Crack" if i%3 else "Rubble",x,z,rand(.21,.77),rand(0,TAU),.013)
	for i in 42:
		batch("Puddle",rand(-5,31),rand(-4,20),rand(.24,1.04),rand(0,TAU),.012)
	for v in [[13.25,7.1,1.3],[16.9,12.1,1.05],[21.9,6.85,.64],[21.7,10.8,.39],[22.7,13.18,1.1]]:
		batch("Puddle",v[0],v[1],v[2],.18,.028)
	for i in 1880:
		var x=rand(-10,40)
		var z=rand(-12,30)
		if z>8 and z<12:continue
		var court=x>0 and x<24 and z>0 and z<18
		if court and minf(absf(x-round(x*.5)*2.),absf(z-round(z*.5)*2.))>.17:continue
		batch("Grass" if i%4 else "Straw",x,z,rand(.2,.59) if court else rand(.63,1.05))
	for i in 164:
		var x=rand(-18,53)
		var z=rand(-19,35)
		if (x>-6 and x<40 and z>-6 and z<21) or (z>6 and z<13):continue
		batch(["Snag","Spruce","Oak","Maple","Fir","Snag"][i%6],x,z,rand(.82,1.8))
	for i in 91:
		var x=rand(-5,39)
		var z=rand(-10,25)
		if z> -4 and z<18:continue
		batch("Dry" if i%3 else "Bush",x,z,rand(.65,1.4))
	for v in [[-3.,-6.], [4.,-5.], [18.,-6.],[20.,19.5],[23.,19.5],[7.,19.4]]:
		batch("Freight",v[0],v[1],1.,rand(-.05,.05))
	batch("Van",14.6,20.4,1.,-.23)
	batch("Van",24.6,-6.,1.05,.42)
	for x in [1,8,11,15,21]:
		batch("Snag",x,20.7,rand(.78,1.32))
		batch("Fence",x,18.8)
	for x in [4.25,13.33,20.91]:
		batch("Cache",x,18.82)
		batch("Cache",x+1.03,18.79,.95)
		batch("Cache",x+.51,18.78,.81,.11,.83)
	add_child(walls)
	perimeter()
	var center=flat(projection.logical_to_world(Perimeter.GATE))
	gate=unique("GateLive",center.x,center.z)
	screen=MeshInstance3D.new()
	var mesh=BoxMesh.new()
	mesh.size=Vector3(.039,1.41,2.3)
	var mat=StandardMaterial3D.new()
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color(.34,.82,.8,.20)
	mesh.material=mat
	screen.mesh=mesh
	screen.position=center+Vector3.UP*.75
	screen.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(screen)
	lamp(center+Vector3.UP,"69e0d0",2.4,3.7)
	energy_lamp=lights[-1]
	headlamp.light_color=Color("ffe6c2")
	headlamp.omni_range=2.25
	headlamp.omni_attenuation=1.18
	add_child(headlamp)

func use_light(which:int):
	super.use_light(which)
	env.fog_light_color=Color(["839598","7a8e9a","344e63"][which])
	env.ambient_light_color=Color(["859bb0","8799a1","94a8c2"][which])
	env.ambient_light_energy=[.53,.59,.32][which]
	env.fog_density=.37
	env.tonemap_exposure=[.87,.84,.96][which]
	env.adjustment_saturation=[.60,.63,.66][which]
	sun.light_energy=[1.14,.96,.39][which]
	sun.light_color=Color(["dfc9a7","dfa275","afc5da"][which])
	power_level=-1
	sun.rotation_degrees=[Vector3(-27,-49,0),Vector3(-17,-144,0),Vector3(-32,-55,0)][which]


func wall_wire(prev:Vector3,spot:Vector3):
	cable(prev,spot)
	var wire=get_child(-1)
	wire.reparent(walls)
	var points:=PackedVector2Array()
	for j in 9:
		var t:=j*.125
		var a:=prev.lerp(spot,t)-Vector3.UP*sin(t*PI)*.51
		points.append(projection.logical_to_world(Vector2(a.x,a.z)*48.)-Vector2(0,a.y*58.8))
	wire_segments.append([wire,points])

func perimeter():
	bounds = arena.state.base.bounds.duplicate()
	fades.clear()
	wire_segments.clear()
	for item in walls.get_children():
		item.visible=false
		item.queue_free()
	for l in wall_lamps:lights.erase(l)
	wall_lamps.clear()
	var edge:Rect2=Perimeter.bounds_rect(bounds)
	var right:=edge.end.x/48.+.05
	var top:=edge.position.y/48.+.26
	var prev:=Vector3.ZERO
	var bottom:=edge.end.y/48.-.28
	for x in range(int(edge.position.x/48.)+1,int(right)-2,6):
		unique("Flood",x,bottom).reparent(walls)
		var spot:=Vector3(x,3.41,bottom)
		if prev!=Vector3.ZERO:wall_wire(prev,spot)
		prev=spot
		lamp(Vector3(x,2.77,bottom-.79),"ffd695",3.4,5.5)
		wall_lamps.append(lights[-1])
		lights[-1].reparent(walls)
	prev=Vector3.ZERO
	for z in [top+3.29,7.75,12.42,bottom-.2]:
		var pole:=unique("Flood",right,z,.96)
		pole.rotation.y=-PI*.5
		pole.reparent(walls)
		lamp(Vector3(right-.91,2.48,z),"ffc16a",4.3,5.)
		wall_lamps.append(lights[-1])
		lights[-1].reparent(walls)
		var spot:=Vector3(right,3.33,z)
		if prev!=Vector3.ZERO:
			wall_wire(prev,spot)
		prev=spot
	prev=Vector3.ZERO
	for x in range(int(edge.position.x/48.)+3,int(right),6):
		unique("Flood",x,top).reparent(walls)
		var spot:=Vector3(x,3.43,top)
		if prev!=Vector3.ZERO:
			wall_wire(prev,spot)
		prev=spot
		lamp(Vector3(x,2.6,top+.86),"ffcf83",4.0,4.6)
		wall_lamps.append(lights[-1])
		lights[-1].reparent(walls)
	use_light(phase)
	for rect in Perimeter.wall_rects(bounds):
		var along_x := rect.size.x > rect.size.y
		var span := maxf(rect.size.x,rect.size.y) / projection.logical_cell
		var count := ceili(span/2.)
		for i in count:
			var pos := rect.get_center()
			if along_x:pos.x=rect.position.x+rect.size.x*(i+.5)/count
			else:pos.y=rect.position.y+rect.size.y*(i+.5)/count
			var wall:=MeshInstance3D.new()
			wall.mesh=parts.Rampart
			wall.position=flat(projection.logical_to_world(pos))
			wall.rotation.y=0. if along_x else -PI*.5
			wall.scale=Vector3(span/count*.5,1.,1.)
			walls.add_child(wall)
	for child in walls.get_children():
		if child is MeshInstance3D and not child.is_queued_for_deletion() and not child.mesh is ImmediateMesh:
			var anchor:=projection.logical_to_world(Vector2(child.position.x,child.position.z)*48.)
			fades.append([child,anchor])

# Both in-world plots and their inventory preview root the plants at bed height.
func plant_rows(model:MeshInstance3D, plots:Array):
	for i in mini(plots.size(),2):
		var row:Dictionary=plots[i]
		var crop:=MeshInstance3D.new()
		crop.mesh=parts.Leaf if row.crop=="catalyst" else parts.Grain
		var growth:=1. if not row.harvest.is_empty() else (.58 if row.age>0 else .23)
		crop.scale=Vector3(.48,growth,.94)
		crop.position=Vector3(-.49+i*.98,(1.-growth)*1.86/8.,0.)
		model.add_child(crop)

func build_model(unit,record:Dictionary) -> MeshInstance3D:
	var id: String = Models[unit.kind] if record.get("durability",1)>0 else "Ruin"
	var model := MeshInstance3D.new()
	model.mesh=parts[id]
	model.position=flat(unit.position)
	add_child(model)
	if id=="Depot" and Sample.displayed(arena.state):
		# Keep the stand under the clock so occlusion hides both together.
		var clock:=Props.clock_model(model,Vector3(1.03,.39,1.37))
		clock.scale=Vector3.ONE*.46
		Props.block(clock,Vector3(0,-.1,0),Vector3(1.18,.19,.93),Color("72503b"))
		Props.block(clock,Vector3(0,-.46,0),Vector3(1.02,.54,.8),Color("364445"))
		Props.block(clock,Vector3(0,-.79,0),Vector3(1.14,.12,.89),Color("27292a"))
		Props.block(clock,Vector3(0,-.4,.41),Vector3(.52,.17,.04),Color("bb945e"))
	if id=="Radio": Props.keepsakes(model,Memories.display_mask(arena.state))
	if id=="Plant":exhaust(model)
	if id=="Defense":
		if preload("res://scripts/base/turret_drive.gd").live(arena.state,unit.id):
			var socket:=Node3D.new()
			socket.name="Drive"
			model.add_child(socket)
			socket.position=Vector3(.45,.72,.45)
			socket.rotation.y=PI*.25
			Props.block(socket,Vector3.ZERO,Vector3(.74,.44,.35),Color("202d30"))
			Props.block(socket,Vector3(0,0,.14),Vector3(.62,.32,.18),Color("bd612e"))
			for dy in [-.08,.08]:
				Props.block(socket,Vector3(0,dy,.24),Vector3(.48,.064,.06),Color("92ebd6"))
		var head:=MeshInstance3D.new()
		head.mesh=parts.Sentinel
		head.position.y=1.07
		model.add_child(head)
	if id=="Beds":
		plant_rows(model,record.get("batches",[]))
	if id in ["Radio","Depot","Shop","Lab","Market","Plant"]:
		var l:=OmniLight3D.new()
		l.position=Vector3(0.,1.12,1.15)
		l.light_color=Color("89dacf" if id=="Depot" else "ffb966")
		l.omni_range=3.8
		l.omni_attenuation=1.2
		model.add_child(l)
	return model

func update_yard(dt: float):
	var player=arena.player
	var cam:Camera2D=player.camera
	var center=flat(cam.get_screen_center_position())
	camera.size=arena.get_viewport_rect().size.y / (CELL*cam.zoom.y)
	camera.position=center+EYE.normalized()*54.
	camera.look_at(center)
	if bounds!=arena.state.base.bounds:perimeter()
	var desired:int={"morning":0,"day":1,"dusk":1,"night":2}.get(arena.state.phase,0)
	if desired!=phase:use_light(desired)
	var level:int=(1+arena.state.base.expansion_level) if arena.state.base.energy_store.energy>0 and arena.station_active() else 0
	if power_level!=level:
		power_level=level
		for l in lights:
			l.light_energy=l.get_meta("strength")*[.33,.11,.76][phase]*(1.+.1*(level-1)) if level>0 else 0.
	var charged:bool=arena.state.base.shield.energy>0
	gate.visible=charged
	screen.visible=charged
	energy_lamp.light_energy=1.7 if charged else 0.
	var pos:Vector2=player.global_position
	hero.position=flat(pos)+Vector3.UP*.036
	shadow.position=flat(pos)+Vector3.UP*.073
	headlamp.position=hero.position+Vector3(.7,1.67,.72)
	headlamp.light_energy=1.06 if desired==2 else .48
	people.sync(dt)
	elapsed+=dt
	flash.position=people.flash_point()
	flash.light_energy=flash_amount*(0. if arena.player.handling!=null and arena.player.handling.impacts.fx.dim else 3.7)
	flash_amount=move_toward(flash_amount,0.,dt*32.)
	var gate_delta:=projection.logical_to_world(Perimeter.GATE)-pos
	var near_gate:=absf(gate_delta.x)<103. and gate_delta.y> -39. and gate_delta.y<171.
	gate.transparency=.78 if near_gate else 0.
	var obstructed:=false
	for segment in wire_segments:
		var over:=false
		for sample in segment[1]:
			if absf(sample.x-pos.x)<37. and sample.y<pos.y and sample.y>pos.y-93.:
				over=true
				obstructed=true
				break
		segment[0].transparency=.94 if over else 0.
	for fade in fades:
		var wall:MeshInstance3D=fade[0]
		var relative:Vector2=fade[1]-pos
		var tall:bool=wall.mesh==parts.Flood
		var across:bool=absf(relative.x)<67. and relative.y> -8. and relative.y<(231. if tall else 120.)
		wall.transparency=(.975 if tall else .86) if across else 0.
		if across and not tall and absf(relative.x)<39.:obstructed=true
	var alive:={}
	for unit in arena.fixtures:
		if not is_instance_valid(unit) or unit.retired:continue
		unit.modulate.a=0.
		var key:int=unit.get_instance_id()
		alive[key]=true
		var record:Dictionary=unit.data()
		var stamp:=int(record.get("durability",1)>0)
		if stamp and unit.kind=="turret" and preload("res://scripts/base/turret_drive.gd").live(arena.state,unit.id): stamp+=2
		if stamp and unit.kind=="warehouse" and Sample.displayed(arena.state): stamp += 2
		if stamp and unit.kind=="quest": stamp += Memories.display_mask(arena.state)*2
		if stamp and unit.kind=="farm":
			for row in record.get("batches",[]):
				var growth:=3 if not row.harvest.is_empty() else (2 if row.age>0 else 1)
				stamp=stamp*8+growth+(4 if row.crop=="catalyst" else 0)
		if not models.has(key) or models[key].stamp!=stamp:
			if models.has(key):models[key].mesh.queue_free()
			models[key]={"mesh":build_model(unit,record),"stamp":stamp}
		var model:MeshInstance3D=models[key].mesh
		var delta:Vector2=unit.position-pos
		var covered:=absf(delta.x)<92. and delta.y>0. and delta.y<137.
		if unit.kind=="shield":
			model.mesh=parts.GateFoot if near_gate else parts.Gate
			covered=false
		model.transparency=.79 if covered else 0.
		if covered and unit.kind!="farm":obstructed=true
		for child in model.get_children():
			if child.name in ["Keepsakes","FreightClock","Drive"]: child.visible=not covered
			elif child is OmniLight3D:
				child.light_energy=(1.8 if desired==0 else (3.1 if desired==2 else 1.1)) if power_level>0 else .0
			elif child is MeshInstance3D:
				if child.mesh==smoke_mesh:
					var step:=fmod(elapsed*.44+float(child.get_meta("phase")),1.)
					child.visible=not covered
					child.position=Vector3(-.51-step*1.1,2.36+step*1.47,-.49+sin(step*5.)*.084)
					child.scale=Vector3(.26,.18,.21)*(.51+step*1.65)
					child.transparency=step
					continue
				child.transparency=model.transparency
				if unit.kind=="turret":
					var aim:Vector2=projection.world_to_logical(unit.art_visual.aim)-projection.origin
					child.rotation.y=atan2(aim.x,aim.y)
	people.reveal_player(obstructed)
	for key in models.keys():
		if not alive.has(key):
			models[key].mesh.queue_free()
			models.erase(key)
	for item in arena.perimeter_walls:item.modulate.a=0.
