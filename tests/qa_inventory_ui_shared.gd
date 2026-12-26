extends "res://tests/ui_input_helpers.gd"

var failures := []
var chosen := []
var s := WorldState.fresh()
var inv := InventoryService.new(JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json")).items)
var p := InventoryPanel.new()
var ids := []

func _initialize():
	call_deferred("run")

func ck(ok:bool, label:String):
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures.append(label)

func settle():
	for i in range(8): await process_frame

func center(control:Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size * 0.5)

func item_point(id:String, right:=false) -> Vector2:
	var item:Dictionary = s.items[id]
	return p.grid.get_global_transform_with_canvas() * (p.item_rect(item,item.container_id,right).position + Vector2(16,16))

func tile(cell:Vector2i, grab:=Vector2(16,16), right:=false) -> Vector2:
	var origin := p.grid_origin(right) - p.grid_offset(right)
	return p.grid.get_global_transform_with_canvas() * (origin + Vector2(cell)*p.cell_size(right) + grab + Vector2(4,4))

func snapshot(label:String):
	var folder := OS.get_environment("CHECKROOT")
	if folder.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	ck(root.get_texture().get_image().save_png(folder.path_join(label+".png"))==OK,"capture "+label)

func select_sources():
	var original := WorldState.encode(s)
	for n in range(3):
		var source:String = ["equipment","bag","warehouse"][n]
		p.open_selector(func(i):return i.definition_id=="rifle_basic",chosen.append,true)
		await settle()
		await click_at(center(p.tabs_by_source[source]))
		await settle()
		var clicks := chosen.size()
		await click_at(item_point(ids[n]))
		await settle()
		ck(p.source==source and p.selected==ids[n],"selector exact source instance "+source)
		var confirm = find_button(p,"确认选中物品")
		if confirm!=null and not confirm.disabled: await click_at(center(confirm))
		await settle()
		ck(chosen.size()==clicks+1 and chosen[-1]==ids[n] and not p.visible,"callback stable ID "+source)
	ck(chosen==ids and WorldState.encode(s)==original,"same-name selection leaves inventory intact")

	p.open_selector(func(_i):return true,chosen.append,true)
	await settle()
	await click_at(center(p.tabs_by_source.bag))
	await settle()
	var before := WorldState.encode(s)
	await click_at(item_point(ids[1]),true)
	ck(p.selected==ids[1] and WorldState.encode(s)==before and p.last_feedback.is_empty(),"selector double click cannot transfer")
	var start_cell:Array=s.items[ids[1]].cell.duplicate()
	await drag_between(item_point(ids[1]),tile(Vector2i.ZERO))
	print("SELECTOR drag ",start_cell," -> ",s.items[ids[1]].cell)
	ck(start_cell!=[0,0] and p.selected==ids[1] and WorldState.encode(s)==before,"selector drag cannot rearrange the bag")
	var count := chosen.size()
	p.close_panel()
	p.confirm_selection()
	ck(chosen.size()==count and WorldState.encode(s)==before,"cancel clears callback and preserves arrangement")
	p.open_selector(func(_i):return false,chosen.append,true)
	p.selected=ids[1]
	p.confirm_selection()
	ck(chosen.size()==count,"filter blocks confirmation")
	p.close_panel()

	p.open_selector(func(_i):return true,chosen.append,true)
	await settle()
	await click_at(center(p.tabs_by_source.warehouse))
	await settle()
	await click_at(item_point(ids[2]))
	ck(p.source=="warehouse" and p.selected==ids[2],"warehouse was selected before departure")
	p.at_base=false
	p.refresh()
	ck(not p.tabs_by_source.warehouse.visible and p.source=="bag" and p.selected.is_empty(),"field clears warehouse selection")
	p.selected=ids[2] # Simulate a stale ID reinjected by an old caller.
	p.confirm_selection()
	ck(chosen.size()==count and not p.accessible_item(ids[2]),"field rejects stale warehouse callback")
	p.close_panel()

func equipment():
	p.at_base=true
	p.open_panel()
	await settle()
	var id:String=ids[1]
	var slot:Button=p.slot_buttons.weapon_2
	await drag_between(item_point(id),center(slot))
	ck(s.player.equipment.weapon_2==id and s.items[id].container_id=="equipment","bag to equipment slot")
	await drag_between(center(slot),tile(Vector2i.ZERO,Vector2(inv.dimensions(s.items[id]))*p.cell_size(false)*0.5))
	ck(s.items[id].container_id=="bag" and s.items[id].cell==[0,0] and s.player.equipment.weapon_2=="","equipment slot to exact bag cell")
	p.close_panel()

func external():
	var gate := {"allowed":true}
	p.bind_external_container("warehouse",func():return gate.allowed)
	p.open_panel()
	await settle()
	var before := WorldState.encode(s)
	var start := item_point(ids[2],true)
	var finish := tile(Vector2i(3,0))
	var down := InputEventMouseButton.new()
	down.button_index=MOUSE_BUTTON_LEFT
	down.pressed=true
	down.position=start
	root.push_input(down,true)
	await process_frame
	for step in range(1,13):
		var move := InputEventMouseMotion.new()
		move.button_mask=MOUSE_BUTTON_MASK_LEFT
		move.position=start.lerp(finish,step/12.0)
		root.push_input(move,true)
		await process_frame
	ck(p.gesture.get("id")==ids[2] and p.gesture.get("dragging",false),"permission was live when drag started")
	gate.allowed=false
	var up := down.duplicate()
	up.pressed=false
	up.position=finish
	root.push_input(up,true)
	await process_frame
	ck(p.gesture.is_empty() and WorldState.encode(s)==before,"revoked external permission denies GUI transfer")
	p.close_panel()
	p.open_panel()
	await settle()
	await drag_between(start,finish)
	ck(s.items[ids[2]].container_id=="bag" and s.items[ids[2]].cell==[3,0],"close external context restores legitimate transfer")
	ck(inv.move(s,ids[2],"warehouse").ok,"return exact item to production fixture")
	p.bind_external_container("warehouse",func():return true,func(i):return i.definition_id=="medical_needle")
	before=WorldState.encode(s)
	ck(not p.transfer_item(ids[2],"bag") and WorldState.encode(s)==before,"external filter blocks stale item atomically")
	var product := inv.spawn(s,"medical_needle","warehouse",5)
	p.refresh()
	await settle()
	var total:int = s.items.size()
	await drag_between(item_point(product.id,true),tile(Vector2i(4,1)))
	var landed:Dictionary=s.items.get(product.id,{})
	ck(landed.get("container_id")=="bag" and landed.cell==[4,1] and landed.quantity==5 and s.items.size()==total,"production actual item drag no duplicate")
	p.close_panel()

func overflow(pack_id:String):
	p.at_base=true
	p.open_panel()
	for n in range(5): ck(not inv.spawn(s,"rifle_basic","bag").is_empty(),"fit overflow fixture "+str(n))
	p.refresh()
	await settle()
	var before := WorldState.encode(s)
	var preview := inv.unequip(s.duplicate(true),"backpack",false,true)
	var spill:Array=preview.get("overflow",[])
	ck(preview.get("confirmation_required",false) and not spill.is_empty(),"fixture requires overflow confirmation")
	var all_ids:Array = s.items.keys()
	var target := tile(Vector2i(3,3),Vector2(inv.dimensions(s.items[pack_id]))*p.cell_size(true)*0.5,true)
	for confirm in [false,true]:
		await drag_between(center(p.slot_buttons.backpack),target)
		await settle()
		ck(p.dialog.visible and p.pending.is_valid() and WorldState.encode(s)==before,"overflow preview no mutation before "+("confirm" if confirm else "cancel"))
		if not p.dialog.visible: continue
		if not confirm: await snapshot("overflow")
		var button := p.dialog.get_ok_button() if confirm else p.dialog.get_cancel_button()
		await click_at(Vector2(p.dialog.position)+center(button))
		await settle()
		ck(not p.dialog.visible and not p.pending.is_valid(),"dialog consumed pointer decision")
		if not confirm: ck(WorldState.encode(s)==before,"overflow cancel atomic")
	ck(s.player.equipment.backpack=="" and s.items[pack_id].container_id=="warehouse" and s.items[pack_id].cell==[3,3],"overflow confirm unequips to exact landing cell")
	ck(s.containers.bag.width==3 and s.containers.bag.height==2 and s.items.size()==all_ids.size() and s.items.has_all(all_ids) and spill.all(func(id):return s.items[id].container_id=="warehouse"),"overflow preserves every original ID")
	await snapshot("after")

func run():
	if DisplayServer.get_name()=="headless": root.size=Vector2i(640,360)
	root.gui_embed_subwindows=true
	inv.setup(s)
	var pack := inv.spawn(s,"backpack_small","warehouse")
	ck(inv.equip(s,pack.id,"backpack").ok,"equip fixture pack")
	for loc in ["bag","bag","warehouse"]: ids.append(inv.spawn(s,"rifle_basic",loc).id)
	ck(inv.equip(s,ids[0],"weapon_1").ok,"equip fixture weapon")
	p.bind_state(s,inv)
	root.add_child(p)
	print("VIEWPORT ",root.size)
	await select_sources()
	await equipment()
	await external()
	await overflow(pack.id)
	print("QA_FAILURES ",failures)
	quit(1 if failures.size() else 0)
