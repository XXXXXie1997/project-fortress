extends "res://tests/test_relay_growth.gd"
const Sample=preload("res://scripts/game/session/freight_sample.gd")

func badge():
	var hint=shell.field_alert
	assert(shell.panel.visible and hint.visible and not paused)
	assert(hint.mouse_filter==Control.MOUSE_FILTER_IGNORE)
	assert(root.get_visible_rect().grow(1).encloses(hint.get_global_rect()))
	assert(not hint.get_global_rect().intersects(shell.panel.get_global_rect()))
	assert(is_equal_approx(hint.health,state.player.vitals.hp))

func sample():
	await hotkey(KEY_F1)
	await press(find_button(shell.rows,"支线"))
	await mounted()
	var a=shell.arena
	for point in a.catalog.armory.events:
		if point.id==Sample.POINT:
			a.player.position=Vector2(point.position[0]+45,point.position[1]+22)
	await frames(10)
	await hotkey(KEY_F)
	badge()
	var original:Rect2=find_button(shell.rows,"带走样机").get_global_rect()
	var hp:float=state.player.vitals.hp
	await snapshot("sample")
	for i in 600:
		await process_frame
		if shell.field_alert.recent>0:break
	await frames(2)
	badge()
	assert(state.player.vitals.hp<hp and shell.field_alert.recent>0)
	assert(find_button(shell.rows,"带走样机").get_global_rect()==original and Sample.entry(state).is_empty())
	await snapshot("hit")
	print("FIELD_HIT ",hp," -> ",shell.field_alert.health)
	await hotkey(KEY_ESCAPE)
	assert(not shell.panel.visible and not shell.field_alert.visible and not shell.interface_open())
	assert(Sample.entry(state).is_empty())
	await hotkey(KEY_P)
	for i in 240:
		await process_frame
		if shell.field_alert.visible:break
	badge()
	assert(shell.field_alert.recent>0.)
	var profile=shell.rows.get_child(1)
	assert(profile.readings.hp.text.begins_with("%d / "%ceili(shell.field_alert.health)))
	await snapshot("profile")
	await hotkey(KEY_P)
	assert(not shell.field_alert.visible)
	await hotkey(KEY_ESCAPE)
	assert(paused and not shell.field_alert.visible)
	await hotkey(KEY_ESCAPE)
	assert(not paused)
	# 持续受击倒下后，切回基地应清掉旧界面。
	await hotkey(KEY_P)
	for i in 2800:
		await process_frame
		if not state.expedition.get("active",false): break
	await mounted()
	assert(state.session.location=="base" and state.phase=="dusk" and not shell.field_alert.visible)
	assert(not shell.panel.visible and Sample.entry(state).is_empty())
	await snapshot("return")

func contacts():
	assert(c.create_world(43).ok)
	await mounted()
	state=c.state
	await hotkey(KEY_F1)
	await press(find_button(shell.rows,"城郊"))
	await mounted()
	var a=shell.arena
	for e in a.targets:e.set_physics_process(false)
	await hotkey(KEY_P)
	assert(shell.panel.visible and not shell.field_alert.visible)
	await hotkey(KEY_P)
	var pos:Vector2=a.projection.logical_to_world(Vector2(360,1660))
	a.player.position=pos
	await frames(8)
	await hotkey(KEY_F)
	badge()
	assert(find_button(shell.rows,"暂不邀请")!=null)
	await snapshot("talk")
	await press(find_button(shell.rows,"暂不邀请"))
	assert(not shell.field_alert.visible)
	for point in a.catalog.suburbs.events:
		if point.id=="distress":a.player.position=Vector2(point.position[0]+49,point.position[1]+23)
	await frames(10)
	await hotkey(KEY_F)
	badge()
	await press(find_button(shell.rows,"打开公路广播"))
	await frames(9)
	badge()
	await snapshot("radio")
	await hotkey(KEY_ESCAPE)
	assert(not shell.field_alert.visible)

func run():
	await start()
	await hotkey(KEY_P)
	assert(shell.panel.visible and not shell.field_alert.visible)
	await hotkey(KEY_P)
	await sample()
	await contacts()
	print("RELAY_FIELD_ALERT_PASS ", root.size)
	shell.request_exit()
