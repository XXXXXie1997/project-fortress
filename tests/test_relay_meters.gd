extends "res://tests/test_relay_yard.gd"
## Mounted HUD regression. Window runs also capture the very first completed base frame.
var c
var meters
var hud
var state:Dictionary
var output:=OS.get_environment("CHECKROOT")
var tag:=OS.get_environment("RUN")
var gui:=DisplayServer.get_name()!="headless"

func capture(id:String):
	if not gui or output.is_empty():return
	await RenderingServer.frame_post_draw
	var path:=output+"/"+tag+"-"+str(root.size.x)+"-"+id+".png"
	assert(root.get_texture().get_image().save_png(path)==OK)

func key(code:Key):
	if gui and not root.has_focus():
		print("WINDOW_FOCUS_LOST ",code)
		for i in 60:
			await process_frame
			if root.has_focus():break
		assert(root.has_focus(),"Test window lost focus")
	for pressed in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=pressed
		root.push_input(event,true)
		await process_frame
	await steps(4)

func check_phase():
	var rect:Rect2=shell.phases.get_global_rect()
	var visible_area:=root.get_visible_rect()
	assert(shell.phases.visible and visible_area.encloses(rect),str([visible_area,rect]))
	assert(rect.end.y<=visible_area.size.y* .90)

func check_bag():
	assert(hud.custom_hud and hud.quick_slots.is_empty() and hud.card==null and hud.label==null)
	var energy:=0.
	for cell in arena.inventory.items_in(state,"bag"):
		if cell.is_battery:energy+=cell.energy
	assert(is_equal_approx(energy,meters.total))
	for slot in 6:
		var count:int=arena.inventory.quick_count(state,slot)
		assert(count==meters.quantities.get(state.player.quick[slot],0))

func check_overview():
	var map=hud.navigator
	for key_name in meters.Signals.Cells:
		var symbol=meters.Signals.icon(key_name)
		assert(symbol.get_size()==Vector2(24,24))
		assert(Rect2(Vector2.ZERO,symbol.atlas.get_size()).encloses(symbol.region))
	assert(shell.phase_row.get_child_count()==4)
	assert(shell.phases.size.y<=65)
	assert(shell.phase_row.get_child(0).accessibility_name=="白天出发")
	player.item().energy=37.
	await key(KEY_M)
	assert(map.visible and hud.full_map and not paused and shell.interface_open())
	assert(not shell.phases.visible and not meters.visible and hud.panel==null)
	assert(map.groups.has("warehouse") and map.groups.has("shield"))
	assert(map.player_at.distance_to(map.at(player.position))<.1)
	await capture("map")
	if gui:
		Input.warp_mouse(root.get_stretch_transform()*(map.get_global_transform_with_canvas()*map.row(0).get_center()))
		await steps(9)
		if map.selected=="warehouse":await capture("pin")
	var initial:Vector2=player.position
	Input.action_press("move_right")
	await steps(4)
	Input.action_release("move_right")
	await steps(4)
	assert(player.position.x>initial.x and map.at(player.position).distance_to(map.player_at)<.1)
	await key(KEY_E)
	await key(KEY_F2)
	assert(player.slot==1 and state.phase=="morning")
	await key(KEY_ESCAPE)
	assert(not paused and not shell.interface_open() and not map.visible and meters.visible)
	await key(KEY_M)
	var close_point:Vector2=map.get_global_transform_with_canvas()*map.Close.get_center()
	await pointer(MOUSE_BUTTON_LEFT,true,close_point)
	await steps(14)
	assert(not hud.full_map and not shell.interface_open() and player.item().energy==37.)
	await pointer(MOUSE_BUTTON_LEFT,false,close_point)
	await key(KEY_M)
	await key(KEY_TAB)
	assert(not map.visible and hud.inventory_panel.visible)
	await key(KEY_M)
	assert(not map.visible and hud.inventory_panel.visible)
	await key(KEY_ESCAPE)
	assert(not shell.interface_open() and not paused)
	await key(KEY_ESCAPE)
	assert(paused and not meters.visible and not player.handling.visible)
	await capture("paused")
	await key(KEY_ESCAPE)
	assert(not paused and meters.visible and player.handling.visible)
	print("BASE_MAP_FOCUS_PASS ",root.size)

func live_readouts():
	var inv=arena.inventory
	var station:=""
	for obj in arena.fixtures:
		if obj.kind=="workstation":station=obj.id
	var plugin:Dictionary=inv.spawn(state,"tactical_light","warehouse")
	assert(c.services.workstation.modify(state,station,player.item().id,"install",plugin.id))
	state.items[plugin.id].energy=20.
	await steps(5)
	await key(KEY_V)
	await key(KEY_R)
	assert(player.tactical.enabled and state.player.combat.charging)
	check_bag()
	await capture("charge")
	await key(KEY_R)
	assert(not state.player.combat.charging)
	var batteries:Array=inv.items_in(state,"bag").filter(func(cell):return cell.is_battery)
	state.items[plugin.id].energy=0.
	player.request_inventory_charge(plugin.id,batteries[0].id)
	await steps(5)
	assert(meters.charging_item.id==plugin.id and meters.charging_item.energy>0.)
	await capture("module")
	await key(KEY_R)
	await key(KEY_E)
	await key(KEY_E)
	assert(player.item().is_empty())
	await capture("empty")
	await key(KEY_E)
	for i in 6:state.player.quick[i]="medical_needle"
	assert(inv.consume(state,"medical_needle",inv.quick_count(state,0)))
	await steps(4)
	check_bag()
	await capture("depleted")
	assert(not inv.spawn(state,"medical_needle","bag",3).is_empty())
	await steps(4)
	check_bag()
	assert(meters.quantities.medical_needle==3)
	await capture("refill")
	shell.report({"ok":true})
	shell._save_error({})
	await steps(4)
	assert(shell.save_notice.visible and not shell.phase_note.visible)
	await capture("error")
	assert(root.get_visible_rect().encloses(shell.save_notice.get_global_rect()))
	await key(KEY_M)
	assert(hud.full_map)
	var button:Button=shell.save_notice.get_child(1)
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=button.get_global_rect().get_center()
		event.global_position=event.position
		event.pressed=pressed
		root.push_input(event,true)
		await process_frame
	await steps(4)
	assert(not shell.save_notice.visible and hud.full_map)
	await key(KEY_ESCAPE)
	print("LIVE_METERS_PASS ",root.size)

func run():
	shell=Session.instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://relay-meters-%s"%Time.get_ticks_usec())
	assert(c.create_world(115).ok)
	if gui:
		while shell.arena==null or shell.mounting or shell.mount_queued:await process_frame
		await capture("entry")
		check_phase()
	await settle()
	state=c.state
	hud=arena.hud
	meters=arena.get_node("Compound").get_child(-1)
	check_phase()
	check_bag()
	if gui:
		Input.warp_mouse(root.get_stretch_transform()*(root.get_visible_rect().size*Vector2(.68,.62)))
		await steps(5)
	if gui:
		Input.warp_mouse(root.get_stretch_transform()*(meters.get_global_transform_with_canvas()*Vector2(80,45)))
		await steps(10)
		print("HUD_HINT ",meters.explanation)
		if Rect2(24,30,192,36).has_point(meters.pointer):assert(meters.explanation=="生命值")
		await capture("hover")
	await check_overview()
	var before:float=state.base.shield.energy
	var refill:Button=shell.phase_row.get_child(3)
	assert(refill.accessibility_name=="补充基地护盾")
	await pointer(MOUSE_BUTTON_LEFT,true,refill.get_global_rect().get_center())
	await pointer(MOUSE_BUTTON_LEFT,false,refill.get_global_rect().get_center())
	assert(state.base.shield.energy>before and player.item().energy==37.)
	await live_readouts()
	assert(meters.quantities.get("medical_needle")==3)
	assert(c.depart("suburbs","south").ok)
	shell.queue_mount()
	await settle()
	state=c.state
	hud=arena.hud
	meters=arena.geometry.scenery.layer.get_child(-1)
	assert(hud.quest_list==null and meters.visible)
	check_bag()
	await key(KEY_M)
	assert(hud.full_map and not meters.visible and not paused)
	await key(KEY_ESCAPE)
	assert(not hud.full_map and meters.visible)
	state.player.combat.stamina=0.
	state.player.combat.exhausted=true
	state.player.combat.recovery_delay=1.
	DamageRules.start_heal(player.heals,{"cast_time":3.})
	await steps(5)
	assert(state.player.combat.exhausted and not player.heals.is_empty())
	await capture("field")
	print("RELAY_METERS_PASS ",root.size)
	shell.request_exit()
