extends RefCounted
## A mirror of the active simulation. No new colliders, targeting or visibility queries.
const Library=preload("res://assets/runtime/relay/people.glb")
const Feedback=preload("res://scripts/relay/warnings.gd")
const Figure=preload("res://scripts/relay/hiker.gd")
# The same rear face on all three carry meshes meets the jacket in chest space.
const SHOULDER_CONTACT:=Vector3(.126,1.055,.135)
const GRIPS:Array[Vector3]=[Vector3(-.038,-.045,.153),Vector3(.018,-.057,-.019)]
const Equipment=preload("res://scripts/relay/armory_models.gd")
const Parts=preload("res://scripts/relay/infected_parts.gd")
const Roles={"courier":"Drifter","spitter":"Spore","pavise":"Drifter","basic":"Drifter","fast":"Runner","armored":"Bulwark","ranged":"Spore","boss":"Hulk"}
const Builds={"courier":Vector3(.88,.95,.88),"spitter":Vector3(1.02,.95,1.),"pavise":Vector3(1.,1.03,1.),"basic":Vector3(.87,.91,.89),"fast":Vector3(.71,.85,.8),"armored":Vector3(1.14,1.02,1.08),
	"ranged":Vector3(.94,.9,.93),"boss":Vector3(1.47,1.26,1.37)}
const Gear={"arc":0,"pulse":0,"lance":2,"rifle_basic":0,"rifle_advanced":0,"scatter_basic":1,"scatter_advanced":1,"sniper_basic":2,
	"sniper_advanced":2,"knife_basic":3,"knife_advanced":3,"energy_blade":4,"energy_blade_advanced":4,"trade_blade":5}
var shots=preload("res://scripts/relay/shot_trails.gd").new()
var traces=preload("res://scripts/relay/traces.gd").new()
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
var last_shot:=0
var recoil:=0.
var charge_hand:=0.
var strike_duration:=0.
var trail=preload("res://scripts/relay/swing_trail.gd").new()
var health:=0.
var last_pos:=Vector2.ZERO
var held_id:=""
var fall:=0.
var crowded:=false
var prints:Array[MeshInstance3D]=[]
var print_time:=0.
var evading:=false

func setup(world):
	stage=world
	traces.setup(stage)
	trail.setup(stage)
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
	# Two flattened boot silhouettes reuse the ground shadow material.
	for boot in hero.boots:
		var mark:=MeshInstance3D.new()
		mark.mesh=boot.mesh
		mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mark.material_override=stage.shadow.mesh.material
		mark.hide()
		stage.add_child(mark)
		prints.append(mark)
	last_pos=stage.arena.player.position
	health=stage.arena.state.player.vitals.hp
	fall=1. if health<=0 else 0.
	held_id=stage.arena.player.item().get("id","")
	cooldown=stage.arena.player.cooldown

func add_visitor(child:Node):
	if not is_instance_valid(child) or child.is_queued_for_deletion():return
	for pair in visitors:
		if pair[0]==child:return
	child.modulate.a=0.
	var guest=Figure.new()
	stage.add_child(guest)
	guest.build(stage.parts,"Visitor")
	guest.scale=Vector3.ONE*.81
	visitors.append([child,guest])

func direction(vector:Vector2)->Vector2:
	return stage.projection.world_to_logical(vector+stage.projection.origin)

func foot_marks(dodging:bool,motion:Vector2,dt:float):
	print_time=maxf(0.,print_time-dt)
	if motion.length_squared()>40000. or health<=0.:
		print_time=0.
	elif dodging and not evading and motion.length_squared()>.01:
		print_time=.24
		var delta:Vector3=stage.flat(last_pos)-stage.flat(last_pos-motion)
		for i in prints.size():
			var mark:=prints[i]
			var boot:MeshInstance3D=stage.hero.boots[i]
			mark.transform=stage.hero.transform*stage.hero.lower.transform*boot.transform
			mark.position-=delta
			mark.position.y=stage.shadow.position.y+.012
			mark.scale.y=.05
	# A key event can precede the first physics displacement by a render frame.
	evading=dodging and (evading or motion.length_squared()>.01)
	for mark in prints:
		mark.visible=print_time>0.
		if mark.visible:mark.transparency=1.-print_time/.24

# Local center of the front face on each voxel mesh (one voxel = .025).
func tip(mesh:Mesh)->Vector3:
	return Vector3(0.,.0125,mesh.get_aabb().end.z)

func flash_point()->Vector3:
	return carried.to_global(tip(carried.mesh))

# Use the current input heading and physics position, even if the last
# rendered pose is still looking the other way. No camera or zoom dependency.
func gear_mesh(definition:String,slot:int)->Mesh:
	return Equipment.mesh(definition) if definition in ["lance","arc","pulse"] else stage.parts["Carry"+str(slot)]

func shot_origin(aim:Vector2)->Vector2:
	var player=stage.arena.player
	var gear:int=Gear.get(player.item().get("definition_id",""),-1)
	if gear<0 or gear>=3:return player.aim_origin()
	var mesh:Mesh=gear_mesh(player.item().definition_id,gear)
	var hero=stage.hero
	var local:Vector3=hero.upper.transform*carried.transform*tip(mesh)
	if not carried.visible or carried.mesh!=mesh:
		# Switching and firing can share a physics tick before the new pose.
		local=Vector3(.121,.855,.244)+tip(mesh)
	var face:=direction(aim)
	var offset:Vector3=(hero.scale*local).rotated(Vector3.UP,atan2(face.x,face.y))
	offset.y+=hero.position.y
	return player.global_position+project_offset(offset)

func project_offset(offset:Vector3)->Vector2:
	var ground:Vector2=stage.projection.logical_vector_to_world(Vector2(offset.x,offset.z)*stage.projection.logical_cell)
	return ground-Vector2.DOWN*offset.y*stage.CELL*cos(PI/6.)

func update_hero(dt:float):
	var arena=stage.arena
	var player=arena.player
	var hero=stage.hero
	var visual=player.visual
	var motion:Vector2=player.position-last_pos
	last_pos=player.position
	var velocity:Vector2=player.get_real_velocity()
	if motion.length_squared()>40000:
		stride=0.
		hero.gait=Figure.Stride.new()
		velocity=Vector2.ZERO
	var face:=direction(visual.aim).normalized()
	stride=move_toward(stride,minf(1.46,velocity.length()/180.),dt*12.)
	var hp:float=arena.state.player.vitals.hp
	if hp<health:hit=1.
	health=hp
	foot_marks(visual.dodging,motion,dt)
	var item:Dictionary=player.item()
	var next_id:String=item.get("id","")
	var gear:int=Gear.get(item.get("definition_id",""),-1)
	var close:=gear>=3
	# Cooldown belongs to the actor and can outlive the action or the item.
	var changed:=next_id!=held_id
	held_id=next_id
	var interrupted:bool=hp<=0. or gear<0 or visual.dodging or visual.charging
	if not close or interrupted or changed or not arena.state.player.combat.melee:
		strike_duration=0.
	if interrupted:
		recoil=0.
	elif close:
		if arena.state.player.combat.melee and player.cooldown>cooldown:
			strike_duration=player.cooldown
		recoil=clampf(player.cooldown/strike_duration,0.,1.) if strike_duration>0. else 0.
	else:
		if changed:recoil=0.
		if player.cooldown>cooldown or player.shot_serial!=last_shot:recoil=1.
		recoil=move_toward(recoil,0.,dt*7.)
	hero.gait.strike(1.-recoil if close else 1.)
	last_shot=player.shot_serial
	cooldown=player.cooldown
	hit=move_toward(hit,0.,dt*5.)
	fall=move_toward(fall,1. if hp<=0. else 0.,dt*3.8)
	roll=move_toward(roll,1. if visual.dodging and hp>0. else 0.,dt*12.)
	# The diamond projection covers twice the ground along the screen Y axis.
	var walk:=direction(velocity)
	hero.gait.evading=visual.dodging
	hero.gait.ground_speed=walk.length()/stage.projection.logical_cell if not visual.dodging else 0.
	var depth:=walk.length()*sqrt(2.)/maxf(.001,velocity.length())-1.
	hero.gait.depth=lerpf(hero.gait.depth,clampf(depth,0.,1.),1.-exp(-dt*17.))
	var forward:=walk.normalized()
	var travel:=Vector2(-face.cross(forward),face.dot(forward))
	hero.gait.hold(gear>=0 and not close and hp>0.,arena.state.player.combat.aiming,visual.charging or visual.dodging,dt)
	# 握枪的肩先承受后坐，充能时视线跟随左手。换武器清掉上一把的动作。
	if changed or close or hp<=0.:charge_hand=0.
	else:charge_hand=move_toward(charge_hand,1. if visual.charging else 0.,dt*7.5)
	var down:=smoothstep(.15,1.,fall)
	hero.gait.fallen=down
	var collapse:=sin(PI*fall)
	var crouch:=maxf(roll*.19,collapse*.18)
	hero.aim(face if fall==0. else Vector2.ZERO,stride*(1.-fall),dt,travel,crouch,recoil>(.55 if close else 0.) or arena.state.player.combat.aiming)
	var shove:=0. if close else recoil*recoil*.053
	hero.react(roll*.33-hit*.19-shove+.24*collapse)
	hero.head.rotation.x+=.23*charge_hand+.14*collapse
	hero.rotation.x=-1.51*down
	# The stage sets the foot anchor on every frame, including during recovery.
	hero.position.y+=down*.218
	# 地面投影从靴底移到背部，按身体朝向拉长。只调整此角色实例。
	var shade:MeshInstance3D=stage.shadow
	shade.position+=Vector3.FORWARD.rotated(Vector3.UP,hero.rotation.y)*(.58*down)
	shade.rotation.y=hero.rotation.y if down>0. else 0.
	shade.scale=Vector3(1.,1.,1.+down*1.12)
	carried.visible=gear>=0 and hp>0.
	cell.visible=carried.visible and not close and visual.charging
	socket.visible=carried.visible and not close and visual.attachment.visible
	if not carried.visible:return
	carried.mesh=gear_mesh(item.definition_id,gear)
	var kick:=0. if close else recoil*.139
	pose_gear(hero,carried,close,kick,roll,charge_hand>0.)
	if charge_hand>0.:
		# 从护木下方撤手，经过腰侧，再托住电芯。松开时沿原路径回握。
		var progress:=smoothstep(0.,1.,charge_hand)
		var palm:Vector3=carried.transform*GRIPS[0]
		var port:Vector3=carried.transform*Vector3(-.056,-.167,.055)
		var goal:=palm.lerp(port,progress)+Vector3(-.125,-.114,-.104)*sin(PI*progress)
		var shoulder:Vector3=hero.arms[0].position
		goal=shoulder+(goal-shoulder).limit_length(.25+Figure.PALM.length()-.002)
		hero.grasp(0,goal)
		cell.basis=carried.basis
		cell.position=goal+cell.basis*Vector3(.019,.054,0.)
	if socket.visible:
		socket.position=carried.transform*Vector3(0,.108,.166)
		socket.basis=carried.basis
		socket.transparency=0. if visual.attachment.self_modulate==Color.WHITE else .47

func pose_gear(fig,item:MeshInstance3D,close:bool,kick:=0.,dodge:=0.,charging:=false):
	var running:float=0. if fig.gait.braced else fig.gait.run
	var swing:float=fig.gait.push*(.4+running*.6)
	var weight:float=fig.gait.sway
	if close:
		var extend:float=fig.gait.reach_weight
		var cross:float=fig.gait.follow
		var settle:float=fig.gait.recover
		swing*=1.-maxf(extend,cross)
		item.position=Vector3(.236,.894-.062*swing,.286-.128*swing)
		item.position+=Vector3(-.057,.13,.184)*extend+Vector3(-.324,-.076,-.006)*cross
		item.position+=Vector3(.084,-.068,-.085)*settle+Vector3(-.21,.066,.06)*kick
		item.rotation=Vector3(-.29+swing*.47,.21,.085+weight*.094)
		item.rotation+=Vector3(-.40,-.27,-.25)*extend+Vector3(.64,-1.27,-.71)*cross
		item.rotation+=Vector3(.21,.37,.19)*settle-Vector3(.42,1.,0.)*kick
		var shoulder:Vector3=fig.arms[1].position
		item.position=shoulder+(item.position-shoulder).limit_length(.25+Figure.PALM.length()-.001)
		fig.grasp(1,item.position)
	else:
		# Compose the prop in the actor's facing frame, then express it in
		# chest space. Both wrists use this same transform, including on turns.
		var focus:float=fig.gait.focus
		var rest:float=maxf(maxf(fig.gait.tuck,dodge),fig.gait.run_lowering*.65)
		var inverse:Basis=fig.upper.basis.transposed()
		# Recoil only animates the current pose. Only aim can raise it.
		var offset:=Vector3(.121+.014*weight,-.201+.014*swing,.244-.023*swing)
		offset+=Vector3(.019,-.047,-.042)*rest
		offset+=Vector3(0.,.04,-.29)*kick
		var tilt:=Vector3(.022*(1.-focus)+.64*rest-kick-.037*swing,-.74*rest,weight*.051)
		item.basis=inverse*Basis.from_euler(tilt)
		var low:=Vector3(0.,1.056,0.)+inverse*offset
		var rear:=Vector3(0.,0.,item.mesh.get_aabb().position.z)
		var raised:=SHOULDER_CONTACT-item.basis*rear
		item.position=low.lerp(raised,focus)
		# Adjust the whole prop at the reach boundary so a hand can't slip
		# off during a hard pivot, even when the elbows are fully extended.
		for i in 2:
			if i==0 and charging:continue
			var center:Vector3=fig.arms[i].position-item.basis*GRIPS[i]
			item.position=center+(item.position-center).limit_length(.25+Figure.PALM.length()-.005)
		fig.grasp(1,item.transform*GRIPS[1])
		if not charging:fig.grasp(0,item.transform*GRIPS[0])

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
	var view:={"fig":fig,"shadow":shade,"prop":prop,"dead":0.,"wind":0.,"hurt":0.,"hp":0.,"alert":0.}
	if infected and actor.kind=="courier":view.pack=fig.piece(Parts.pack(),Vector3(0.,1.,-.35))
	if infected and actor.kind=="spitter":view.sac=fig.piece(Parts.throat(),Vector3(0.,1.,.17))
	return view

func overlaps_player(point:Vector2)->bool:
	var relative:Vector2=point-stage.arena.player.global_position
	return absf(relative.x)<38. and relative.y>-43. and relative.y<68.

# Apply after each map has culled its hidden visitors. Only the player is outlined.
func reveal_player(obstructed:=false):
	if not crowded:
		for pair in visitors:
			if pair[1].visible and overlaps_player(pair[0].global_position):
				crowded=true
				break
	stage.hero.reveal((crowded or obstructed) and fall==0.)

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
	if not dead and not crowded: crowded=overlaps_player(actor.global_position)
	if hp<v.hp:v.hurt=1.
	v.hp=hp
	v.hurt=move_toward(v.hurt,0.,dt*5.)
	v.dead=move_toward(v.dead,1. if dead else 0.,dt*3.7)
	var facing:Vector2=Feedback.facing(actor,actor.record()) if infected else visual.aim
	var speed:=0. if dead else minf(actor.velocity.length()/105.,1.5)
	if infected:
		if actor.kind=="fast":speed*=1.12
		elif actor.kind in ["armored","boss"]:speed*=.82
	var face:=direction(facing).normalized()
	if infected:
		fig.aim(face,speed,dt)
	else:
		var gear:Dictionary=stage.arena.state.items.get(actor.data().get("weapon_instance",""),{})
		var index:int=Gear.get(gear.get("definition_id",""),-1)
		fig.gait.hold(index>=0 and index<3 and not dead,actor.cooldown>0.,false,dt)
		var walk:=direction(actor.velocity).normalized()
		fig.aim(face,speed,dt,Vector2(-face.cross(walk),face.dot(walk)))
		v.prop.visible=index>=0 and not dead
		if index>=0:
			v.prop.mesh=gear_mesh(gear.definition_id,index)
			pose_gear(fig,v.prop,index>=3,clampf((actor.cooldown-.22)/.13,0.,1.)*.13)
		fig.react(-v.hurt*.14)
		return
	var data:Dictionary=actor.record()
	var calling:bool=data.call_left>0. and not dead
	v.alert=move_toward(v.alert,1. if data.alerted and not dead else 0.,dt*5.)
	var striking:bool=data.cooldown>float(actor.spec.interval)-.21 and not dead and not calling
	var winding:bool=not dead and (data.attack_left>0. or calling)
	v.wind=move_toward(v.wind,1. if winding else 0.,dt*7.)
	var progress:=1.-clampf(data.attack_left/actor.spec.windup,0.,1.)
	var release:=clampf((actor.spec.interval-data.cooldown)/.21,0.,1.) if striking else 0.
	var impact:=sin(release*PI)
	var lift:float=v.wind*(.34+.66*progress)
	# 从入射方向转换到角色局部坐标。只改胸肩，不碰脚底、碰撞体或 AI。
	var thrust:=Vector2(0,-v.hurt*.26)
	var handler=stage.arena.player.handling
	if handler!=null:
		var impulse:Dictionary=handler.impacts.fx.impulses.get(key,{})
		if not impulse.is_empty():
			var force:=direction(impulse.axis).normalized()
			var weight:float=(1.-smoothstep(.016,.17,impulse.age))*(1.-v.dead)
			var kick:=.31 if impulse.broken else (.14 if impulse.material=="plate" else .24)
			thrust=Vector2(-face.cross(force),face.dot(force))*weight*kick
	if actor.kind=="pavise" and not v.has("plate"):
		v.plate=fig.piece(Equipment.mesh("pavise"),Vector3.ZERO)
	if not v.has("plate") and data.armor.get("durability",0.)>0.:
		var guard:=BoxMesh.new()
		guard.size=Vector3(.235,.126,.29)
		var material:=StandardMaterial3D.new()
		material.albedo_color=Color("829596")
		material.metallic=.48
		material.roughness=.64
		guard.material=material
		v.plate=fig.piece(guard,Vector3(.046,.016,0),fig.arms[1])
	if v.has("plate"):v.plate.visible=data.armor.get("durability",0.)>0. and v.dead<.5
	var pitch:float=.11+.13*v.alert+.34*impact+thrust.y
	var reach:float=.74+.53*v.alert
	var raise:=.85
	var spread:=0.
	if calling:
		pitch-=.5*v.wind
		raise=1.42
		spread=.28*v.wind
	elif actor.kind=="courier":
		pitch+=.21+.12*v.alert
		reach=.26
		spread=.18
		Parts.swing_pack(v,data,pitch,actor.spec.clatter_stride)
		if data.has("flight") and not dead:
			var exit:Array=data.flight.exits[data.flight.exit]
			v.at_drain=actor.position.distance_to(Vector2(exit[0],exit[1]))<16.
	elif actor.kind=="spitter":
		pitch+=.16-.81*lift+.22*impact
		raise=.37
		reach=.45
		spread=.24+.69*lift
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
	fig.body.rotation.z=-thrust.x
	fig.body.position.x=-thrust.x*.64
	fig.head.position.x=thrust.x*.61
	fig.body.rotation.x=pitch
	fig.body.position.z=-sin(pitch)*.63
	fig.head.position.z=.16+sin(pitch)*.49
	fig.head.position.y-=absf(pitch)*.14
	fig.head.rotation=Vector3(pitch*.4,0.,-.13)
	for i in 2:
		var arm=fig.arms[i]
		arm.position.x=(.237 if i else -.237)+thrust.x*.46
		arm.position.z=sin(pitch)*.44
		arm.rotation.z=spread*(1. if i else -1.)
		arm.rotation.x-=lerpf(reach if i==0 else reach*.54,1.62,impact)+lift*raise
	if actor.kind=="spitter":
		if winding:fig.head.rotation.x-=.22*lift
		Parts.inflate(v,pitch,lift,impact)
	if actor.kind=="pavise" and v.plate.visible:
		var drop:float=v.wind*(.16+.14*progress)
		v.plate.position=Vector3(thrust.x*.42,.77-drop,.467+.15*impact+thrust.y*.45)
		v.plate.rotation=Vector3(-.08-.26*lift+.44*impact,-.06,-.07-thrust.x)
		for arm in fig.arms:arm.rotation.x=-.69+drop*.74-impact*.46
	if v.dead>0. or fig.rotation.x!=0.:
		if not v.has("rest_yaw"):v.rest_yaw=rest_yaw(actor.enemy_id,data)
		fallen(v,actor.kind)

# Animation facing isn't saved. Use the last observed point in the existing
# record so a restored body lies in the same direction, even without its actor.
func rest_yaw(id:String,data:Dictionary)->float:
	var point:Array=data.get("position",[])
	var last:Array=data.get("last_known",[])
	if point.size()==2 and last.size()==2:
		var dir:=direction(Vector2(point[0]-last[0],point[1]-last[1]))
		if dir.length_squared()>.01:return atan2(dir.x,dir.y)
	return float(id.hash()%16)*PI/8.

# Use the same resting pose for a live fall and a restored ground record.
func fallen(v:Dictionary,kind:String):
	var fig=v.fig
	if v.has("pack"):v.pack.hide()
	var weight:=smoothstep(0.,1.,v.dead)
	fig.rotation.y=lerp_angle(fig.rotation.y,v.rest_yaw,weight)
	fig.rotation.x=1.54*weight
	fig.position.y+=.17*weight
	fig.scale.y=Builds[kind].y*(1.-.26*weight)
	fig.body.rotation.x*=1.-weight
	fig.body.position.z*=1.-weight
	fig.head.position.z=lerpf(fig.head.position.z,.047,weight)
	fig.head.position.y=lerpf(fig.head.position.y,1.142,weight)
	fig.head.rotation=fig.head.rotation.lerp(Vector3(0,.42,-.16),weight)
	for i in 2:
		var arm=fig.arms[i]
		arm.position.z*=1.-weight
		arm.rotation=arm.rotation.lerp(Vector3(.03,0.,.38 if i else -.52),weight)

func sync_fallen(alive:Dictionary):
	var blood=stage.arena.blood_visual
	if not is_instance_valid(blood):return
	for id in blood.corpses:
		var source=blood.corpses[id]
		if not is_instance_valid(source):continue
		var key:int=source.get_instance_id()
		alive[key]=true
		source.modulate.a=0.
		if not views.has(key):
			var v:=create(source,true)
			views[key]=v
			v.dead=1.
			var exp:Dictionary=stage.arena.state.expedition
			var enemies:Dictionary=exp.get("maps",{}).get(exp.get("map_id",""),{}).get("enemies",{})
			v.rest_yaw=rest_yaw(str(id),enemies.get(id,{}).get("ai",{}))
			v.fig.position=stage.flat(source.global_position)+Vector3.UP*.04
			v.shadow.position=v.fig.position+Vector3.UP*.036
			fallen(v,source.kind)
		var visible_here:bool=source.is_visible_in_tree()
		if "geometry" in stage:visible_here=visible_here and stage.geometry.scenery.visible_at(source.global_position)
		views[key].fig.visible=visible_here
		views[key].shadow.visible=visible_here

func sync(dt:float):
	crowded=false
	var player=stage.arena.player
	if player.handling!=null:player.handling.stage=stage
	update_hero(dt)
	trail.tick(dt,carried,1.-recoil if strike_duration>0. else 1.)
	if not shots.active.is_empty():
		shots.tick(dt,player.position+project_offset(flash_point()-stage.flat(player.position)),held_id)
	for i in range(visitors.size()-1,-1,-1):
		var pair=visitors[i]
		var guest=pair[1]
		if not is_instance_valid(pair[0]) or pair[0].is_queued_for_deletion():
			guest.hide()
			guest.queue_free()
			visitors.remove_at(i)
			continue
		guest.visible=pair[0].is_visible_in_tree()
		if guest.visible:
			guest.position=stage.flat(pair[0].position)+Vector3.UP*.04
			guest.aim(direction(pair[0].position.direction_to(stage.arena.player.position)),0.,dt)
	var alive:={}
	if "residents" in stage.arena:
		for actor in stage.arena.residents:sync_actor(actor,false,dt,alive)
	for actor in stage.arena.targets:sync_actor(actor,true,dt,alive)
	sync_fallen(alive)
	traces.sync(stage)
	for key in views.keys():
		if not alive.has(key):
			# Only a runner last seen reaching a drain goes below ground. No actor, shadow or target remains.
			var v:Dictionary=views[key]
			if v.get("at_drain",false) and v.fig.visible and v.dead==0.:
				v.shadow.hide()
				v.descent=minf(1.,v.get("descent",0.)+dt*3.8)
				v.fig.rotation.x=v.descent*.65
				v.fig.position.y=.04-1.83*v.descent*v.descent
				if v.descent<1.:continue
			views[key].fig.queue_free()
			views[key].shadow.queue_free()
			views.erase(key)
