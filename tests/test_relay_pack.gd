extends "res://tests/ui_input_helpers.gd"
## Exercise real button and grid events in the new session, without touching player saves.
const Art=preload("res://scripts/relay/supplies.gd")
var shell
var c
var p:InventoryPanel
var inv:InventoryService
var state:Dictionary
var selected:=""

func _initialize():
	call_deferred("run")

func frames(n:=4):
	for i in n:await process_frame

func mounted():
	while shell.mounting or shell.mount_queued or not is_instance_valid(shell.arena):await process_frame
	await frames(10)

func center(control:Control)->Vector2:
	return control.get_global_transform_with_canvas()*(control.size*.5)

func slot(id:String)->Vector2:
	return center(p.slot_buttons[id])

func item(id:String,grab:=Vector2.ZERO)->Vector2:
	var it:Dictionary=state.items[id]
	var box:=p.item_rect(it,it.container_id,it.container_id==p.remote_location())
	return p.grid.get_global_transform_with_canvas()*(box.get_center() if grab==Vector2.ZERO else box.position+grab)

func tile(x:int,y:int,grab:=Vector2(32,32))->Vector2:
	return p.grid.get_global_transform_with_canvas()*(p.grid_origin(false)+Vector2(x,y)*p.cell_size(false)+grab+Vector2(1,1))

func press(b:Button):
	assert(b!=null and b.is_visible_in_tree())
	await click_at(center(b))
	await frames()

func snapshot(key:String):
	if OS.get_environment("CHECKROOT").is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("CHECKROOT")+"/"+OS.get_environment("RUN")+"-"+key+".png")

func open():
	p.open_panel()
	await frames(9)
	assert(p.visible and p.source=="bag" and p.presentation!=null)

func dismiss():
	p.close_panel()
	await frames(10)
	assert(not p.visible)

func catalog():
	var images:={}
	var drawn:=["arc","pulse","arc_plan","pulse_plan","lance","drive","rattle","lance_plan","focus_ring","quick_sight","light_stick","glue_flask"]
	assert(inv.definitions.size()==Art.Cells.size()+1+drawn.size() and inv.definitions.has("freight_clock"))
	for key in drawn:assert(inv.definitions.has(key))
	for code in inv.definitions:
		var tex:=Art.icon(code)
		assert(tex!=null and tex.get_size()==Vector2(40,40),code)
		if code=="freight_clock":
			assert(tex is ImageTexture and tex==FortressArt.item_icon(code))
		elif code in drawn:
			assert(tex is ImageTexture and Art.icon(code)==tex)
		else:
			assert(tex is AtlasTexture and tex.atlas==Art.Sheet,code)
		var pixels:=tex.get_image()
		var key:=hash(pixels.get_data())
		assert(not images.has(key) and pixels.get_used_rect().has_area(),code)
		images[key]=code
	print("RELAY_PACK_ICONS_PASS ",images.size())
	for code in Art.Guides:
		var tex:=Art.icon(code)
		var side:=24 if code.begins_with("hud_") else 40
		assert(tex is AtlasTexture and tex.atlas==Art.Sheet and tex.get_size()==Vector2(side,side))
		var pixels:=tex.get_image()
		var key:=hash(pixels.get_data())
		assert(not images.has(key) and pixels.get_used_rect().has_area(),code)
		images[key]=code
	assert(images.size()==49+drawn.size() and Art.Cells.size()+Art.Guides.size()==48)
	print("RELAY_PACK_ATLAS_PASS ",images.size())

func sources():
	var stored:String=inv.spawn(state,"rifle_basic","warehouse").id
	var packed:String=inv.spawn(state,"rifle_basic","bag").id
	var equipped:String=state.player.equipment.weapon_1
	var ids:={"equipment":equipped,"bag":packed,"warehouse":stored}
	for source in ids:
		selected=""
		p.open_selector(func(i):return i.definition_id=="rifle_basic",func(id):selected=id,true)
		await frames(9)
		await press(p.tabs_by_source[source])
		assert(p.source==source)
		var target:String=ids[source]
		var before:=WorldState.encode(state)
		await click_at(item(target),true)
		assert(p.selected==target and p.visible and WorldState.encode(state)==before)
		if source=="bag":
			await drag_between(item(target,Vector2(16,16)),tile(0,1,Vector2(16,16)))
			assert(p.selected==target and p.gesture.is_empty() and WorldState.encode(state)==before)
		await press(find_button(p,"确认选中物品"))
		await frames(9)
		assert(selected==target and not p.visible)
	selected=""
	p.open_selector(func(_i):return true,func(id):selected=id,true)
	await frames(9)
	await press(p.tabs_by_source.warehouse)
	await click_at(item(stored))
	assert(p.selected==stored)
	p.at_base=false
	p.refresh()
	await frames()
	p.selected=stored
	p.confirm_selection()
	assert(p.visible and not p.tabs_by_source.warehouse.visible and selected=="" and not p.accessible_item(stored))
	await dismiss()
	p.at_base=true
	await open()
	assert(p.source=="bag" and p.remote_location()=="warehouse")
	await dismiss()
	print("RELAY_PACK_THREE_SOURCES_PASS")

func run():
	shell=load("res://scenes/relay/main.tscn").instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://relay-pack-%s"%Time.get_ticks_usec())
	assert(c.create_world(928).ok)
	await mounted()
	p=shell.arena.management.inventory_panel
	state=c.state
	inv=c.services.inventory
	catalog()
	var artifact:=inv.spawn(state,"boss_core","warehouse")
	var held:=inv.spawn(state,"knife_advanced","warehouse")
	var slot_id:String=held.id
	var origin:=[artifact.id,slot_id]
	assert(inv.relocate(state,artifact.id,Vector2i(10,0),false))
	await open()
	assert(p.grid_hscroll[1].visible)
	p.grid_hscroll[1].value=384
	await frames()
	var grab:=Vector2(9,13)
	await drag_between(item(artifact.id,grab),tile(5,3,grab))
	assert(state.items[artifact.id].container_id=="bag" and state.items[artifact.id].cell==[5,3])
	p.grid_hscroll[1].value=0
	await frames()
	await drag_between(item(slot_id),tile(4,1,Vector2(32,64)))
	assert(state.items[slot_id].container_id=="bag" and state.items[slot_id].cell==[4,1])
	var before:=WorldState.encode(state)
	await drag_between(item(slot_id),slot("armor"))
	assert(WorldState.encode(state)==before and not p.last_feedback.is_empty())
	await drag_between(item(slot_id),slot("weapon_3"))
	assert(state.player.equipment.weapon_3==slot_id)
	await drag_between(slot("weapon_3"),tile(4,1,Vector2(32,64)))
	assert(state.items[slot_id].container_id=="bag" and state.player.equipment.weapon_3=="")
	assert(state.items.has(origin[0]) and state.items.has(origin[1]))
	var med:Dictionary=inv.items_in(state,"bag").filter(func(i):return i.definition_id=="medical_needle")[0]
	for i in 6:
		await drag_between(item(med.id),center(p.binding_row.get_child(i)))
		assert(state.player.quick[i]==med.definition_id)
	assert(inv.consume(state,med.definition_id,inv.quick_count(state,0)))
	await frames()
	for i in 6:assert(inv.quick_count(state,i)==0 and p.presentation.quick_counts[i]==0)
	assert(p.selected=="" and is_equal_approx(p.weight_bar.value,inv.weight(state,"bag")))
	await snapshot("depleted")
	inv.spawn(state,med.definition_id,"bag",1)
	await frames()
	for i in 6:assert(inv.quick_count(state,i)==1 and p.presentation.quick_counts[i]==1)
	assert(is_equal_approx(p.weight_bar.value,inv.weight(state,"bag")))
	await snapshot("bound")
	await dismiss()
	print("RELAY_PACK_DRAG_PASS ",root.size)
	var product:Dictionary=inv.spawn(state,"scrap","warehouse",3)
	preload("res://scripts/ui/inventory/consumer_adapters.gd").production(p,["scrap"])
	await frames(9)
	assert(p.visible_items("warehouse").size()==1 and p.visible_items("warehouse")[0].id==product.id)
	var total:int=state.items.size()
	await drag_between(item(product.id),tile(3,3))
	assert(state.items[product.id].container_id=="bag" and state.items[product.id].quantity==3)
	assert(state.items.size()==total and p.visible_items(p.remote_location()).is_empty())
	await dismiss()
	print("RELAY_PACK_PRODUCTION_PASS")
	await sources()
	print("RELAY_PACK_PASS")
	shell.request_exit()
