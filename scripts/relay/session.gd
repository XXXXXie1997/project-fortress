extends "res://scripts/game/session/session_shell.gd"
const Screen = preload("res://scripts/relay/screen.gd")
var curtain := Screen.new()
var slot_buttons: Array[Button] = []
var slot_details: Label
var resume_button: Button
var new_button: Button
var retry_button: Button
var slot_info: Array[Dictionary] = []
var pause_origin := false
var winch_active := false
var marked_drop:=""
var field_alert := preload("res://scripts/relay/field_alert.gd").new()
var phase_note: Label
var note_time := 0.0
var writing := false
var showing_contact := false

const BaseArena = preload("res://scripts/base/actors/base_arena.gd")
const Score = preload("res://scripts/relay/score.gd")

# The first title refresh already reads all three slots, including fallback copies.
func _create_coordinator() -> Coordinator:
	return Coordinator.new("user://relay/saves")

func _ready() -> void:
	custom_hud = true
	set_meta("inventory_view",preload("res://scripts/relay/pack.gd"))
	add_child(preload("res://scripts/ui/pixel_layout.gd").new())
	super._ready()
	world_host.child_entered_tree.connect(func(world:Node):
		if world is BaseArena:
			world.draw_environment = false
		elif "logical_catalog" in world:
			world.set_meta("navigation_view",preload("res://scripts/relay/chart.gd"))
			world.set_meta("expedition_view",preload("res://scripts/relay/field_view.gd")))
	var original: Node = audio_manager
	audio_manager = Score.new()
	audio_manager.levels = original.levels.duplicate()
	remove_child(original)
	original.queue_free()
	add_child(audio_manager)
	audio_manager.play_context("menu")
	Screen.style_button(save_notice.get_child(1), false, true)
	save_notice.add_theme_constant_override("separation",0)
	save_notice_text.add_theme_stylebox_override("normal",Screen.flat(Screen.INK,Screen.AMBER,18))
	save_notice_text.add_theme_font_override("font",Screen.headline())
	save_notice_text.add_theme_font_size_override("font_size",17)
	save_notice_text.add_theme_color_override("font_color",Screen.AMBER)
	save_notice_text.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	save_notice_text.custom_minimum_size=Vector2(348,44)
	phase_note = Screen.line(overlay,"",Screen.PAPER,19)
	phase_note.add_theme_stylebox_override("normal", Screen.flat(Screen.INK,Screen.AMBER,16))
	phase_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	phase_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	phase_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	phase_note.hide()
	overlay.add_child(field_alert)

func mount_current() -> void:
	note_time = 0.
	curtain.loss_frame = null
	if coordinator.state.get("cycle",{}).get("failed",false) and is_instance_valid(arena) and arena.is_inside_tree() and arena.has_node("Compound") and DisplayServer.get_name() != "headless":
		var image: Image = arena.get_node("Compound").view.get_texture().get_image()
		if image != null and not image.is_empty(): curtain.loss_frame = ImageTexture.create_from_image(image)
	await super.mount_current()
	if exiting or mount_queued or mounting or not is_instance_valid(arena): return
	# Failure replaces the arena with an overlay. Deferred deletion leaves the old
	# reference valid until the end of this frame, but it must never own another view.
	if not arena.is_inside_tree() or arena.is_queued_for_deletion(): return
	if not arena.session_context.ready or not is_instance_valid(arena.player): return
	var actor = arena.player
	var route:=marked_drop
	marked_drop=""
	if coordinator.state.session.location=="exploration" and not route.is_empty():
		var trip:Dictionary=coordinator.state.expedition
		if trip.get("active",false) and is_instance_valid(arena.hud.navigator):
			arena.hud.navigator.home_path.toggle_drop(arena.catalog[trip.map_id],coordinator.state,route)
	if actor.handling != null: return
	actor.progression_panel.presentation = preload("res://scripts/relay/progress.gd").new(actor.progression_panel)
	var layer := CanvasLayer.new()
	layer.layer = 2
	actor.add_child(layer)
	var view := preload("res://scripts/relay/handling.gd").new()
	view.actor = actor
	view.session = self
	actor.handling = view
	layer.add_child(view)
	if coordinator.state.session.location == "base":
		var yard := preload("res://scripts/relay/yard_view.gd").new()
		yard.name = "Compound"
		yard.arena = arena
		arena.add_child(yard)
		var arrival := preload("res://scripts/game/session/road_story.gd").update_arrival(coordinator.state)
		if arrival.is_empty() and coordinator.state.day==1 and coordinator.state.phase=="morning" and coordinator.state.world.has("handover"):
			arrival = "按 J 看交接条，按 F3 查看遗物与地面箱。"
		if arrival.is_empty():arrival=city_opening(coordinator.state)
		if arrival.is_empty() and coordinator.state.phase in ["morning","dusk"]:
			var trip:Dictionary=coordinator.state.expedition
			var expected:="dusk" if trip.get("period","")=="day" else "morning"
			if expected==coordinator.state.phase and trip.has("new_recipes"):
				var names:=PackedStringArray()
				for code:String in trip.new_recipes:names.append(coordinator.services.inventory.definitions[code].name)
				arrival="工作站已学会制作"+"、".join(names)
		if not arrival.is_empty():
			phase_note.text = arrival
			note_time = 6.

# 只在怪潮升到二级的当天清晨提示，已有来访消息优先。
static func city_opening(state:Dictionary)->String:
	if state.phase!="morning" or state.threat.stage!=2 or state.threat.entered_day!=state.day:return ""
	if "city" not in state.world.exploration.unlocked or not state.quests.completed.has("main_1"):return ""
	if state.quests.completed.has("main_2"):return ""
	if state.quests.active.has("main_2"):return "废弃城区已开放　按 F1 出发，先去公寓找钥匙。"
	if not state.base.buildings.values().any(func(b):return b.type=="quest" and b.durability>0):
		return "废弃城区已开放　按 B 修好任务终端再接主线。"
	return "废弃城区已开放　到任务终端接下一条主线。"

func add_illustration(texture: Texture2D, extent: Vector2) -> void:
	if texture == preload("res://assets/runtime/ui/field_kit/radio.png") and overlay_mode == "stage":
		showing_contact = true
		panel.custom_minimum_size.x = 760
		var art := TextureRect.new()
		art.texture = preload("res://assets/runtime/relay/contact.png")
		art.custom_minimum_size = art.texture.get_size() * 2
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rows.add_child(art)
		rows.move_child(art,0)
		var heading: Label = rows.get_child(1)
		var header := HBoxContainer.new()
		rows.add_child(header)
		heading.reparent(header,false)
		heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var day := Screen.line(header,"第 %d 天    /    主线完成" % coordinator.state.day,Screen.AMBER,17)
		day.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		return
	if is_instance_valid(arena) and arena.has_node("Compound") and extent==Vector2(72,72):
		arena.management.facility_layout.art(rows,"hero" if overlay_mode=="player" else "visitor",false,128)
		return
	if extent==Vector2(72,72) and is_instance_valid(arena) and is_instance_valid(arena.get("geometry")) and arena.geometry.presentation!=null:
		var layout=preload("res://scripts/relay/blueprints.gd").new()
		layout.stage=arena.geometry.scenery.stage
		layout.art(rows,"hero" if overlay_mode=="player" else "visitor",false,128)
		return
	super.add_illustration(texture,extent)

func update_audio_context() -> void:
	if curtain.title_scene and panel.visible: return
	if coordinator.state.session.location == "base" and coordinator.state.phase == "night" and is_instance_valid(arena) and arena is BaseArena and arena.is_inside_tree() and arena.running:
		audio_manager.set_charge(bool(coordinator.state.player.combat.charging),get_tree().paused)
		audio_manager.sfx.set_listener(arena.player.global_position)
		audio_manager.play_context("battle")
		return
	super.update_audio_context()

func _process(delta: float) -> void:
	super._process(delta)
	curtain.scale = panel.scale
	note_time = maxf(0.,note_time - delta)
	phase_note.visible = note_time > 0. and not interface_open() and not save_notice.visible
	if phase_note.visible:
		phase_note.scale = panel.scale
		phase_note.size = Vector2(510,44)
		var warned:bool = is_instance_valid(arena) and arena is BaseArena and arena.hud.loss_warning.visible
		phase_note.position = Vector2(385,136 if warned else 92) * panel.scale.x
	var anchor := Vector2(82,285) if overlay_mode == "start" else ((curtain.size-panel.size)*0.5).round()
	if winch_active:
		anchor.x+=79.
		anchor.y=curtain.size.y-panel.size.y-25.
	panel.position = anchor * panel.scale.x
	field_alert.sync(self,delta)

func _overlay_visibility() -> void:
	if is_instance_valid(arena) and is_instance_valid(arena.player) and arena.player.handling != null:
		arena.player.handling.capture_pointer()
		arena.player.handling.visible=not panel.visible
		if panel.visible:
			if arena is BaseArena:arena.hud.loss_warning.hide()
			elif arena.hud.get("map_view")!=null:arena.hud.map_view.hide()
	curtain.visible = panel.visible
	super._overlay_visibility()

func _input(event: InputEvent):
	if exiting:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if is_instance_valid(arena) and is_instance_valid(arena.player):
			if panel.visible or (phases.visible and phases.get_global_rect().has_point(event.position)) or (save_notice.visible and save_notice.get_global_rect().has_point(event.position)):
				arena.player.progression_pointer_guard = true
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_P:
		if is_instance_valid(arena) and not mounting and not mount_queued and not interface_open():
			show_profile()
			get_viewport().set_input_as_handled()
			return
	super._input(event)

func show_candidate(id: String) -> void:
	super.show_candidate(id)
	if arena is BaseArena or not coordinator.state.expedition.get("active",false): return
	_add_field_choices(arena.nearby_boxes(), arena.nearby_point("extraction"))

func offer_extraction() -> bool:
	var gate: Dictionary = arena.nearby_point("extraction")
	var boxes:Array = arena.nearby_boxes()
	if boxes.is_empty() or (gate.is_empty() and boxes.size()==1) or not near_candidate().is_empty(): return false
	overlay_mode = "stage"
	clear("选择搜刮目标" if gate.is_empty() else "撤离点", 440)
	message_line()
	_add_field_choices(boxes, gate)
	button("取消  Esc", cancel_overlay)
	status.text = "选一个打开，其他物品留在原地。" if gate.is_empty() else "撤离只带走身上的物品。"
	return true

func _add_field_choices(boxes: Array, gate: Dictionary) -> void:
	var list:VBoxContainer
	if boxes.size()>3:
		var scroll:=ScrollContainer.new()
		scroll.custom_minimum_size.y=174
		scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		rows.add_child(scroll)
		rows.move_child(scroll,status.get_index())
		list=VBoxContainer.new()
		list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		scroll.add_child(list)
	for i in boxes.size():
		var label: String = arena.geometry.scenery.indicators.box_prompt(boxes[i])
		if boxes.size()>1:label+="   #%d"%(i+1)
		var search := button(label, _search_nearby.bind(arena, arena.loaded_map, boxes[i]))
		search.icon = preload("res://scripts/relay/insignia.gd").icon("storage")
		if list:search.reparent(list,false)
		else:rows.move_child(search, status.get_index())
	if not gate.is_empty():
		var leave := button("撤离回基地", _leave_nearby.bind(arena, arena.loaded_map, gate.id), true)
		leave.icon = preload("res://scripts/relay/insignia.gd").icon("map")
		rows.move_child(leave, status.get_index())

func _leave_nearby(field: Node2D, region: String, gate_id: String) -> void:
	if not panel.visible or overlay_mode != "stage" or mounting or mount_queued: return
	if not is_instance_valid(field) or field != arena or not arena.ready_world: return
	if arena.loaded_map != region or arena.nearby_point("extraction").get("id") != gate_id:
		status.text = "离得太远了，靠近撤离点再试。"
		return
	cancel_overlay()
	arena.finish(false, gate_id)

func _search_nearby(field: Node2D, region:String, box_id: String) -> void:
	if not panel.visible or overlay_mode != "stage" or mounting or mount_queued: return
	if not is_instance_valid(field) or field != arena: return
	if arena.loaded_map!=region or box_id not in arena.nearby_boxes():
		status.text = "离得太远了，靠近再试。"
		return
	cancel_overlay()
	arena.interact(box_id)

func show_profile():
	overlay_mode = "player"
	clear("玩家信息", 940)
	var heading:Label = rows.get_child(0)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	rows.add_child(bar)
	preload("res://scripts/relay/works.gd").badge(bar, preload("res://scripts/relay/insignia.gd").icon("profile"), 40)
	heading.reparent(bar, false)
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Screen.line(bar, "世界仍在运行    /    P  玩家信息", Screen.ICE, 16).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	button("关闭  Esc", cancel_overlay).reparent(bar, false)
	var profile := preload("res://scripts/relay/profile.gd").new()
	rows.add_child(profile)
	profile.setup(self)
	Screen.line(rows, "关闭后按  Tab  查看背包与装备      /      T  分配天赋点", Screen.PAPER, 16)

func refresh_phase_controls() -> void:
	super.refresh_phase_controls()
	if coordinator.state.phase=="morning" and not preload("res://scripts/base/morning_report.gd").current(coordinator.state).is_empty():
		phase_button("昨夜战报",show_report)
	phases.custom_minimum_size.x = 0
	phases.reset_size()

func show_base_containers() -> void:
	super.show_base_containers()
	var relics:={}
	for child in rows.get_children():
		if child is Button:
			var id:String=child.get_meta("container_id","")
			var art:="return" if id.is_empty() else ("relics" if id.begins_with("relics_") else "loot")
			if not id.is_empty():
				var count:int=coordinator.services.inventory.items_in(coordinator.state,id).size()
				var title:="前代幸存者遗物　·　第 %s 任"%id.trim_prefix("relics_") if art=="relics" else "基地地面箱"
				child.text="%s　/　%d 组"%[title,count]
				if art=="relics":relics[int(id.trim_prefix("relics_"))]=child
			preload("res://scripts/relay/works.gd").decorate(child,art)
	# Match the most recent box first in the handover.
	var generations:=relics.keys()
	generations.sort()
	for generation in generations:rows.move_child(relics[generation],1)
	limit_list()

func show_report() -> void:
	if coordinator.state.phase!="morning" or coordinator.state.session.location!="base": return
	var details := preload("res://scripts/base/morning_report.gd").current(coordinator.state)
	if details.is_empty(): return
	overlay_mode="stage"
	clear("清晨　/　第 %d 夜战报" % details.day,784)
	preload("res://scripts/relay/morning_view.gd").show_report(self,details)

func show_night_loot() -> void:
	overlay_mode = "stage"
	clear("守夜    /    战利品",820)
	var rewards := preload("res://scripts/relay/night_loot.gd").new()
	rows.add_child(rewards)
	rewards.setup(self)
	message_line()

func show_failure() -> void:
	overlay_mode = "failure"
	get_tree().paused = true
	clear("基地失守    /    选择下一步",994)
	var choices := preload("res://scripts/relay/recovery.gd").new()
	rows.add_child(choices)
	message_line()
	choices.setup(self)

func cancel_overlay() -> void:
	if writing or exiting: return
	marked_drop=""
	match overlay_mode:
		"confirm": show_start()
		"exit": show_pause()
		"failure": rows.get_child(1).reset()
		"settings": return_from_settings()
		_: super.cancel_overlay()

func _save_error(result: Dictionary) -> void:
	# A rejected replacement is removed from the write queue. Retrying the
	# current run would only save the failed world, not the selected replacement.
	if overlay_mode=="failure":
		if coordinator.saver.pending.is_empty() and coordinator.saver.worker==null: return
		super._save_error(result)
		if is_instance_valid(status): status.text="没能保存。当前进度还在，可以再试一次。"
		return
	super._save_error(result)

func report(result: Dictionary) -> void:
	if not panel.visible and not mount_queued and not mounting and not coordinator.state.is_empty():
		var base: Dictionary = coordinator.state.base
		note_time = 2.6
		if result.get("ok",false):
			phase_note.text = "第 %d 天 · 已进入黄昏" % coordinator.state.day if coordinator.state.phase == "dusk" and phase_signature.contains("morning") else "护盾能量  %.0f / %.0f" % [base.shield.energy, base.shield.capacity]
		elif base.shield.energy >= base.shield.capacity:
			phase_note.text = "护盾已充满"
		elif base.energy_store.energy <= 0:
			phase_note.text = "基地储能已耗尽，无法补充护盾"
		else:
			phase_note.text = "现在还不能这么做"
		return
	if not is_instance_valid(status): return
	if result.get("ok",false):
		status.text = "进度已保存" if overlay_mode == "pause" else "操作完成"
		if overlay_mode == "pause": save_notice.hide()
		return
	var reason := str(result.get("reason",result.get("error","")))
	var messages := {
		"save":"没能保存，选择还没生效。请重新确认。",
		"busy":"进度正在写入，请稍后重试。",
		"busy_or_no_world":"当前进度尚未准备好。",
		"wave_plan":"守夜队列加载失败，请重试。",
		"no_world":"当前没有可保存的进度。",
		"invalid_target":"存档栏位无效，请重新选择。"
	}
	if reason.begins_with("load_failed"):
		refresh_slots()
		status.text = "读取存档失败。请重试或选择其他栏位。"
	elif save_notice.visible:
		status.text = "写入失败。请检查存档目录与可用空间，再重试保存。"
	else:
		status.text = messages.get(reason,"未满足操作条件。" if reason.is_empty() else "操作未完成 · " + reason)

func slot_version(slot: String) -> Array:
	var path: String = coordinator.saver.root.path_join(slot).path_join("latest.json")
	return [slot, FileAccess.get_sha256(path) if FileAccess.file_exists(path) else null,
		FileAccess.get_sha256(path+".bak") if FileAccess.file_exists(path+".bak") else null]

func commit_selection(new_game: bool, version: Array) -> void:
	if mount_queued or mounting or exiting or writing: return
	var saver: SaveService = coordinator.saver
	var info := Screen.slot_info(saver, selected_slot, coordinator.services.exploration.maps)
	if version != slot_version(selected_slot) or (not info.ok and not (info.empty and new_game)):
		show_start()
		status.text = "存档已变化，请重新选择。"
		return
	if info.get("recovered",false) and version[1] != null:
		# A corrupt primary would block the next atomic write. Preserve it only
		# after explicit consent and fresh validation of the fallback snapshot.
		var path := saver.root.path_join(selected_slot).path_join("latest.json")
		var target := path + ".damaged-" + str(Time.get_ticks_usec())
		if (saver.worker != null or saver.pending.has(selected_slot + "/latest")
				or str(version[1]).is_empty() or FileAccess.file_exists(target)
				or DirAccess.rename_absolute(path,target) != OK):
			status.text = "无法保留损坏文件。请检查目录权限并重试。"
			return
	report(load_selected(new_game))

func continue_selected() -> void:
	var previous := slot_info[int(selected_slot.trim_prefix("slot_")) - 1]
	commit_selection(false, previous.version)

func show_loading_error_menu() -> void:
	# A failed mount never owned a playable world. Do not capture its partial state.
	coordinator.capture_runtime = Callable()
	coordinator.state = {}
	if is_instance_valid(arena):
		world_host.remove_child(arena)
		arena.queue_free()
		arena = null
	show_start()

func fit_winch(up:Button,salvage:Button,leave:Button,room:String):
	winch_active=true
	# Keep the curtain as an input shield, without hiding the live encounter.
	curtain.self_modulate.a=0.
	preload("res://scripts/relay/winch_controls.gd").new().fit(self,up,salvage,leave,room)

func clear(title: String, width := 540) -> void:
	winch_active=false
	curtain.self_modulate.a=1.
	showing_contact = false
	panel.theme = preload("res://scripts/ui/keeper_theme.gd").get_theme()
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	curtain.show_logo = overlay_mode == "start"
	var menu_help := overlay_mode == "settings" or (overlay_mode == "tutorial" and tutorial_return == "settings")
	curtain.title_scene = curtain.show_logo or overlay_mode == "confirm" or (menu_help and not pause_origin)
	curtain.refresh()
	panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new() if curtain.show_logo else Screen.frame())
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	rows.add_theme_constant_override("separation",10)
	panel.custom_minimum_size = Vector2(width,0)
	panel.size = panel.custom_minimum_size
	preload("res://scripts/ui/panel_transition.gd").reveal(panel)
	if is_instance_valid(arena) and is_instance_valid(arena.player): arena.player.progression_ui_blocked = true
	if not title.is_empty():
		var heading := Screen.line(rows,title,Screen.PAPER,26)
		heading.add_theme_font_override("font",Screen.headline())
		heading.custom_minimum_size.y = 52
		heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func button(label: String, action: Callable, primary := false) -> Button:
	var control := Button.new()
	control.text = label
	if showing_contact:
		# The session owns completion and dismissal. Restyle its existing message.
		var notice: Label = rows.get_child(-1)
		notice.text = "通信恢复。三封来信已存入 J 站务簿，随时可以回信或继续探索。"
		notice.add_theme_color_override("font_color",Screen.PAPER)
		notice.add_theme_font_size_override("font_size",19)
		notice.custom_minimum_size.y = 48
	Screen.style_button(control,primary or showing_contact)
	control.pressed.connect(menu_click)
	control.pressed.connect(action)
	rows.add_child(control)
	if showing_contact: control.grab_focus()
	return control

func menu_click() -> void:
	if is_instance_valid(audio_manager) and not exiting:
		audio_manager.click()

func message_line() -> void:
	status = Screen.line(rows,"",Screen.AMBER,17)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.y = 24
	if showing_contact: status.hide()

func show_start() -> void:
	if not curtain.is_inside_tree():
		overlay.add_child(curtain)
		overlay.move_child(curtain,0)
	if audio_manager is Score:
		audio_manager.resume_audio()
		audio_manager.play_context("menu")
	overlay_mode = "start"
	get_tree().paused = true
	pause_origin = false
	clear("",352)
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation",8)
	rows.add_child(slots)
	slot_buttons.clear()
	var group := ButtonGroup.new()
	for n in 3:
		var pick := Button.new()
		pick.text = "存档  0%d" % (n+1)
		pick.toggle_mode = true
		pick.button_group = group
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Screen.style_button(pick,false,true)
		pick.add_theme_stylebox_override("pressed",Screen.flat(Screen.ICE,Screen.PAPER,6,SIDE_BOTTOM))
		pick.add_theme_stylebox_override("hover_pressed",Screen.flat(Screen.PAPER,Screen.ICE,6,SIDE_BOTTOM))
		pick.add_theme_color_override("font_hover_pressed_color",Screen.INK)
		pick.pressed.connect(menu_click)
		pick.pressed.connect(select_slot.bind(n))
		slots.add_child(pick)
		slot_buttons.append(pick)
	slot_details = Screen.line(rows,"",Screen.ICE)
	slot_details.custom_minimum_size.y = 44
	resume_button = button("继续游戏",continue_selected,true)
	resume_button.accessibility_name = "继续当前栏位"
	new_button = button("新游戏",confirm_new)
	new_button.accessibility_name = "开始新过程"
	retry_button = button("重新读取栏位", refresh_slots)
	button("设置与帮助",show_settings)
	button("退出游戏",request_exit)
	message_line()
	refresh_slots()
	call_deferred("check_profile",coordinator.saver)

func check_profile(previous:SaveService) -> void:
	if previous != coordinator.saver:refresh_slots()

func refresh_slots() -> void:
	if overlay_mode != "start":return
	slot_info.clear()
	for n in 3:
		var info := Screen.slot_info(coordinator.saver,"slot_%d" % (n+1),coordinator.services.exploration.maps)
		info.version = slot_version("slot_%d" % (n+1))
		slot_info.append(info)
		slot_buttons[n].tooltip_text = info.text
	select_slot(clampi(int(selected_slot.trim_prefix("slot_")) - 1, 0, 2))

func select_slot(index:int) -> void:
	selected_slot = "slot_%d" % (index+1)
	slot_buttons[index].set_pressed_no_signal(true)
	var info := slot_info[index]
	slot_details.text = info.text
	resume_button.text = "从备份继续" if info.get("recovered",false) else "继续游戏"
	retry_button.visible = not info.ok and not info.empty
	resume_button.visible = not info.empty
	resume_button.disabled = not info.ok
	new_button.disabled = not info.ok and not info.empty
	Screen.style_button(new_button,info.empty)
	status.text = "原文件损坏时将单独保留。" if info.get("recovered",false) else ""
	if retry_button.visible:
		retry_button.grab_focus()
	else:
		(new_button if info.empty else resume_button).grab_focus()

func confirm_new() -> void:
	overlay_mode = "confirm"
	var info := Screen.slot_info(coordinator.saver,selected_slot,coordinator.services.exploration.maps)
	clear("存档  0%s   /   新游戏" % selected_slot.trim_prefix("slot_"))
	if info.empty:
		Screen.line(rows,"第 1 天   /   清晨   /   避难所",Screen.ICE)
		Screen.line(rows,"白天搜集物资，夜里守住基地。\n去任务终端接收第一条线索。",Screen.PAPER)
	elif info.ok:
		Screen.line(rows,info.text,Screen.ICE)
		Screen.line(rows,"新游戏会覆盖此存档，无法撤销。",Screen.AMBER)
	else:
		Screen.line(rows,info.text,Screen.AMBER)
	if info.ok or info.empty:
		var confirm := button("开始生存" if info.empty else "覆盖存档并开始",commit_selection.bind(true,slot_version(selected_slot)),info.empty)
		confirm.accessibility_name = "确认新建"
		if info.empty:confirm.grab_focus()
	var cancel := button("取消",show_start)
	if not info.empty:cancel.grab_focus()
	message_line()

func save_session() -> void:
	if writing or exiting: return
	writing = true
	status.text = "正在保存…"
	for child in rows.get_children():
		if child is Button: child.disabled = true
	await get_tree().process_frame
	await get_tree().process_frame
	writing = false
	if exiting: return
	for child in rows.get_children():
		if child is Button: child.disabled = false
	report(coordinator.shutdown())

func request_exit() -> void:
	if exiting: return
	exiting = true
	var previous_mode := world_host.process_mode
	world_host.process_mode = Node.PROCESS_MODE_DISABLED
	var saved: Dictionary = coordinator.shutdown()
	if not saved.ok:
		exiting = false
		world_host.process_mode = previous_mode
		if coordinator.state.get("cycle",{}).get("failed",false): show_failure()
		else: show_pause()
		_save_error(saved)
		return

	# The mixer drains independently of simulation time, including during pause.
	audio_manager.shutdown_audio()
	world_host.queue_free()
	audio_manager.queue_free()
	get_tree().paused = true
	phases.hide()
	save_notice.hide()
	overlay_mode = "closing"
	clear("进度已保存" if not coordinator.state.is_empty() else "正在退出",448)
	var deadline := Time.get_ticks_msec() + 170
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	get_tree().quit()

func confirm_exit() -> void:
	overlay_mode = "exit"
	clear("保存并退出游戏", 480)
	Screen.line(rows,"进度将写入存档 0%s。" % coordinator.slot.trim_prefix("slot_"),Screen.ICE)
	button("确认保存并退出", request_exit)
	button("取消", show_pause).grab_focus()
	message_line()

func show_pause() -> void:
	overlay_mode = "pause"
	get_tree().paused = true
	clear("已暂停    /    第 %d 天" % coordinator.state.get("day",1),448)
	button("继续游戏", func(): preload("res://scripts/ui/panel_transition.gd").dismiss(panel); get_tree().paused = false,true)
	button("保存进度", save_session)
	button("设置与帮助", show_settings)
	button("保存并退出", confirm_exit)
	message_line()

func add_settings_controls() -> void:
	var options := VBoxContainer.new()
	rows.add_child(options)
	var sprint := CheckButton.new()
	sprint.text = "Shift 冲刺 · 按一下切换"
	sprint.button_pressed = bool(preferences.get_value("controls","sprint_toggle",false))
	options.add_child(sprint)
	sprint.toggled.connect(func(enabled):
		preferences.set_value("controls","sprint_toggle",enabled)
		if is_instance_valid(arena): arena.hud.sprint_toggle=enabled
		save_preferences())
	var feedback:=HBoxContainer.new()
	options.add_child(feedback)
	var effects:={"low_flash":"低闪烁","low_particles":"少粒子"}
	for option in effects:
		var toggle:=CheckButton.new()
		toggle.text=effects[option]
		toggle.button_pressed=preferences.get_value("video",option,false)
		feedback.add_child(toggle)
		toggle.toggled.connect(func(enabled):
			preferences.set_value("video",option,enabled)
			save_preferences())
	var channels := {"music":"背景音乐", "ambience":"环境声音", "effects":"动作音效"}
	for key in channels:
		var caption := Label.new()
		var channel: String = channels[key]
		caption.text = "%s    %d%%" % [channel, roundi(audio_manager.levels[key]*100)]
		options.add_child(caption)
		var slider := HSlider.new()
		slider.custom_minimum_size.y=32
		slider.max_value=1
		slider.step=0.05
		slider.value=audio_manager.levels[key]
		slider.accessibility_name=channel
		options.add_child(slider)
		slider.value_changed.connect(func(value):
			caption.text="%s    %d%%" % [channel,roundi(value*100)]
			audio_manager.levels[key]=value
			audio_manager.apply_levels()
			preferences.set_value("audio",key,value)
			save_preferences())

const PhaseArt := {"白天出发":"depart","留在基地至黄昏":"dusk","亲自守夜":"manual",
	"自动休息":"rest","夜间探索":"explore","遗物与地面箱":"relics",
	"补充基地护盾":"shield","领取守夜战利品":"loot","昨夜战报":"receipt"}

var phase_row:HBoxContainer

func check_manual(ordinary:Callable):
	var state:Dictionary=coordinator.state
	if not preload("res://scripts/base/night_receiver.gd").offer(state).is_empty() or not preload("res://scripts/base/turret_drive.gd").available(state).is_empty():
		confirm_night("manual")
	else:ordinary.call()

func phase_button(label: String, action: Callable) -> void:
	if phases.get_child_count()==0:
		phase_row=HBoxContainer.new()
		phase_row.add_theme_constant_override("separation",4)
		phases.add_child(phase_row)
		return
	if label=="亲自守夜":action=check_manual.bind(action)
	phase_actions.append(action)
	var pick:=Button.new()
	var key:="F%d"%phase_actions.size()
	pick.accessibility_name=label
	pick.tooltip_text=key+"    "+label
	Screen.style_button(pick,false,true)
	preload("res://scripts/relay/works.gd").decorate(pick,PhaseArt[label])
	pick.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	pick.custom_minimum_size=Vector2(56,62)
	for style in ["normal","hover","pressed","disabled"]:
		var box:=pick.get_theme_stylebox(style)
		box.content_margin_left=4
		box.content_margin_right=4
		box.content_margin_bottom=20
	pick.focus_mode=Control.FOCUS_NONE
	var keycap:=Screen.line(pick,key,Screen.ICE,16)
	keycap.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	keycap.position=Vector2(0,34)
	keycap.size=Vector2(56,24)
	keycap.mouse_filter=Control.MOUSE_FILTER_IGNORE
	pick.pressed.connect(action)
	phase_row.add_child(pick)

const Guide = preload("res://scripts/relay/objective_guide.gd")

func power_tip(state:Dictionary) -> String:
	return preload("res://scripts/relay/power_plan.gd").departure(state,coordinator.services)

func prepare_gear(location:String,weapon:String) -> void:
	if exiting or writing or mounting or mount_queued or not panel.visible or overlay_mode!="stage":return
	var state:Dictionary=coordinator.state
	if state.session.location!="base" or state.phase not in ["morning","dusk"] or state.base.get("combat",false):return
	if arena.management.presentation_open() or not state.containers.has(location):return
	if state.items.get(weapon,{}).get("container_id")!=location:return
	var page:int=rows.get_child(0).get_instance_id()
	var resume:=resume_gear.bind(page,state.day,state.phase,arena.player.slot)
	var inventory:InventoryPanel=arena.management.inventory_panel
	cancel_overlay()
	inventory.at_base=true
	if location=="ground" or location.begins_with("relics_"):
		inventory.bind_external_container(location,func():return coordinator.state.session.location=="base")
	inventory.selected=""
	inventory.open_panel()
	inventory.presentation.show_gear(weapon,arena.player.slot,resume)

func resume_gear(weapon:String,page:int,day:int,phase:String,original:int):
	if exiting or writing or mounting or mount_queued or get_tree().paused or interface_open():return
	if rows.get_child_count()==0 or rows.get_child(0).get_instance_id()!=page:return
	var state:Dictionary=coordinator.state
	if state.session.location!="base" or state.day!=day or state.phase!=phase or state.base.get("combat",false):return
	var actor=arena.player
	if actor.slot==original and actor.selected_charge_target.is_empty() and state.items.get(weapon,{}).get("durability",0)>0:
		for offset in [-1,1]:
			if state.player.equipment["weapon_%d"%(posmod(original-1+offset,3)+1)]==weapon:
				actor.cycle_weapon(offset)
				break
	show_departures(phase=="dusk")

func prepare_supplies(job:Dictionary,night:bool,page:int) -> void:
	if exiting or writing or mounting or mount_queued or not panel.visible or overlay_mode!="stage": return
	if rows.get_child_count()==0 or rows.get_child(0).get_instance_id()!=page: return
	var state:Dictionary=coordinator.state
	if state.session.location!="base" or state.phase!=("dusk" if night else "morning"): return
	var progress=arena.player.progression_panel.presentation
	if not progress.permitted() or arena.management.presentation_open(): return
	var journal=progress.journal
	var task:Dictionary=state.quests.active.get(job.id,{})
	if task.get("instance")!=job.order:
		show_departures(night)
		return
	var quote:Dictionary=journal.report.describe(job.id,false,true)
	if quote.expired or quote.target!=job.target or quote.stock!=job.stock or job.deposit<=0:
		show_departures(night)
		return
	cancel_overlay()
	journal.open_delivery(quote,show_departures.bind(night))

func show_departures(night: bool) -> void:
	marked_drop=""
	const LoadView=preload("res://scripts/relay/departure_load.gd")
	overlay_mode = "stage"
	clear("夜间探索" if night else "白天出发",1212)
	const Desk=preload("res://scripts/relay/field_desk.gd")
	Desk.frame(self,night)
	var state:Dictionary = coordinator.state
	var loadout:=VBoxContainer.new()
	loadout.add_theme_constant_override("separation",6)
	rows.add_child(loadout)
	preload("res://scripts/relay/departure_charge.gd").populate(loadout,self)
	var power := power_tip(state)
	var jobs := Guide.collect(state,coordinator.services.quests.config.definitions)
	var anywhere := Guide.summary(jobs,"")
	var notes := PackedStringArray()
	var next_main:="main_2" if state.quests.completed.has("main_1") else "main_1"
	var available:bool=state.quests.get("ending","")=="" and not state.quests.active.has(next_main) and not state.quests.completed.has(next_main)
	var completed:=jobs.filter(func(j):return j.done and j.stock.get("missing",0)==0 and j.deposit==0)
	var pending:=jobs.filter(func(j):return j.deposit>0)
	if not pending.is_empty(): LoadView.supplies(self,pending,night)
	var terminal:bool=state.base.buildings.values().any(func(b):return b.type=="quest" and b.durability>0)
	if (available or not completed.is_empty() or not pending.is_empty()) and not terminal:
		notes.append("任务终端坏了，按 B 修好才能接任务、交任务。")
	elif not completed.is_empty():
		var report:=preload("res://scripts/relay/quest_quote.gd").new(state,coordinator.services.inventory)
		var ready:=completed.filter(func(j):return report.describe(j.id,true,true).ready)
		if not ready.is_empty():
			notes.append("另有 %d 项可去任务终端交付。"%ready.size() if not pending.is_empty() else "有任务已做完，可先去终端交任务")
		else:
			notes.append("奖励放不下，按 J 查看任务详情。")
	if available and terminal:
		if next_main=="main_1":
			if completed.is_empty():notes.append("到任务终端按 F 接主线")
		else:
			var when:="废弃城区已开放" if "city" in state.world.exploration.unlocked else "废弃城区明早开放"
			notes.append(when+"，到任务终端按 F 接下一条主线。")
	if not anywhere.is_empty(): notes.append("任意地图都能"+anywhere)
	for job in jobs:
		if not job.done and job.main and job.area not in state.world.exploration.unlocked:
			notes.append(Guide.Areas[job.area]+"明早开放")
	if not notes.is_empty():
		Screen.line(rows,"    /    ".join(notes),Screen.AMBER,17).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var notice:=preload("res://scripts/relay/dusk.gd").broadcast_notice(state)
	var instruction:="夜探回来后查看守夜结果" if night else "回来时是黄昏"
	Screen.line(rows,("选起点" if notice.is_empty() else notice)+"    /    "+instruction,Screen.PAPER if notice.is_empty() else Screen.AMBER,17)
	var list := ScrollContainer.new()
	list.follow_focus = true
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var places := VBoxContainer.new()
	places.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(places)
	var desk:=HBoxContainer.new()
	desk.add_theme_constant_override("separation",18)
	rows.add_child(desk)
	var chart=preload("res://scripts/relay/dispatch_map.gd").new()
	desk.add_child(chart)
	chart.setup(self,jobs)
	desk.add_child(list)
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	places.add_theme_constant_override("separation",7)
	var regions:Array = state.world.exploration.unlocked.duplicate()
	var destinations:={}
	for area:String in regions:destinations[area]=Guide.destination(state,jobs,area)
	regions.sort_custom(func(a,b): return not destinations[a].is_empty() and destinations[b].is_empty())
	var grouped:=regions.any(func(area):return state.world.exploration.spawns[area].size()>1)
	for id: String in regions:
		var map: Dictionary = coordinator.services.exploration.maps[id]
		var goals:String = destinations[id]
		var lead:=Guide.letter_lead(state,jobs,id)
		var row:=LoadView.region_row(places,map.title,goals,lead) if grouped else null
		for point: String in state.world.exploration.spawns[id]:
			var start:String=map.points[point].get("label",point)
			var pick := button(start if grouped else "%s   /   %s" % [map.title,start], func():
				if not is_instance_valid(chart) or not chart.is_visible_in_tree() or mount_queued or mounting:return
				marked_drop=chart.take_mark(id)
				if night: confirm_night("explore", id, point)
				elif coordinator.depart(id, point).ok: queue_mount()
				else:
					marked_drop=""
					report({"reason":"此地点暂时不可用"}))
			if id=="armory":
				pick.icon=preload("res://scripts/relay/supplies.gd").icon("shutter")
				pick.tooltip_text="工坊卷门可拆驱动匣。"+preload("res://scripts/base/turret_drive.gd").usage(state.base,night)
			if grouped:
				pick.reparent(row,false)
				chart.link(pick,id,point,not goals.is_empty())
				pick.custom_minimum_size.x=148
				pick.accessibility_name=" ".join([map.title,start,goals,lead]).strip_edges()
				continue
			if not lead.is_empty():
				preload("res://scripts/relay/works.gd").decorate(pick,"receipt")
				pick.text+="　　来信 · "+lead
				pick.alignment=HORIZONTAL_ALIGNMENT_LEFT
			if not lead.is_empty() or not goals.is_empty():
				pick.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
				pick.add_theme_font_size_override("font_size",17)
			if not goals.is_empty():
				pick.custom_minimum_size.y = 62
				pick.text += "\n"+goals
				pick.add_theme_color_override("font_color",Screen.AMBER)
				pick.add_theme_stylebox_override("normal",Screen.flat(Color("26373c"),Screen.AMBER,14))
			pick.reparent(places,false)
			pick.alignment=HORIZONTAL_ALIGNMENT_LEFT
			pick.custom_minimum_size.y=84
			chart.link(pick,id,point,not goals.is_empty())
	var footer:=HBoxContainer.new()
	rows.add_child(footer)
	message_line()
	status.reparent(footer,false)
	status.text=power
	status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	status.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var back:=button("取消    Esc", func(): preload("res://scripts/ui/panel_transition.gd").dismiss(panel))
	Desk.button(back)
	back.reparent(footer,false)
	back.custom_minimum_size.x=196
	back.size_flags_horizontal=Control.SIZE_SHRINK_END

func confirm_night(mode: String, map_id := "", point := "", receive := false, drive:Dictionary={}) -> void:
	overlay_mode = "stage"
	clear("黄昏守夜",1224)
	preload("res://scripts/relay/field_desk.gd").frame(self,true)
	var preview := preload("res://scripts/relay/dusk.gd").new()
	rows.add_child(preview)
	preview.setup(self,mode,map_id,point,receive,drive)
	message_line()

func limit_list() -> void:
	if rows.get_child_count() <= 8:return
	var items := rows.get_children().slice(1)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 390
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rows.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for item in items:item.reparent(list,false)

func return_from_settings() -> void:
	if pause_origin:show_pause()
	else:show_start()

func show_settings() -> void:
	if overlay_mode!="tutorial":pause_origin = overlay_mode=="pause"
	get_tree().paused = true
	overlay_mode = "settings"
	clear("设置与帮助")
	add_settings_controls()
	button("回看分页教学", func(): tutorial_return = "settings"; show_tutorial(0))
	button("重置教学完成记录", func(): report(coordinator.saver.reset_tutorial()))
	button("返回",return_from_settings)
	message_line()

func show_tutorial(page: int) -> void:
	get_tree().paused = true
	overlay_mode = "tutorial"
	tutorial_page = page
	var config: Dictionary = preload("res://scripts/content/catalog.gd").read("scripts/relay/tutorial.json")
	var entry: Dictionary = config.pages[page]
	clear("0%d   /   0%d      %s" % [page+1,config.pages.size(),entry.title],760)
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation",8)
	rows.add_child(strip)
	for hint in entry.hints:
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.add_theme_stylebox_override("panel",Screen.flat(Color("182f3c"),Screen.ICE,12,SIDE_BOTTOM))
		strip.add_child(tile)
		var copy := VBoxContainer.new()
		copy.alignment = BoxContainer.ALIGNMENT_CENTER
		copy.custom_minimum_size.y = 110
		tile.add_child(copy)
		Screen.line(copy,hint[0],Screen.ICE,23).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		Screen.line(copy,hint[1],Screen.PAPER,18).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var body := Screen.line(rows,entry.body,Screen.PAPER,19)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.y = 148
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation",12)
	rows.add_child(nav)
	if page > 0:
		var previous := button("上一页",show_tutorial.bind(page-1))
		previous.reparent(nav,false)
		previous.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var next: Button
	if page+1 < config.pages.size():
		next = button("下一页",show_tutorial.bind(page+1),true)
	else:
		next = button("开始游玩" if tutorial_return == "game" else "完成教学",finish_tutorial,true)
	next.reparent(nav,false)
	next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next.grab_focus()
	message_line()

func mount_error(reason: String) -> void:
	overlay_mode = "error"
	mounting = false
	coordinator.capture_runtime = Callable()
	if is_instance_valid(arena):
		world_host.remove_child(arena)
		arena.queue_free()
		arena = null
	get_tree().paused = true
	clear("场景加载失败")
	button("重试加载当前进度", queue_mount)
	button("返回开始菜单", show_loading_error_menu)
	message_line()
	status.text = reason
