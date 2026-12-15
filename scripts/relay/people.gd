extends RefCounted
## A mirror of the active simulation. No new colliders, targeting or visibility queries.
const Library=preload("res://assets/runtime/relay/people.glb")
const Feedback=preload("res://scripts/relay/warnings.gd")
const Figure=preload("res://scripts/relay/hiker.gd")
const Roles={"basic":"Drifter","fast":"Runner","armored":"Bulwark","ranged":"Spore","boss":"Hulk"}
const Builds={"basic":Vector3(.87,.91,.89),"fast":Vector3(.71,.85,.8),"armored":Vector3(1.14,1.02,1.08),
	"ranged":Vector3(.94,.9,.93),"boss":Vector3(1.47,1.26,1.37)}
const Gear={"rifle_basic":0,"rifle_advanced":0,"scatter_basic":1,"scatter_advanced":1,"sniper_basic":2,
	"sniper_advanced":2,"knife_basic":3,"knife_advanced":3,"energy_blade":4,"energy_blade_advanced":4,"trade_blade":5}
var views:={}
var visitors:=[]
var carried:MeshInstance3D
var cell:MeshInstance3D
var socket:MeshInstance3D
var stage
var stride:=0.
var roll:=0.
var hit:=0.
var cooldown:=0.
var recoil:=0.
var health:=0.
var last_pos:=Vector2.ZERO

func setup(world):
	stage=world
	var library=Library.instantiate()
	for part in library.get_children():
		if part is MeshInstance3D:stage.parts[part.name]=part.mesh
	library.free()
	var hero=stage.hero
	for child in stage.arena.get_children():
		if child.get_script()==preload("res://scripts/game/session/survivor_encounter.gd"):
			add_visitor(child)
	carried=hero.piece(stage.parts.Carry0,Vector3.ZERO)
	cell=hero.piece(stage.parts.PowerCell,Vector3.ZERO)
	socket=hero.piece(stage.parts.Sensor,Vector3.ZERO)
	last_pos=stage.arena.player.position
	health=stage.arena.state.player.vitals.hp

func add_visitor(child:Node):
	if not is_instance_valid(child) or child.is_queued_for_deletion():return
	child.modulate.a=0.
	var guest=Figure.new()
	stage.add_child(guest)
	guest.build(stage.parts,"Visitor")
	guest.scale=Vector3.ONE*.81
	visitors.append([child,guest])

func direction(vector:Vector2)->Vector2:
	return stage.projection.world_to_logical(vector+stage.projection.origin)

func update_hero(dt:float):
	var arena=stage.arena
	var player=arena.player
	var hero=stage.hero
	var visual=player.visual
	var motion:Vector2=player.position-last_pos
	last_pos=player.position
	var velocity:Vector2=player.get_real_velocity()
	if motion.length_squared()>40000:velocity=Vector2.ZERO
	var face:=direction(visual.aim).normalized()
	stride=move_toward(stride,minf(1.46,velocity.length()/180.),dt*12.)
	var hp:float=arena.state.player.vitals.hp
	if hp<health:hit=1.
	health=hp
	if player.cooldown>cooldown:recoil=1.
	cooldown=player.cooldown
	recoil=move_toward(recoil,0.,dt*7.)
	hit=move_toward(hit,0.,dt*5.)
	roll=move_toward(roll,1. if visual.dodging else 0.,dt*12.)
	var forward:=direction(velocity).normalized()
	var travel:=Vector2(-face.cross(forward),face.dot(forward))
	hero.aim(face,stride,dt,travel,roll*.22)
	var lift:float=hero.body.position.y
	hero.body.rotation.x=roll*.41-hit*.19
	hero.body.position.z=-sin(hero.body.rotation.x)*.59
	hero.head.position.y=1.142+lift
	hero.head.position.z=roll*.23-hit*.11
	hero.head.rotation.x=roll*.38-hit*.17+(.23 if visual.charging else 0.)
	hero.rotation.x=1.45 if hp<=0 else 0.
	var gear:int=Gear.get(player.item().get("definition_id",""),-1)
	carried.visible=gear>=0
	cell.visible=visual.charging
	socket.visible=gear>=0 and gear<3 and visual.attachment.visible
	if gear<0:return
	carried.mesh=stage.parts["Carry"+str(gear)]
	var close:=gear>=3
	var kick:=recoil*(1.29 if close else .139)
	pose_gear(hero,carried,close,kick,roll,visual.charging)
	if cell.visible:
		cell.position=Vector3(-.124,.879+lift,.288)
		hero.grasp(0,cell.position+Vector3(-.019,-.054,0))
	socket.position=carried.transform*Vector3(0,.108,.166)
	socket.rotation=carried.rotation

func pose_gear(fig,item:MeshInstance3D,close:bool,kick:=0.,dodge:=0.,charging:=false):
	var lift:float=fig.body.position.y
	if close:
		item.position=Vector3(.218-.21*kick,.901+lift+.066*kick,.31+.06*kick)
		item.rotation=Vector3(-.27-kick*.42,.23-kick,.1)
		fig.grasp(1,item.position)
	else:
		var resting:=1. if charging else dodge
		item.position=Vector3(.043,.975+lift-.124*resting,.248-.31*kick)
		item.rotation=Vector3(.48*resting-.05-kick,-.093-.66*resting,0.)
		fig.grasp(1,item.transform*Vector3(.016,-.066,-.013))
		if not charging:fig.grasp(0,item.transform*Vector3(-.056,-.059,.094))

func create(actor,infected:bool)->Dictionary:
	var role:String=Roles[actor.kind] if infected else "Warden"
	var fig=Figure.new()
	stage.add_child(fig)
	fig.build(stage.parts,role)
	fig.scale=Builds[actor.kind] if infected else Vector3.ONE*.82
	fig.phase=fmod(float(actor.get_instance_id()%79),TAU)
	var shade:=MeshInstance3D.new()
	shade.mesh=stage.shadow.mesh
	shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(shade)
	var prop:MeshInstance3D
	if not infected:
		prop=fig.piece(stage.parts.Carry0,Vector3(.053,.98,.48))
	return {"fig":fig,"shadow":shade,"prop":prop,"dead":0.,"wind":0.,"hurt":0.,"hp":0.}

func sync_actor(actor,infected:bool,dt:float,alive:Dictionary):
	if not is_instance_valid(actor) or actor.is_queued_for_deletion():return
	var key:int=actor.get_instance_id()
	var visual=actor.art_visual if infected else actor.visual
	if not is_instance_valid(visual):return
	visual.modulate.a=0.
	if infected:actor.self_modulate.a=0.
	var shown:bool=actor.is_visible_in_tree() and visual.visible
	if not shown and not views.has(key):return
	if not views.has(key):views[key]=create(actor,infected)
	alive[key]=true
	var v:Dictionary=views[key]
	var fig=v.fig
	fig.visible=shown
	v.shadow.visible=shown
	if not shown:return
	fig.position=stage.flat(actor.global_position)+Vector3.UP*.04
	v.shadow.position=fig.position+Vector3.UP*.036
	var hp:float=actor.record().vitals.hp if infected else actor.data().get("hp",0.)
	var dead:=hp<=0.
	if hp<v.hp:v.hurt=1.
	v.hp=hp
	v.hurt=move_toward(v.hurt,0.,dt*5.)
	v.dead=move_toward(v.dead,1. if dead else 0.,dt*3.7)
	var facing:Vector2=Feedback.facing(actor,actor.record()) if infected else visual.aim
	var speed:=0. if dead else minf(actor.velocity.length()/105.,1.5)
	if infected:
		if actor.kind=="fast":speed*=1.12
		elif actor.kind in ["armored","boss"]:speed*=.82
	fig.aim(direction(facing),speed,dt)
	if not infected:
		var gear:Dictionary=stage.arena.state.items.get(actor.data().get("weapon_instance",""),{})
		var index:int=Gear.get(gear.get("definition_id",""),-1)
		v.prop.visible=index>=0
		if index>=0:
			v.prop.mesh=stage.parts["Carry"+str(index)]
			pose_gear(fig,v.prop,index>=3)
		return
	var data:Dictionary=actor.record()
	var calling:bool=data.call_left>0.
	var striking:bool=data.cooldown>float(actor.spec.interval)-.21 and not dead and not calling
	var winding:bool=not dead and (data.attack_left>0. or calling)
	v.wind=move_toward(v.wind,1. if winding else 0.,dt*7.)
	var progress:=1.-clampf(data.attack_left/actor.spec.windup,0.,1.)
	var release:=clampf((actor.spec.interval-data.cooldown)/.21,0.,1.) if striking else 0.
	var impact:=sin(release*PI)
	var lift:float=v.wind*(.34+.66*progress)
	var pitch:float=.17+.34*impact-v.hurt*.26
	var reach:=1.12
	var raise:=.85
	var spread:=0.
	if calling:
		pitch-=.5*v.wind
		raise=1.42
		spread=.28*v.wind
	elif actor.kind=="ranged":
		pitch-=lift*.44
		reach=.52
		raise=.6
		spread=.79*lift
	elif actor.kind=="fast":
		pitch+=.35-lift*.16
		reach=1.34
		spread=.44*lift
	elif actor.kind in ["armored","boss"]:
		pitch+=.09-lift*.49
		raise=1.72
		spread=.33*lift
	else:
		pitch-=lift*.25
		spread=.23*lift
	fig.body.rotation.x=pitch
	fig.body.position.z=-sin(pitch)*.63
	fig.head.position.z=.16+sin(pitch)*.49
	fig.head.position.y-=absf(pitch)*.14
	fig.head.rotation=Vector3(pitch*.4,0.,-.13)
	for i in 2:
		var arm=fig.arms[i]
		arm.position.z=sin(pitch)*.44
		arm.rotation.z=spread*(1. if i else -1.)
		arm.rotation.x-=lerpf(reach if i==0 else reach*.54,1.62,impact)+lift*raise
	fig.rotation.x=1.54*v.dead
	fig.position.y+=.17*v.dead
	fig.scale.y=Builds[actor.kind].y*(1.-.26*v.dead)

func sync_fallen(alive:Dictionary):
	var blood=stage.arena.blood_visual
	if not is_instance_valid(blood):return
	for source in blood.corpses.values():
		if not is_instance_valid(source):continue
		var key:int=source.get_instance_id()
		alive[key]=true
		source.modulate.a=0.
		if not views.has(key):
			var v:=create(source,true)
			views[key]=v
			v.dead=1.
			v.fig.position=stage.flat(source.global_position)+Vector3.UP*.21
			v.fig.rotation.x=1.54
			v.fig.scale.y*=.74
			v.shadow.position=v.fig.position-Vector3.UP*.14
		var visible_here:bool=source.is_visible_in_tree()
		if "geometry" in stage:visible_here=visible_here and stage.geometry.scenery.visible_at(source.global_position)
		views[key].fig.visible=visible_here
		views[key].shadow.visible=visible_here

func sync(dt:float):
	update_hero(dt)
	for pair in visitors:
		var guest=pair[1]
		guest.visible=is_instance_valid(pair[0]) and pair[0].is_visible_in_tree()
		if guest.visible:
			guest.position=stage.flat(pair[0].position)+Vector3.UP*.04
			guest.aim(direction(pair[0].position.direction_to(stage.arena.player.position)),0.,dt)
	var alive:={}
	if "residents" in stage.arena:
		for actor in stage.arena.residents:sync_actor(actor,false,dt,alive)
	for actor in stage.arena.targets:sync_actor(actor,true,dt,alive)
	sync_fallen(alive)
	for key in views.keys():
		if not alive.has(key):
			views[key].fig.queue_free()
			views[key].shadow.queue_free()
			views.erase(key)
