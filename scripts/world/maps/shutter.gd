extends RefCounted
## 卷门只记在本次探索，钥匙门仍走永久解锁。提交失败时保留原碰撞体与物资。
const Drive=preload("res://scripts/base/turret_drive.gd")

static func near(arena)->bool:
	if not is_instance_valid(arena.geometry) or arena.geometry.shutter_rect.size==Vector2.ZERO:return false
	var exp:Dictionary=arena.state.expedition
	if not exp.get("active",false) or exp.map_id!=arena.geometry.content.id:return false
	if not exp.maps[exp.map_id].get("shutter","").is_empty():return false
	var rect:Rect2=arena.geometry.shutter_rect
	var p:Vector2=arena.projection.world_to_logical(arena.player.position)
	return absf(p.x-rect.get_center().x)<=100. and absf(p.y-rect.get_center().y)<=rect.size.y*.5

static func choose(state:Dictionary,inv:InventoryService,trip:int,choice:String)->Dictionary:
	var exp:Dictionary=state.expedition
	if not exp.get("active",false) or exp.id!=trip or exp.map_id!="armory" or state.player.vitals.hp<=0.:
		return {"ok":false,"reason":"away"}
	if not exp.maps.armory.get("shutter","").is_empty() or choice not in ["raised","removed"]:
		return {"ok":false,"reason":"spent"}
	if choice=="removed":
		if exp.get("drive_taken",false):return {"ok":false,"reason":"spent"}
		var item:=inv.spawn(state,"drive","bag")
		if item.is_empty():return {"ok":false,"reason":"space"}
		state.expedition.drive_taken=true
	state.expedition.maps.armory.shutter=choice
	return {"ok":true}

static func room_warning(state:Dictionary,inv:InventoryService)->String:
	var limit:float=state.containers.bag.maximum_weight
	if limit>=0. and inv.weight(state,"bag")+inv.definitions.drive.weight>limit:
		return "太重了，驱动匣需要 2 千克余量。"
	# InventoryService.place only mutates this detached probe. It checks both rotations.
	var probe:={"definition_id":"drive","quantity":1,"container_id":"pending","id":""}
	if not inv.place(state,probe,"bag"):return "背包里需要两个相邻的空格。"
	return ""

static func show_choices(shell,arena):
	if not near(arena):return
	var trip:int=arena.state.expedition.id
	shell.overlay_mode="stage"
	shell.clear("工坊卷门",396)
	var up:Button=shell.button("升门  ·  会响",confirm.bind(shell,arena,trip,"raised"))
	var salvage:Button=shell.button("拆走  ·  占两格",confirm.bind(shell,arena,trip,"removed"))
	up.icon=preload("res://scripts/relay/supplies.gd").icon("shutter")
	salvage.icon=preload("res://scripts/relay/supplies.gd").icon("drive")
	salvage.tooltip_text="驱动匣 2 kg · "+Drive.usage(arena.state.base,arena.state.expedition.period=="night")
	up.tooltip_text="打开试射廊。卷扬机会惊动附近的感染者。"
	var leave:Button=shell.button("离开  Esc",shell.cancel_overlay)
	shell.message_line()
	if shell.has_method("fit_winch"):
		shell.fit_winch(up,salvage,leave,room_warning(arena.state,arena.inventory))

static func confirm(shell,arena,trip:int,choice:String):
	if not is_instance_valid(arena) or arena!=shell.arena or shell.mounting or shell.mount_queued:return
	if not shell.panel.visible or shell.overlay_mode!="stage" or not near(arena):
		if shell.panel.visible and shell.overlay_mode=="stage":shell.status.text="靠近卷门才能操作。"
		return
	var answer:Dictionary=shell.coordinator.commit_story(func(trial):
		return choose(trial,arena.inventory,trip,choice))
	if not answer.ok:
		shell.status.text="需要相邻两格和 2 千克余量。" if answer.get("reason")=="space" else "操作未完成，卷门保持原状。"
		return
	shell.cancel_overlay()
	var location:Vector2=arena.projection.logical_to_world(arena.geometry.shutter_rect.get_center())
	if choice=="raised":
		arena.geometry.open_shutter()
		arena.emit_sfx("shutter_raise",location,true,"winch")
		arena.emit_sound(location,1.)
	else:
		arena.emit_sfx("shutter_unplug",location,true,"winch")
		if arena.player.handling!=null:
			arena.player.handling.hint("驱动匣已装包。"+Drive.usage(arena.state.base,arena.state.expedition.period=="night"),false,2.2)
