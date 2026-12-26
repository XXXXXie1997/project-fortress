extends SceneTree
## World coordinates, authoritative anchors and visibility must survive a view change.
var shell
var arena
var coordinator
var view

func _initialize():
	call_deferred("run")

func steps(n:=4):
	for i in n:await physics_frame

func mounted():
	while shell.mounting or shell.mount_queued or shell.arena==null:await process_frame
	arena=shell.arena
	await steps(7)

func interact():
	for down in [true,false]:
		var action:=InputEventAction.new()
		action.action="interact"
		action.pressed=down
		root.push_input(action,true)
		await process_frame
	await steps(7)

func place(x:float,y:float):
	arena.player.position=arena.projection.logical_to_world(Vector2(x,y))
	await steps(9)
	await process_frame

func check_room_enemy(actor,locked:bool):
	# Open doors now reveal the enemy through a local roof cutout.
	var seen:bool=actor.visible_to_player()
	assert(actor.visible==seen and (not locked or not seen))
	var model:Dictionary=view.stage.people.views.get(actor.get_instance_id(),{})
	assert((not model.is_empty() and model.fig.visible and model.shadow.visible)==seen)

func pose_samples()->Array:
	var samples:=[]
	var player=arena.player
	for actor in [player]+arena.targets:
		var body:CollisionShape2D=actor.get_node("ProjectileBody").get_child(0)
		samples.append([body.position,body.shape.radius,body.shape.height])
	var rig=player.visual.get_meta("hd_actor")
	rig.elapsed=0.
	rig.equip_age=1.
	rig.last_weapon=clampi(player.visual.weapon_index,0,3)
	rig.advance(0.)
	samples.append(player.aim_origin()-player.position)
	for n in 16:
		samples.append(player.visual.muzzle_position(Vector2.from_angle(n*PI/8.))-player.position)
	for b in arena.geometry.get_children():
		if b is StaticBody2D:
			var poly:CollisionPolygon2D=b.get_child(0)
			samples.append([b.position,b.collision_layer,poly.polygon])
	return samples

func load_suburbs(scene:String):
	shell=load(scene).instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	coordinator=shell.coordinator
	coordinator.saver=SaveService.new("user://expedition-test-%s"%Time.get_ticks_usec())
	assert(coordinator.create_world(648).ok)
	await mounted()
	assert(coordinator.depart("suburbs","south").ok)
	shell.queue_mount()
	await mounted()
	for actor in arena.targets:actor.set_physics_process(false)

func run():
	await load_suburbs("res://scenes/main.tscn")
	var control:=pose_samples()
	assert(coordinator.shutdown().ok)
	shell.audio_manager.shutdown_audio()
	shell.queue_free()
	await steps()
	await load_suburbs("res://scenes/relay/main.tscn")
	var observed:=pose_samples()
	assert(control.size()==observed.size())
	for n in control.size():
		assert(control[n]==observed[n],"anchor or geometry mismatch %d"%n)
	print("RELAY_PROJECTION_IDENTICAL_PASS samples=",observed.size())
	view=arena.geometry.scenery
	assert(view.stage.structures.size()==3 and view.stage.solids.size()==6)
	assert(arena.geometry.box_visuals.size()==8)
	var region:Dictionary=arena.catalog.suburbs
	assert(view.landmarks.size()==region.points.size()+region.objectives.size()+region.events.size())
	for obj in region.objectives+region.events:
		assert(view.landmarks.has(obj.id))
		assert(view.landmarks[obj.id].position==Vector2(obj.position[0],obj.position[1]))
	assert(view.stage.hero.visible and view.anchors.size()==11)
	assert(arena.targets.filter(func(e):return e.kind=="spitter" and view.anchors.has(e)).size()==1)
	assert(arena.targets.filter(func(e):return e.kind=="courier" and view.anchors.has(e)).size()==1)
	assert(not view.anchors[arena.player].is_visible_in_tree())
	var start:Vector2=arena.player.position
	Input.action_press("move_right")
	Input.action_press("aim")
	await steps(41)
	Input.action_release("move_right")
	Input.action_release("aim")
	assert(arena.player.position.x>start.x+55.)
	await steps(14)
	for key in arena.geometry.box_visuals:
		var box=arena.geometry.box_visuals[key]
		var record:Dictionary=arena.exploration.box(arena.state,key)
		assert(box.position==Vector2(record.position[0],record.position[1]))
		var obj=view.props[box]
		assert((obj.position-Vector3.UP*.047).distance_to(view.stage.flat(box.position))<.001)
	for i in arena.geometry.content.rooms.size():
		var room:Dictionary=arena.geometry.content.rooms[i]
		var door:Rect2=arena.geometry.rect(room.door)
		var rect:Rect2=arena.geometry.rect(room.rect)
		await place(door.get_center().x,door.end.y+70.)
		for enemy in arena.targets:
			if rect.has_point(arena.projection.world_to_logical(enemy.position)):
				check_room_enemy(enemy,room.locked)
		var entry=view.stage.structures[i]
		assert(entry.cap.visible)
		if room.locked:continue
		await place(rect.get_center().x,rect.get_center().y)
		assert(not entry.cap.visible and not entry.walls.visible and entry.shell.visible)
	print("RELAY_ROOM_VISIBILITY_PASS")
	await place(1680,650)
	await interact()
	assert(arena.geometry.doors.has("supply") and view.stage.gates.supply.visible)
	await place(1320,1190)
	assert(arena.nearby().id=="key_cache")
	await interact()
	assert(arena.hud.inventory_panel.visible)
	arena.exploration.tick_search(arena.state,5)
	assert(arena.exploration.take_all(arena.state,"key_cache").size()==1)
	arena.hud.inventory_panel.close_panel()
	while arena.hud.inventory_panel.visible:await process_frame
	await place(1680,650)
	await interact()
	assert(not arena.geometry.doors.has("supply") and not view.stage.gates.supply.visible)
	await place(1650,350)
	assert(not view.stage.structures[0].cap.visible and arena.nearby().id=="supply_vault")
	var saved:Vector2=arena.player.position
	assert(coordinator.shutdown().ok)
	assert(coordinator.restore().ok)
	await mounted()
	assert(arena.player.position.distance_to(saved)<.1)
	assert(not arena.geometry.doors.has("supply"))
	assert(not arena.geometry.scenery.stage.gates.supply.visible)
	print("RELAY_LOCK_AND_RELOAD_PASS")
	await place(2260,1200)
	await interact()
	assert(arena.state.expedition.map_id=="armory")
	assert(arena.player.visual.modulate.a==0. and not arena.player.visual.has_meta("hd_actor"))
	assert(arena.geometry.scenery.stage.hero.is_visible_in_tree())
	await place(110,1500)
	await interact()
	assert(arena.state.expedition.map_id=="suburbs")
	assert(arena.player.visual.has_meta("hd_actor"))
	assert(arena.geometry.scenery.stage.hero.visible)
	assert(not arena.geometry.doors.has("supply"))
	await place(100,1720)
	await interact()
	await mounted()
	assert(coordinator.state.session.location=="base" and arena.has_node("Compound"))
	print("RELAY_RETURN_FROM_HIGHWAY_PASS")
	shell.request_exit()
