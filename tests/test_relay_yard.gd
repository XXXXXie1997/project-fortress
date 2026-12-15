extends SceneTree
## Regression test for the alternate base. Use a separate store and the actual input map.
const Session = preload("res://scenes/relay/main.tscn")
const Handling = preload("res://scripts/relay/handling.gd")
var shell
var arena
var player

func _initialize():
	call_deferred("run")

func steps(n: int):
	for i in n: await physics_frame

func settle():
	while shell.arena == null or shell.mounting or shell.mount_queued: await process_frame
	arena = shell.arena
	player = arena.player
	await steps(5)

func pointer(button: MouseButton, pressed: bool, point: Vector2):
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.position = root.get_stretch_transform() * point
	e.global_position = e.position
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await steps(3)

func check_view():
	var stage = arena.get_node("Compound").stage
	assert(not arena.draw_environment and not stage.pixel.visible and not stage.silhouette.visible)
	assert(stage.models.size() == arena.fixtures.size())
	assert(stage.hero.visible and player.visual.modulate.a == 0.)
	for unit in arena.fixtures:
		assert(unit.modulate.a == 0.)
		var model = stage.models[unit.get_instance_id()].mesh
		assert(model.position.distance_to(stage.flat(unit.position)) < .001)
	var size := root.get_visible_rect().size
	for pt in [Vector2.ZERO, size, size*.5, size*-.4, size*3., Vector2(size.x,0), Vector2(0,size.y),
			Vector2(size.x*.5,size.y), Vector2(size.x,size.y*.5), Vector2(0,size.y*.5), Vector2(size.x*.5,0)]:
		var delta: Vector2 = pt - size*.5
		var lead := Handling.lead(pt,size)
		assert(lead.dot(delta) >= 0. and lead.length() <= delta.length()+.1)
		assert(absf(lead.cross(delta.normalized())) < .1)
		assert(absf(lead.x) <= size.x*.236 and absf(lead.y) <= size.y*.176)
		var foot:Vector2=(size*.5-lead)*1280./size.x
		assert(Rect2(309,135,662,475).encloses(Rect2(foot-Vector2(28,92),Vector2(56,100))))
		for width in [60.,200.,275.]:
			var text:=Rect2(Handling.notice_position(foot,width),Vector2(width,36))
			assert(Rect2(309,134,662,473).encloses(text))
	var store: Dictionary = arena.state.base.energy_store
	var amount: float = store.energy
	store.energy = 0.
	await process_frame
	await process_frame
	assert(stage.power_level == 0)
	for lamp in stage.lights:
		if lamp != stage.energy_lamp: assert(lamp.light_energy == 0.)
	store.energy = amount
	await process_frame
	await process_frame
	assert(stage.power_level > 0)
	for lamp in stage.lights:
		if lamp != stage.energy_lamp: assert(lamp.light_energy > 0.)

func charge_key():
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=KEY_R
		e.physical_keycode=KEY_R
		e.pressed=down
		root.push_input(e,true)

func check_charge():
	var item: Dictionary = player.item()
	var energy: float = item.energy
	var combat: Dictionary = arena.state.player.combat
	charge_key()
	assert(combat.charging)
	charge_key()
	assert(not combat.charging)
	await steps(3)
	print("SAME_FRAME ",player.handling.feedback," energy=",item.energy)
	assert(player.handling.feedback=="充电停止" and item.energy==energy)
	var stored:={}
	for id in arena.state.items:
		var battery: Dictionary = arena.state.items[id]
		if battery.container_id=="bag" and battery.get("is_battery",false):
			stored[id]=battery.energy
			battery.energy=0.
	assert(not stored.is_empty())
	charge_key()
	await steps(3)
	assert(not combat.charging and player.handling.feedback=="没有可用的电池")
	for id in stored: arena.state.items[id].energy=stored[id]
	charge_key()
	await steps(4)
	assert(combat.charging and item.energy>energy and player.handling.feedback=="充电中")
	charge_key()
	await steps(3)
	assert(not combat.charging and player.handling.feedback=="充电停止")

func check_input():
	var size := root.get_visible_rect().size
	var center := size * Vector2(.59,.5)
	var item: Dictionary = player.item()
	item.energy = 35.
	var before: float = item.energy
	await pointer(MOUSE_BUTTON_LEFT,true,center)
	await pointer(MOUSE_BUTTON_LEFT,false,center)
	assert(item.energy < before and not arena.management.root_panel.visible)
	await steps(24)
	before = item.energy
	arena.management.show_buildings()
	await steps(5)
	await pointer(MOUSE_BUTTON_LEFT,true,size*.02)
	arena.management.root_panel.hide()
	await steps(18)
	assert(item.energy == before)
	await pointer(MOUSE_BUTTON_LEFT,false,center)
	await pointer(MOUSE_BUTTON_RIGHT,true,center)
	await steps(15)
	assert(arena.state.player.combat.aiming and player.handling.amount == 1.)
	shell.show_pause()
	await process_frame
	shell.cancel_overlay()
	await steps(6)
	assert(not arena.state.player.combat.aiming and player.camera.position.is_zero_approx())
	await pointer(MOUSE_BUTTON_RIGHT,false,center)
	await pointer(MOUSE_BUTTON_LEFT,true,center)
	await pointer(MOUSE_BUTTON_LEFT,false,center)
	assert(item.energy < before)

func check_focus():
	var pos: Vector2 = player.position
	var before: float = player.item().energy
	player.sprint_latched = true
	player.handling.blur()
	for action in ["move_right","sprint","aim","fire"]: Input.action_press(action)
	await steps(12)
	assert(not player.sprint_latched)
	player.handling.refocus()
	await steps(12)
	assert(player.position == pos and player.item().energy == before)
	assert(not arena.state.player.combat.sprinting and player.handling.amount == 0.)
	Input.action_press("move_left")
	await steps(3)
	assert(player.position.x < pos.x and not arena.state.player.combat.sprinting)
	for action in ["move_left","move_right","sprint","aim","fire"]: Input.action_release(action)
	await steps(3)
	Input.action_press("move_right")
	Input.action_press("sprint")
	await steps(3)
	assert(player.velocity.x > 0. and arena.state.player.combat.sprinting)
	Input.action_release("move_right")
	Input.action_release("sprint")
	await steps(4)

func run():
	shell = Session.instantiate()
	root.add_child(shell)
	shell.tutorial_enabled = false
	var c = shell.coordinator
	c.saver = SaveService.new("user://relay-yard-%d" % Time.get_ticks_usec())
	assert(c.create_world(115).ok)
	await settle()
	await check_view()
	await check_charge()
	await check_input()
	await check_focus()
	var pos: Vector2 = player.position
	var energy: float = player.item().energy
	assert(c.shutdown().ok)
	for action in ["move_right","sprint","aim","fire"]: Input.action_press(action)
	assert(c.restore().ok)
	await settle()
	await steps(20)
	assert(not arena.state.player.combat.aiming and player.handling.amount == 0.)
	for action in ["move_right","sprint","aim","fire"]: Input.action_release(action)
	await steps(4)
	assert(player.position.distance_to(pos) < .01 and is_equal_approx(energy,player.item().energy))
	await check_view()
	Input.action_press("fire")
	await steps(3)
	Input.action_release("fire")
	assert(player.item().energy < energy)
	print("RELAY_YARD_INPUT_RESTORE_PASS")
	shell.request_exit()
