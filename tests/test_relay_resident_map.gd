extends "res://tests/test_relay_driver.gd"
const Lost:="field:suburbs:survivor_1"
const People=preload("res://scripts/game/session/resident_memories.gd")

func hover(map,point:Vector2):
	var motion:=InputEventMouseMotion.new()
	motion.position=map.get_global_transform_with_canvas()*point
	motion.global_position=motion.position
	root.push_input(motion,true)
	await frames(5)
	print("HOVER ",map.resident_hover," ",map.resident_detail," ",map.pointer," expected ",point)

func run():
	await start()
	await reload_scene()
	await hotkey(KEY_M)
	assert(a.hud.navigator.residents.is_empty())
	await hotkey(KEY_M)
	await hotkey(KEY_F1)
	await click_option("城郊")
	await reload_scene()
	var person:Dictionary=state.world.recruitment.candidates[Lost]
	var location:Vector2=a.projection.logical_to_world(Vector2(person.logical_position[0],person.logical_position[1]))
	a.player.position=location+Vector2(46,20)
	await frames(18)
	var site:Dictionary=a.geometry.scenery.roadside
	assert(site.plate.visible and not site.chalk.visible)
	await snapshot("waiting")
	await hotkey(KEY_F)
	assert(contains_line("17 号门牌") and contains_line("小屋"))
	await snapshot("met")
	await click_option("暂不邀请")
	assert(site.plate.visible and not site.chalk.visible and People.records(state).is_empty())
	await hotkey(KEY_F)
	await click_option("邀请加入基地")
	assert(state.world.recruitment.candidates[Lost].accepted)
	assert(not site.plate.visible and site.chalk.visible)
	await snapshot("chalk")
	await exit_field()
	await hotkey(KEY_M)
	var map=a.hud.navigator
	assert(map.residents.size()==1 and map.residents[0].point==map.at(a.residents[0].global_position))
	await hover(map,map.resident_slot(0).get_center())
	assert("迷路的幸存者" in map.resident_detail and "旧门牌" not in map.resident_detail)
	await snapshot("joined")
	await hotkey(KEY_M)
	assert(c.begin_night("manual").ok and c.finish_night({"enemy_power":0},true).held)
	assert(c.shutdown().ok and c.restore().ok)
	await reload_scene()
	assert(People.records(state).plate.watch==1)
	await hotkey(KEY_M)
	map=a.hud.navigator
	await hover(map,map.residents[0].point)
	assert("旧门牌" in map.resident_detail)
	await snapshot("plate")
	await hover(map,map.row(0).get_center())
	assert(map.resident_hover==-1 and map.selected=="warehouse")
	await hotkey(KEY_M)
	await hotkey(KEY_F1)
	await click_option("城郊")
	await reload_scene()
	a.player.position=location+Vector2(46,20)
	await frames(18)
	assert(shell.near_candidate().is_empty() and state.world.recruitment.candidates[Lost].accepted)
	site=a.geometry.scenery.roadside
	assert(not site.plate.visible and site.chalk.visible and "粉笔" in People.text(state,"plate"))
	await snapshot("revisit")
	assert(c.shutdown().ok and c.restore().ok)
	await reload_scene()
	site=a.geometry.scenery.roadside
	assert(not site.plate.visible and site.chalk.visible)
	assert(site.wood.get_parent().find_children("RoadsideBoard","MeshInstance3D",true,false).size()==1)
	await snapshot("restored")
	await hotkey(KEY_F)
	assert(a.hud.inventory_panel.visible and a.hud.inventory_panel.box_id=="starter_cache")
	await hotkey(KEY_ESCAPE)
	await exit_field()
	assert(state.base.residents.size()==1)
	# Two visitors share a name. Only the first owns the handwritten tag.
	state.base.resident_capacity=6
	for i in 5:
		var source:="visitor:fixture:%d"%i
		c.services.recruitment.create_candidate(state,source,"base",[1090,470],"来访的幸存者")
		assert(c.services.recruitment.accept(state,source,inv).ok)
	assert(c.begin_night("manual").ok and c.finish_night({"enemy_power":0},true).held)
	assert(c.shutdown().ok and c.restore().ok)
	await reload_scene()
	await hotkey(KEY_M)
	map=a.hud.navigator
	assert(map.residents.size()==6)
	var before:Dictionary=state.world.story.duplicate(true)
	for actor in a.residents:actor.position=a.residents[0].position
	await frames(6)
	for i in 6:
		await hover(map,map.resident_slot(i).get_center())
		assert(map.resident_hover==i and "%02d 号"%(i+1) in map.resident_detail)
		assert(("手写仓签" in map.resident_detail)==(i==1))
	assert(map.resident_slot(5).end.x<877)
	await snapshot("six")
	a.residents[5].position+=Vector2(84,42)
	state.base.residents[5].hp=12.5
	await frames(6)
	assert(map.residents[5].point==map.at(a.residents[5].global_position) and "生命 13 /" in map.resident_detail)
	await snapshot("hurt")
	var inherited:=state.duplicate(true)
	inherited.world.erase("story")
	inherited.day=1
	var label:=People.identity(inherited,inherited.base.residents[1])
	assert("02 号" in label and "手写仓签" not in label and "加入" not in label)
	state.base.residents[5].hp=0
	await frames(6)
	assert(map.residents.size()==5 and map.resident_detail=="")
	assert(ResidentService.new(inv).dismiss(state,state.base.residents[1].id))
	await frames(6)
	assert(map.residents.size()==4 and state.world.story==before)
	await hover(map,map.resident_slot(1).get_center())
	assert("03 号" in map.resident_detail and "手写仓签" not in map.resident_detail)
	print("RESIDENT_MAP_PASS")
	shell.request_exit()
