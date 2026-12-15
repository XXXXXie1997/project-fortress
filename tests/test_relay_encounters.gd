extends "res://tests/test_relay_chart.gd"
const Alerts=preload("res://scripts/relay/warnings.gd")
var map_id:="armory"
var sample_id:=""
var visible_cues:={}

func verify_cues():
	var overlay=a.geometry.scenery.indicators
	var visible=overlay.warnings.panels
	var occupied:=[]
	var hero:Vector2=a.player.get_global_transform_with_canvas().origin/overlay.factor
	var avoid:=Rect2(hero-Vector2(20,84),Vector2(40,84))
	for id in visible:
		var rect:Rect2=visible[id].area
		assert(Alerts.Screen.encloses(rect) and not rect.intersects(avoid),str([rect,avoid]))
		for other in occupied:assert(not other.intersects(rect))
		occupied.append(rect)
		visible_cues[visible[id].cue]=true

func interrupt_call():
	var unit=enemy("a_barracks" if map_id=="armory" else "c_0")
	unit.position=a.player.position+Vector2(95,0)
	unit.hear(a.player.position,true)
	unit.set_physics_process(true)
	await frames(15)
	assert(unit.record().call_left>0.)
	var info=a.geometry.scenery.indicators.warnings.panels
	assert(info[unit.get_instance_id()].cue==Alerts.Cue.CALL)
	await snapshot("call")
	a.hit(unit,1.)
	await frames()
	assert(unit.record().call_left==0. and unit.record().call_retry>0.)
	assert(info[unit.get_instance_id()].cue!=Alerts.Cue.CALL)
	unit.set_physics_process(false)
	unit.position=Vector2(-6000,0)
	print("DISTRICT_CALL_PASS ",map_id)


func local(point:Vector2):
	a.player.position=a.projection.logical_to_world(point)
	await frames(9)

func check_positions(night:bool):
	var data:Dictionary=a.logical_catalog[map_id]
	var points:Array=data.enemies.duplicate()
	if night:points.append_array(data.night_enemies)
	assert(a.targets.size()==points.size())
	var stage=a.geometry.scenery.stage
	for spawn in points:
		var unit=enemy(spawn.id)
		assert(unit!=null and unit.kind==spawn.type)
		var expected:Vector2=a.projection.logical_to_world(Vector2(spawn.position[0],spawn.position[1]))
		assert(unit.position.distance_to(expected)<6.)
		var found:=false
		for step in [Vector2(0,95),Vector2(-95,0),Vector2(95,0),Vector2(0,-95)]:
			a.player.position=expected+step
			await frames(7)
			if not unit.visible or not unit.art_visual.visible:continue
			var key:int=unit.get_instance_id()
			assert(stage.people.views.has(key) and stage.people.views[key].fig.visible)
			assert(chart.contacts.has(chart.map_point(unit.position)))
			await snapshot(("night-" if night else "day-")+spawn.id)
			found=true
			break
		assert(found,spawn.id)
	print("DISTRICT_POSITIONS_PASS ",map_id," ",points.size()," ",night)

func enemy(id):
	for e in a.targets:
		if e.enemy_id==id:return e
	return null

func trip(night:bool):
	var session=state.expedition.id
	await approach("armory_road" if map_id=="armory" else "city_road")
	await tap("interact")
	freeze()
	await frames()
	assert(state.expedition.map_id==map_id and state.expedition.id==session)
	await check_positions(night)
	if not night:
		var extra=inv.spawn(state,"bandage",a.exploration.box(state,"rack" if map_id=="armory" else "clinic_supplies").container_id)
		assert(not extra.is_empty())
		sample_id=extra.id
	else:
		assert(sample_id!="" and not state.items.has(sample_id))
		await fight()
	await approach("road")
	await tap("interact")
	freeze()
	assert(state.expedition.map_id=="suburbs" and state.expedition.id==session)
	await frames(20)
	for e in a.targets:assert(not e.enemy_id.begins_with("a_" if map_id=="armory" else "c_"))
	print("DISTRICT_RETURN_PASS ",map_id," ",night)

func heavy_attack():
	var unit=enemy("a_guard" if map_id=="armory" else "c_3")
	unit.position=a.player.position+Vector2(50,0)
	unit.hear(a.player.position,true)
	unit.set_physics_process(true)
	await frames(31)
	assert(unit.record().attack_left>0.)
	var info=a.geometry.scenery.indicators.warnings.panels
	assert(info[unit.get_instance_id()].cue==Alerts.Cue.IMPACT)
	verify_cues()
	await snapshot("impact")
	unit.set_physics_process(false)
	unit.position=Vector2(-6000,0)

func fight():
	for e in a.targets:
		e.position=Vector2(-6000,0)
	var spitter=enemy("a_guard2" if map_id=="armory" else "c_2")
	spitter.position=a.projection.logical_to_world(Vector2(1110,997) if map_id=="armory" else Vector2(1250,992))
	await local(Vector2(900,1040) if map_id=="armory" else Vector2(1120,1040))
	assert(spitter.visible)
	await interrupt_call()
	await heavy_attack()
	spitter.hear(a.player.position,true)
	spitter.set_physics_process(true)
	await frames(15)
	assert(spitter.record().attack_left>0.)
	var panel=a.geometry.scenery.indicators.warnings.panels[spitter.get_instance_id()]
	assert(panel.cue==Alerts.Cue.SPORE)
	var figure=a.geometry.scenery.stage.people.views[spitter.get_instance_id()].fig
	var goal:Vector2=a.projection.world_to_logical(a.player.position)-a.projection.world_to_logical(spitter.position)
	assert(Vector2(sin(figure.rotation.y),cos(figure.rotation.y)).dot(goal.normalized())>.99)
	verify_cues()
	await snapshot("windup")
	await frames(16)
	await snapshot("about")
	var hp:float=state.player.vitals.hp
	if map_id=="armory":
		assert(a.nearby().get("id","")=="workbench")
		await tap("interact")
	for tick in 120:
		if state.player.vitals.hp<hp:break
		await process_frame
	print("HIT ",hp," ",state.player.vitals.hp)
	assert(state.player.vitals.hp<hp)
	if map_id=="armory":
		assert(hud.inventory_panel.visible and a.player.inventory_movement_locked and not paused)
		await snapshot("hit")
		await tap("cancel")
	spitter.set_physics_process(false)
	spitter.position=Vector2(-6000,0)
	var center:=Vector2(480,804) if map_id=="armory" else Vector2(1440,900)
	await local(center+Vector2(0,-48))
	var crowd=[]
	var i:=0
	for e in a.targets:
		if e==spitter or e.kind=="ranged":continue
		e.position=a.projection.logical_to_world(center+Vector2(-16+16*i,56+30*i))
		crowd.append(e)
		e.hear(a.player.position,true)
		e.set_physics_process(true)
		i+=1
		if i==4:break
	await frames(18)
	verify_cues()
	await snapshot("door")
	await frames(43)
	verify_cues()
	await snapshot("close")
	await frames(30)
	verify_cues()
	await snapshot("rush")
	await frames(35)
	verify_cues()
	await snapshot("fight")
	for e in crowd:e.set_physics_process(false)
	print("DISTRICT_FIGHT_PASS ",map_id," ",state.player.vitals.hp," ",visible_cues)

func run():
	if "city" in OS.get_cmdline_user_args():map_id="city"
	shell=load("res://scenes/relay/main.tscn").instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://district-%s"%Time.get_ticks_usec())
	assert(c.create_world(387).ok)
	await mounted()
	inv=c.services.inventory
	if map_id=="city":assert(c.services.exploration.unlock_map(state,"city"))
	assert(c.depart("suburbs","south").ok)
	shell.queue_mount()
	await mounted()
	await trip(false)
	await approach("escape")
	await tap("interact")
	await mounted()
	assert(c.begin_night("explore",true,"suburbs","south").ok)
	shell.queue_mount()
	await mounted()
	await trip(true)
	assert(visible_cues.has(Alerts.Cue.SPORE) and visible_cues.has(Alerts.Cue.RAKE) and visible_cues.has(Alerts.Cue.IMPACT))
	print("DISTRICT_SCENARIO_PASS")
	shell.request_exit()
