extends "res://tests/test_relay_drive.gd"
## Input-driven checks for the departure map, the compact HUD and real tower positions.
func inspect_chart():
	await hotkey(KEY_F1)
	var chart=shell.rows.find_child("DispatchMap",true,false)
	assert(chart!=null and chart.area=="armory")
	assert(chart.objectives.size()==1 and chart.objectives[0].title=="查签收单")
	assert(chart.exit_position.is_finite() and chart.entry_position.is_finite())
	assert(chart.get_rect().size.x>400. and root.get_visible_rect().encloses(shell.panel.get_global_rect()))
	var stamps:Array=shell.rows.find_children("DistrictPrint","Control",true,false)
	assert(stamps.size()==2)
	var armory=stamps[0]
	var road=stamps[1]
	assert(armory.lit and armory.jobs and armory.area=="armory" and armory.number==2)
	assert(not road.lit and not road.jobs and road.area=="suburbs" and road.number==1)
	var over:=InputEventMouseMotion.new()
	over.position=center(road)
	root.push_input(over,true)
	await frames(5)
	assert(road.lit and not armory.lit and chart.area=="suburbs" and chart.objectives.is_empty())
	var loadout:=WorldState.encode(state)
	var region:Dictionary=c.services.exploration.maps.armory
	var first:=Vector2(chart.entry_position)
	for button:Button in shell.rows.find_children("*","Button",true,false):
		if button.has_meta("route") and button.get_meta("entry")=="roof_camp":
			var move:=InputEventMouseMotion.new()
			move.position=center(button)
			root.push_input(move,true)
			await frames(5)
			assert(chart.area=="armory" and chart.start=="roof_camp" and chart.entry_position!=first)
			assert(chart.exit_position==chart.at(region.points.escape.position))
			assert(armory.lit and not road.lit and chart.objectives.size()==1)
			for route:Button in shell.rows.find_children("*","Button",true,false):
				if route.get_meta("route","")=="suburbs":
					route.grab_focus()
					await frames(3)
					assert(road.lit and chart.area=="suburbs")
			button.grab_focus()
			await frames(3)
			assert(armory.lit and chart.start=="roof_camp" and WorldState.encode(state)==loadout)
			print("DISTRICT_PRINT_MOUSE_FOCUS_ORDER_PASS")
			assert(button.tooltip_text.contains("驱动匣") and button.tooltip_text.contains("费电"))
			await press(button)
			await mounted()
			return
	assert(false,"missing roof camp")

func inspect_hud():
	var zone=shell.arena
	assert(state.expedition.point_id=="roof_camp")
	var meter=instance_from_id(zone.hud.get_meta("field_meters"))
	assert(meter.tasks.any(func(t):return t.local and t.title=="查签收单"))
	var count:=0
	for key in state.player.quick:
		if not key.is_empty():count+=1
	assert(count<6 and meter.rig.visible_slots==count)
	var keys_before=state.player.quick.duplicate()
	for id in [KEY_4,KEY_5]:
		var e:=InputEventAction.new()
		e.action="quick_4" if id==KEY_4 else "quick_5"
		e.pressed=true
		Input.parse_input_event(e)
		await frames(4)
		e.pressed=false
		Input.parse_input_event(e)
		await frames(4)
		assert(meter.rig.visible_slots==6)
	await frames(122)
	assert(meter.rig.visible_slots==count and state.player.quick==keys_before)
	print("DISPATCH_CHART_HUD_PASS ",count,"/6")
	await hotkey(KEY_M)
	assert(zone.hud.full_map)
	await hotkey(KEY_M)
	assert(not zone.hud.full_map)
	assert(c.finish_exploration(false,[],"escape").ok)
	shell.queue_mount()
	await mounted()
	bind()

func inspect_wiring():
	await hotkey(KEY_F2)
	var view=shell.rows.get_child(1)
	var sketch
	for entry in view.find_children("*","Control",true,false):
		if entry is Board and entry.overview:
			sketch=entry
			break
	assert(sketch is Board and sketch.overview and sketch.pickable)
	assert(sketch.dots.size()==2)
	var other:String=sketch.towers[1]
	var pos:Vector2=sketch.get_global_transform_with_canvas()*sketch.dots[other]
	var before:=WorldState.encode(state)
	await click_at(pos)
	await frames(12)
	var board=shell.rows.get_child(0)
	assert(board is Board and board.offer.tower==other)
	await press(board.install)
	await frames(12)
	assert(shell.rows.get_child(1).drive.tower==other and before==WorldState.encode(state))
	await hotkey(KEY_ESCAPE)
	assert(state.items.has(part) and before==WorldState.encode(state))
	print("DISPATCH_TOWER_MAP_CLICK_CANCEL_PASS ",other)

func run():
	await start()
	cycle=c.services.cycle
	state.quests.offers["daily:1:0"]="daily_freight"
	assert(c.services.quests.accept(state,"daily:1:0",true).ok)
	state.world.exploration.spawns.armory.append("roof_camp")
	for cell in [[13,7],[18,11]]:
		assert(not c.services.building.build(state,"turret",cell,Rect2i(0,0,24,18)).is_empty())
	part=inv.spawn(state,"drive","warehouse").id
	await inspect_chart()
	await inspect_hud()
	await inspect_wiring()
	shell.show_departures(true)
	await frames(10)
	assert(shell.rows.find_children("*","Button",true,false).any(func(b):return b.tooltip_text.contains("驱动匣") and b.tooltip_text.contains("下个黄昏")))
	print("DISPATCH_PASS ",root.size)
	shell.request_exit()
