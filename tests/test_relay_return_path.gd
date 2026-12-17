extends "res://tests/test_relay_chart.gd"
## 只在测试里定位房间，实际点击地图、走路和按 F。保持原有敌人显示判定。
var route

func click_chart(at:Vector2):
	await click_at(chart.get_global_transform_with_canvas()*at)
	await frames(10)
	assert(hud.full_map)

func check_line(region:String):
	assert(route.region==region and not route.points.is_empty(),region+str(a.player.position))
	var start:Vector2=a.player.position
	for point in route.points:
		assert(route.straight(a.get_world_2d().direct_space_state,start,point),str([region,start,point]))
		start=point
	var gate:Array=a.catalog[region].points.escape.position
	assert(start.is_equal_approx(Vector2(gate[0],gate[1])))

func rooms(region:String):
	var area:Dictionary=a.logical_catalog[region]
	for room in area.rooms:
		var center:=Vector2(room.rect[0],room.rect[1])+Vector2(room.rect[2],room.rect[3])*.5
		await jump(a.projection.project_array([center.x,center.y]))
		await frames(9)
		if room.locked:
			assert(route.points.is_empty(),"sealed "+room.id)
			continue
		check_line(region)
		await snapshot(region+"-"+room.id)
		var door:=Vector2(room.door[0],room.door[1])+Vector2(room.door[2],room.door[3])*.5
		for y in [-54,0,54]:
			await jump(a.projection.project_array([door.x,door.y+y]))
			await frames(8)
			check_line(region)
		print("ROOM_PASS ",room.id)

func toggle(region:String):
	var old_position:Vector2=a.player.position
	var before:float=charge()
	var shot=a.player.item().get("energy",0.)
	var tasks:Dictionary=state.quests.active.duplicate(true)
	await tap("map")
	check_bounds()
	assert(route.region.is_empty())
	var home=entry("escape")
	assert(home.kind=="extraction" and chart.ReturnButton.end.x<chart.size.x)
	var pos:Vector2=chart.ReturnButton.get_center()
	await click_chart(pos)
	check_line(region)
	await snapshot(region+"-"+state.expedition.period+"-full")
	await click_chart(entry("escape").badge.get_center())
	assert(route.points.is_empty() and route.region.is_empty())
	var rank=chart.labels.find(entry("escape"))
	await click_chart(chart.label_rects[rank].get_center())
	check_line(region)
	for entry_data in chart.labels:
		if entry_data.kind=="exit":
			await click_chart(entry_data.badge.get_center())
			check_line(region)
			break
	var count:int=a.telemetry.navigation_total
	await frames(24)
	assert(a.telemetry.navigation_total==count)
	await tap("map")
	assert(not hud.full_map and not paused and not shell.interface_open())
	print("TOGGLE ",region," ",old_position," -> ",a.player.position," cell ",before," -> ",charge()," gun ",shot," -> ",a.player.item().get("energy",0.))
	assert(a.player.position.is_equal_approx(old_position) and charge()==before)
	assert(a.player.item().get("energy",0.)==shot and tasks==state.quests.active)
	check_line(region)
	await snapshot(region+"-"+state.expedition.period+"-field")

func exit_to(key:String,region:String):
	await approach(key)
	await tap("interact")
	await frames(12)
	freeze()
	assert(state.expedition.map_id==region and route.region.is_empty() and route.points.is_empty())

func run():
	shell=load("res://scenes/relay/main.tscn").instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://return-route-%d"%Time.get_ticks_usec())
	assert(c.create_world(65).ok)
	await mounted()
	inv=c.services.inventory
	assert(c.services.exploration.unlock_map(state,"city"))
	assert(c.services.quests.accept(state,"main_1",true).ok)
	await tap("charge")
	await frames(150)
	assert(not state.player.combat.charging)
	assert(c.depart("suburbs","south").ok)
	shell.queue_mount()
	await mounted()
	route=chart.home_path
	assert(a.player.item().energy>0)
	await jump(a.catalog.suburbs.objectives[0].position)
	await tap("interact")
	assert(state.quests.active.main_1.progress==1)
	await toggle("suburbs")
	await rooms("suburbs")
	await jump([132.9376,1174.629])
	check_line("suburbs")
	await jump(a.projection.project_array([216,72]))
	await frames(10)
	check_line("suburbs")
	await exit_to("armory_road","armory")
	await jump(a.catalog.armory.events[0].position)
	await toggle("armory")
	await rooms("armory")
	await exit_to("road","suburbs")
	await exit_to("city_road","city")
	await jump(a.catalog.city.objectives[1].position)
	await toggle("city")
	await rooms("city")
	var saved:Dictionary=state.quests.active.duplicate(true)
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	route=chart.home_path
	print("RESTORE ",route.region," ",saved," -> ",state.quests.active)
	assert(route.region.is_empty() and JSON.parse_string(JSON.stringify(saved))==state.quests.active)
	await approach("escape")
	await tap("interact")
	await mounted()
	assert(state.phase=="dusk" and state.quests.active.main_1.progress==1)
	assert(c.services.quests.deliver(state,"main_1",true).ok and state.quests.active.is_empty())
	assert(c.begin_night("explore",true,"suburbs","south").ok)
	shell.queue_mount()
	await mounted()
	route=chart.home_path
	await jump(a.projection.project_array([820,1530]))
	await toggle("suburbs")
	var start_charge:=charge()
	assert(state.quests.active.is_empty())
	await approach("escape")
	await frames(10)
	assert(prompt().contains("撤离") and state.expedition.active)
	await snapshot("night-gate")
	await tap("interact")
	await mounted()
	print("CHARGE ",start_charge," -> ",charge())
	assert(not state.expedition.active and state.day==2 and is_equal_approx(charge(),start_charge))
	print("RELAY_RETURN_PATH_PASS ",root.size)
	shell.request_exit()
