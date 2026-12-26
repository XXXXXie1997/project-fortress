extends "res://tests/test_relay_expedition.gd"
## Compare old and new scenes through real map transitions, not just directly loaded levels.
func travel(x:float,y:float,map:String):
	await place(x,y)
	assert(arena.nearby().kind=="exit")
	await interact()
	assert(arena.state.expedition.map_id==map)
	for actor in arena.targets:actor.set_physics_process(false)

func sample_district()->Array:
	var result:=[]
	var player=arena.player
	assert(not player.visual.has_meta("hd_actor"))
	for actor in [player]+arena.targets:
		var body:CollisionShape2D=actor.get_node("ProjectileBody").get_child(0)
		result.append([body.position,body.shape.radius,body.shape.height])
	for angle in 16:
		result.append(player.visual.muzzle_position(Vector2.from_angle(angle*PI/8.))-player.position)
	for b in arena.geometry.get_children():
		if b is StaticBody2D:
			result.append([b.position,b.collision_layer,b.get_child(0).polygon])
	return result

func persistence(door:String,locked:bool):
	var feet:Vector2=arena.player.position
	assert(coordinator.shutdown().ok)
	assert(coordinator.restore().ok)
	await mounted()
	for actor in arena.targets:actor.set_physics_process(false)
	view=arena.geometry.scenery
	assert(arena.player.position.distance_to(feet)<.2)
	assert(arena.geometry.doors.has(door)==locked and view.stage.gates[door].visible==locked)
	assert(arena.player.visual.modulate.a==0. and not arena.player.visual.has_meta("hd_actor"))
	assert(view.stage.hero.is_visible_in_tree())

func explore(city:bool):
	view=arena.geometry.scenery
	var stage=view.stage
	var data:Dictionary=arena.geometry.content
	assert(stage.structures.size()==(5 if city else 3))
	assert(stage.solids.size()==(9 if city else 7))
	assert(stage.roads.size()==(4 if city else 2))
	var extra:=["city_contact","survey_clinic"] if city else ["survey_freight","survey_repair","freight_sample"]
	assert(view.landmarks.size()==5+extra.size())
	for entry in arena.catalog[data.id].objectives+arena.catalog[data.id].events:
		assert(entry.id in extra and view.landmarks.has(entry.id))
		assert(view.landmarks[entry.id].position==Vector2(entry.position[0],entry.position[1]))
		extra.erase(entry.id)
	assert(extra.is_empty())
	assert(arena.targets.size()==(11 if city else 8))
	var special:="spitter" if city else "pavise"
	assert(arena.targets.filter(func(e):return e.kind==special).size()==1)
	assert(arena.geometry.box_visuals.size()==(9 if city else 8))
	assert(view.anchors.is_empty() and stage.hero.is_visible_in_tree())
	assert(arena.player.visual.modulate.a==0.)
	for key in data.points:
		var entry:Dictionary=arena.catalog[data.id].points[key]
		assert(view.landmarks[key].position==Vector2(entry.position[0],entry.position[1]))
	for box in data.containers:
		var anchor=arena.geometry.box_visuals[box.id]
		var p:Vector2=arena.projection.logical_to_world(Vector2(box.position[0],box.position[1]))
		assert(anchor.position.is_equal_approx(p))
		assert((view.props[anchor].position-Vector3.UP*.047).distance_to(stage.flat(p))<.001)
	var locked:Dictionary
	for i in data.rooms.size():
		var room:Dictionary=data.rooms[i]
		var door:Rect2=arena.geometry.rect(room.door)
		var rect:Rect2=arena.geometry.rect(room.rect)
		await place(door.get_center().x,door.end.y+66.)
		var house:Dictionary=stage.structures[i]
		assert(house.cap.visible and house.walls.visible)
		for actor in arena.targets:
			if rect.has_point(arena.projection.world_to_logical(actor.position)):
				check_room_enemy(actor,room.locked)
		for box in arena.geometry.box_visuals.values():
			if rect.has_point(arena.projection.world_to_logical(box.position)):
				assert(not box.visible and not view.props[box].visible)
		if room.locked:
			locked=room
			continue
		await place(rect.get_center().x,rect.get_center().y)
		assert(not house.cap.visible and not house.walls.visible and house.shell.visible)
	var at:Vector2=arena.geometry.rect(locked.door).get_center()+Vector2(0,52)
	await place(at.x,at.y)
	assert(arena.nearby().kind=="door")
	await interact()
	await persistence(locked.id,true)
	var key:="apartment_key" if city else "locker_key"
	var item:Dictionary=arena.exploration.box(arena.state,key)
	arena.player.position=Vector2(item.position[0],item.position[1])+Vector2(25,0)
	await steps(10)
	assert(arena.nearby().id==key)
	await interact()
	assert(arena.hud.inventory_panel.visible)
	arena.exploration.tick_search(arena.state,5.)
	assert(arena.exploration.take_all(arena.state,key).size()==1)
	arena.hud.inventory_panel.close_panel()
	while arena.hud.inventory_panel.visible:await process_frame
	await place(at.x,at.y)
	await interact()
	assert(not arena.geometry.doors.has(locked.id) and not view.stage.gates[locked.id].visible)
	var center:Vector2=arena.geometry.rect(locked.rect).get_center()
	await place(center.x,center.y)
	await persistence(locked.id,false)
	await steps(9)
	for house in view.stage.structures:
		if house.grid.has_point(center/48.):
			assert(not house.cap.visible and not house.walls.visible and house.shell.visible)
	if city:
		await place(2530,330)
		assert(arena.nearby().id=="city_contact" and view.props[view.landmarks.city_contact].visible)
	print("RELAY_DISTRICT_RELOAD_PASS ",data.id)

func run():
	var controls:={}
	for modern in [false,true]:
		await load_suburbs("res://scenes/relay/main.tscn" if modern else "res://scenes/main.tscn")
		# Only prerequisite for the urban crossing. Door keys still come from real containers.
		assert(arena.exploration.unlock_map(arena.state,"city"))
		for city in [false,true]:
			var map:="city" if city else "armory"
			await travel(2260,320 if city else 1200,map)
			var samples:=sample_district()
			if modern:
				assert(controls[map].size()==samples.size())
				for k in samples.size():
					assert(controls[map][k]==samples[k],"%s sample %s"%[map,k])
				print("RELAY_DISTRICT_PROJECTION_PASS ",map," ",samples.size())
				await explore(city)
			else:
				controls[map]=samples
			await travel(100,1940 if city else 1500,"suburbs")
			assert(arena.player.visual.has_meta("hd_actor") and arena.player.visual.modulate.a==1.)
			if modern:assert(arena.geometry.scenery.stage.hero.is_visible_in_tree())
		if not modern:
			assert(coordinator.shutdown().ok)
			shell.audio_manager.shutdown_audio()
			shell.queue_free()
			await steps()
	await place(100,1720)
	await interact()
	await mounted()
	assert(arena.has_node("Compound"))
	print("RELAY_DISTRICTS_PASS")
	shell.request_exit()
