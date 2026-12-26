extends "res://tests/test_relay_orders.gd"
const PlayerFigure=preload("res://scripts/relay/hiker.gd")
var initial_outline:ShaderMaterial
var crew
var actor
func pulse(k:Key):
	for pressed in [true,false]:
		var e:=InputEventKey.new()
		e.physical_keycode=k
		e.keycode=k
		e.pressed=pressed
		root.push_input(e,true)
		await process_frame
func strike():
	Input.action_press("fire")
	await frames(2)
	Input.action_release("fire")
var stage
var scene

func connect_view():
	scene=shell.arena.get_node("Compound")
	actor=shell.arena.player
	stage=scene.stage
	crew=stage.people

func two_handed_input():
	actor.item().energy=32.
	var hero=stage.hero
	var item=crew.carried
	var waist:float=(hero.upper.transform*item.position).y
	await snapshot("waist")
	await strike()
	assert(crew.recoil>0. and hero.gait.focus==0.)
	assert(absf((hero.upper.transform*item.position).y-waist)<.04)
	await frames(17)
	Input.action_press("aim")
	await create_timer(.20).timeout
	assert(state.player.combat.aiming and hero.gait.focus==1.)
	await snapshot("aimed")
	var high:float=(hero.upper.transform*item.position).y
	var contact:Vector3=item.transform*Vector3(0.,0.,item.mesh.get_aabb().position.z)
	assert(contact.distance_to(crew.SHOULDER_CONTACT)<.001)
	assert(high-waist>.12 and high-waist<.23)
	await strike()
	assert(crew.recoil>0. and hero.gait.focus==1.)
	assert(absf((hero.upper.transform*item.position).y-high)<.04)
	var rear:Vector3=item.transform*Vector3(0.,0.,item.mesh.get_aabb().position.z)
	assert(rear.distance_to(crew.SHOULDER_CONTACT)<.001)
	Input.action_release("aim")
	await create_timer(.20).timeout
	assert(hero.gait.focus==0. and absf((hero.upper.transform*item.position).y-waist)<.02)
	await frames(8)
	print("TWO_HANDED_INPUT_PASS hip=",waist," aim=",high)

func swing_cycle():
	await pulse(KEY_E)
	await frames(15)
	assert(actor.slot==2 and actor.cooldown==0.)
	var hero=stage.hero
	var last:Vector3=crew.carried.position
	var peak:=0.
	var turned:=0.
	var active:=0
	var swept:=false
	var duration:=0.
	await strike()
	assert(hero.gait.reach_weight>=.35 and crew.carried.position.distance_to(last)>.025)
	# 帧间位移必须逐帧测量。排队截取本帧，避免等待绘制时漏掉一帧动作。
	snapshot("strike-start")
	for tick in 48:
		var current:Vector3=crew.carried.position
		peak=maxf(peak,current.distance_to(last))
		last=current
		turned=maxf(turned,absf(hero.upper.rotation.y))
		if crew.recoil>0.:
			active+=1
			duration=crew.strike_duration
		if not swept and crew.trail.ribbon.get_surface_count()>0:
			swept=true
			snapshot("swing")
		var hand:Vector3=hero.sleeves[1].global_transform*crew.Figure.PALM
		assert(hand.distance_to(crew.carried.global_position)<.001)
		if tick>4 and actor.cooldown==0.: break
		await process_frame
	assert(peak<.15 and turned>.31 and swept and active>12)
	await frames(5)
	assert(crew.trail.samples.is_empty() and hero.gait.follow==0. and hero.gait.recover==0.)
	await pulse(KEY_Q)
	await frames(10)
	print("SWING_CYCLE_PASS span=",duration," active=",active," peak=",peak," yaw=",turned)

func interruptions():
	actor.item().energy=32.
	await frames()
	await strike()
	assert(actor.cooldown>0. and crew.recoil>0.)
	await pulse(KEY_E)
	assert(actor.slot==2 and crew.recoil==0. and actor.cooldown>0.)
	await frames(18)
	await strike()
	assert(crew.recoil>0. and state.player.combat.melee)
	await pulse(KEY_SPACE)
	assert(crew.roll>0. and crew.recoil==0. and not state.player.combat.melee)
	assert(crew.trail.samples.is_empty() and stage.hero.gait.reach_weight==0.)
	await frames(3)
	assert(crew.prints.size()==2 and crew.prints[0].visible and crew.prints[1].visible)
	await snapshot("interrupted")
	await frames(33)
	await pulse(KEY_Q)
	await pulse(KEY_R)
	await frames(3)
	assert(crew.roll==0. and crew.cell.visible and not crew.prints[0].visible)
	var palm:Vector3=stage.hero.sleeves[0].global_transform*crew.Figure.PALM
	var cell_grip:Vector3=crew.cell.global_transform*Vector3(-.019,-.054,0.)
	assert(palm.distance_to(cell_grip)<.001)
	await snapshot("charge")
	await pulse(KEY_E)
	assert(not crew.cell.visible and not state.player.combat.charging)
	await pulse(KEY_E)
	assert(crew.recoil==0. and not crew.carried.visible and not crew.cell.visible and not crew.socket.visible)
	await snapshot("empty")
	await pulse(KEY_E)
	assert(actor.slot==1)
	print("ACTION_INTERRUPTS_PASS")

func equipment_models():
	var id:String=actor.item().id
	for kind in ["light","laser","launcher"]:
		var mod_id:String=inv.spawn(state,"tactical_"+kind,"warehouse").id
		assert(c.services.workstation.modify(state,Station,id,"install",mod_id))
		state.items[mod_id].energy=15.
		await frames(4)
		assert(crew.socket.visible and crew.socket.transparency>0.)
		await pulse(KEY_V)
		assert(crew.socket.visible and is_zero_approx(crew.socket.transparency))
		await snapshot(kind)
		await pulse(KEY_V)
		assert(c.services.workstation.modify(state,Station,id,"uninstall","tactical"))
		await frames()
		assert(not crew.socket.visible)
	var count:=0
	for kind in crew.Gear:
		var next:Dictionary=inv.spawn(state,kind,"warehouse")
		if next.is_empty():
			for entry in state.items.values():
				if entry.definition_id==kind:
					next=entry
					break
		assert(not next.is_empty(),kind)
		id=actor.item().id
		assert(inv.equip(state,next.id,"weapon_1").ok)
		assert(inv.move(state,id,"warehouse").ok)
		await frames(3)
		assert(crew.held_id==next.id and crew.carried.visible and not crew.socket.visible)
		if kind in ["lance","pulse","arc"]:assert(crew.carried.mesh==crew.Equipment.mesh(kind) and crew.carried.mesh!=stage.parts["Carry"+str(crew.Gear[kind])])
		else:assert(crew.carried.mesh==stage.parts["Carry"+str(crew.Gear[kind])])
		await snapshot(kind)
		count+=1
	assert(count==14)
	print("EQUIPMENT_MODELS_PASS ",count)

func contacts():
	assert(ResidentService.new(inv).recruit(state,"contact").ok)
	c.services.recruitment.create_candidate(state,"guest","base",[1090,470],"来访的幸存者")
	assert(c.install_choice(state).ok)
	await mounted()
	bind()
	connect_view()
	var a=shell.arena
	var resident=a.residents[0]
	var visitor=crew.visitors.front()[0]
	var guest=crew.visitors.front()[1]
	var guard=crew.views[resident.get_instance_id()].fig
	assert(guard.body.mesh!=guest.body.mesh and guest.head.mesh!=stage.hero.head.mesh)
	actor.position=visitor.position+Vector2(9,42)
	resident.position=visitor.position-Vector2(21,-19)
	await frames(9)
	assert(shell.near_candidate()=="guest" and stage.hero.revealed)
	assert(PlayerFigure.outline==initial_outline)
	assert(stage.hero.surfaces.all(func(part):return part.material_overlay==initial_outline))
	assert(guest.surfaces.all(func(part):return part.material_overlay==null))
	await snapshot("group")
	var labels=scene.get_child(-2)
	if DisplayServer.get_name()!="headless":
		var box:Rect2=labels.talk_boxes.guest
		assert(Rect2(0,0,1280,720).encloses(box))
		for unit in [actor,resident,visitor]:
			var point:Vector2=a.get_canvas_transform()*unit.position/labels.factor
			var zoom:float=actor.camera.zoom.x/labels.factor
			assert(not box.intersects(Rect2(point-Vector2(20,80)*zoom,Vector2(40,80)*zoom)))
	visitor.queue_free()
	await frames(4)
	assert(crew.visitors.is_empty() and not is_instance_valid(guest))
	actor.position=Vector2(380,660)
	await frames(4)
	assert(not stage.hero.revealed)
	assert(stage.hero.surfaces.all(func(part):return part.material_overlay==null))
	print("CONTACTS_PASS")

func reactions():
	var a=shell.arena
	var original:float=state.player.vitals.hp
	actor.receive_attack({"damage":4,"penetration":100})
	await frames(3)
	assert(crew.hit>0. and state.player.vitals.hp<original)
	await snapshot("hurt")
	# Briefly freeze the simulation to exercise the view before a remount.
	a.process_mode=Node.PROCESS_MODE_DISABLED
	scene.process_mode=Node.PROCESS_MODE_ALWAYS
	state.player.vitals.hp=0.
	await frames(9)
	assert(crew.fall>0. and crew.fall<1.)
	await snapshot("fall")
	await frames(20)
	assert(crew.fall==1. and not crew.carried.visible)
	assert(absf(stage.hero.boots[0].position.y-stage.hero.boots[1].position.y)>.11)
	assert(stage.shadow.scale.z>1.9)
	assert(stage.shadow.position.distance_to(stage.hero.position)>.5)
	await snapshot("down")
	state.player.vitals.hp=original
	await frames(22)
	assert(crew.fall==0. and crew.carried.visible)
	assert(stage.shadow.scale.is_equal_approx(Vector3.ONE) and stage.hero.gait.fallen==0.)
	scene.process_mode=Node.PROCESS_MODE_INHERIT
	a.process_mode=Node.PROCESS_MODE_INHERIT
	await frames(4)
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	bind()
	connect_view()
	assert(crew.fall==0. and crew.recoil==0. and crew.hit==0.)
	await snapshot("restored")
	print("HURT_RESTORE_PASS")

func run():
	await start()
	connect_view()
	initial_outline=PlayerFigure.outline
	assert(initial_outline!=null and initial_outline.get_rid().is_valid())
	assert(not stage.hero.revealed and stage.hero.surfaces.all(func(part):return part.material_overlay==null))
	await two_handed_input()
	await swing_cycle()
	await interruptions()
	await equipment_models()
	await contacts()
	await reactions()
	print("RELAY_POSES_PASS ",root.size)
	shell.request_exit()