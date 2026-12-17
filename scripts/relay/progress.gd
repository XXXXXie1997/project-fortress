extends RefCounted
## The original panel still owns the actor, input gates, services and save signal.
const Screen = preload("res://scripts/relay/screen.gd")
const Badge = preload("res://scripts/relay/insignia.gd")
const Works = preload("res://scripts/relay/works.gd")
const Layout = preload("res://scripts/relay/blueprints.gd")
const Art = preload("res://scripts/relay/supplies.gd")
const Upkeep = preload("res://scripts/relay/maintenance.gd")
const Dim := Color("aec1bb")
const Danger := Color("ff9778")
const Ink := Color("0e202a")
const Names := {"stamina":"耐力", "vitality":"体魄", "accuracy":"精准", "stealth":"潜行", "hurt_speed":"应激"}
const Effect := {"stamina":"体力上限", "vitality":"生命上限", "accuracy":"基础散布", "stealth":"视觉警觉积累", "hurt_speed":"受伤后移速"}
const Text := {
	"vitality":"提高生命上限。增加的部分需要治疗才能补满。",
	"stamina":"提高体力上限，延长连续冲刺的时间。",
	"accuracy":"减少基础散布。投入一级后可以学习潜行。",
	"stealth":"敌人看见你时，警觉积累得更慢。对声音没有影响。",
	"hurt_speed":"损失生命时短暂提高移速。再次受伤会刷新时间，仅护甲受损时无效。"
}
var layout := Layout.new()
var ui
var journal
var state:Dictionary
var skills:PlayerGrowth
var inv:InventoryService
var selected := "vitality"
var resetting := false
var stamp:Array
var serial := 0
var tiles := {}
var hit_panel:PanelContainer
var hit_label:Label
var hit_left := 0.
var last_hp := -1.

func _init(panel):
	ui = panel
	journal = preload("res://scripts/relay/journal.gd").new(panel)
	state = panel.actor.arena.state
	skills = panel.actor.growth_bridge.growth
	inv = panel.actor.arena.inventory
	panel.get_window().focus_exited.connect(disarm)
	panel.visibility_changed.connect(clear_hit)

func clear_hit():
	hit_left = 0.
	last_hp = -1.

func handles() -> bool:
	return ui.mode in ["talents", "technology", "quests"]

func begin():
	resetting = false
	journal.begin()
	var frame := Screen.frame()
	for edge in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]: frame.set_content_margin(edge, 16)
	ui.box.add_theme_stylebox_override("panel", frame)
	ui.box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ui.box.size = Vector2(1152,616)
	ui.rows.add_theme_constant_override("separation", 12)

func disarm():
	if is_instance_valid(ui) and ui.visible and (resetting or journal.abandoning):
		journal.abandoning = false
		resetting = false
		ui.refresh()

func facility(kind:String) -> Dictionary:
	for b:Dictionary in state.base.get("buildings", {}).values():
		if b.type == kind: return b
	return {}

func permitted() -> bool:
	return ui.at_base() and not state.base.get("combat", false)

func terminal(kind:String) -> bool:
	return ui.terminal and permitted() and facility(kind).get("durability", 0) > 0

func signature() -> Array:
	if ui.mode == "quests": return journal.signature()
	var key := [ui.mode, permitted(), int(state.player.get("growth", {}).get("revision", 0))]
	if ui.mode == "technology" or (ui.mode == "talents" and permitted()):
		key.append(state.base.energy_store.energy)
	if ui.mode == "technology":
		key.append(inv.count(state, "scrap", "warehouse"))
		var depot := facility("warehouse")
		key.append_array([terminal("technology"), depot.get("level"), depot.get("durability"),
			state.base.get("technology", {}).size()])
	return key

func tick():
	if is_instance_valid(hit_panel):
		var hp:float = state.player.vitals.hp
		var handling = ui.actor.handling
		if hp < last_hp or (is_instance_valid(handling) and handling.damage_flash > 0.):
			hit_left = 1.8
		else:
			hit_left = maxf(0.,hit_left-ui.get_process_delta_time())
		last_hp = hp
		update_hit()
	var now:=signature()
	if now != stamp:
		if ui.mode=="quests" and journal.balance_only(stamp,now) and journal.navigating():return
		journal.abandoning = false
		resetting = false
		ui.refresh()

func live(token:int, navigation:=false) -> bool:
	if not ui.visible or not ui.box.visible or ui.get_tree().paused or token != serial: return false
	var now:=signature()
	if now == stamp: return true
	if navigation and ui.mode=="quests" and journal.balance_only(stamp,now):return true
	journal.abandoning = false
	resetting = false
	ui.refresh()
	ui.feedback.text = "状态有变化，请重新核对"
	return false

func line(parent:Control, text:String, ink:=Dim, px:=17, strong:=false) -> Label:
	return layout.line(parent, text, ink, px, strong)

func copy(parent:Control, text:String, ink:=Dim, px:=17) -> Label:
	var label := line(parent, text, ink, px)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func row(parent:Control, gap:=10) -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", gap)
	parent.add_child(bar)
	return bar

func spacer(parent:Control):
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(gap)

func button(parent:Control, text:String, callback:Callable, icon:String, enabled:=true, primary:=false) -> Button:
	var pick := Button.new()
	pick.text = text
	pick.disabled = not enabled
	pick.pressed.connect(callback)
	parent.add_child(pick)
	Screen.style_button(pick, primary and enabled)
	if icon in Badge.Cells: pick.icon = Badge.icon(icon)
	elif not icon.is_empty(): Works.decorate(pick, icon)
	return pick

func update_hit():
	hit_panel.visible = hit_left > 0.
	if hit_panel.visible:
		var vitals:Dictionary = state.player.vitals
		hit_label.text = "受击  %d / %d" % [ceili(vitals.hp),vitals.max_hp]

func header(title:String, icon:String, hint:String):
	var top := row(ui.rows)
	Works.badge(top, Badge.icon(icon), 40)
	line(top, title, Screen.PAPER, 25, true).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ui.feedback = line(top, "", Screen.ICE)
	ui.feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.feedback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hit_panel = null
	if state.expedition.get("active",false):
		hit_panel = PanelContainer.new()
		hit_panel.add_theme_stylebox_override("panel",Screen.flat(Color("522529"),Danger,10))
		top.add_child(hit_panel)
		var alert := row(hit_panel)
		Works.badge(alert,Art.icon("hud_heart"),28)
		hit_label = line(alert,"",Screen.PAPER,17,true)
		hit_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		update_hit()
	line(top, hint + "    ", Dim).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	button(top, "关闭  Esc", ui.close, "")

func refresh():
	serial += 1
	stamp = signature()
	tiles.clear()
	match ui.mode:
		"talents": talents()
		"technology": technology()
		"quests": journal.draw()

func select(key:String, token:int):
	if not live(token): return
	selected = key
	resetting = false
	ui.refresh()

func reason(key:String, g:Dictionary) -> String:
	var node:Dictionary = skills.config.nodes[key]
	if g.ranks.get(key,0) >= node.max_rank: return "已满级"
	for need in node.requires:
		if g.ranks.get(need,0) < 1: return "需%s 1 级" % Names[need]
	if g.points < 1: return "暂无可用点"
	return ""

func value(key:String, rank:int) -> String:
	var node:Dictionary = skills.config.nodes[key]
	var effect:float = node.per_rank * rank
	if key in ["stamina","vitality"]: return "+%d" % effect
	if effect == 0: return "0%"
	return ("+" if key == "hurt_speed" else "−") + "%d%%" % roundi(effect * 100)

func talents():
	var g := skills.snapshot(state)
	header("个人天赋", "experience", "世界仍在运行    /    T  天赋")
	var body := row(ui.rows, 14)
	var tree := layout.plate(body, Vector2(714,518))
	var info := layout.plate(body, Vector2(392,518))
	var bar := row(tree)
	line(bar, "等级  %d" % g.level, Screen.PAPER, 21, true)
	var xp := line(bar, "    累计经验  %d" % g.xp)
	xp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line(bar, "可用天赋点  %d" % g.points, Screen.AMBER, 21, true)
	var step:int = skills.config.xp_per_level
	var remaining:int = step - int(g.xp) % step
	var gauge := ProgressBar.new()
	gauge.show_percentage = false
	gauge.max_value = step
	gauge.value = step - remaining
	gauge.custom_minimum_size.y = 6
	gauge.add_theme_stylebox_override("background", Screen.flat(Ink))
	gauge.add_theme_stylebox_override("fill", Screen.flat(Screen.AMBER))
	tree.add_child(gauge)
	line(tree, "距下一级还需 %d 经验    /    每级获得 %d 点" % [remaining, skills.config.points_per_level])
	var board := Control.new()
	board.custom_minimum_size = Vector2(676,336)
	tree.add_child(board)
	# Lines mark the actual prerequisites; the reset action is outside the tree.
	for edge in [["stamina", 338], ["accuracy", 570]]:
		var link := ColorRect.new()
		link.position = Vector2(edge[1]-2, 140)
		link.size = Vector2(4,56)
		link.color = Screen.ICE if g.ranks.get(edge[0],0)>0 else Color("48616c")
		board.add_child(link)
	var slots := ["vitality", "stamina", "accuracy", "", "hurt_speed", "stealth"]
	for i in slots.size():
		if slots[i] != "": talent_tile(board, slots[i], Vector2(i%3*232, i/3*196), g)
	var help := copy(board, "分支条件\n\n前置天赋投入 1 点，\n就能学习下方天赋。")
	help.position = Vector2(0,201)
	help.size = Vector2(212,132)
	spacer(tree)
	line(tree, "点击节点查看效果    /    野外可加点，回基地后可重置", Dim, 16)
	if resetting: reset_panel(info, g)
	else: detail(info, g)

func talent_tile(board:Control, key:String, pos:Vector2, g:Dictionary):
	var pick := button(board, "", select.bind(key, serial), "")
	tiles[key] = pick
	pick.position = pos
	pick.size = Vector2(212,140)
	var chosen := key == selected and not resetting
	var rank:int = g.ranks.get(key, 0)
	var maximum:int = skills.config.nodes[key].max_rank
	var blocked := reason(key, g)
	var accent := Screen.ICE if rank > 0 else (Screen.AMBER if blocked.is_empty() else Color("49626b"))
	pick.add_theme_stylebox_override("normal", Screen.flat(Color("264853") if chosen else Ink, Screen.PAPER if chosen else accent, 0, SIDE_TOP))
	pick.add_theme_stylebox_override("pressed", Screen.flat(Color("265862"), Screen.ICE))
	pick.accessibility_name = "%s %d / %d" % [Names[key], rank, maximum]
	var group := VBoxContainer.new()
	group.position = Vector2(12,12)
	group.size = Vector2(188,116)
	group.alignment = BoxContainer.ALIGNMENT_CENTER
	group.add_theme_constant_override("separation", 6)
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pick.add_child(group)
	var bar := row(group, 8)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Works.badge(bar, Badge.icon(key), 40)
	var title := line(bar, Names[key], Screen.PAPER, 20, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line(bar, "%d / %d" % [rank, maximum], Screen.ICE if rank else Dim, 17).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var ranks := row(group, 4)
	ranks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for n in maximum:
		var segment := ColorRect.new()
		segment.color = Screen.ICE if n<rank else Color("405863")
		segment.mouse_filter = Control.MOUSE_FILTER_IGNORE
		segment.custom_minimum_size.y = 5
		segment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ranks.add_child(segment)
	line(group, Effect[key], Screen.PAPER, 16)
	line(group, blocked if blocked else "可投入", Dim if blocked else Screen.AMBER, 16)

func detail(info:Control, g:Dictionary):
	var key := selected
	var rank:int = g.ranks.get(key, 0)
	var maximum:int = skills.config.nodes[key].max_rank
	var blocked := reason(key, g)
	var intro := row(info, 14)
	Works.badge(intro, Badge.icon(key), 80)
	var title := VBoxContainer.new()
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	intro.add_child(title)
	line(title, Names[key], Screen.PAPER, 24, true)
	line(title, "当前等级  %d / %d" % [rank, maximum])
	copy(info, Text[key], Dim, 18)
	var future := "" if rank >= maximum else ("    →    " + value(key, rank+1))
	line(info, "%s    %s%s" % [Effect[key], value(key, rank), future], Screen.ICE, 18, true)
	if key == "hurt_speed":
		line(info, "持续 %d 秒" % skills.config.nodes[key].duration)
	spacer(info)
	line(info, "每次消耗 1 点" if blocked.is_empty() else blocked, Screen.AMBER)
	button(info, "投入 1 点", invest.bind(key,serial), "upgrade", blocked.is_empty(), true)
	var cost:Dictionary = skills.config.reset_cost
	var at_home := permitted()
	var note := "仅基地准备阶段可重置"
	if at_home: note = "重置消耗 %d 储能    /    现有 %d" % [cost.energy, state.base.energy_store.energy]
	line(info, note, Dim, 16)
	button(info, "预览重置" if not g.ranks.is_empty() else "尚未投入天赋点", reset_view.bind(true,serial), "reset", at_home and not g.ranks.is_empty())

func invest(key:String, token:int):
	if live(token) and not resetting: ui.invest(key)

func reset_view(active:bool, token:int):
	if not live(token): return
	resetting = active and permitted()
	ui.refresh()

func reset_panel(info:Control, g:Dictionary):
	var offer := skills.preview_reset(state, permitted())
	if not offer.ok:
		resetting = false
		detail(info,g)
		return
	var total := 0
	for n in g.ranks.values(): total += int(n)
	var intro := row(info, 14)
	Works.badge(intro, Badge.icon("reset"), 80)
	line(intro, "重置全部天赋", Screen.PAPER, 21, true).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	copy(info, "清除所有已投等级，返还 %d 点。保留角色等级和累计经验。" % total)
	line(info, "可用点数    %d    →    %d" % [g.points, g.points+total], Screen.ICE, 19, true)
	var available:float = state.base.energy_store.energy
	var charge:float = offer.cost.energy
	line(info, "消耗储能    %d / 现有 %d" % [charge, available], Screen.AMBER)
	if available >= charge: line(info, "重置后储能    %d" % (available-charge))
	else: line(info, "储能还差 %d" % ceili(charge-available), Danger)
	spacer(info)
	button(info, "确认重置", reset.bind(offer,serial), "approve", available>=charge, true)
	button(info, "取消重置", reset_view.bind(false,serial), "cancel")

func reset(offer:Dictionary, token:int):
	if not live(token) or not resetting: return
	resetting = false
	ui.result(ui.actor.growth_bridge.reset(state, inv, offer, permitted()))

func technology():
	var home:BaseManagementUI = ui.actor.arena.get("management")
	if home == null:
		header("科技终端", "storage", "需在基地准备阶段使用")
		line(ui.rows, "返回基地，在科技终端旁按 %s 研究科技。" % OS.get_keycode_string(InputBindings.KEYS.interact))
		return
	var service:TechnologyService = home.services.technology
	var store:Dictionary = state.base.energy_store
	header("科技终端", "storage", "储能  %d / %d      仓库废料  %d" % [store.energy, store.capacity, inv.count(state,"scrap","warehouse")])
	var body := row(ui.rows, 14)
	for key in ["storage", "agriculture"]:
		var card := layout.plate(body, Vector2(364,518))
		var tech:Dictionary = service.config.nodes[key]
		var learned:bool = state.base.get("technology", {}).has(key)
		var missing := home.missing_materials(tech.materials)
		var block := ""
		for need in tech.requires:
			if not state.base.get("technology", {}).has(need): block = "需先解锁" + ui.names[need]
		if not terminal("technology"): block = "需在可用的科技终端操作"
		if block == "" and missing != "": block = missing
		if block == "" and store.energy < tech.energy: block = "储能还差 %d" % ceili(tech.energy-store.energy)
		if learned: block = "已解锁"
		var top := row(card)
		Works.badge(top, Badge.icon(key), 80)
		line(top, ui.names[key], Screen.PAPER, 23, true).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line(card, "基础科技" if tech.requires.is_empty() else "前置    /    " + ui.names[tech.requires[0]], Screen.ICE)
		if key == "storage":
			var count := 0
			for recipe in home.services.production.recipes.values():
				if key in recipe.get("requires", []): count += 1
			copy(card, "允许仓库升至 %d 级，并开放工作站的 %d 项进阶配方。" % [tech.effects.storage_level,count], Screen.PAPER, 18)
		else:
			copy(card, "作物成熟时保证返还种子。种子与收成一起入库，仓库满时留在田里。", Screen.PAPER, 18)
		spacer(card)
		if not learned:
			line(card, "研究费用", Dim)
			price(card, Art.icon("hud_station"), "储能  %d" % tech.energy, 24)
			price(card, Art.icon("scrap"), layout.cost(home, tech.materials), 40)
		line(card, "可立即解锁" if block == "" else block, Screen.ICE if learned else Screen.AMBER)
		tiles[key] = button(card, "已解锁" if learned else "解锁"+ui.names[key], unlock.bind(key, serial), "approve", block == "", true)
	var depot := facility("warehouse")
	var station := layout.plate(body, Vector2(364,518))
	line(station, "仓库升级", Screen.PAPER, 23, true)
	if depot.is_empty():
		line(station, "没有可用仓库", Danger)
		return
	home.facility_layout.art(station, "warehouse", depot.durability<=0, 126)
	var rule := Upkeep.upgrade_limit(home, depot)
	if not terminal("technology"): rule = "需在可用的科技终端操作"
	var config:Dictionary = home.services.building.config
	var capped:bool = depot.level >= 2
	var grid:Dictionary = state.containers.warehouse
	line(station, "当前等级  %d" % depot.level, Screen.ICE)
	line(station, "仓库格数    %d × %d" % [grid.width,grid.height] + ("" if capped else "   →   %d × %d" % [grid.width+2,grid.height+2]), Screen.PAPER)
	line(station, "储能上限    %d" % store.capacity + ("" if capped else "   →   %d" % (store.capacity+config.storage_increment)), Screen.PAPER)
	spacer(station)
	if not capped: price(station, Art.icon("scrap"), layout.cost(home, config.types.warehouse.cost), 40)
	line(station, "可立即升级" if rule.is_empty() else rule, Screen.ICE if capped else Screen.AMBER)
	tiles.depot = button(station, "升级仓库", improve.bind(serial), "upgrade", rule.is_empty(), true)

func price(card:Control, image:Texture2D, caption:String, extent:int):
	var bar := row(card)
	Works.badge(bar, image, extent)
	line(bar,caption,Screen.PAPER,18).vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func unlock(key:String, token:int):
	if live(token) and terminal("technology"): ui.unlock(key)

func improve(token:int):
	if not live(token) or not terminal("technology"): return
	ui.result(ui.actor.growth_bridge.storage_upgrade(state, ui.actor.arena.management.services.building))
