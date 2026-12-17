extends "res://tests/test_relay_pack.gd"
const PackView=preload("res://scripts/relay/pack.gd")
const Layout=preload("res://scripts/ui/pixel_layout.gd")

var checks:=0

func boundaries():
	var changed:={"encumbrance":{"comfort_ratio":.7}}
	assert(not PackView.load_info(21.,30.,changed).active)
	assert(PackView.load_info(21.01,30.,changed).cue=="减 0.01 kg 恢复")
	var tiny:=PackView.load_info(24.001,30.,{})
	assert(tiny.active and not tiny.effects.contains("0%") and tiny.cue=="减 0.01 kg 恢复")
	assert(PackView.load_info(24.019,30.,{}).cue=="减 0.02 kg 恢复")
	assert(not PackView.load_info(24.,30.,{}).active)
	assert(not PackView.load_info(29.,-1.,{}).active)
	assert(PackView.load_info(5.,5.,{}).cue=="减 1 kg 恢复")
	print("LOAD_BOUNDARY_PASS")

func inspect(key:String,weight:float):
	await frames(10)
	var info:Dictionary=p.presentation.burden
	var factors:Dictionary=shell.arena.player.encumbrance()
	assert(is_equal_approx(inv.weight(state,"bag"),weight) and is_equal_approx(p.weight_bar.value,weight))
	print(key," ",info," ",info.weight," feedback=",p.feedback.text)
	assert(info.active==(factors.load_fraction>.000001) and p.presentation.world==shell.arena)
	if info.active:
		assert(info.effects.contains("-%d%%"%roundi((1.-factors.speed_factor)*100)))
		assert(info.effects.contains("%d%%"%roundi((factors.stamina_factor-1.)*100)))
	else:assert(info.effects.is_empty())
	var view:Control=p.presentation
	var px:=Layout.readable_size(view,16)
	var title_px:=Layout.readable_size(view,17)
	assert(view.regular.get_string_size(info.cue,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=157.,info.cue)
	assert(view.regular.get_string_size(info.weight,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=176.,info.weight)
	assert(view.heavy.get_string_size(info.effects,HORIZONTAL_ALIGNMENT_LEFT,-1,title_px).x<=554.,info.effects)
	checks+=1
	await snapshot(key)

func run():
	boundaries()
	shell=load("res://scenes/relay/main.tscn").instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://load-%d"%Time.get_ticks_usec())
	assert(c.create_world(928).ok)
	await mounted()
	p=shell.arena.management.inventory_panel
	state=c.state
	inv=c.services.inventory
	await open()
	await inspect("light",2.)
	assert(not inv.spawn(state,"scrap","bag",110).is_empty())
	await inspect("threshold",24.)
	var one:=inv.spawn(state,"scrap","warehouse",20)
	assert(not one.get("merged",false))
	p.refresh()
	await frames()
	var from:=item(one.id)
	await drag_between(from,tile(5,3))
	await inspect("partial",28.)
	var two:=inv.spawn(state,"scrap","warehouse",10)
	p.refresh()
	await frames()
	await drag_between(item(two.id),tile(4,3))
	await inspect("full",30.)
	await drag_between(item(one.id),from)
	await inspect("reverse",26.)
	await dismiss()
	p.open_selector(func(i):return i.definition_id=="scrap",func(_id):pass,true)
	await frames(10)
	assert(p.presentation.selecting and not p.weight_bar.visible)
	await snapshot("selector")
	await dismiss()
	assert(c.depart("suburbs","south").ok)
	shell.queue_mount()
	await mounted()
	var a=shell.arena
	for actor in a.targets:actor.set_physics_process(false)
	var box:Dictionary=a.exploration.box(c.state,"starter_cache")
	a.player.position=Vector2(box.position[0],box.position[1])
	await frames(6)
	a.hud.open_inventory("starter_cache")
	p=a.hud.inventory_panel
	state=c.state
	await frames(115)
	await inspect("field",26.)
	await press(p.loot_take)
	await frames(10)
	await inspect("picked",inv.weight(state,"bag"))
	assert(inv.weight(state,"bag")>26.)
	await dismiss()
	assert(checks==7)
	print("PACK_LOAD_PASS ",root.size)
	shell.request_exit()
