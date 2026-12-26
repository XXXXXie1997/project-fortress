extends "res://tests/test_relay_shots.gd"
## Real projectile collision, damage, visual grouping and the independent foley channel.
var sounds:Array[String]=[]
var victim
var barrier:StaticBody2D

func field(night:=false):
	await setup_world()
	if night:
		assert(c.to_dusk().ok and c.begin_night("explore",true,"suburbs","south").ok)
	else:assert(c.depart("suburbs","south").ok)
	shell.queue_mount()
	await mounted()
	var arena=shell.arena
	state=c.state
	actor=arena.player
	stage=arena.geometry.scenery.stage
	crew=stage.people
	arena.presentation_sound.connect(func(event,_point,_spatial,_id):sounds.append(event))
	for enemy in arena.targets:enemy.set_physics_process(false)
	victim=arena.targets[0]
	actor.position=Vector2(400,400)
	victim.position=actor.position+Vector2(150,0)
	victim.record().position=[victim.position.x,victim.position.y]
	barrier=StaticBody2D.new()
	var shape:=CollisionShape2D.new()
	shape.shape=RectangleShape2D.new()
	shape.shape.size=Vector2(4,160)
	barrier.add_child(shape)
	barrier.position=actor.position+Vector2(88,0)
	arena.add_child(barrier)
	seed(47)
	equip("rifle_basic")
	point(Vector2(150,-36))
	await frames(25)

func shot(kind:String):
	equip(kind)
	actor.item().energy=minf(actor.item().capacity,50.)
	actor.bloom=0.
	actor.cooldown=0.
	sounds.clear()
	await strike()
	await frames(1)

func locomotion():
	point(Vector2(205,-36))
	for i in 8:
		var dir:=Vector2.RIGHT.rotated(i*PI/4.)
		var actions:Array[String]=[]
		if absf(dir.x)>.2:actions.append("move_right" if dir.x>0 else "move_left")
		if absf(dir.y)>.2:actions.append("move_down" if dir.y>0 else "move_up")
		actor.position=Vector2(400,400)
		state.player.combat.stamina=100.
		for key in actions:Input.action_press(key)
		Input.action_press("sprint")
		await frames(13)
		assert(actor.get_real_velocity().normalized().dot(dir)>.95 and stage.hero.gait.run>.6,str([i,actor.velocity,stage.hero.gait.run]))
		for key in actions:Input.action_release(key)
		Input.action_release("sprint")
		await frames(21)
		assert(stage.hero.gait.pace<.01)
	actor.position=Vector2(400,400)
	toggle_aim(true)
	await frames(12)
	var item=crew.carried
	assert((item.transform*Vector3(0,0,item.mesh.get_aabb().position.z)).distance_to(crew.SHOULDER_CONTACT)<.001)
	toggle_aim(false)
	await frames(12)
	assert(actor.handling.amount==0.)
	print("EIGHT_START_STOP_SHOULDER_PASS")

func lifetime():
	for hz in [30,60,120]:
		var fade=preload("res://scripts/relay/shot_trails.gd").new()
		fade.active.append({"fresh":false,"age":0.})
		var ticks:=0
		while ticks<hz and not fade.active.is_empty():
			fade.tick(1./hz,Vector2.ZERO,"")
			ticks+=1
		assert(ticks==ceili(hz*fade.FADE))
		print("FADE_PASS ",hz," ",ticks)
func run():
	lifetime()
	await field()
	var fx=actor.handling.impacts.fx
	var impacts=actor.handling.impacts
	var arena=shell.arena
	for surface in ["steel","concrete","wood"]:
		barrier.set_meta("impact_surface",surface)
		var hp:float=victim.record().vitals.hp
		await shot("rifle_basic")
		assert(victim.record().vitals.hp==hp and fx.contacts.size()==1,str([sounds,fx.contacts]))
		var entry:Dictionary=fx.contacts.front()
		assert(entry.material==surface and entry.point.distance_to(crew.shots.active.front().end)<.01)
		assert(sounds.has("wall_"+surface) and not sounds.has("hit_enemy") and impacts.events.is_empty())
		await frames(17)
	print("MATERIAL_ENDPOINTS_PASS")
	barrier.queue_free()
	await frames(5)
	var r:Dictionary=victim.record()
	r.armor.durability=60.
	await shot("scatter_basic")
	r=victim.record()
	var e:Dictionary=fx.contacts.front()
	assert(fx.contacts.size()==1 and e.tips.size()==6 and e.material=="plate",str(e))
	assert(impacts.events.size()==2 and is_equal_approx(impacts.events[1].amount,60.-r.armor.durability),str([impacts.events,r.armor]))
	assert(is_equal_approx(impacts.events[0].amount,e.hp) and (sounds.has("hit_mixed") or sounds.has("hit_plate")))
	var view:Dictionary=crew.views[victim.get_instance_id()]
	assert(view.plate.visible and fx.impulses.has(victim.get_instance_id()))
	print("VOLLEY_PASS ",e.tips.size()," hits, ",impacts.events.size()," totals ",sounds)
	await frames(46)
	r.armor.durability=1.
	await shot("scatter_basic")
	assert(fx.contacts.size()==1 and fx.contacts[0].broken and sounds.count("break_plate")==1)
	assert(not view.plate.visible and r.armor.durability==0.)
	await frames(46)
	r.action.dodge_left=.3
	var before:float=r.vitals.hp
	await shot("rifle_basic")
	assert(victim.record().vitals.hp==before and fx.contacts.is_empty() and not sounds.has("hit_enemy"))
	assert(impacts.events.size()==1 and impacts.events[0].kind=="blocked")
	await frames(46)
	victim.record().action.dodge_left=0.
	victim.position=actor.position+Vector2(54,0)
	await frames(6)
	await shot("knife_basic")
	assert(fx.contacts.size()==1 and fx.contacts[0].melee and sounds.has("melee_hit"),str(sounds))
	assert(stage.hero.gait.reach_weight>=.6)
	await frames(46)
	victim.record().vitals.hp=22.
	await shot("sniper_basic")
	assert(fx.contacts.size()==1 and fx.contacts[0].dead and sounds.count("hit_final")==1,str(sounds))
	await frames(20)
	assert(fx.impulses.is_empty() and fx.contacts.is_empty())
	await shot("rifle_basic")
	assert(not sounds.has("hit_enemy") and not sounds.has("hit_final"))
	print("BREAK_DODGE_MELEE_KILL_PASS")
	shell.preferences.set_value("video","low_flash",true)
	shell.preferences.set_value("video","low_particles",true)
	await frames(2)
	await shot("rifle_basic")
	assert(fx.dim and fx.reduced and stage.flash.light_energy==0.)
	impacts.clear()
	assert(fx.contacts.is_empty() and fx.impulses.is_empty() and fx.pending.is_empty())
	await locomotion()
	print("RELAY_IMPACTS_PASS")
	shell.request_exit()
