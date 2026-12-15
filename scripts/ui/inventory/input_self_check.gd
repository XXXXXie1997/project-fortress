extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var s := WorldState.fresh()
	var inv := InventoryService.new(JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json")).items)
	inv.setup(s)
	var pack := inv.spawn(s,"backpack_small","warehouse")
	inv.equip(s,pack.id,"backpack")
	var needle := inv.spawn(s,"medical_needle","bag",20)
	var panel := InventoryPanel.new()
	panel.bind_state(s,inv)
	root.add_child(panel)
	panel.open_panel()
	await process_frame
	await process_frame
	var pos := panel.grid.get_global_transform_with_canvas()*(panel.item_rect(s.items[needle.id],"bag",false).position+Vector2(15,23))
	var click := InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.position=pos
	click.pressed=true
	Input.parse_input_event(click)
	await process_frame
	assert(not panel.selected.is_empty())
	click=click.duplicate()
	click.pressed=false
	Input.parse_input_event(click)
	await process_frame
	s.player.quick[0]="medical_needle"
	assert(inv.quick_count(s,0)==20)
	# Rotation is now a secondary click during a drag. Releasing outside cancels.
	var before:=WorldState.encode(s)
	click.pressed=true
	root.push_input(click,true)
	await process_frame
	var drag:=InputEventMouseMotion.new()
	drag.button_mask=MOUSE_BUTTON_MASK_LEFT
	drag.position=pos+Vector2(20,0)
	root.push_input(drag,true)
	for down in [true,false]:
		var rotate:=InputEventMouseButton.new()
		rotate.button_index=MOUSE_BUTTON_RIGHT
		rotate.pressed=down
		rotate.position=drag.position
		root.push_input(rotate,true)
		await process_frame
	assert(panel.rotated and panel.gesture.dragging)
	var cancel:=InputEventMouseButton.new()
	cancel.button_index=MOUSE_BUTTON_LEFT
	cancel.position=Vector2(3,5)
	root.push_input(cancel,true)
	await process_frame
	assert(panel.gesture.is_empty() and WorldState.encode(s)==before)
	click=click.duplicate()
	click.pressed=true
	click.double_click=true
	Input.parse_input_event(click)
	await process_frame
	click=click.duplicate()
	click.pressed=false
	Input.parse_input_event(click)
	await process_frame
	assert(inv.count(s,"medical_needle","warehouse")==5)
	panel.close_panel()
	panel.queue_free()
	await process_frame
	print("INVENTORY_UI_INPUT_PASS")
	quit()



