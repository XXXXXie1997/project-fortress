extends "res://tests/test_relay_chart.gd"
## 独立场景定位验证，只冻结敌人移动。首日连续实战另走 test_relay_first_sortie。
var subject
var stage
var door:Vector2

func verify(tag:String,expected:bool):
	await frames(12)
	var view:Dictionary=stage.people.views.get(subject.get_instance_id(),{})
	var shown:bool=not view.is_empty() and view.fig.visible and view.shadow.visible
	var marked:bool=chart.contacts.has(chart.map_point(subject.position))
	print("DOOR ",tag," los=",subject.visible_to_player()," shown=",shown," marked=",marked)
	await snapshot(tag)
	assert(a.enemy_visible_to_player(subject)==expected,tag)
	assert(subject.visible==expected and shown==expected and marked==expected,tag)

func place(offset:Vector2,inside:Vector2):
	a.player.position=a.projection.logical_to_world(door+offset)
	subject.position=a.projection.logical_to_world(door+inside)

func room(name:String):
	for r in a.logical_catalog[state.expedition.map_id].rooms:
		if r.id==name:
			door=Vector2(r.door[0]+r.door[2]*.5,r.door[1]+r.door[3])
			return
	assert(false)

func visit(region:String,open:String,locked:String,night:bool):
	assert(c.create_world(11).ok)
	await mounted()
	if region not in state.world.exploration.unlocked:assert(c.services.exploration.unlock_map(state,region))
	var start:String=c.services.exploration.maps[region].initial_spawn
	if night:
		assert(c.to_dusk().ok)
		assert(c.begin_night("explore",true,region,start).ok)
	else:assert(c.depart(region,start).ok)
	shell.queue_mount()
	await mounted()
	stage=a.geometry.scenery.stage
	assert(stage.cutouts.size()>=a.targets.size()+1)
	subject=a.targets.filter(func(e):return e.kind=="basic")[0]
	var tag:=region+("-night" if night else "-day")
	room(open)
	place(Vector2(0,54),Vector2(0,-144))
	await verify(tag+"-open",true)
	assert(not a.geometry.scenery.visible_at(subject.position))
	place(Vector2(-148,54),Vector2(0,-144))
	await verify(tag+"-wall",false)
	place(Vector2(0,54),Vector2(0,-144))
	var light:float=a.ambient_brightness
	a.ambient_brightness=.01
	await verify(tag+"-dark",false)
	a.ambient_brightness=light
	place(Vector2(0,-66),Vector2(0,-144))
	await verify(tag+"-inside",true)
	place(Vector2(0,54),Vector2(2400,0))
	await verify(tag+"-offscreen",false)
	room(locked)
	place(Vector2(0,54),Vector2(0,-144))
	assert(a.geometry.doors.has(locked))
	await verify(tag+"-locked",false)

func run():
	shell=load("res://scenes/relay/main.tscn").instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://doorway-%d"%Time.get_ticks_usec())
	await visit("suburbs","cottage","supply",false)
	await visit("armory","workshop","vault",false)
	await visit("city","clinic","radio",true)
	print("DOORWAY_PASS ",root.size)
	shell.request_exit()
