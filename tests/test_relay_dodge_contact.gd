extends "res://tests/test_relay_chart.gd"

func run():
	shell=load("res://scenes/relay/main.tscn").instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://moving-%d"%Time.get_ticks_usec())
	assert(c.create_world(65).ok)
	await mounted()
	inv=c.services.inventory
	assert(c.depart("suburbs","south").ok)
	shell.queue_mount()
	await mounted()
	var p=a.player
	var handling=p.handling
	# Freeze the rest of the group, but keep the actual blocker moving on both maps.
	var enemy=a.targets.filter(func(e):return not e.spec.get("boss",false) and not e.spec.get("ranged",false))[0]
	var combat:Dictionary=state.player.combat
	var place:Array=a.projection.project_array([680,1500])
	await jump(place)
	var origin:Vector2=p.position
	enemy.position=origin+Vector2(60,0)
	await frames(8)
	enemy.set_physics_process(true)
	enemy.hear(origin,true)
	Input.action_press("move_right")
	for i in 180:
		await physics_frame
		if handling.dodge_tip:
			print("HINT ",enemy.kind," at tick ",i," elapsed=",handling.blocked_for," hp=",state.player.vitals.hp," attack=",enemy.record().attack_left)
			await snapshot("contact")
			break
	assert(handling.dodge_tip)
	await frames(6)
	var mask:int=enemy.collision_mask
	assert(mask==11 and enemy.is_physics_processing())
	var start:Vector2=enemy.position
	await dodge()
	assert(enemy.collision_mask==(mask & ~2))
	for i in 11:await physics_frame
	print("DODGED stamina=",combat.stamina," hp=",state.player.vitals.hp," beyond_enemy=",p.position.x-enemy.position.x," hint=",handling.dodge_tip)
	Input.action_release("move_right")
	assert(p.position.x>enemy.position.x+12 and combat.stamina<100 and not handling.dodge_tip)
	await snapshot("clear")
	for i in 5:await physics_frame
	assert(enemy.collision_mask==mask and enemy.position.distance_to(start)<32.)
	await approach("escape")
	await tap("interact")
	await mounted()
	assert(c.begin_night("manual").ok)
	shell.queue_mount()
	await mounted()
	assert(a.running and not a.targets.is_empty())
	enemy=a.targets[0]
	p=a.player
	origin=a.grid.logical_to_world(Vector2(1450,750))
	p.position=origin
	enemy.position=origin+Vector2(55,0)
	start=enemy.position
	mask=enemy.collision_mask
	assert(mask==119 and enemy.is_physics_processing())
	Input.action_press("move_right")
	for i in 5:await physics_frame
	await snapshot("base-before")
	await dodge()
	print("BASE MASK ",mask," -> ",enemy.collision_mask," player=",p.collision_mask)
	assert(enemy.collision_mask==(mask & ~2) and p.collision_mask==41)
	for i in 14:await physics_frame
	Input.action_release("move_right")
	print("BASE AFTER ",enemy.collision_mask," p=",p.position-origin," e=",enemy.position-start)
	assert(enemy.collision_mask==mask and p.collision_mask==45)
	assert(p.position.x>enemy.position.x+12 and enemy.position.distance_to(start)<40)
	await snapshot("base-clear")
	print("ACTIVE_DODGE_PASS")
	shell.request_exit()

func dodge():
	for down in [true,false]:
		var key:=InputEventKey.new()
		key.physical_keycode=KEY_SPACE
		key.pressed=down
		root.push_input(key,true)
		await physics_frame
