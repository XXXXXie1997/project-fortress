extends "res://tests/test_relay_shots.gd"
const Guard=preload("res://scripts/combat/front_guard.gd")
const Supplies=preload("res://scripts/relay/supplies.gd")
class TowerRange extends Node2D:
	var running:=true
	func hit(target,damage,packet,dir):
		get_parent().hit(target,damage,packet,dir)
	func fire_at(unit,side):
		var round=preload("res://scripts/base/actors/base_projectile.gd").new()
		round.arena=self
		round.damage=4.
		round.direction=-side
		round.position=Body.center(unit)+side*68.
		add_child(round)

var shield
var line:Array=[]
var a
var rack_id:String
var reports:Array[String]=[]

func armory():
	await setup_world()
	assert(c.depart("armory","entrance").ok)
	shell.queue_mount()
	await mounted()
	state=c.state
	a=shell.arena
	actor=a.player
	stage=a.geometry.scenery.stage
	crew=stage.people
	for enemy in a.targets:
		enemy.set_physics_process(false)
		if enemy.kind=="pavise":shield=enemy
		elif line.size()<4:line.append(enemy)
	assert(is_instance_valid(shield) and line.size()==4)
	var service=c.services.exploration
	var rack=service.box(state,"prototype_rack")
	assert(not rack.is_empty())
	rack_id=inv.items_in(state,rack.container_id).front().id
	actor.position=Vector2(rack.position[0],rack.position[1])
	await frames(10)
	assert(a.nearby_boxes().has("prototype_rack"))
	assert(a.geometry.scenery.sample_gun.visible)
	assert(Supplies.icon("lance").get_size()==Vector2(40,40))
	a.presentation_sound.connect(func(event,_where,_spatial,_id):reports.append(event))

func sample():
	var service=c.services.exploration
	var t=state.duplicate(true)
	var box="prototype_rack"
	assert(service.open_search(t,box))
	assert(not service.pickup(t,box,rack_id))
	service.close_search(t)
	assert(not t.world.exploration.has("collected"))
	assert(service.finish(t,true,[0,0]).ok and service.start(t,"armory","entrance","night"))
	assert(inv.items_in(t,service.box(t,box).container_id).size()==1)
	assert(service.open_search(state,box))
	service.tick_search(state,1.)
	var denied=state.duplicate(true)
	denied.containers.bag.maximum_weight=0.
	assert(not service.pickup(denied,box,rack_id) and not denied.world.exploration.has("collected"))
	assert(service.pickup(state,box,rack_id) and not service.pickup(state,box,rack_id))
	service.close_search(state)
	assert(state.world.exploration.collected.armory_sample)
	t=WorldState.decode(WorldState.encode(state))
	assert(not t.is_empty() and t.items[rack_id].energy==60.)
	assert(service.finish(t,true,[0,0]).ok and service.start(t,"armory","entrance","night"))
	assert(inv.items_in(t,service.box(t,box).container_id).is_empty() and t.items[rack_id].container_id.begins_with("death_"))
	assert(inv.equip(state,rack_id,"weapon_1",false,false).ok)
	await frames(4)
	assert(not a.geometry.scenery.sample_gun.visible)
	assert(actor.item().energy==60. and crew.carried.mesh==crew.Equipment.mesh("lance"))
	print("SAMPLE_ONCE_PASS ",rack_id)

func place(enemy,at:Vector2):
	enemy.position=at
	enemy.record().position=[at.x,at.y]
	enemy.get_node("ProjectileBody").force_update_transform()

func protection():
	var grid:GridProjection=a.projection
	var rec:Dictionary=shield.record()
	var face:=Vector2.LEFT
	rec.guard=[-1.,0.]
	for angle in [0.,45.,59.99,60.,60.01,90.,180.,-60.,-60.01]:
		var incoming:Vector2=-grid.logical_vector_to_world(Guard.ground(grid,face).rotated(deg_to_rad(angle)))
		assert(Guard.protects(grid,shield.spec,rec,incoming)==(absf(angle)<=60.),str(angle))
	var origin:=Vector2(-80,1550)
	actor.position=origin
	place(shield,origin+Vector2(112,0))
	await frames(6)
	assert(shield.art_visual.visible and crew.views[shield.get_instance_id()].plate.visible)
	a.hit(shield,10.,{"penetration":5.},Vector2.RIGHT)
	assert(rec.armor.durability<60. and rec.vitals.hp>85.)
	var old:float=rec.armor.durability
	var prev:float=rec.vitals.hp
	a.hit(shield,10.,{"penetration":5.},Vector2.LEFT)
	assert(rec.armor.durability==old and is_equal_approx(prev-rec.vitals.hp,10.))
	prev=rec.vitals.hp
	var epicenter:Vector2=shield.position+Vector2(76,0)
	var wall:=slab(shield.position+Vector2(38,0))
	await frames(3)
	actor.tactical.explode(epicenter)
	assert(rec.vitals.hp==prev)
	wall.queue_free()
	await frames(4)
	actor.tactical.explode(epicenter)
	assert(rec.vitals.hp<prev and rec.armor.durability==old)
	actor.position=shield.position-Vector2(46,0)
	shield.set_physics_process(true)
	await frames(5)
	assert(rec.attack_left>0. and rec.attack_left<=.75)
	var locked:=Guard.facing(rec)
	actor.position=shield.position+Vector2(47,0)
	await frames(49)
	assert(Guard.facing(rec).is_equal_approx(locked) and Guard.recovering(shield.spec,rec))
	await frames(30)
	assert(not Guard.facing(rec).is_equal_approx(locked))
	shield.set_physics_process(false)
	rec.guard=[-1.,0.]
	rec.attack_left=0.
	var proxy:=TowerRange.new()
	a.add_child(proxy)
	proxy.fire_at(shield,Vector2.RIGHT)
	await frames(14)
	assert(rec.armor.durability==old)
	proxy.fire_at(shield,Vector2.LEFT)
	await frames(14)
	assert(rec.armor.durability<old)
	old=rec.armor.durability
	proxy.queue_free()
	actor.position=shield.position+Vector2(54,0)
	point(Vector2(-190,-36))
	await cycle(KEY_E)
	await frames(8)
	prev=rec.vitals.hp
	await fire_row()
	assert(rec.vitals.hp<prev and rec.armor.durability==old)
	await cycle(KEY_Q)
	await frames(32)
	assert(actor.slot==1)
	print("TOWER_SIDES_MELEE_PASS")
	print("GUARD_ARC_BLAST_RECOVERY_PASS ",rec.vitals.hp," ",rec.armor.durability)

func slab(at:Vector2)->StaticBody2D:
	var body:=StaticBody2D.new()
	var shape:=CollisionShape2D.new()
	shape.shape=RectangleShape2D.new()
	shape.shape.size=Vector2(4,150)
	body.add_child(shape)
	body.position=at
	a.add_child(body)
	return body

func fire_row():
	actor.cooldown=0.
	actor.bloom=0.
	reports.clear()
	Input.action_press("fire")
	await frames(2)
	Input.action_release("fire")
	await frames(2)

func cycle(key:Key):
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=key
		event.physical_keycode=key
		event.pressed=down
		game.push_input(event,true)
		await process_frame

func resumed_trace():
	actor.position=Vector2(-450,1590)
	place(shield,actor.position+Vector2(0,-240))
	for i in line.size():
		place(line[i],actor.position+Vector2(90+100*i,0))
		line[i].record().vitals.hp=100.
		line[i].record().armor.durability=0.
	await frames(6)
	var ray:=Projectile.new()
	ray.arena=a
	ray.position=actor.position-Body.TO_FLOOR
	ray.damage=44.
	ray.direction=Vector2.RIGHT
	ray.attack={"through":a.weapons.lance.through}
	a.add_child(ray)
	assert(not ray.trace_row(ray.position+Vector2(90,0)))
	var save=JSON.stringify(ray.attack)
	assert(not save.contains("Vector") and not save.contains("contact_point"))
	ray.attack=JSON.parse_string(save)
	ray.position+=Vector2(90,0)
	assert(ray.trace_row(ray.position+Vector2(350,0)))
	assert(line.map(func(e):return e.record().vitals.hp)==[56.,66.,76.,100.])
	ray.queue_free()
	await frames(20)
	print("SERIALIZED_SEGMENTS_PASS")

func row():
	# 货运入口外沿的开阔横线，首敌在枪管内。额外投射体形状仍然属于同一目标。
	actor.position=Vector2(-450,1590)
	place(shield,actor.position+Vector2(0,-240))
	for i in line.size():
		var e=line[i]
		place(e,actor.position+Vector2([26,137,234,336][i],0))
		e.record().vitals.hp=100.
		e.record().armor.durability=0.
		e.set_meta("hp",100.)
	Body.install(line[0],256,Vector2(6,-36),Vector2(32,60))
	point(Vector2(390,-36))
	await frames(20)
	verify_origin()
	var before:float=actor.item().durability
	await fire_row()
	var hp=line.map(func(e):return e.record().vitals.hp)
	print("ROW ",hp," ",reports," ",crew.shots.active)
	assert(hp==[56.,66.,76.,100.] and actor.item().energy==52.)
	assert(crew.shots.active.front().breaks.size()==2 and reports.count("shot_lance")==1)
	assert(is_equal_approx(actor.item().durability,before-a.config.ranged_durability_wear))
	var wall:=slab(actor.position+Vector2(82,0))
	await frames(16)
	await fire_row()
	assert(line[0].record().vitals.hp==12. and line[1].record().vitals.hp==66.)
	assert(reports.has("wall_concrete"))
	wall.queue_free()
	await frames(13)
	line[1].record().action.dodge_left=.5
	await fire_row()
	hp=line.map(func(e):return e.record().vitals.hp)
	assert(hp==[0.,66.,42.,76.],str(hp))
	assert(actor.item().energy==36. and a.exploration.box(state,"loot_"+line[0].enemy_id).has("container_id"))
	await cycle(KEY_E)
	assert(actor.slot==2)
	await cycle(KEY_Q)
	assert(actor.slot==1 and actor.item().energy==36.)
	await frames(10)
	actor.item().energy=7.
	await fire_row()
	assert(actor.item().energy==7. and not reports.has("shot_lance"))
	print("THROUGH_NEAR_DUPLICATE_WALL_DODGE_KILL_SWITCH_PASS")

func run():
	await armory()
	await sample()
	await protection()
	await resumed_trace()
	await row()
	print("LANCE_END")
	shell.request_exit()
