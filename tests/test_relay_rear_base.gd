extends "res://tests/test_relay_rear.gd"

func run():
	await setup_world()
	assert(c.to_dusk().ok and c.begin_night("manual").ok)
	shell.queue_mount()
	await mounted()
	bind()
	connect_view()
	var a=shell.arena
	a.set_physics_process(false)
	for node in a.targets+a.fixtures+a.residents:node.set_physics_process(false)
	actor.position=Vector2(350,586)
	a.presentation_sound.connect(func(event,_point,_spatial,_id):sounds.append(event))
	var def:={"id":"blade_watch","position":[404,586],"type":"basic","cost":1.}
	state.expedition.maps.base.enemies[def.id]=def.duplicate(true)
	a.spawn_enemy(def)
	victim=a.targets[-1]
	victim.set_physics_process(false)
	fx=actor.handling.impacts.fx
	for row in [[false,42.],[true,24.]]:
		put(victim,Vector2.RIGHT*54.,Vector2.RIGHT)
		victim.base_target=actor
		if row[0]:victim.record().attack_left=.3
		await ready_swing("trade_blade")
		await swing_once()
		var amount:float=100.-victim.record().vitals.hp
		assert(amount==row[1],str([amount,row,actor.position,victim.position,sounds]))
		assert(fx.contacts.size()==1 and fx.contacts[0].rear==(not row[0]))
		assert(sounds.has("blade_rear")==(not row[0]))
		await snapshot("watch-front" if row[0] else "watch-rear")
		print("BASE_SWING ",row," damage=",amount)
	print("BLADE_BASE_PASS")
	shell.request_exit()
