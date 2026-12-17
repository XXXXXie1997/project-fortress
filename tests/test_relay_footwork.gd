extends "res://tests/test_relay_first_sortie.gd"
## 基地实机输入，在同一瞄向下前进、后退、冲刺和挥刀。
func run():
	shell=load("res://scenes/relay/main.tscn").instantiate()
	game.size=Vector2i(root.get_visible_rect().size)
	game.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(game)
	game.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://footwork-%d"%Time.get_ticks_usec())
	assert(c.create_world(11).ok)
	await mounted()
	game.size=Vector2i(root.get_visible_rect().size)
	await frames(6)
	var stage=shell.arena.get_node("Compound").stage
	var hero=stage.hero
	var crew=stage.people
	var mouse:=InputEventMouseMotion.new()
	mouse.position=root.get_visible_rect().size*Vector2(.82,.5)
	mouse.global_position=mouse.position
	game.push_input(mouse,true)
	await frames(12)
	shell.arena.hud.sprint_toggle=false
	for action in ["move_right","move_left","sprint"]:
		var move:String="move_right" if action=="sprint" else action
		if action=="sprint":Input.action_press("sprint")
		Input.action_press(move)
		await frames(17)
		var rate:float=hero.gait.ground_speed
		print("STEP ",action," speed=",rate," drive=",hero.gait.drive," run=",hero.gait.run)
		await snapshot(action)
		assert(rate>2. and (hero.gait.run>.8)==(action=="sprint"))
		assert(hero.gait.drive.y*(-1. if action=="move_left" else 1.)>.75)
		Input.action_release(move)
		Input.action_release("sprint")
		await frames(20)
		assert(hero.gait.pace<.01)
	await key(KEY_E)
	await frames(72)
	await snapshot("ready")
	Input.action_press("fire")
	await frames(2)
	Input.action_release("fire")
	await snapshot("launch")
	await frames(6)
	await snapshot("cut")
	assert(hero.gait.follow>.6)
	await frames(10)
	await snapshot("return")
	await frames(16)
	assert(hero.gait.recover==0. and crew.trail.samples.is_empty())
	print("FOOTWORK_PASS")
	shell.request_exit()
