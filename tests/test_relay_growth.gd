extends "res://tests/test_relay_orders.gd"
const Badge = preload("res://scripts/relay/insignia.gd")
var panel

func hotkey(code:Key):
	for down in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)
		await frames(2)
	await frames(10)

func activate(key:String):
	for down in [true,false]:
		var event := InputEventAction.new()
		event.action = key
		event.pressed = down
		root.push_input(event, true)
		await frames(3)
	await frames(9)

func screen(key:String):
	await frames(10)
	assert(panel.visible and not paused)
	var scroller:ScrollContainer = panel.rows.get_parent()
	assert(not scroller.get_h_scroll_bar().visible and not scroller.get_v_scroll_bar().visible, key+str(panel.rows.size))
	assert(root.get_visible_rect().encloses(panel.box.get_global_rect()), key)
	for label:Label in panel.rows.find_children("*","Label",true,false):
		if label.visible: assert(panel.box.get_global_rect().grow(1).encloses(label.get_global_rect()), label.text)
	await snapshot(key)

func command(prefix:String) -> Button:
	var b:Button = find_button(panel.rows, prefix)
	assert(b != null and root.get_visible_rect().has_point(center(b)),prefix)
	return b

func use(prefix:String):
	var b := command(prefix)
	assert(not b.disabled, prefix)
	await press(b)
	await frames(7)

func tile_pick(key:String):
	var b:Button = panel.presentation.tiles[key]
	assert(not b.disabled)
	await press(b)
	await frames(6)
	assert(panel.presentation.selected == key)

func profile(key:String):
	await hotkey(KEY_P)
	assert(shell.panel.visible and shell.overlay_mode == "player" and not paused)
	assert(root.get_visible_rect().encloses(shell.panel.get_global_rect()),key)
	var page = shell.rows.get_child(1)
	assert(page.readings.hp.text.begins_with(str(ceili(state.player.vitals.hp))))
	var health:float = state.player.vitals.hp
	state.player.vitals.hp -= 3
	await frames(10)
	assert(page.readings.hp.text.begins_with(str(ceili(health-3))))
	await snapshot(key)
	await hotkey(KEY_P)
	assert(not shell.panel.visible)

func art():
	var seen := {}
	for key in Badge.Cells:
		var texture := Badge.icon(key)
		var image := texture.get_image()
		var fingerprint := hash(image.get_data())
		assert(texture.get_size() == Vector2(40,40) and not seen.has(fingerprint) and image.get_used_rect().has_area())
		seen[fingerprint] = true
	assert(seen.size() == 16)

func run():
	await start()
	art()
	panel = shell.arena.player.progression_panel
	await profile("player")
	await hotkey(KEY_T)
	await screen("empty")
	assert(command("投入 1 点").disabled and command("尚未投入天赋点").disabled)
	var growth:PlayerGrowth = c.services.growth
	assert(growth.award(state, "quest", 1175, "progress-check").ok)
	await frames(9)
	await tile_pick("stealth")
	assert(command("投入 1 点").disabled)
	await tile_pick("accuracy")
	await use("投入 1 点")
	assert(state.player.growth.ranks.accuracy == 1)
	await tile_pick("stealth")
	await screen("branch")
	await use("投入 1 点")
	assert(state.player.growth.ranks.stealth == 1 and command("投入 1 点").disabled)
	await tile_pick("vitality")
	for i in 3: await use("投入 1 点")
	assert(state.player.vitals.max_hp == 130 and command("投入 1 点").disabled)
	await tile_pick("stamina")
	await use("投入 1 点")
	await tile_pick("hurt_speed")
	await use("投入 1 点")
	assert(state.player.vitals.hurt_speed_talent and state.player.growth.points == 4)
	await screen("skills")
	await use("预览重置")
	await screen("reset")
	await use("取消重置")
	assert(state.base.energy_store.energy == 200 and state.player.growth.points == 4)
	await use("预览重置")
	root.focus_exited.emit()
	await frames(3)
	root.focus_entered.emit()
	assert(not panel.presentation.resetting and state.player.growth.points == 4)
	state.base.energy_store.energy = 49
	await frames(4)
	await use("预览重置")
	assert(command("确认重置").disabled)
	state.base.energy_store.energy = 200
	await frames(6)
	assert(not panel.presentation.resetting)
	await use("预览重置")
	await use("确认重置")
	assert(state.base.energy_store.energy == 150 and state.player.growth.ranks.is_empty())
	assert(state.player.growth.points == 11 and state.player.vitals.max_hp == 100)
	await activate("cancel")
	assert(not panel.visible)
	await tech()
	await field()
	print("RELAY_GROWTH_PASS 16 icons, profile, tree, prerequisites, reset, storage, agriculture, restore, field ",root.size)
	shell.request_exit()

func tech():
	for fixture in shell.arena.fixtures:
		if fixture.kind == "technology": shell.arena.player.position = fixture.position
	await frames(4)
	await hotkey(KEY_F)
	assert(panel.terminal and panel.mode=="technology")
	await screen("locked")
	assert(command("解锁稳定返种").disabled and command("升级仓库").disabled)
	state.base.energy_store.energy = 10
	await frames(4)
	assert(command("解锁仓储技术").disabled)
	state.base.energy_store.energy = 150
	assert(inv.consume(state,"scrap",89,"warehouse"))
	await frames(4)
	assert(command("解锁仓储技术").disabled and state.base.energy_store.energy==150)
	assert(not inv.spawn(state,"scrap","warehouse",89).is_empty())
	await frames(4)
	await use("解锁仓储技术")
	assert(scrap()==88 and state.base.energy_store.energy == 130)
	await screen("ready")
	await use("升级仓库")
	assert(state.base.energy_store.capacity == 1500 and state.containers.warehouse.width == 14)
	await use("解锁稳定返种")
	assert(state.base.energy_store.energy == 100 and state.base.technology.agriculture)
	await screen("done")
	assert(command("升级仓库").disabled and scrap()==75)
	await activate("quests")
	assert(panel.mode == "quests" and not panel.terminal)
	await hotkey(KEY_T)
	await tile_pick("accuracy")
	await use("投入 1 点")
	await use("关闭")
	assert(not panel.visible)

func field():
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	bind()
	assert(state.base.technology.storage and state.base.technology.agriculture)
	assert(state.containers.warehouse.width == 14 and state.base.energy_store.capacity == 1500)
	assert(state.player.growth.points == 10 and state.player.growth.ranks.accuracy == 1)
	assert(c.depart("armory", "entrance").ok)
	shell.queue_mount()
	await mounted()
	panel = shell.arena.player.progression_panel
	state = c.state
	for enemy in shell.arena.targets: enemy.set_physics_process(false)
	await hotkey(KEY_T)
	assert(not panel.terminal and not panel.at_base() and not paused)
	assert(command("预览重置").disabled)
	state.player.combat.stamina = 40
	await tile_pick("stealth")
	await use("投入 1 点")
	await screen("field")
	assert(state.player.growth.ranks.stealth == 1 and state.player.growth.points == 9)
	assert(state.player.combat.stamina > 40 and is_equal_approx(state.player.vitals.visual_accumulation_factor, 0.8))
	await hotkey(KEY_T)
	assert(not panel.visible)
	await profile("outside")
	panel.open_view("technology",true)
	await frames(5)
	assert(not panel.terminal and find_button(panel.rows,"升级仓库") == null)
	assert(panel.rows.find_children("*","Label",true,false).any(func(node): return node.text.contains("按 F ")))
	await activate("cancel")
