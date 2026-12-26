extends "res://tests/test_relay_drive.gd"
## 真实死亡和存读档。第二个同点袋与空袋、过期袋是构造的边界样本。
const Bags=preload("res://scripts/relay/recovery_bags.gd")
var lost:String
var plan_id:String
var zone
var nav

func fixture(s:Dictionary,id:String,kind:String,days:int):
	var data:Dictionary=s.world.exploration.death_bags[lost].duplicate(true)
	data.container_id=id
	data.expires_day=s.day+days
	data.revealed=[]
	s.containers[id]=inv.container(0,0,-1)
	if not kind.is_empty():data.revealed.append(inv.spawn(s,kind,id,3).id)
	s.world.exploration.death_bags[id]=data

func map_pick(entry:String)->Button:
	for b:Button in shell.rows.find_children("*","Button",true,false):
		if b.get_meta("entry","")==entry:return b
	return null

func preview(night:bool):
	if night:
		shell.show_departures(true)
		await frames(12)
	else:await hotkey(KEY_F1)
	var chart=shell.rows.find_child("DispatchMap",true,false)
	assert(is_instance_valid(chart))
	map_pick("entrance").grab_focus()
	await frames()
	assert(chart.area=="armory" and chart.tag.is_visible_in_tree())
	assert(chart.current_drop().id==lost and chart.marked.is_empty())
	assert(chart.tag.tooltip_text.contains("贯穿枪图纸") and chart.tag.tooltip_text.contains("驱动匣"))
	assert(Bags.closest(chart.region,["entrance"],chart.current_drop().position)=="entrance")
	assert(Bags.closest(chart.region,["entrance","roof_camp"],chart.current_drop().position)=="roof_camp")
	var before:=WorldState.encode(state)
	await press(chart.tag)
	assert(chart.take_mark("armory")==lost and chart.take_mark("suburbs")=="")
	if chart.cycle.visible:
		await press(chart.cycle)
		assert(chart.marked.is_empty() and chart.current_drop().names[0].ends_with("×3"))
		await press(chart.cycle)
		await press(chart.tag)
	assert(WorldState.encode(state)==before and chart.marked==lost)
	await snapshot("dispatch-night" if night else "dispatch-day")
	await press(map_pick("entrance"))

func enter():
	await mounted()
	state=c.state
	zone=shell.arena
	nav=zone.hud.navigator
	for e in zone.targets:e.set_physics_process(false)
	await frames(16)
	assert(shell.marked_drop.is_empty() and state.expedition.map_id=="armory")

func verify_line(id:String):
	var path=nav.home_path
	assert(path.objective.id==id and path.order==path.DROP)
	var pos:Array=state.world.exploration.death_bags[id].position
	assert(not path.points.is_empty() and path.target.is_equal_approx(Vector2(pos[0],pos[1])))
	var start:Vector2=zone.player.position
	for point in path.points:
		assert(path.straight(zone.get_world_2d().direct_space_state,start,point))
		start=point
	assert(start.distance_to(path.target)<64.)

func choose_on_map(id:String,stamp:=false):
	for i in nav.labels.size():
		var label:Dictionary=nav.labels[i]
		if label.id!=id:continue
		var at:Vector2=label.badge.get_center() if stamp else nav.label_rects[i-nav.first].get_center()
		await click_at(nav.get_global_transform_with_canvas()*at)
		await frames(12)
		return
	assert(false,"找不到地图标记 "+id)

func shutter_check():
	# 上一局开过卷门，下一局复位时袋子可能正好在门板上。
	var row:Dictionary=state.world.exploration.death_bags.death_99
	var gate:Vector2=zone.projection.logical_to_world(Vector2(1380,1128))
	row.position=[gate.x,gate.y]
	zone.player.position=zone.projection.logical_to_world(Vector2(1752,1128))
	await frames(12)
	print("BAG_GATE_CLOSED ",nav.home_path.points," -> ",gate)
	verify_line("death_99")
	var endpoint:Vector2=nav.home_path.points[-1]
	assert(not endpoint.is_equal_approx(gate))
	zone.player.position=endpoint
	await frames(12)
	assert("death_99" in zone.nearby_boxes())
	zone.geometry.open_shutter()
	await frames(12)
	verify_line("death_99")
	assert(nav.home_path.points[-1].is_equal_approx(gate))
	print("BAG_GATE_REPLAN_PASS")

func run():
	await start()
	state.world.exploration.spawns.armory.append("roof_camp")
	assert(c.depart("armory","entrance").ok)
	shell.queue_mount()
	await enter()
	assert(nav.home_path.region.is_empty())
	plan_id=inv.spawn(state,"lance_plan","bag").id
	assert(not plan_id.is_empty() and not inv.spawn(state,"drive","bag").is_empty())
	zone.player.position=zone.projection.logical_to_world(Vector2(1250,1460))
	await frames()
	state.player.vitals.hp=0
	await frames(12)
	await mounted()
	bind()
	lost=state.items[plan_id].container_id
	assert(lost.begins_with("death_") and state.phase=="dusk")
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	bind()
	var sample:=state.duplicate(true)
	fixture(sample,"old","scrap",0)
	fixture(sample,"empty","",1)
	assert(Bags.collect(sample).armory.size()==1 and not Bags.has_cargo(sample,"old","armory"))
	await snapshot("home")
	await preview(true)
	assert(shell.marked_drop==lost)
	await press(find_button(shell.rows,"取消"))
	assert(shell.marked_drop.is_empty() and state.phase=="dusk")
	await preview(true)
	await press(find_button(shell.rows,"确认行动"))
	await enter()
	verify_line(lost)
	print("BAG_NIGHT_CANCEL_RESTORE_PASS")
	assert(c.finish_exploration(false,[],"escape").ok)
	shell.queue_mount()
	await mounted()
	bind()
	print("BAG_BACK ",state.phase," ",state.day)
	assert(state.day==2)
	fixture(state,"death_99","scrap",3)
	await preview(false)
	await enter()
	verify_line(lost)
	await snapshot("zone")
	await hotkey(KEY_M)
	assert(zone.hud.full_map)
	await choose_on_map("death_99")
	verify_line("death_99")
	assert(nav.labels.filter(func(e):return e.kind=="death" and e.get("active",false)).size()==1)
	await snapshot("map")
	await choose_on_map("death_99",true)
	assert(nav.home_path.region.is_empty())
	await choose_on_map("escape")
	assert(nav.home_path.region=="armory" and nav.home_path.objective.is_empty())
	await choose_on_map(lost)
	verify_line(lost)
	await hotkey(KEY_M)
	zone.player.position=nav.home_path.target
	await frames(12)
	assert(lost in zone.nearby_boxes())
	var exp=c.services.exploration
	assert(exp.open_search(state,lost))
	assert(exp.pickup(state,lost,plan_id))
	await frames(12)
	assert(nav.home_path.order==nav.home_path.DROP)
	assert(not exp.take_all(state,lost).is_empty())
	exp.close_search(state)
	await frames(12)
	assert(nav.home_path.region.is_empty() and state.items[plan_id].container_id=="bag")
	assert(Bags.collect(state).armory.size()==1 and not Bags.has_cargo(state,lost,"armory"))
	await hotkey(KEY_M)
	await choose_on_map(lost)
	assert(nav.home_path.region.is_empty())
	await choose_on_map("death_99")
	await hotkey(KEY_M)
	await shutter_check()
	state.world.exploration.death_bags.death_99.expires_day=state.day
	await frames(12)
	assert(nav.home_path.region.is_empty() and Bags.collect(state).is_empty())
	state.world.exploration.death_bags.death_99.expires_day=state.day+1
	var path=nav.home_path
	path.toggle_drop(zone.catalog.armory,state,"death_99")
	assert(path.region=="armory")
	var road:Array=zone.catalog.armory.points.road.position
	zone.player.position=Vector2(road[0],road[1])
	await frames(12)
	await hotkey(KEY_F)
	await frames(18)
	assert(state.expedition.map_id=="suburbs" and path.region.is_empty())
	print("BAG_LEAVE_MAP_PASS")
	print("BAG_DAY_OVERLAP_TOGGLE_PARTIAL_EMPTY_EXPIRED_PASS ",root.size)
	shell.request_exit()
