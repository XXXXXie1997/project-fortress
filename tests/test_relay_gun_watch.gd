extends "res://tests/test_relay_shots.gd"
## Repeat the same engagement with the old rifle and both prototypes.
var dummies:Array=[]
var reports:Array=[]
var a

func setup_guns():
	await setup_world()
	var shop:WorkstationService=c.services.workstation
	for key in ["arc","pulse"]:
		equip(key)
		for part in ["quick_sight","tactical_launcher","focus_ring"]:
			var id:String=inv.spawn(state,part,"warehouse").id
			assert(shop.modify(state,Station,actor.item().id,"install",id))
		actor.handling.refocus()
		toggle_aim(true)
		point(Vector2(108,-36))
		await frames(12)
		assert(is_equal_approx(actor.handling.spread_angle,.015))
		assert(actor.handling.amount==.75)
		assert(is_equal_approx(actor.handling.lens.y,1. if key=="arc" else .93))
		verify_origin()
		toggle_aim(false)
		await frames(12)
		actor.tactical.toggle()
		assert(actor.tactical.mode==2 and actor.tactical.enabled)
		actor.cooldown=0.
		await strike()
		assert(actor.item().energy==35. and actor.tactical.flight>0.)
		assert(actor.burst.is_empty() and crew.shots.active.is_empty())
		actor.tactical.toggle()
		actor.tactical.reset_map_effects()
		print("FITTED_ZOOM_THROWER_PASS ",key)
	assert(c.to_dusk().ok and c.begin_night("manual").ok)
	shell.queue_mount()
	await mounted()
	bind()
	connect_view()
	a=shell.arena
	a.set_physics_process(false)
	for node in a.targets+a.fixtures+a.residents:node.set_physics_process(false)
	actor.position=Vector2(350,586)
	a.presentation_sound.connect(func(event,_point,_spatial,_id):reports.append(event))
	for i in 3:
		var def:={"id":"testing_"+str(i),"position":[461+65*i,586],"type":"basic","cost":1.}
		state.expedition.maps.base.enemies[def.id]=def.duplicate(true)
		a.spawn_enemy(def)
		dummies.append(a.targets.back())
		a.targets.back().set_physics_process(false)
	point(Vector2(111,-36))
	await frames(24)

func check(key:String,expected:Array,cost:int,last:int):
	equip(key)
	actor.handling.refocus()
	actor.cooldown=0.
	actor.bloom=0.
	actor.item().durability=100.
	for e in dummies:
		e.record().vitals.hp=100.
		e.record().armor.durability=0.
		e.set_meta("hp",100.)
	await frames(17)
	actor.handling.impacts.clear()
	reports.clear()
	seed(137)
	var at:=[]
	await physics_frame
	Input.action_press("fire")
	for i in 20:
		var prior:float=actor.item().energy
		await physics_frame
		if actor.item().energy<prior:at.append(i)
	Input.action_release("fire")
	await frames(2)
	var hp=dummies.map(func(e):return e.record().vitals.hp)
	print("WATCH ",key," hp=",hp," cost=",50.-actor.item().energy," shots=",at," ",reports)
	assert(hp==expected and actor.item().energy==50-cost)
	assert(at.back()==last and at.front()==0)
	if key=="arc":assert(reports.has("arc_contact"))
	if key=="pulse":assert(reports.count("shot_echo")==2 and reports.count("shot_pulse")==1)

func run():
	await setup_guns()
	await check("rifle_basic",[55.,100.,100.],6,18)
	await check("arc",[68.,77.,77.],9,0)
	await check("pulse",[58.,100.,100.],6,9)
	print("GUN_WATCH_COMPARISON_PASS")
	shell.request_exit()
