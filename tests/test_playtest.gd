extends "res://tests/test_relay_growth.gd"
const Runner = preload("res://tests/playtest/run.gd")
const Scenarios = Runner.Scenarios
const Morning = preload("res://scripts/base/morning_report.gd")
const Sample = preload("res://scripts/game/session/freight_sample.gd")
var roots := {}
var first_watch := {}
var start_pos := Vector2.INF
var sample_grid := []

func run():
	var cases := {}
	var clinic_counts := {"P02A-day":4,"P02A-night":2,"P02B-day":2,"P02B-night":4}
	for person in range(1,7):
		for task in Scenarios.Cases:
			for turn in [1,2]:
				var value := Scenarios.schedule(person,task,turn)
				cases[value] = cases.get(value,0)+1
				print("PLAN ",person," ",task," ",turn," ",value)
	assert(cases.size()==12)
	for code:String in cases:
		assert(cases[code]==clinic_counts.get(code,6))
	for wrong in [[0,"P01",1],[7,"P02",1],[2,"P06",1],[2,"P01",3]]:
		assert(Scenarios.schedule(wrong[0],wrong[1],wrong[2]).is_empty())
	assert(not Scenarios.prepare(Scenarios.Session.new("user://invalid-test"),"P01A"))
	var series := cases.keys()
	series.append("P03A")
	for code:String in series:
		shell=Runner.TrialSession.new()
		shell.tutorial_enabled=false
		root.add_child(shell)
		c=shell.coordinator
		assert(await Runner.launch(shell,code),code)
		assert(not roots.has(c.saver.root))
		roots[c.saver.root]=true
		assert(not Scenarios.prepare(c,code))
		state=c.state
		inv=c.services.inventory
		await frames(14)
		assert(not paused and not shell.save_notice.visible)
		if shell.panel.visible: assert(root.get_visible_rect().grow(1).encloses(shell.panel.get_global_rect()))
		assert(state.items[state.player.equipment.weapon_1].energy>0)
		await snapshot(code)
		match code.left(3):
			"P01": await route(code)
			"P02": await clinic(code)
			"P03": await sample(code)
			"P04": await return_visit(code)
			"P05": await report(code)
		print("PLAYTEST_CASE_PASS ",code)
		assert(c.shutdown().ok)
		if code==series[-1] and roots.size()==series.size():
			shell.request_exit()
			break
		shell.audio_manager.shutdown_audio()
		shell.queue_free()
		await frames(8)
	print("PLAYTEST_PASS ",root.size," sessions=",roots.size())

func route(code:String):
	assert(state.phase=="dusk" and state.quests.active.size()==2)
	var left:float=state.containers.bag.maximum_weight-inv.weight(state,"bag")
	assert(left>20 if code=="P01A" else left<3)
	assert(shell.rows.find_child("DepartureLoad",true,false).get_child(1).text.contains("28 kg" if code=="P01A" else "2.9 kg"))
	await press(find_button(shell.rows,"城郊"))
	await frames(10)
	var preview=shell.rows.get_child(1)
	assert(preview.plan.rating==("weak" if code=="P01A" else "advantage"))
	var load_info=shell.rows.find_child("DepartureLoad",true,false)
	assert(load_info.get_child(1).text.contains("28 kg" if code=="P01A" else "2.9 kg"))
	assert((load_info.get_child_count()==3)==(code=="P01B"))
	await snapshot(code+"-confirm")
	await press(find_button(shell.rows,"确认行动"))
	await mounted()
	assert(state.phase=="night" and state.expedition.map_id=="suburbs")

func clinic(code:String):
	assert(state.expedition.map_id=="city" and state.expedition.period==code.get_slice("-",1))
	if not start_pos.is_finite():start_pos=shell.arena.player.position
	assert(start_pos.distance_to(shell.arena.player.position)<1.)
	var marked:=code.begins_with("P02A")
	assert(state.quests.active.size()==(1 if marked else 0))
	assert(not state.world.get("story",{}).has("clinic"))
	var watch:=Runner.ClinicWatch.new()
	watch.observe(shell)
	await frames(3)
	assert(watch.first.is_empty())
	var chart=shell.arena.hud.map_view
	await hotkey(KEY_M)
	assert(shell.arena.hud.full_map)
	var entries:Array=chart.labels.filter(func(entry):return entry.id=="survey_clinic")
	assert((not entries.is_empty())==marked)
	await snapshot(code+"-map")
	assert(watch.first.keys()==["MAP_OPEN_MS"])
	var opened:int=watch.first.MAP_OPEN_MS
	if code=="P02A-day":
		var marker:Vector2=chart.get_global_transform_with_canvas()*entries[0].badge.get_center()
		await click_at(marker)
		await frames(5)
		assert(watch.first.has("CLINIC_ROUTE_MS") and not chart.home_path.points.is_empty())
		var routed:int=watch.first.CLINIC_ROUTE_MS
		for i in 2:
			await click_at(marker)
			await frames(4)
		assert(watch.first.CLINIC_ROUTE_MS==routed and routed>=opened)
	elif not marked:
		await click_at(chart.get_global_transform_with_canvas()*chart.ReturnButton.get_center())
		await frames(5)
		assert(chart.home_path.region=="city" and chart.home_path.objective.is_empty())
	await hotkey(KEY_ESCAPE)
	await hotkey(KEY_M)
	await hotkey(KEY_ESCAPE)
	assert(watch.first.MAP_OPEN_MS==opened)
	assert(watch.first.has("CLINIC_ROUTE_MS")==(code=="P02A-day"))
	assert(not watch.first.has("CLINIC_ENTER_MS"))
	for obj in shell.arena.catalog.city.objectives:
		if obj.id=="survey_clinic":
			shell.arena.player.position=Vector2(obj.position[0]+32,obj.position[1]+8)
	await frames(5)
	assert(watch.first.has("CLINIC_ENTER_MS") and not watch.finished and not watch.first.has("CLINIC_FOUND_MS"))
	await hotkey(KEY_F)
	assert(watch.finished and watch.first.CLINIC_FOUND_MS>=watch.first.CLINIC_ENTER_MS)
	assert(state.world.story.clinic.period==state.expedition.period and not shell.panel.visible)
	if marked:assert(state.quests.active["daily:1:0"].progress==1)

func sample(code:String):
	var left:float=state.containers.bag.maximum_weight-inv.weight(state,"bag")
	assert(is_equal_approx(left,4.5 if code=="P03A" else 4.4))
	var grid:=[]
	for it in inv.items_in(state,"bag"): grid.append([it.definition_id,it.cell,it.rotated])
	if sample_grid.is_empty(): sample_grid=grid
	assert(grid==sample_grid and Sample.entry(state).is_empty())
	var clone:=state.duplicate(true)
	if code=="P03B":
		assert(Sample.decision(clone,inv,"take").reason=="weight")
		assert(inv.consume(clone,"medical_needle",1))
	assert(Sample.decision(clone,inv,"take").ok)
	await hotkey(KEY_F)
	assert(find_button(shell.rows,"带走样机").disabled==(code=="P03B"))
	await snapshot(code+"-choice")
	if DisplayServer.get_name()=="headless":
		for i in 2700:await physics_frame
		assert(state.expedition.active and state.player.vitals.hp==100 and shell.panel.visible)
	await press(find_button(shell.rows,"带走样机" if code=="P03A" else "只拓印"))
	assert(Sample.entry(state).choice==("take" if code=="P03A" else "rub"))
	assert(Sample.note(state).contains("响两声"))

func return_visit(code:String):
	var person:Dictionary=state.world.story.people.plate
	assert(state.day==2 and person.watch==1 and state.base.residents.size()==1)
	if first_watch.is_empty(): first_watch=person.duplicate(true)
	assert(person==first_watch)
	var rich:=code=="P04B"
	assert(state.world.exploration.unlocked.size()==(3 if rich else 2))
	assert((inv.count(state,"medical_needle","warehouse")>=30)==rich)
	await hotkey(KEY_F1)
	assert((find_button(shell.rows,"废弃城区")!=null)==rich)
	await snapshot(code+"-map")

func report(code:String):
	var last:=Morning.current(state)
	assert(shell.panel.visible and last.held and state.day==2)
	if code=="P05A":
		assert(last.damage.size()>0 and not last.has("bulletin"))
		assert(c.services.building.repair(state.duplicate(true),last.damage[0].id))
		var pin=find_button(shell.rows,"任务终端")
		pin.get_parent().get_parent().ensure_control_visible(pin)
		await frames(5)
		await press(pin)
		assert(not shell.panel.visible and not shell.arena.hud.navigator.pinned.is_empty())
	else:
		assert(last.damage.is_empty() and last.bulletin.fee>0 and last.before+last.bulletin.fee==230)
		await hotkey(KEY_ESCAPE)
		assert(not shell.panel.visible)
