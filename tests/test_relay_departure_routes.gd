extends "res://tests/test_relay_departure_supplies.gd"

func inspect_routes()->ScrollContainer:
	var list:ScrollContainer=shell.rows.find_children("*","ScrollContainer",true,false)[0]
	assert(not list.get_v_scroll_bar().visible and not list.get_h_scroll_bar().visible)
	assert(root.get_visible_rect().grow(1).encloses(shell.panel.get_global_rect()))
	for item in list.find_children("*","Control",true,false):
		if item is Button or item is Label:
			assert(list.get_global_rect().grow(1).encloses(item.get_global_rect()),item.text)
	return list

func check_route(area:String,point:String,night:bool):
	await hotkey(KEY_F3 if night else KEY_F1)
	var list:=inspect_routes()
	var map:Dictionary=c.services.exploration.maps[area]
	var target:String=map.points[point].label
	var pick:Button=find_button(list,target)
	assert(pick and pick.accessibility_name.begins_with(map.title))
	assert(list.find_children("*","Button",true,false).size()==6)
	var labels:=list.find_children("*","Label",true,false)
	for part in [map.title,"抄电表","查签收单","查值班表","也能用来回信","十七路电台","报站钟"]:
		assert(labels.filter(func(l):return l.text.contains(part)).size()==1,part)
	if point==map.initial_spawn and area=="suburbs":await snapshot("night" if night else "day")
	await press(pick)
	if night:
		await frames(12)
		assert(shell.rows.find_children("*","Label",true,false).any(func(l):return l.text.contains(target) and l.text.contains(map.title)))
		await press(find_button(shell.rows,"确认行动"))
	await mounted()
	var trip:Dictionary=c.state.expedition
	assert(trip.active and trip.map_id==area and trip.point_id==point)
	assert(trip.period==("night" if night else "day"))
	var pos:Array=map.points[point].position
	assert(shell.arena.player.position.distance_to(Vector2(pos[0],pos[1]))<1)
	print("ARRIVAL ",trip.period," ",area," ",point)

func run():
	await start()
	assert(c.services.exploration.unlock_map(state,"city"))
	state.quests.ending="contact_restored"
	state.session.ending_seen=true
	preload("res://scripts/game/session/letters.gd").receive(state)
	state.quests.offers.clear()
	for key in ["daily_meter","daily_freight","daily_clinic"]:
		var id:="daily:1:%d"%state.quests.active.size()
		state.quests.offers[id]=key
		assert(c.services.quests.accept(state,id,true).ok)
	var single:=state.duplicate(true)
	unlock_starts()
	var all:=state.duplicate(true)
	state.world.exploration.spawns.city=single.world.exploration.spawns.city
	await hotkey(KEY_F1)
	assert(inspect_routes().find_children("*","Button",true,false).size()==5)
	await snapshot("mixed")
	await hotkey(KEY_ESCAPE)
	InventoryService.commit(state,all)
	for night in [false,true]:
		if night:
			await hotkey(KEY_F2)
			await mounted()
			bind()
			assert(state.phase=="dusk")
		var saved:=state.duplicate(true)
		for area in saved.world.exploration.unlocked:
			for point in saved.world.exploration.spawns[area]:
				await check_route(area,point,night)
				InventoryService.commit(c.state,saved.duplicate(true))
				shell.queue_mount()
				await mounted()
				bind()
	print("DEPARTURE_ROUTES_PASS day=6 night=6 mixed=5 ",root.size)
	shell.request_exit()
