extends "res://tests/ui_input_helpers.gd"
## Run with a rendered Godot window. Motion and UI actions go through the viewport.
## Positioning and enemy freeze isolate interaction, visibility and persistence.
var shell
var c
var a
var hud
var chart
var state:Dictionary
var inv:InventoryService

func _initialize():
	call_deferred("run")

func frames(n:=5):
	for i in n:await process_frame

func mounted():
	while shell.mounting or shell.mount_queued or not is_instance_valid(shell.arena):await process_frame
	await frames(10)
	a=shell.arena
	state=c.state
	hud=a.hud
	if state.expedition.get("active",false):
		chart=hud.map_view
		freeze()
		await frames()

func freeze():
	for e in a.targets:e.set_physics_process(false)

func snapshot(key:String):
	if OS.get_environment("CHECKROOT").is_empty():return
	await RenderingServer.frame_post_draw
	var path:=OS.get_environment("CHECKROOT")+"/"+OS.get_environment("RUN")+"-"+key+".png"
	assert(root.get_texture().get_image().save_png(path)==OK)

func tap(key:String):
	for down in [true,false]:
		var event:=InputEventAction.new()
		event.action=key
		event.pressed=down
		root.push_input(event,true)
		await frames(2)
	await frames(9)

func wheel():
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_WHEEL_DOWN
	e.position=chart.get_global_transform_with_canvas()*Vector2(1045,292)
	e.pressed=true
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)
	await frames()

func jump(pos:Array):
	a.player.position=Vector2(pos[0],pos[1])
	await frames(6)

func approach(key:String):
	await jump(a.catalog[state.expedition.map_id].points[key].position)
	assert(a.nearby().get("id","")==key,key)

func prompt()->String:
	return a.geometry.scenery.indicators.prompt()

func entry(id:String)->Dictionary:
	for e in chart.labels:
		if e.id==id:return e
	return {}

func check_bounds():
	assert(hud.full_map and chart.visible and not paused)
	assert(chart.player_at.is_equal_approx(chart.map_point(a.player.position)))
	var occupied:=[]
	var map_id=state.expedition.map_id
	for e in chart.labels:
		if a.logical_catalog[map_id].points.has(e.id):
			var pt=a.logical_catalog[map_id].points[e.id].position
			var anchor=a.projection.logical_to_world(Vector2(pt[0],pt[1]))
			assert(e.point.is_equal_approx(chart.map_point(anchor)))
		assert(chart.chart_area.encloses(e.badge))
		for previous in occupied:assert(not previous.intersects(e.badge),"Overlapping "+e.id)
		occupied.append(e.badge)
	for i in chart.label_rects.size():
		var r=chart.label_rects[i]
		assert(Rect2(Vector2.ZERO,chart.size).encloses(r))
		for j in i:assert(not r.intersects(chart.label_rects[j]))
		assert(not chart.chart_area.intersects(r))
	for id in a.logical_catalog:
		for b in a.logical_catalog[id].containers:assert(preload("res://scripts/relay/field_markers.gd").Names.has(b.id))

func panels():
	assert(prompt().contains("出发点") and chart.visible)
	await snapshot("hud")
	var slot=a.player.slot
	await tap("map")
	check_bounds()
	assert(not entry("south").is_empty() and entry("north_camp").is_empty())
	assert(entry("relay").is_empty() and entry("city_road").icon=="locked")
	assert(entry("armory_road").kind=="exit" and entry("escape").kind=="extraction")
	assert(entry("suburbs_contact").kind=="objective" and entry("suburbs_contact").active)
	assert(entry("escape").active and chart.recommended_regions.is_empty())
	assert(inv.consume(state,"medical_needle",inv.count(state,"medical_needle"),"bag"))
	await frames()
	assert(not entry("escape").active and chart.recommended_regions.size()==1)
	assert(chart.recommended_regions[0].region=="suburbs" and chart.recommended_regions[0].count==2)
	var hover:=InputEventMouseMotion.new()
	hover.position=chart.get_global_transform_with_canvas()*chart.label_rects[0].get_center()
	root.push_input(hover,true)
	await frames()
	assert(chart.hover==0)
	await snapshot("full")
	await tap("interact")
	assert(hud.full_map and not shell.panel.visible)
	await tap("charge")
	assert(not state.player.combat.charging)
	await wheel()
	assert(a.player.slot==slot)
	await tap("quests")
	assert(not hud.full_map and not chart.visible and a.player.progression_panel.visible)
	await tap("map")
	assert(not hud.full_map)
	await tap("cancel")
	assert(chart.visible and not paused)
	await tap("map")
	await tap("inventory")
	assert(not hud.full_map and not chart.visible and hud.inventory_panel.visible)
	await tap("map")
	assert(not hud.full_map)
	await tap("cancel")
	assert(chart.visible and not paused)
	await tap("map")
	await tap("cancel")
	assert(not hud.full_map and not shell.panel.visible and not paused)
	await tap("map")
	await click_at(chart.get_global_transform_with_canvas()*chart.Close.get_center())
	await frames()
	assert(not hud.full_map and chart.visible)
	print("CHART_MODAL_PASS ",root.size)

func visibility():
	var enemy=a.targets[0]
	await jump(a.projection.project_array([680,1500]))
	enemy.position=a.player.position+Vector2(96,0)
	await frames(15)
	assert(a.enemy_visible_to_player(enemy) and chart.contacts.has(chart.map_point(enemy.position)))
	await snapshot("contact")
	a.ambient_brightness=.01
	await frames()
	assert(not a.enemy_visible_to_player(enemy) and not chart.contacts.has(chart.map_point(enemy.position)))
	a.ambient_brightness=1.
	enemy.position=a.player.position+Vector2(2900,0)
	await frames()
	assert(not chart.contacts.has(chart.map_point(enemy.position)))
	enemy.position=a.projection.logical_to_world(Vector2(510,1200))
	await frames()
	assert(not enemy.visible_to_player())
	assert(not a.enemy_visible_to_player(enemy) and not chart.contacts.has(chart.map_point(enemy.position)))
	enemy.position=a.player.position+Vector2(38,0)
	var key="loot_"+enemy.enemy_id
	a.hit(enemy,9999,{"penetration":1000})
	await frames(8)
	assert(a.nearby().get("id","")==key and prompt().contains("遗留物") and not prompt().contains("loot_"))
	await snapshot("drop")
	await tap("interact")
	assert(hud.inventory_panel.box_id==key)
	await tap("cancel")
	print("CHART_CONTACT_PASS")

func focus():
	var point:Dictionary=a.exploration.box(state,"starter_cache")
	await jump(point.position)
	assert(prompt()=="搜刮  路边物资箱")
	var data:Dictionary=state.world.recruitment.candidates
	for id in ["one","two"]:
		data[id]={"id":id,"name":"访客 "+id,"logical_position":[350,1590],"map_id":"suburbs","accepted":false,"hp":100,"power":1}
	preload("res://scripts/game/session/world_mount.gd").mount_encounters(a)
	await frames(10)
	var who:String=shell.near_candidate()
	assert(not who.is_empty() and prompt()=="交谈    /    搜刮  路边物资箱")
	await snapshot("talk")
	await tap("interact")
	assert(shell.panel.visible and find_button(shell.rows,"暂不邀请")!=null and not hud.full_map)
	var decline=find_button(shell.rows,"暂不邀请")
	await click_at(decline.get_global_transform_with_canvas()*(decline.size*.5))
	await frames(12)
	assert(not shell.panel.visible)
	for id in ["one","two"]:data[id].accepted=true
	preload("res://scripts/game/session/world_mount.gd").mount_encounters(a)
	await frames()
	for id in ["one","two"]:data.erase(id)
	assert(prompt().contains("路边物资箱"))
	await tap("interact")
	assert(hud.inventory_panel.visible and hud.inventory_panel.box_id=="starter_cache")
	await tap("cancel")
	assert(prompt()=="继续搜  路边物资箱")
	await snapshot("unfinished")
	await jump(a.projection.project_array([660,1510]))
	assert(prompt().is_empty())
	await jump(a.catalog.suburbs.objectives[0].position)
	assert(prompt().contains("调查"))
	await tap("interact")
	assert(state.quests.active.main_1.progress==1)
	await jump(a.projection.project_array([1680,650]))
	assert(prompt().contains("缺少"))
	assert(not inv.spawn(state,"suburbs_key","bag").is_empty())
	await frames()
	assert(prompt().contains("消耗"))
	await tap("interact")
	assert(state.world.exploration.doors.has("suburbs:supply"))
	print("CHART_PROMPT_PASS")

func charge()->float:
	var value:=0.
	for b in inv.items_in(state,"bag"):
		if b.get("is_battery",false):value+=b.energy
	return value

func repair():
	await approach("relay")
	assert(prompt().contains("3") and prompt().contains("修复"))
	var key:String=state.expedition.map_id+":relay"
	assert(not state.world.exploration.travel.has(key))
	await tap("interact")
	assert(not state.world.exploration.travel.has(key) and not hud.menu.visible)
	assert(not inv.spawn(state,"scrap","bag",3).is_empty())
	await tap("interact")
	assert(state.world.exploration.travel.has(key) and hud.menu.visible)
	assert(inv.count(state,"scrap","bag")==0)
	assert(prompt().contains("15"))
	await tap("cancel")
	assert(not hud.menu.visible and not shell.panel.visible)

func scroll_check():
	await approach("north_camp")
	assert("north_camp" in state.world.exploration.spawns.suburbs)
	var bags=state.world.exploration.death_bags
	for i in 4:
		var key="death_%d"%(900+i)
		bags[key]={"map_id":"suburbs","position":[-280+i*2,1040+i*2],"expires_day":state.day+1+i,"container_id":key}
		state.containers[key]=inv.container(0,0,-1.)
	await tap("map")
	check_bounds()
	assert(entry("death_901").tag=="剩 2 天" and not entry("north_camp").is_empty())
	assert(chart.labels.size()>chart.MaxRows)
	var slot=a.player.slot
	await wheel()
	assert(chart.first==1 and a.player.slot==slot)
	await snapshot("crowded")
	await tap("cancel")
	await jump(bags.death_900.position)
	assert(prompt().contains("剩 1 天"))
	for key in bags.keys():
		state.containers.erase(key)
		bags.erase(key)
	print("CHART_SCROLL_DAYS_PASS")

func search_again():
	var point:Dictionary=a.exploration.box(state,"starter_cache")
	await jump(point.position)
	assert(prompt()=="继续搜  路边物资箱")
	await tap("interact")
	await frames(100)
	await tap("cancel")
	assert(prompt()=="路边物资箱  ·  还有物资")
	await snapshot("remaining")
	await tap("interact")
	assert(a.exploration.take_all(state,"starter_cache").size()==2)
	await tap("cancel")
	assert(prompt()=="路边物资箱  ·  已空")
	await snapshot("empty")
	await tap("interact")
	assert(hud.inventory_panel.visible and hud.inventory_panel.box_id=="starter_cache")
	await tap("cancel")
	assert(prompt()=="路边物资箱  ·  已空")
	print("CHART_BOX_PASS")

func trips():
	var expedition=state.expedition.id
	await repair()
	await scroll_check()
	await approach("city_road")
	assert(prompt().contains("未解锁"))
	await tap("interact")
	assert(state.expedition.map_id=="suburbs")
	await approach("armory_road")
	assert(prompt().contains("出口"))
	await tap("interact")
	freeze()
	assert(state.expedition.map_id=="armory" and state.expedition.id==expedition)
	await tap("map")
	check_bounds()
	assert(entry("roof_camp").is_empty() and entry("relay").is_empty())
	await snapshot("armory")
	await tap("cancel")
	await repair()
	var old:={}
	for b in inv.items_in(state,"bag"):
		if b.get("is_battery",false):
			old[b.id]=b.energy
			b.energy=0.
	await tap("interact")
	assert(hud.menu.visible and chart.status_line.text.contains("不足"))
	var dest=find_button(hud.menu,"城郊")
	assert(dest!=null and dest.disabled)
	await snapshot("short")
	await tap("cancel")
	for id in old:state.items[id].energy=old[id]
	await tap("interact")
	dest=find_button(hud.menu,"城郊")
	assert(not dest.disabled)
	await snapshot("travel")
	var total:=charge()
	await click_at(dest.get_global_transform_with_canvas()*(dest.size*.5))
	await frames(20)
	freeze()
	assert(not hud.menu.visible and state.expedition.map_id=="suburbs" and state.expedition.id==expedition)
	assert(is_equal_approx(charge(),total-15.))
	assert(entry("relay").icon=="travel")
	await search_again()
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	assert(state.expedition.map_id=="suburbs" and state.expedition.id==expedition)
	assert(not entry("relay").is_empty() and not entry("north_camp").is_empty())
	assert(state.world.exploration.travel.has("armory:relay") and not a.geometry.doors.has("supply"))
	assert(is_equal_approx(charge(),total-15.))
	assert(prompt()=="路边物资箱  ·  已空")
	print("CHART_TRAVEL_RESTORE_PASS")
	assert(a.exploration.unlock_map(state,"city"))
	await approach("city_road")
	assert(not prompt().contains("未解锁"))
	await tap("interact")
	freeze()
	assert(state.expedition.map_id=="city")
	await tap("map")
	check_bounds()
	assert(entry("city_contact").is_empty())
	await snapshot("city")
	await tap("cancel")
	await approach("road")
	await tap("interact")
	freeze()
	assert(state.expedition.map_id=="suburbs" and state.expedition.id==expedition)
	await approach("escape")
	assert(prompt().contains("撤离"))
	await tap("interact")
	await mounted()
	assert(state.phase=="dusk" and not state.expedition.active)
	assert(c.begin_night("explore",true,"suburbs","north_camp").ok)
	shell.queue_mount()
	await mounted()
	assert(state.expedition.id!=expedition and state.expedition.period=="night")
	assert(entry("relay").kind=="travel" and entry("north_camp").kind=="spawn")
	assert(not a.geometry.doors.has("supply"))
	await tap("map")
	check_bounds()
	await snapshot("night")
	await tap("cancel")
	await jump(a.exploration.box(state,"starter_cache").position)
	assert(prompt()=="搜刮  路边物资箱")
	print("CHART_CROSS_MAP_NEXT_PASS")

func overlap():
	# Use the real first survivor and road cache on a fresh expedition.
	var who:="field:suburbs:survivor_1"
	var person:Dictionary=state.world.recruitment.candidates[who]
	var pos:Vector2=a.projection.logical_to_world(Vector2(person.logical_position[0],person.logical_position[1]))
	var point:Dictionary=a.exploration.box(state,"starter_cache")
	var middle:Vector2=pos.lerp(Vector2(point.position[0],point.position[1]),.5)
	await jump([pos.x,pos.y])
	assert(prompt()=="交谈  "+person.name)
	await tap("interact")
	assert(find_button(shell.rows,"搜刮")==null)
	await tap("cancel")
	await jump([middle.x,middle.y])
	assert(shell.near_candidate()==who and prompt()=="交谈    /    搜刮  路边物资箱")
	await snapshot("hint")
	await tap("interact")
	var decline=find_button(shell.rows,"暂不邀请")
	await click_at(decline.get_global_transform_with_canvas()*(decline.size*.5))
	await frames(12)
	assert(not shell.panel.visible and not person.accepted)
	await tap("interact")
	await snapshot("choice")
	var search=find_button(shell.rows,"搜刮  路边物资箱")
	assert(search!=null)
	# Moving out of range while the choice is open must not open a remote box.
	await jump([pos.x,pos.y])
	await click_at(search.get_global_transform_with_canvas()*(search.size*.5))
	assert(shell.panel.visible and shell.status.text.contains("靠近"))
	await tap("cancel")
	await jump([middle.x,middle.y])
	await tap("interact")
	search=find_button(shell.rows,"搜刮  路边物资箱")
	await click_at(search.get_global_transform_with_canvas()*(search.size*.5))
	await frames(10)
	assert(not shell.panel.visible and hud.inventory_panel.visible and hud.inventory_panel.box_id=="starter_cache")
	assert(a.player.inventory_movement_locked and not paused and not state.world.recruitment.candidates[who].accepted)
	await tap("interact")
	assert(not shell.panel.visible and hud.inventory_panel.visible)
	await snapshot("search")
	await tap("cancel")
	assert(not a.player.inventory_movement_locked and prompt().contains("继续搜"))
	await tap("interact")
	assert(find_button(shell.rows,"继续搜  路边物资箱")!=null)
	await tap("cancel")
	print("CHART_OVERLAP_PASS")

func run():
	shell=load("res://scenes/relay/main.tscn").instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://relay-chart-%d"%Time.get_ticks_usec())
	assert(c.create_world(928).ok)
	await mounted()
	inv=c.services.inventory
	assert(c.services.quests.accept(state,"main_1",true).ok)
	# 物资刚好够交时不再提示搜集，消耗后应立刻恢复推荐区。
	state.quests.offers["daily:1:0"]="daily_medicine"
	assert(c.services.quests.accept(state,"daily:1:0",true).ok)
	assert(inv.count(state,"medical_needle")>=2)
	assert(c.depart("suburbs","south").ok)
	shell.queue_mount()
	await mounted()
	await panels()
	await visibility()
	await focus()
	await trips()
	await overlap()
	print("RELAY_CHART_PASS")
	shell.request_exit()
