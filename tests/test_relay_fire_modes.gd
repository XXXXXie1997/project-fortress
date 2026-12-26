extends "res://tests/test_relay_lance.gd"
## Live muzzle, physical bodies, shield, walls, camera and HUD on the same range.
const Snapshot=preload("res://scripts/game/session/runtime_snapshot.gd")
var hits:Array[Dictionary]=[]
var effect
const Grouped:=[Vector2(128,0),Vector2(177,-55),Vector2(245,-92),Vector2(317,-97)]

func arrange(offsets:Array):
	actor.handling.refocus()
	actor.position=Vector2(-450,1590)
	place(shield,actor.position+Vector2(0,-240))
	for i in line.size():
		var e=line[i]
		place(e,actor.position+(offsets[i] if i<offsets.size() else Vector2(390+75*i,148)))
		var r:Dictionary=e.record()
		r.vitals.hp=200.
		r.armor.durability=0.
		r.action.dodge_left=0.
		e.set_meta("hp",200.)
		e.push=Vector2.ZERO
	actor.item().energy=50.
	actor.item().durability=100.
	actor.cooldown=0.
	actor.bloom=0.
	point(Vector2(128,-36))
	await frames(12)
	crew.shots.active.clear()
	actor.handling.impacts.clear()
	hits.clear()
	reports.clear()
	seed(893)

func photo(key:String):
	var path:=OS.get_environment("CHECKROOT")
	if path.is_empty():return
	await RenderingServer.frame_post_draw
	assert(game.get_texture().get_image().save_png(path+"/"+key+".png")==OK)

func fire_arc(n:int):
	actor.handling.refocus()
	await strike()
	assert(stage.flash.light_color.b>stage.flash.light_color.r)
	var trace:Dictionary=crew.shots.active.back()
	assert(trace.links.size()==n and trace.pattern=="arc",str([n,trace,hits]))
	assert(reports.has("shot_arc") and actor.item().energy==41.)
	assert(is_equal_approx(actor.item().durability,99.9))
	for i in n:
		assert(hits[i+1].point==trace.links[i][0] and hits[i+1].segment==i+1)
		assert(hits[i+1].series==trace.series and hits[i+1].volley==hits[0].volley)

func control_group():
	for gun in ["scatter_basic","sniper_basic","lance"]:
		equip(gun)
		await arrange([Vector2(84,0),Vector2(183,0),Vector2(280,0)])
		if gun=="lance":
			point(Vector2(280,-36))
			await frames(5)
		var spec:Dictionary=a.weapons[gun]
		await strike()
		assert(actor.item().energy==50.-spec.energy_cost and is_equal_approx(actor.item().durability,99.9))
		assert(reports.count(spec.report)==1)
		for i in hits.size():
			var contact=hits[i]
			assert(contact.series==hits[0].series and contact.volley==hits[0].volley and contact.visible)
			assert(contact.normal.length()>.99 and contact.before_hp>contact.hp)
			assert(contact.pellet==(i if gun=="scatter_basic" else 0))
			assert(contact.segment==(i if gun=="lance" else 0))
			assert(contact.pattern==spec.pattern)
		match gun:
			"scatter_basic":
				assert(hits.size()==6 and effect.contacts.size()==1 and effect.contacts[0].tips.size()==6)
				var limit:float=60.*(1.-line[0].record().vitals.knockback_resistance)
				assert(hits.back().hp==152. and line[0].push.length()>limit*.99 and line[0].push.length()<=limit+.001)
			"sniper_basic":assert(hits.size()==1 and hits[0].hp==140.)
			"lance":assert(hits.size()==3 and hits[0].hp==156. and hits[1].hp==166. and hits[2].hp==176.)
		print("CONTROL_GROUP_PASS ",gun," hits=",hits.size()," push=",line[0].push.length()," energy=",actor.item().energy)

func chains():
	equip("arc")
	await arrange(Grouped)
	verify_origin()
	await fire_arc(2)
	await photo("arc")
	await frames(1)
	assert(hits.size()==3 and effect.contacts.size()==3 and reports.has("arc_contact"),str([hits,effect.contacts,reports]))
	for i in 3:
		assert(hits[i].target==line[i].enemy_id and hits[i].point==effect.contacts[i].point)
		assert(hits[i].before_hp-hits[i].hp==[32.,23.,23.][i])
	assert(line[3].record().vitals.hp==200.)
	print("ARC_CLUSTER_PASS ",hits)
	await arrange([Grouped[0],Vector2(218,0)])
	await fire_arc(1)
	await arrange([Grouped[0],Vector2(219,0)])
	await fire_arc(0)
	assert(hits.size()==1 and hits[0].hp==168.)
	await arrange([Vector2(320,0),Vector2(365,-45)])
	await fire_arc(0)
	var trace=crew.shots.active.front()
	assert(hits.is_empty() and not trace.contact and is_equal_approx(trace.muzzle.distance_to(trace.end),210.),str(trace))
	await arrange([Vector2(25,0),Vector2(107,0)])
	await fire_arc(1)
	assert(crew.shots.active.front().clipped)
	print("ARC_SPREAD_90_91_MISS_210_CLIPPED_PASS")
	await arrange(Grouped)
	var wall:=slab(actor.position+Vector2(151,0))
	await frames(3)
	await fire_arc(0)
	assert(hits.size()==1)
	wall.position=actor.position+Vector2(24,0)
	await frames(12)
	hits.clear()
	actor.item().energy=50.
	actor.item().durability=100.
	actor.cooldown=0.
	await fire_arc(0)
	assert(hits.is_empty() and crew.shots.active.front().clipped)
	wall.queue_free()
	# Two visible endpoints, with a small piece of geometry only between them.
	await arrange([Grouped[0],Vector2(128,-84)])
	wall=slab(actor.position+Vector2(128,-42))
	wall.get_child(0).shape.size=Vector2(25,6)
	await frames(3)
	assert(line[0].visible_to_player() and line[1].visible_to_player())
	await fire_arc(0)
	assert(hits.size()==1)
	wall.queue_free()
	await arrange(Grouped)
	line[0].record().action.dodge_left=.2
	await fire_arc(0)
	assert(hits.size()==1 and hits.front().hp==200. and effect.contacts.is_empty())
	await arrange(Grouped)
	line[1].record().action.dodge_left=.2
	await fire_arc(0)
	await arrange(Grouped)
	line[1].record().vitals.hp=0.
	await fire_arc(0)
	await arrange([Grouped[0],Grouped[0]])
	await fire_arc(0)
	assert(hits.size()==1)
	await arrange(Grouped)
	var light:float=a.ambient_brightness
	a.ambient_brightness=0.
	await fire_arc(0)
	assert(hits.size()==1 and not hits[0].visible and effect.contacts.is_empty())
	a.ambient_brightness=light
	print("ARC_TWO_WALL_PLANES_DODGE_DEAD_DUPLICATE_DARK_PASS")
	var tie:=[Grouped[0],Vector2(176,-60),Vector2(176,60)]
	for rev in 2:
		a.targets.reverse()
		await arrange(tie)
		await fire_arc(1)
		assert(hits[1].target==[line[1].enemy_id,line[2].enemy_id].min(),str(hits))
	await arrange([Grouped[0]])
	place(shield,actor.position+Vector2(204,0))
	shield.record().guard=[-1.,0.]
	shield.record().armor.durability=60.
	await frames(3)
	await fire_arc(1)
	var armor=hits.back()
	assert(armor.target==shield.enemy_id and armor.armor<60. and armor.before_hp-armor.hp<23.)
	print("ARC_STABLE_ID_SHIELD_PASS ",armor)
	shell.preferences.set_value("video","low_flash",true)
	shell.preferences.set_value("video","low_particles",true)
	await arrange(Grouped)
	await fire_arc(2)
	assert(effect.reduced and effect.dim and stage.flash.light_energy==0.)
	await photo("dim")
	shell.preferences.set_value("video","low_flash",false)
	shell.preferences.set_value("video","low_particles",false)

func tick(hz:int,key:=false):
	if key:Input.action_press("fire")
	actor._physics_process(1./hz)
	if key:Input.action_release("fire")

func reset_clock(energy:=50.):
	actor.item().energy=energy
	actor.item().durability=100.
	actor.burst.clear()
	actor.cooldown=0.
	actor.bloom=0.
	crew.shots.active.clear()
	actor.handling.impacts.clear()
	reports.clear()
	hits.clear()
	actor.handling.refocus()

func schedule():
	# Test different input sampling rates independent of presentation frames.
	equip("pulse")
	await arrange([])
	actor.set_physics_process(false)
	point(Vector2(173,-225))
	for hz in [30,60,120]:
		reset_clock()
		var ticks:=[]
		Input.action_press("fire")
		for frame in ceili(.52*hz)+1:
			var serial:int=actor.shot_serial
			tick(hz)
			if actor.shot_serial>serial:
				ticks.append(frame)
				var beam=crew.shots.active.back()
				var aim:Vector2=actor.get_global_mouse_position()-beam.muzzle
				assert(absf(aim.angle_to(beam.end-beam.muzzle))<=actor.handling.spread_angle+.0001)
				assert(is_equal_approx(actor.handling.spread_angle,.04+.005*(ticks.size()-1)))
		Input.action_release("fire")
		assert(ticks==[0,ceili(.07*hz),ceili(.14*hz),ceili(.52*hz)],str([hz,ticks]))
		assert(actor.item().energy==42. and is_equal_approx(actor.item().durability,99.8))
		print("PULSE_HELD_SPREAD_PASS ",hz," ",ticks," ",actor.item().energy," ",actor.item().durability)
	for power in range(8):
		reset_clock(power)
		tick(60,true)
		for frame in 35:tick(60)
		var count:=mini(3,floori(power/2.))
		assert(crew.shots.active.size()==count and actor.item().energy==power-count*2 and actor.burst.is_empty())
		assert(is_equal_approx(actor.item().durability,100. if count==0 else 99.9))
	reset_clock()
	actor.item().durability=.05
	tick(60,true)
	for i in 36:tick(60)
	assert(actor.item().energy==48. and actor.item().durability==0.)
	print("PULSE_PARTIAL_0_TO_7_WEAR_PASS")
	reset_clock()
	actor.set_physics_process(true)
	await frames(12)

func redirect():
	await arrange([Grouped[0],Vector2(128,-103),Vector2(128,95)])
	await strike()
	point(Vector2(128,-139))
	await frames(5)
	assert(stage.flash.light_color.b<stage.flash.light_color.r)
	await photo("pulse")
	point(Vector2(128,59))
	await frames(5)
	assert(hits.size()==3 and reports.count("shot_pulse")==1 and reports.count("shot_echo")==2,str([hits,reports]))
	for i in 3:
		assert(hits[i].target==line[i].enemy_id and hits[i].beam==i and hits[i].hp==186.,str(hits))
		assert(hits[0].series==hits[i].series and hits[0].volley+i==hits[i].volley)
	assert(effect.contacts.size()==3 and effect.contacts[2].beam==2)
	assert(actor.item().energy==44. and actor.burst.is_empty())
	print("PULSE_FOLLOW_PASS ",hits)
	await arrange([Grouped[0]])
	await strike()
	point(Vector2(128,-180))
	await frames(5)
	point(Vector2(128,-36))
	await frames(6)
	assert(hits.size()==2 and hits[1].beam==2 and hits[1].hp==172. and actor.item().energy==44.)
	print("PULSE_MISS_ONE_PASS ",hits.back().hp)
	await arrange([Grouped[0]])
	await strike()
	var time:float=actor.burst.elapsed
	shell.show_pause()
	await frames(16)
	assert(paused and actor.burst.elapsed==time and actor.item().energy==48.)
	shell.cancel_overlay()
	await frames(15)
	assert(actor.item().energy==44. and actor.burst.is_empty())
	print("PULSE_PAUSE_RESUME_PASS")

func interrupts():
	await arrange([])
	actor.set_physics_process(false)
	point(Vector2(145,-205))
	assert(not inv.spawn(state,"rattle","bag").is_empty())
	var launcher:String=inv.spawn(state,"tactical_launcher","warehouse").id
	assert(launcher!="")
	state.items[launcher].container_id="plugin"
	actor.item().plugins.tactical=launcher
	for mode in ["switch","charge","blocked","throw","blur","dodge","launcher","dead","context","unmount","load"]:
		reset_clock()
		tick(60,true)
		assert(actor.burst.size()>0 and actor.item().energy==48.,mode)
		match mode:
			"switch":
				actor.cycle_weapon(1)
				actor.cycle_weapon(-1)
			"charge":
				actor.toggle_weapon_charge()
				actor.toggle_weapon_charge()
			"blocked":actor.progression_ui_blocked=true
			"throw":
				actor.handling.prepare_throw()
				assert(not actor.handling.throw_map.is_empty())
				actor.handling.prepare_throw()
			"blur":
				actor.handling.blur()
				actor.handling.refocus()
			"dodge","launcher":
				var event:=InputEventAction.new()
				event.action="dodge" if mode=="dodge" else "tactical"
				event.pressed=true
				actor._unhandled_input(event)
				if mode=="launcher":assert(actor.tactical.enabled and actor.tactical.mode==2)
				else:assert(state.player.combat.dodge_left>0.)
			"dead":state.player.vitals.hp=0.
			"context":actor.burst.map="different"
			"unmount":
				a.clear_map_effects()
				assert(crew.shots.active.is_empty() and effect.contacts.is_empty())
			"load":
				Snapshot.capture(a,state)
				assert(not state.session.runtime.player.has("burst"))
				var decoded=WorldState.decode(WorldState.encode(state))
				assert(not decoded.is_empty())
				actor.cooldown=0.
				Snapshot.restore(a,decoded)
				assert(is_equal_approx(actor.cooldown,.52))
		tick(60)
		actor.progression_ui_blocked=false
		state.player.vitals.hp=100.
		state.player.combat.dodge_left=0.
		if actor.tactical.enabled:actor.tactical.toggle()
		for frame in 14:tick(60,true)
		assert(actor.burst.is_empty() and actor.item().energy==48. and actor.cooldown>0.,str([mode,actor.burst,actor.cooldown]))
		print("PULSE_CANCEL_PASS ",mode)
	actor.set_physics_process(true)

func finish_range():
	# Keep lethal hits last. These are real exploration actors with permanent loot.
	await arrange(Grouped)
	line[0].record().vitals.hp=40.
	await strike()
	await frames(11)
	assert(hits.size()==3 and hits[2].hp==0. and actor.item().energy==44.)
	equip("arc")
	place(line[0],actor.position+Vector2(-310,0))
	actor.cooldown=0.
	actor.bloom=0.
	for i in 3:place(line[i+1],actor.position+Grouped[i])
	line[1].record().vitals.hp=32.
	line[2].record().vitals.hp=23.
	await frames(14)
	hits.clear()
	await fire_arc(2)
	assert(hits[0].hp==0. and hits[1].hp==0. and hits[2].hp==177.)
	print("PULSE_40_ARC_DOUBLE_LETHAL_PASS")

func run():
	await armory()
	effect=actor.handling.impacts.fx
	actor.weapon_contact.connect(func(record):hits.append(record))
	await control_group()
	await chains()
	await schedule()
	await redirect()
	await interrupts()
	await finish_range()
	print("FIRE_MODES_END")
	shell.request_exit()
