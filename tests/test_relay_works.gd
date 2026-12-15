extends "res://tests/test_relay_pack.gd"
## Real buttons in an isolated world. Set up damage and stock through the services.
const Works = preload("res://scripts/relay/works.gd")
const Repair = preload("res://scripts/relay/maintenance.gd")
var ui:BaseManagementUI

func action(prefix:String) -> Button:
	var button:Button = find_button(ui.content,prefix)
	assert(button != null, prefix)
	assert(root.get_visible_rect().has_point(center(button)),prefix)
	return button

func choose(prefix:String):
	var button := action(prefix)
	assert(not button.disabled,prefix)
	await press(button)
	await frames(9)

func check_panel(key:String):
	await frames(10)
	assert(ui.root_panel.visible and root.get_visible_rect().encloses(ui.root_panel.get_global_rect()))
	assert(not ui.scroll.get_h_scroll_bar().visible and not ui.scroll.get_v_scroll_bar().visible,key)
	for node:Button in ui.content.find_children("*","Button",true,false):
		assert(ui.scroll.get_global_rect().grow(1).encloses(node.get_global_rect()),node.text)
		if not node.text.begins_with("关闭"):
			assert(node.icon is AtlasTexture and node.icon.atlas == Works.Sheet,node.text)
	await snapshot(key)

func damage(kind:String,amount:float):
	for f in shell.arena.fixtures:
		if f.kind==kind and not f.retired:
			f.receive_damage(amount)
			return
	assert(false,kind)

func scrap() -> int:
	return inv.count(state,"scrap","warehouse")

func verify_icons():
	var unique:={}
	for key in Works.Cells:
		var icon:=Works.icon(key)
		assert(icon.get_size()==Vector2(32,32))
		var pixels:=icon.get_image()
		var fingerprint:=hash(pixels.get_data())
		assert(pixels.get_used_rect().has_area() and not unique.has(fingerprint),key)
		unique[fingerprint]=key
	assert(unique.size()==40)

func run():
	shell=load("res://scenes/relay/main.tscn").instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://relay-maintenance-%d"%Time.get_ticks_usec())
	assert(c.create_world(131).ok)
	await mounted()
	ui=shell.arena.management
	p=ui.inventory_panel
	state=c.state
	inv=c.services.inventory
	verify_icons()
	var building:BuildingService=c.services.building
	var station:="building_1"
	var generator:="building_6"
	var energy:float=state.base.energy_store.energy
	damage("warehouse",100)
	damage("generator",41)
	var initial:=Repair.quote(state)
	assert(initial.price=={"scrap":15} and initial.damaged.size()==2)
	assert(not shell.arena.station_active() and not inv.spawn(state,"scrap","warehouse",14).is_empty())
	var before:=WorldState.encode(state)
	assert(not Repair.apply(state,building,initial) and WorldState.encode(state)==before)
	ui.show_buildings()
	await check_panel("shortage")
	assert(action("一键修复").disabled and action("扩建区域").disabled)
	await press(action("一键修复"))
	assert(scrap()==14 and state.base.buildings[station].durability==0)
	ui.inspect(station)
	await check_panel("offline")
	assert(action("拆除").disabled and action("升级").disabled)
	await choose("仓库 / 能源")
	assert(p.visible and p.remote_location()=="warehouse")
	var stack:String=inv.items_in(state,"warehouse")[0].id
	await click_at(item(stack),true)
	await frames()
	assert(scrap()<10 and state.base.energy_store.energy==energy)
	await dismiss()
	await frames(8)
	assert(action("维修").disabled)
	assert(not inv.spawn(state,"scrap","warehouse",80).is_empty())
	damage("generator",10)
	before=WorldState.encode(state)
	assert(not Repair.apply(state,building,initial) and WorldState.encode(state)==before)
	ui.show_buildings()
	await check_panel("estimate")
	var stock:=scrap()
	await choose("一键修复")
	assert(shell.arena.station_active() and scrap()==stock-16)
	assert(state.base.energy_store.energy==energy and state.base.buildings[generator].durability==100)
	assert(action("一键修复").disabled)
	await check_panel("fixed")
	await choose("扩建区域")
	assert(scrap()==stock-36 and state.base.expansion_level==1 and state.base.resident_capacity==6)
	assert(action("扩建区域").disabled)
	ui.inspect(station)
	await frames(8)
	assert(action("升级").disabled)
	assert(c.services.technology.unlock(state,"storage",true).ok)
	ui.inspect(station)
	await check_panel("storage")
	await choose("升级")
	assert(state.containers.warehouse.width==14 and state.containers.warehouse.height==10)
	assert(state.base.energy_store.capacity==1500 and state.base.energy_store.energy==energy-20)
	assert(action("升级").disabled and scrap()==stock-48)
	ui.inspect(generator)
	await frames(10)
	assert(action("维修").disabled)
	await choose("升级")
	assert(state.base.buildings[generator].durability==200)
	damage("generator",71)
	ui.inspect(generator)
	await check_panel("repair")
	await choose("维修")
	assert(state.base.buildings[generator].durability==200 and scrap()==stock-66)
	damage("generator",71)
	ui.inspect(generator)
	await frames(10)
	await choose("拆除")
	assert(not state.base.buildings.has(generator) and scrap()==stock-54)
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	state=c.state
	ui=shell.arena.management
	assert(scrap()==stock-54 and state.base.expansion_level==1 and state.containers.warehouse.width==14)
	assert(c.to_dusk().ok and c.begin_night("manual").ok)
	shell.queue_mount()
	await mounted()
	ui=shell.arena.management
	state=c.state
	damage("warehouse",7)
	ui.show_buildings()
	await check_panel("night")
	assert(action("一键修复").disabled and action("建造发电厂").disabled)
	before=WorldState.encode(state)
	assert(not Repair.apply(state,building,Repair.quote(state)) and WorldState.encode(state)==before)
	ui.inspect(station)
	await frames(8)
	assert(action("维修").disabled and action("移动").disabled)
	print("RELAY_MAINTENANCE_PASS icons=40 shortage=14/15 repaired=16 upgrade=10 single=8 refund=12 restored=true night_locked=true ",root.size)
	shell.request_exit()
