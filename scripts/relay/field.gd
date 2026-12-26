extends "res://scripts/relay/block_world.gd"
## The streets use the session's logical rectangles. Nothing placed here can block a move.
const Library=preload("res://assets/runtime/relay/expedition.glb")
const Yard=preload("res://assets/runtime/relay/yard.glb")
var arena
var geometry
var data:Dictionary
var people=preload("res://scripts/relay/people.gd").new()
var structures:=[]
var winch
var gates:={}
var patches:=preload("res://scripts/relay/tool_patches.gd").new()
var roads:Array[Rect2]=[]
var plots:Array[Rect2]=[]
var mask:=ShaderMaterial.new()
var cutouts:=PackedVector4Array()
var openings:=PackedVector2Array()
var solids:=[]
var flash:=OmniLight3D.new()
var pulse:=0.
var personal:=OmniLight3D.new()
var beam:=SpotLight3D.new()

func _ready():
	super._ready()
	pixel.hide()
	silhouette.hide()
	people.setup(self)
	personal.omni_range=2.55
	personal.light_color=Color("ebe4cb")
	add_child(personal)
	flash.light_color=Color("ffcf8d")
	flash.omni_range=3.3
	add_child(flash)
	arena.presentation_sound.connect(sound)
	beam.spot_range=6.7
	beam.spot_angle=28.
	beam.shadow_enabled=true
	beam.light_color=Color("ffe3b5")
	beam.light_energy=7.3
	beam.spot_attenuation=.56
	add_child(beam)
	use_light(2 if arena.state.expedition.period=="night" else 1)

func sound(event:String,_point:Vector2,_spatial:bool,source:String):
	if source=="player" and event.begins_with("shot_"):
		flash.light_color=Color("8ce9f0") if event=="shot_arc" else Color("ffcf8d")
		pulse=.68 if event=="shot_echo" else 1.

func site():
	# 废弃城区夜探最多 15 名感染者，另留玩家位置。
	cutouts.resize(16)
	openings.resize(cutouts.size())
	mask.shader=preload("res://scripts/relay/field_cutaway.gdshader")
	projection=geometry.projection
	data=geometry.content
	for scene in [Library,Yard]:
		var lib=scene.instantiate()
		for node in lib.get_children():
			if node is MeshInstance3D:parts[node.name]=node.mesh
		lib.free()
	for r in data.roads:roads.append(grid_rect(r))
	for entry in data.rooms:plots.append(grid_rect(entry.rect))
	for a in data.barriers:solids.append(grid_rect(a))
	var extent:=Vector2(data.size[0],data.size[1])/48.
	ground(extent)
	for i in roads.size():road(i)
	for i in data.rooms.size():building(data.rooms[i],plots[i])
	for r in solids:obstruction(r)
	for i in data.trees.size():
		var p:Array=data.trees[i]
		var at:=Vector2(p[0],p[1])/48.
		var tree=occluder(["Fir","Oak","Spruce","Maple","Birch"][i%5],at,rand(.87,1.18))
		tree.rotation.y=rand(0.,TAU)
		for j in 6:
			batch("Leaves",at.x+rand(-1.,1.),at.y+rand(-1.,1.),rand(.51,1.2))
	edges(extent)
	if data.id=="suburbs":highway()
	if data.has("courier"):
		for itinerary in data.courier.routes:
			var end:Array=itinerary.back()
			var drain:=MeshInstance3D.new()
			drain.mesh=preload("res://scripts/relay/infected_parts.gd").drain()
			drain.position=Vector3(end[0]/projection.logical_cell,.055,end[1]/projection.logical_cell)
			drain.add_to_group("courier_drains")
			add_child(drain)

func grid_rect(values:Array)->Rect2:
	return Rect2(values[0]/48.,values[1]/48.,values[2]/48.,values[3]/48.)

func occluder(id:String,p:Vector2,s:=1.)->MeshInstance3D:
	var obj:=unique(id,p.x,p.y,s)
	hide_when_near(obj)
	return obj

func hide_when_near(obj:MeshInstance3D):
	obj.material_override=mask

func belongs(point:Vector2,groups:Array,grow:=0.,skip:=-1)->bool:
	for i in groups.size():
		if i!=skip and groups[i].grow(grow).has_point(point):return true
	return false

func ground(extent:Vector2):
	# Larger seamless tiles outside the arena cover the edge of the furthest camera pan.
	for x in range(-54,int(extent.x)+54,2):
		for z in range(-54,int(extent.y)+54,2):
			var p:=Vector2(x+1,z+1)
			var surface:="Grassland" if sin(x*.33)+cos(z*.41)<.62 else "Moss"
			if belongs(p,plots,1.1):surface="Paving"
			elif belongs(p,roads,1.17):surface="Mud"
			batch(surface,x,z)
	for i in 4050:
		var p:=Vector2(rand(-10,extent.x+10),rand(-10,extent.y+10))
		if belongs(p,plots,.24) or belongs(p,roads,.08):continue
		var tall:=sin(p.x*.78)+cos(p.y*.67)>.23
		batch("Grass" if i%3 else "Straw",p.x,p.y,rand(.44,1.06) if tall else rand(.15,.44),rand(0.,TAU))
		if i%12==0:
			batch("Dry" if i%5 else "Bush",p.x,p.y,rand(.23,.71))
	for i in 140:
		var x=rand(0,extent.x)
		var z=rand(0,extent.y)
		if belongs(Vector2(x,z),plots,.74):continue
		batch("Puddle" if i%4==0 else "Crack",x,z,rand(.25,1.06),rand(0,TAU),.048)

func road(i:int):
	var r:=roads[i]
	var vertical:=r.size.y>r.size.x
	var along:=Vector2.DOWN if vertical else Vector2.RIGHT
	var across:=Vector2.RIGHT if vertical else Vector2.DOWN
	var length:=r.size.dot(along)
	# The depot and garage occupy part of an old street. End the surface and
	# its shoulder dressing at the actual building edge, leaving navigation intact.
	var start:=0.
	var cuts:Array[Rect2]=[]
	for plot in plots:
		if plot.intersects(r):cuts.append(r.intersection(plot))
	cuts.sort_custom(func(a,b):return a.position.dot(along)<b.position.dot(along))
	for gap in cuts:
		var edge:float=(gap.position-r.position).dot(along)
		if edge>start:road_section(i,r.position+along*start,edge-start,r.size.dot(across),vertical)
		var near:float=(gap.position-r.position).dot(across)
		var far:float=(r.end-gap.end).dot(across)
		if near>0.:road_section(i,r.position+along*edge,gap.size.dot(along),near,vertical,false)
		if far>0.:road_section(i,r.position+along*edge+across*(r.size.dot(across)-far),gap.size.dot(along),far,vertical,false)
		start=maxf(start,edge+gap.size.dot(along))
	if start<length:road_section(i,r.position+along*start,length-start,r.size.dot(across),vertical)

func road_section(i:int,origin:Vector2,length:float,width:float,vertical:bool,markings:=true):
	var along:=Vector2.DOWN if vertical else Vector2.RIGHT
	var across:=Vector2.RIGHT if vertical else Vector2.DOWN
	var angle:=-PI*.5 if vertical else 0.
	var height:=.024+.003*i
	for segment in ceili(length*.5):
		var step:=2.*segment
		var span:=minf(2.,length-step)
		var pos:=origin+along*step
		var tile:=Transform3D(Basis.IDENTITY.scaled(Vector3(width*.5,1.,span*.5) if vertical else Vector3(span*.5,1.,width*.5)),Vector3(pos.x,height,pos.y))
		if not batches.has("Road"):batches.Road=[]
		batches.Road.append(tile)
		if not markings or belongs(pos+along+across*width*.5,roads,.45,i):continue
		if segment%3!=0:
			var p:=pos+across*(width*.5-.09)
			batch("Dash",p.x,p.y,minf(span*.76,1.),angle,height)
		for side in [-1,1]:
			var p:=pos+across*(.22 if side<0 else width-.22)
			if belongs(p+along,roads,.34,i):continue
			batch("Edge",p.x,p.y,span*.5,angle,height)
			p+=across*(side*.31)
			if seed_gen.randf()>.29:
				var curb:=p+(across*.15 if vertical else Vector2.ZERO)
				batch("Curb",curb.x,curb.y,span*.5,angle,height)
			else:batch("Rubble",p.x,p.y,.61,angle,height+.022)
			for j in 4:
				var bit:=p+along*rand(0.,span)+across*rand(-.45,.45)
				batch("Leaves" if j%2 else "Straw",bit.x,bit.y,rand(.35,1.27),angle,height+.018)
		if segment%3==1:
			var p:=pos+along+across*rand(.48,width-.48)
			batch("Crack",p.x,p.y,rand(.63,1.16),angle,height+.013)

func building(room:Dictionary,r:Rect2):
	var shell:=unique("Shell_"+room.id,r.position.x,r.position.y)
	var walls:=unique("Front_"+room.id,r.position.x,r.position.y)
	var cap:=unique("Cover_"+room.id,r.position.x,r.position.y)
	for part in [shell,walls,cap]:hide_when_near(part)
	if room.has("shutter"):
		winch=preload("res://scripts/relay/winch.gd").new()
		winch.setup(self,grid_rect(room.shutter))
	var door:=grid_rect(room.door).get_center()
	if room.locked:
		var lock:=unique("Locked",door.x,door.y)
		gates[room.id]=lock
	lamp(Vector3(door.x,1.71,door.y+.68),"ffc078",1.58,3.63)
	lamp(Vector3(r.get_center().x,1.94,r.get_center().y),"f3c58b" if room.id=="cottage" else "98cbcb",1.41,r.size.x*.64)
	structures.append({"grid":r,"shell":shell,"walls":walls,"cap":cap,"amount":0.})
	for j in 25:
		var x:=rand(r.position.x,r.end.x)
		var z:=rand(r.end.y+.02,r.end.y+.83)
		if absf(x-door.x)<1.25:continue
		batch("Rubble" if j%4==0 else "Grass",x,z,rand(.23,.69))

func obstruction(r:Rect2):
	var inside:=belongs(r.get_center(),plots)
	var axis:=Vector2.RIGHT if r.size.x>=r.size.y else Vector2.DOWN
	var total:=maxf(r.size.x,r.size.y)
	var across:=minf(r.size.x,r.size.y)
	if inside:
		var shelf:=unique("Barrier",r.get_center().x,r.get_center().y)
		shelf.scale=Vector3(total/2.,1.,across/.43)
		return
	var n:=ceili(total/2.)
	for i in n:
		var p:=r.get_center()+axis*(float(i)+.5-n*.5)*total/n
		var piece:=unique("Barrier",p.x,p.y)
		piece.rotation.y=-PI*.5 if axis==Vector2.DOWN else 0.
		piece.scale=Vector3(total/n*.49,1.,across/.43)
		batch("Rubble",p.x+.22,p.y+.42,.41)

func edges(extent:Vector2):
	for dim in [0,1]:
		for side in [0,1]:
			for i in range(0,int(extent[dim]),2):
				var p:=Vector2(i+1,.25 if side==0 else extent[1-dim]-.25)
				if dim==1:p=Vector2(p.y,p.x)
				var fence:=unique("Fence",p.x,p.y)
				fence.rotation.y=-PI*.5 if dim==1 else 0.
				if side:hide_when_near(fence)
	for i in 360:
		var p:=Vector2(rand(-22,extent.x+22),rand(-22,extent.y+22))
		if Rect2(Vector2.ZERO,extent).grow(2.5).has_point(p):continue
		var id=["Snag","Oak","Spruce","Fir","Maple","Snag"][i%6]
		var s:=rand(.84,1.79)
		if Rect2(Vector2.ZERO,extent).grow(12.).has_point(p) and (p.x>extent.x or p.y>extent.y):
			occluder(id,p,s)
		else:batch(id,p.x,p.y,s,rand(0,TAU))

func highway():
	# Outside the fence: an interrupted convoy, a second lane, and a dead transformer.
	for i in range(-28,80,2):
		for z in [42,44]:batch("Road",i,z,1.,0.,.024)
		batch("Dash",i,43.87,1.,0.,.024)
		batch("Edge",i,42.19,1.,0.,.024)
		batch("Edge",i,45.74,1.,0.,.024)
	for v in [[1.,42.96,-.1],[8.6,44.7,.28],[15.2,43.05,.03],[30.8,44.87,.12],
			  [40.5,42.98,.02],[51.8,6.,1.56],[-3.3,31.8,1.26],[-2.8,35.5,1.66]]:
		var van:=occluder("Van",Vector2(v[0],v[1]),.99)
		van.rotation.y=v[2]
	for v in [[-4.,40.3],[9.1,40.3],[21.8,40.3],[34.1,40.3],[46.4,40.3]]:
		occluder("Pole",Vector2(v[0],v[1]))
		lamp(Vector3(v[0],2.26,v[1]+1.25),"ffb253",2.05,4.87)
	for p in [[4.,30.],[20.,32.8],[37.2,33.1],[42.3,14.2],[46.5,7.59],[10.6,11.]]:
		occluder("Sign",Vector2(p[0],p[1]),.76)
	for p in [[-3.,12.],[-4.7,17.],[1.22,-3.],[7.,-2.5],[18.,-4.],[36.,-6.8],[56.,15.],[55.,36.]]:
		batch("Freight",p[0],p[1],1.,rand(-.15,.15))
	for p in [[2.6,5.4],[9.,4.6],[4.,11.6],[13.,6.],[36.2,34.6],[43.2,15.4]]:
		for j in 38:
			var x=rand(-2.5,2.5)+p[0]
			var z=rand(-2.5,2.5)+p[1]
			batch("Leaves" if j%2 else "Dry",x,z,rand(.37,.83),rand(0.,TAU))

# 沿已经通过视线检测的线段揭开屋顶，止于房间外沿。
func doorway_span(target:Vector2,foot:Vector2)->Vector2:
	for house in structures:
		var r:Rect2=house.grid
		if r.has_point(target) and foot.x>r.end.x and winch!=null and geometry.shutter==null:
			var side:Vector2=(foot-target)*((r.end.x-target.x)/(foot.x-target.x))
			if winch.extent.grow(.06).has_point(target+side):
				return Vector2(48.*(side.x-side.y),24.*(side.x+side.y))
		if r.has_point(target) and foot.y>r.end.y:
			var delta:Vector2=(foot-target)*((r.end.y-target.y)/(foot.y-target.y))
			return Vector2(48.*(delta.x-delta.y),24.*(delta.x+delta.y))
	return Vector2.ZERO

func update_field(dt:float):
	var player=arena.player
	var cam:Camera2D=player.camera
	var center:=flat(cam.get_screen_center_position())
	camera.size=arena.get_viewport_rect().size.y/(CELL*cam.zoom.y)
	camera.position=center+EYE.normalized()*54.
	camera.look_at(center)
	var pos:Vector2=player.global_position
	hero.position=flat(pos)+Vector3.UP*.059
	cutouts[0]=Vector4(hero.position.x,hero.position.y,hero.position.z,78.)
	shadow.position=flat(pos)+Vector3.UP*.088
	people.sync(dt)
	patches.sync(self)
	for pair in people.visitors:
		if is_instance_valid(pair[0]):
			var p:Vector2=pair[0].global_position
			pair[1].visible=pair[1].visible and geometry.scenery.visible_at(p) and arena.clear_line(pos,p,1)
	people.reveal_player()
	var count:=1
	var foot:=Vector2(hero.position.x,hero.position.z)
	# Only the simulation can reveal an actor. Never make a hidden actor cut a hole.
	for record in people.views.values():
		var unit=record.fig
		if not unit.visible or record.hp<=0. or count>=cutouts.size():continue
		var pt:Vector3=unit.position
		cutouts[count]=Vector4(pt.x,pt.y,pt.z,86.*unit.scale.y)
		openings[count]=doorway_span(Vector2(pt.x,pt.z),foot)
		count+=1
	mask.set_shader_parameter("openings",openings)
	mask.set_shader_parameter("actors",cutouts)
	mask.set_shader_parameter("actor_count",count)
	for house in structures:
		var r:Rect2=house.grid
		var inside:=r.grow(8./48.).has_point(foot)
		house.amount=move_toward(house.amount,1. if inside else 0.,dt*10.)
		for part in [house.walls,house.cap]:
			part.transparency=house.amount
			part.visible=house.amount<.999
	for id in gates:gates[id].visible=geometry.doors.has(id)
	if winch!=null:winch.update(self,dt)
	var night:=phase==2
	personal.position=hero.position+Vector3(.72,1.64,.63)
	personal.light_energy=.86 if night else .71
	flash.position=people.flash_point()
	flash.light_energy=pulse*(0. if arena.player.handling!=null and arena.player.handling.impacts.fx.dim else 3.7)
	pulse=move_toward(pulse,0.,dt*32.)
	if night:
		var enhanced:bool=arena.darkness.color.r>.38
		env.ambient_light_energy=.63 if enhanced else .24
		env.ambient_light_color=Color("96c6ab") if enhanced else Color("8ca8c9")
	beam.visible=is_instance_valid(player.tactical) and player.tactical.light.enabled
	if beam.visible:
		var aim:Vector2=pos.direction_to(player.get_global_mouse_position())
		# The roof cutaway can hide an opaque wall mesh. Use the same
		# obstruction as the floor light, even while that wall is invisible.
		var end:=pos+aim*280.
		var query:=PhysicsRayQueryParameters2D.create(pos,end,1)
		var hit:Dictionary=player.get_world_2d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():end=hit.position
		var reach:=flat(end)-flat(pos)
		if reach.length_squared()<.04:
			beam.hide()
			return
		var dir:=reach.normalized()
		var gap:=minf(.6,reach.length()*.32)
		beam.position=hero.position+Vector3.UP*1.26+dir*gap
		beam.spot_range=maxf(.2,reach.length()-gap+.17)
		beam.spot_angle=clampf(115./beam.spot_range,15.,32.)
		beam.look_at(beam.position+dir-Vector3.UP*.32)
