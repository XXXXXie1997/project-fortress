extends "res://tests/test_relay_task_route.gd"

# 单独覆盖通信站的三步指路。只在建档时预置第一章已交付，钥匙走正常的搜刮和开门流程。
func run():
	shell=load("res://scenes/relay/main.tscn").instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://station-route-%d"%Time.get_ticks_usec())
	assert(c.create_world(65).ok)
	await mounted()
	inv=c.services.inventory
	assert(c.services.exploration.unlock_map(state,"city"))
	state.quests.completed.main_1=true
	assert(c.services.quests.accept(state,"main_2",true).ok)
	var pool:=["daily_repair"]
	state.quests.offers.clear()
	for n in pool.size():
		var key:="daily:1:%d"%n
		state.quests.offers[key]=pool[n]
		assert(c.services.quests.accept(state,key,true).ok,key)
	await tap("charge")
	await frames(150)
	assert(c.depart("suburbs","south").ok)
	shell.queue_mount()
	await mounted()
	route=chart.home_path
	await exit_to("armory_road","armory")
	await tap("map")
	await select_marker("survey_repair")
	verify_goal("survey_repair")
	await tap("map")
	await exit_to("road","suburbs")
	await exit_to("city_road","city")
	await tap("map")
	await select_marker("city_contact")
	await check_stage("去公寓找钥匙","apartment")
	var box:Dictionary=a.exploration.box(state,"apartment_key")
	assert(not route.target.is_equal_approx(Vector2(box.position[0],box.position[1])))
	await tap("map")
	await jump(box.position)
	await tap("interact")
	await frames(240)
	var take=find_button(shell,"全部拾取")
	assert(take!=null)
	await click_at(take.get_global_transform_with_canvas()*(take.size*.5))
	await tap("cancel")
	assert(inv.count(state,"city_key")==1)
	await tap("map")
	await check_stage("去通信站开门","door")
	await tap("map")
	await jump([route.target.x,route.target.y])
	assert(a.nearby().get("id")=="radio")
	await snapshot("unlock")
	await tap("interact")
	assert(not a.geometry.doors.has("radio") and inv.count(state,"city_key")==0)
	await tap("map")
	await check_stage("恢复通信","terminal")
	await tap("map")
	await jump([route.target.x,route.target.y])
	assert(a.nearby().get("id")=="city_contact")
	await tap("interact")
	assert(state.quests.active.main_2.progress==1 and route.region.is_empty())
	print("RELAY_STATION_ROUTE_PASS ",root.size)
	shell.request_exit()

func check_stage(expected:String,label:String):
	verify_goal("city_contact")
	var pin:=entry("city_contact")
	assert(pin.point.is_equal_approx(chart.map_point(route.target)))
	assert(pin.title==expected and route.title==expected,route.title)
	await snapshot(label)
