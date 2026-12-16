extends "res://scripts/game/session/main_quest_route_check.gd"
# Use the shared positioning shortcuts and real gestures. Never assign quest flags.
func balances() -> Array:
	var c = shell.coordinator
	return [int(c.state.player.growth.xp), float(c.state.base.energy_store.energy),
		c.services.inventory.count(c.state,"scrap","warehouse"),
		c.state.player.growth.awarded_events.duplicate(true), c.state.quests.completed.duplicate(true)]

func resume_snapshot() -> void:
	var before := balances()
	assert(shell.coordinator.shutdown().ok)
	assert(shell.coordinator.restore().ok)
	await mounted()
	for i in 15: await process_frame
	assert(balances() == before)
	assert(not shell.panel.visible and not shell.arena.player.progression_ui_blocked)

func capture(label: String) -> void:
	for i in 15: await process_frame
	if shell.panel.visible:
		assert(root.get_visible_rect().encloses(shell.panel.get_global_rect()))
	var folder := OS.get_environment("CHECKROOT")
	if folder.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(folder.path_join(label + ".png")) == OK)

func run():
	shell = load("res://scenes/relay/main.tscn").instantiate()
	root.add_child(shell)
	shell.tutorial_enabled = false
	var c = shell.coordinator
	c.saver = SaveService.new("user://relay-contact-%d" % Time.get_ticks_usec())
	await click("开始新过程")
	await click("确认新建")
	await mounted()
	await terminal()
	await click("主线 · 调查郊区中继记录")
	await click("接取任务")
	await action("cancel")
	await click("白天出发")
	await click("城郊")
	await mounted()
	await at_box("starter_cache")
	await objective()
	assert(c.state.quests.active.main_1.progress >= 1)
	await extract()
	await terminal()
	await click("确认交付")
	await click("主线 · 恢复城区外界通信")
	await click("接取任务")
	await action("cancel")
	await click("自动休息")
	await click("确认行动")
	await mounted()
	assert(c.state.day == 2 and "city" in c.state.world.exploration.unlocked)
	await click("白天出发")
	await click("废弃城区")
	await mounted()
	await at_box("apartment_key")
	await resume_snapshot()
	assert(c.state.expedition.map_id == "city")
	for room in shell.arena.catalog.city.rooms:
		if room.id == "radio":
			var logical := Rect2(room.door[0],room.door[1],room.door[2],room.door[3]).get_center()
			await position_at(shell.arena.projection.logical_to_world(logical + Vector2(0,35)))
	await action("interact")
	assert(not shell.arena.geometry.doors.has("radio"))
	await objective()
	await extract()
	await deposit_scrap()
	await resume_snapshot()
	assert(c.state.quests.ending.is_empty() and c.state.quests.active.main_2.progress >= 1)
	var before := balances()
	var quest: Dictionary = c.services.quests.config.definitions.main_2
	await terminal()
	await click("确认交付")
	await capture("contact")
	assert(c.state.quests.ending == "contact_restored" and c.state.session.ending_seen)
	assert(shell.panel.visible and not shell.arena.player.progression_panel.visible)
	assert(shell.arena.player.progression_ui_blocked and shell.showing_contact)
	var art: TextureRect = shell.rows.get_child(0)
	assert(art.texture.get_size() == Vector2(352,120))
	assert(art.size == art.texture.get_size() * 2)
	var after := balances()
	assert(after[0] == before[0] + quest.reward.xp and after[1] == before[1] + quest.reward.energy)
	assert(after[2] == before[2] - quest.materials.scrap and after[4].has("main_2"))
	print("Contact rewards ",before.slice(0,3)," -> ",after.slice(0,3))
	await click("继续生存")
	assert(not shell.panel.visible and not shell.arena.player.progression_ui_blocked)
	await resume_snapshot()
	assert(c.state.session.ending_seen and balances() == after)
	assert(c.state.world.story.letters.size()==3)
	await action("quests")
	await click("站务簿")
	await click("尚不清楚")
	await capture("letters-confirm")
	await click("暂缓")
	for letter in c.state.world.story.letters.values(): assert(not letter.has("answer"))
	await click("尚不清楚")
	await click("确认寄出")
	await action("cancel")
	await resume_snapshot()
	var replies:int = c.state.world.story.letters.values().filter(func(letter):return letter.has("answer")).size()
	assert(replies==1 and balances()==after)
	assert(not c.services.quests.deliver(c.state,"main_2",true).ok and balances() == after)
	await action("inventory")
	assert(shell.arena.hud.inventory_panel.remote_location() == "warehouse")
	await action("cancel")
	await terminal()
	assert(find_button(shell,"确认交付") == null)
	await click("每日委托 1")
	await click("接取任务")
	assert(c.state.quests.active.size() == 1)
	await action("cancel")
	await click("夜间探索")
	await click("城郊")
	await click("确认行动")
	await mounted()
	assert(c.state.phase == "night" and c.state.expedition.active and not shell.panel.visible)
	await capture("survival")
	assert(c.shutdown().ok)
	shell.audio_manager.shutdown_audio()
	var deadline := Time.get_ticks_msec() + 160
	while Time.get_ticks_msec() < deadline:
		OS.delay_msec(3)
		await process_frame
	print("RELAY_CONTACT_PASS city_mid_save=true rewards_once=true daily=true night=true")
	quit()
