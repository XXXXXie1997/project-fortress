extends "res://tests/test_relay_districts.gd"
## Inject known hit results through the same actors as real encounters.
var gui:=DisplayServer.get_name()!="headless"
var output:=OS.get_environment("CHECKROOT")
var tag:=OS.get_environment("RUN")
var popups

func snap(id:String):
	if not gui:return
	await RenderingServer.frame_post_draw
	if not output.is_empty():
		assert(root.get_texture().get_image().save_png(output+"/"+tag+"-"+id+".png")==OK)

func kinds()->Array:
	return popups.events.map(func(e):return e.kind)

func check_layout():
	if not gui:return
	var occupied:=[]
	var bars=arena.geometry.scenery.indicators.warnings.panels
	for b in popups.bounds:
		assert(Rect2(0,0,1280,720).encloses(b))
		for other in occupied:assert(not other.intersects(b))
		for panel in bars.values():assert(not b.intersects(panel.area))
		occupied.append(b)
	assert(occupied.size()==popups.events.size(),str([kinds(),occupied]))

func cluster():
	await place(650,1260)
	var hero=arena.player
	popups=hero.handling.impacts
	var offsets:=[Vector2(-163,-34),Vector2(-94,-35),Vector2(117,-30),Vector2(180,12)]
	for i in offsets.size():
		var unit=arena.targets[i]
		unit.position=hero.position+offsets[i]
		unit.record().armor={"durability":40.,"rating":10.}
		unit.record().attack_left=.26
	await steps(5)
	var old:float=arena.config.minimum_damage_fraction
	arena.config.minimum_damage_fraction=0.
	arena.hit(arena.targets[0],6.)
	assert(kinds()==["armor"],str(kinds()))
	assert(not is_instance_valid(arena.blood_visual) or arena.blood_visual.bursts.is_empty())
	arena.config.minimum_damage_fraction=old
	arena.targets[1].record().action.dodge_left=.1
	arena.hit(arena.targets[1],8.)
	arena.hit(arena.targets[2],0.)
	assert(kinds()==["armor","blocked","zero"])
	arena.hit(arena.targets[3],7.8,{"penetration":5.})
	assert(kinds()==["armor","blocked","zero","hp","armor"])
	assert(arena.blood_visual.bursts.size()==1)
	DamageRules.start_heal(hero.heals,{"cast_time":1.,"instant":10.})
	hero.receive_attack({"damage":9,"penetration":3})
	assert(hero.heals.is_empty() and hero.handling.feedback=="治疗中断")
	assert(kinds().slice(-2)==["hp","armor"])
	await steps(4)
	var traces=arena.geometry.scenery.stage.people.traces
	assert(traces.mist!=null and traces.mist.visible_instance_count>0)
	await snap("crowd")
	check_layout()
	var age:float=popups.events[0].age
	paused=true
	for i in 7:await process_frame
	assert(popups.events[0].age==age)
	paused=false
	await steps(45)
	assert(popups.events.is_empty() and arena.blood_visual.bursts.is_empty())
	var hp:float=arena.state.player.vitals.hp
	DamageRules.start_heal(hero.heals,{"instant":1.,"rate":3.,"duration":.45})
	await steps(14)
	assert(kinds()==["heal"] and is_equal_approx(popups.events[0].amount,arena.state.player.vitals.hp-hp))
	await snap("recover")
	check_layout()
	arena.targets[1].hide()
	arena.hit(arena.targets[1],1.)
	assert(kinds()==["heal"])
	print("FEEDBACK_RESULTS_PASS ",root.size," paused=true heal=",popups.events[0].amount)

func remains():
	var unit=arena.targets[3]
	var id:String=unit.enemy_id
	var spot:Vector2=unit.position
	arena.hit(unit,10000.)
	arena.hit(unit,10000.)
	await steps(33)
	assert(arena.blood_visual.stains.keys()==[id])
	await snap("down")
	await travel(2260,1200,"armory")
	assert(popups.events.is_empty() and arena.blood_visual.stains.is_empty())
	await travel(100,1500,"suburbs")
	for iteration in 2:
		await place(650,1260)
		await steps(6)
		var blood=arena.blood_visual
		assert(blood.corpses.keys()==[id] and blood.stains.keys()==[id])
		var group=arena.geometry.scenery.stage.people
		assert(group.traces.pools.visible_instance_count==8)
		var pickup=arena.geometry.box_visuals["loot_"+id]
		assert(pickup.global_position.distance_to(spot)<1.)
		assert(arena.geometry.scenery.props[pickup].scale.x<.6)
		var key=blood.corpses[id].get_instance_id()
		assert(group.views.has(key) and group.views[key].fig.visible)
		assert(blood.corpses[id].global_position.distance_to(spot)<1.)
		assert(not arena.targets.any(func(e):return e.enemy_id==id))
		await snap("restore"+str(iteration))
		if iteration==0:
			assert(coordinator.shutdown().ok and coordinator.restore().ok)
			await mounted()
			for e in arena.targets:e.set_physics_process(false)
			popups=arena.player.handling.impacts
			assert(popups.events.is_empty())
	print("FEEDBACK_REMAINS_PASS ",id," ",spot)

func stress():
	var state:String=WorldState.encode(arena.state)
	var p:Vector2=arena.player.position
	var blood=arena.blood_visual
	for i in 160:
		var at:=p+Vector2(54*(i%10-5),30*(i/10-5))
		popups.add(at,"hp",float(i+1),false)
		blood.show_hit(2.,at)
	assert(popups.events.size()==128 and blood.bursts.size()==24)
	assert(WorldState.encode(arena.state)==state)
	await steps(3)
	await snap("peak")
	print("FEEDBACK_PEAK ",popups.events.size()," drawn=",popups.bounds.size()," bursts=",blood.bursts.size())
	await steps(46)
	assert(popups.events.is_empty() and blood.bursts.is_empty())
	arena.clear_map_effects()
	await steps()
	assert(blood.stains.is_empty() and blood.corpses.is_empty())
	var traces=arena.geometry.scenery.stage.people.traces
	assert(traces.pools.visible_instance_count==0 and traces.mist.visible_instance_count==0)
	print("FEEDBACK_CLEAR_PASS")

func preview():
	var hero=arena.player
	var tool=hero.tactical
	var inv=arena.inventory
	var state:Dictionary=arena.state
	var weapon:Dictionary=hero.item()
	# Isolated equipment fixture. All three overlay modes read the actual plug-in.
	var original:String=weapon.plugins.get("tactical","")
	var pointer:=InputEventMouseMotion.new()
	pointer.position=root.get_visible_rect().size*Vector2(.68,.45)
	pointer.global_position=pointer.position
	root.push_input(pointer,true)
	for kind in ["light","laser","launcher"]:
		var plugin:Dictionary=inv.spawn(state,"tactical_"+kind,"warehouse")
		assert(not plugin.is_empty())
		plugin.container_id="plugin"
		plugin.energy=12.
		weapon=hero.item()
		weapon.plugins.tactical=plugin.id
		weapon.tactical_enabled=true
		await steps(6)
		assert(tool.enabled and tool.battery().id==plugin.id)
		if kind=="light":
			assert(tool.light.enabled)
			var stage=arena.geometry.scenery.stage
			var pos:Vector2=hero.global_position
			var hit:Dictionary=hero.get_world_2d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters2D.create(pos,pos+pos.direction_to(hero.get_global_mouse_position())*280.,1))
			if not hit.is_empty():assert(stage.beam.spot_range<=stage.flat(hit.position).distance_to(stage.flat(pos))+.2)
		if kind=="launcher":
			var polygon:PackedVector2Array=tool.polygon(tool.landing,120.)
			assert(polygon.size()==64)
			var clipped:=0
			for point in polygon:
				var length:float=tool.landing.distance_to(tool.to_global(point))
				assert(length<=120.01)
				if length<119.:clipped+=1
			print("CLIPPED ",clipped)
			tool.destination=tool.landing
			tool.flight_start=hero.global_position+Vector2.UP*40.
			tool.flight=.29
			await snap("flight")
			tool.flight=0.
			tool.pulse=.2
			await steps(2)
		await snap(kind)
		weapon.plugins.tactical=original
		weapon.tactical_enabled=false
		state.items.erase(plugin.id)
		tool.reset_map_effects()
		await steps()
		assert(tool.pulse==0. and tool.flight==0. and not tool.light.enabled)
	print("FEEDBACK_OVERLAYS_PASS")

func after_dark():
	assert(coordinator.create_world(919).ok)
	await mounted()
	assert(coordinator.to_dusk().ok and coordinator.begin_night("explore",true,"suburbs","south").ok)
	shell.queue_mount()
	await mounted()
	assert(arena.state.expedition.period=="night")
	for unit in arena.targets:unit.set_physics_process(false)
	await cluster()
	await preview()
	print("FEEDBACK_NIGHT_PASS")

func doorway():
	var warnings=preload("res://scripts/relay/warnings.gd").new()
	var bodies:Array[Rect2]=[Rect2(610,275,54,103)]
	var taken:Array[Rect2]=[]
	for i in 8:bodies.append(Rect2(550+i*9,286+i*5,52,96))
	for i in 8:
		var panel=warnings.place(Vector2(565+i*6,301-i*3),Vector2(73,24) if i%3==0 else Vector2(48,13),bodies,taken)
		assert(not panel.intersects(bodies[0]))
		for j in i:assert(not panel.intersects(taken[j]))
	print("FEEDBACK_DOORWAY_PASS")

func run():
	doorway()
	await load_suburbs("res://scenes/relay/main.tscn")
	await cluster()
	await remains()
	await stress()
	tag+="-night"
	await after_dark()
	shell.request_exit()
