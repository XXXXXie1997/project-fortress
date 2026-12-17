extends "res://tests/test_relay_chart.gd"

func run():
	shell=load("res://scenes/relay/main.tscn").instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://blocked-%d"%Time.get_ticks_usec())
	assert(c.create_world(65).ok)
	await mounted()
	inv=c.services.inventory
	assert(c.depart("suburbs","south").ok)
	shell.queue_mount()
	await mounted()
	var p=a.player
	var handling=p.handling
	var enemy=a.targets[0]
	var combat:Dictionary=state.player.combat
	var place:Array=a.projection.project_array([680,1500])
	await jump(place)
	var origin:Vector2=p.position
	enemy.position=origin+Vector2(65,0)
	await frames(30)
	assert(a.enemy_visible_to_player(enemy))
	# Keep holding the same direction across invalid states. None may start the hint.
	a.ambient_brightness=.01
	Input.action_press("move_right")
	await quiet(42)
	assert(p.get_slide_collision_count()>0 and not a.enemy_visible_to_player(enemy))
	combat.dodge_cooldown=1.
	a.ambient_brightness=1.
	await quiet(35)
	assert(a.enemy_visible_to_player(enemy))
	combat.dodge_cooldown=0.
	combat.exhausted=true
	combat.stamina=0.
	combat.recovery_delay=1.
	await quiet(35)
	combat.exhausted=false
	combat.stamina=100.
	await tap("map")
	assert(hud.full_map)
	await quiet(30)
	Input.action_release("move_right")
	await tap("cancel")
	# A head-on wall stops movement but can never be crossed with a dodge.
	enemy.position=origin+Vector2(500,0)
	var wall:=StaticBody2D.new()
	var shape:=CollisionShape2D.new()
	var rectangle:=RectangleShape2D.new()
	rectangle.size=Vector2(10,120)
	shape.shape=rectangle
	wall.add_child(shape)
	wall.position=origin+Vector2(65,0)
	a.add_child(wall)
	await jump(place)
	Input.action_press("move_right")
	await quiet(44)
	assert(p.get_slide_collision(0).get_collider()==wall)
	Input.action_release("move_right")
	wall.queue_free()
	await jump(place)
	enemy.position=origin+Vector2(65,39)
	Input.action_press("move_right")
	var contacts:=0
	for i in 44:
		await physics_frame
		if p.get_slide_collision_count()>0:contacts+=1
		assert(not handling.dodge_tip)
	assert(contacts>0 and p.position.x>enemy.position.x)
	Input.action_release("move_right")
	await jump(place)
	enemy.position=origin+Vector2(65,0)
	await frames()
	print("NO_FALSE_HINT_PASS glancing_contacts=",contacts)
	Input.action_press("move_right")
	for i in 14:await physics_frame
	print("TOUCH ",p.position-origin," ",p.get_position_delta()," collisions=",p.get_slide_collision_count())
	assert(not handling.dodge_tip)
	for i in 30:await physics_frame
	print("BLOCKED ",p.position-origin," ",p.get_position_delta()," collisions=",p.get_slide_collision_count()," visible=",a.enemy_visible_to_player(enemy)," feedback=",handling.feedback," remaining=",handling.notice_left)
	await snapshot("blocked")
	assert(handling.dodge_tip and p.get_slide_collision(0).get_collider()==enemy)
	var before:float=combat.stamina
	await tap("dodge")
	assert(not handling.dodge_tip and combat.stamina<before and combat.dodge_cooldown>0)
	print("DODGE ",p.position-origin," ",p.get_position_delta()," stamina=",combat.stamina," cooldown=",combat.dodge_cooldown)
	await snapshot("passed")
	Input.action_release("move_right")
	await frames(20)
	assert(p.position.x>enemy.position.x+24)
	# A second encounter does not spam the player. Advance only the UI timer for the next case.
	await jump(place)
	Input.action_press("move_right")
	await quiet(42)
	assert(handling.dodge_tip_delay>0)
	Input.action_release("move_right")
	await frames()
	handling.dodge_tip_delay=0.
	Input.action_press("move_right")
	for i in 29:await physics_frame
	assert(handling.dodge_tip)
	Input.action_release("move_right")
	await frames()
	assert(not handling.dodge_tip)
	handling.dodge_tip_delay=0.
	Input.action_press("move_right")
	for i in 29:await physics_frame
	assert(handling.dodge_tip)
	await tap("map")
	assert(hud.full_map and not handling.dodge_tip)
	Input.action_release("move_right")
	await tap("cancel")
	handling.dodge_tip_delay=0.
	Input.action_press("move_right")
	for i in 29:await physics_frame
	assert(handling.dodge_tip)
	for i in 90:await physics_frame
	assert(not handling.dodge_tip and p.get_slide_collision_count()>0)
	Input.action_release("move_right")
	print("BODY_BLOCK_PASS")
	shell.request_exit()

func quiet(count:int):
	for i in count:
		await physics_frame
		assert(not a.player.handling.dodge_tip)
