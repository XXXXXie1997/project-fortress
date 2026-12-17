extends "res://tests/test_relay_growth.gd"
## Deterministic daily offers and inventory constraints. Actual selection,
## acceptance, delivery and abandonment go through gameplay controls.
var jobs:QuestService
var ledger
const Fetch := "daily:1:0"
const Hunt := "daily:1:1"

func kiosk():
	for fixture in shell.arena.fixtures:
		if fixture.kind == "quest": shell.arena.player.position = fixture.position + Vector2(0,60)
	await frames(5)
	await hotkey(KEY_F)
	assert(panel.visible and panel.terminal and panel.mode=="quests")

func select_task(id:String):
	assert(ledger.cards.has(id),id)
	var b:Button = ledger.cards[id]
	ledger.list.ensure_control_visible(b)
	await frames(4)
	assert(ledger.list.get_global_rect().has_point(center(b)),id)
	await press(b)
	await frames(5)
	assert(ledger.current == id and ledger.selected.id == id)

func audit(key:String):
	await frames(10)
	var outer:ScrollContainer = panel.rows.get_parent()
	assert(panel.visible and not paused and root.get_visible_rect().encloses(panel.box.get_global_rect()),key)
	assert(not outer.get_h_scroll_bar().visible and not outer.get_v_scroll_bar().visible,key)
	await snapshot(key)
	for b:Button in ledger.cards.values():
		assert(b.get_child(0).size.x <= b.size.x and b.get_child(0).size.y <= b.size.y)
		assert(not b.accessibility_name.contains("daily:"))
	for text in panel.rows.find_children("*","Label",true,false):
		if not is_instance_valid(ledger.list) or not ledger.list.is_ancestor_of(text): assert(panel.box.get_global_rect().grow(1).encloses(text.get_global_rect()),text.text)
		assert(not text.text.contains("daily:") and not text.text.contains("main_"),text.text)
	for button in panel.rows.find_children("*","Button",true,false):
		if button.visible and not button.text.is_empty():
			assert(panel.box.get_global_rect().grow(1).encloses(button.get_global_rect()),button.text)

func tracked():
	await hotkey(KEY_J)
	assert(panel.visible and not panel.terminal and not paused)
	assert(find_button(panel.rows,"接取") == null and find_button(panel.rows,"确认交付") == null)

func shows_detail(text:String)->bool:
	return panel.rows.find_children("*","Label",true,false).any(func(l):return l.text.contains(text))

func prepare():
	await start()
	panel = shell.arena.player.progression_panel
	ledger = panel.presentation.journal
	jobs = c.services.quests
	assert(inv.consume(state, "scrap", 90, "warehouse"))
	assert(not inv.spawn(state, "scrap","bag",2).is_empty())
	# Keep the whole slate consistent, including the cross-day rotation history.
	state.quests.offers.clear()
	state.quests.posted.clear()
	for key in ["daily_scrap","daily_kill","daily_window","daily_repair","daily_camp"]:
		state.quests.offers["daily:1:%d"%state.quests.offers.size()] = key
		state.quests.posted.append(jobs.board.key(jobs.config.definitions[key]))
	await tracked()
	assert(ledger.cards.is_empty())
	assert(panel.rows.find_children("*","Label",true,false).any(func(node): return node.text.contains("按 F ")))
	await audit("empty")
	await activate("cancel")
	await kiosk()
	assert(ledger.cards.size() == 7)
	assert(shows_detail("去这里") and not shows_detail("交付地点"))
	await audit("main")
	await select_task("main_2")
	assert(command("接取任务").disabled)
	await select_task("main_1")
	await use("接取任务")
	assert(state.quests.active.has("main_1") and command("确认交付").disabled)
	await select_task(Fetch)
	await use("接取任务")
	assert(command("确认交付").disabled and ledger.selected.reason.contains("背包转入仓库"))
	assert(shows_detail("物资已找齐") and not shows_detail("可以去这里找"))
	await audit("pack")
	await select_task(Hunt)
	await use("接取任务")
	assert(ledger.selected.progress == 0 and shows_detail("任务范围"))
	assert(shows_detail("还要击败 3 名") and not shows_detail("目标尚未完成"))
	for i in 3: jobs.record(state, "kill","infected","journal-%d"%i)
	await frames(5)
	assert(ledger.selected.progress == 3 and not command("确认交付").disabled)
	assert(shows_detail("已击败 3 名感染者") and not shows_detail("任务范围"))

func capacity():
	state.base.energy_store.energy = 995
	await frames(5)
	assert(command("确认交付").disabled and ledger.selected.reason.contains("储能空间"))
	await audit("energy")
	state.base.energy_store.energy = 200
	fill()
	await frames(7)
	assert(command("确认交付").disabled and ledger.selected.reason.contains("仓库放不下"))
	await audit("full")
	var saved := WorldState.encode(state)
	await press(command("确认交付"))
	assert(WorldState.encode(state)==saved and state.quests.active[Hunt].progress==3)
	assert(inv.destroy(state, inv.items_in(state,"warehouse")[0].id))
	await frames(8)
	assert(not command("确认交付").disabled)
	await use("确认交付")
	assert(state.player.growth.xp==50 and scrap()==1 and state.base.energy_store.energy==210)
	assert(not ledger.cards.has(Hunt) and not state.quests.active.has(Hunt))
	await use("关闭")
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	bind()
	panel = shell.arena.player.progression_panel
	ledger = panel.presentation.journal
	jobs = c.services.quests
	assert(scrap()==1 and state.player.growth.xp==50 and not state.quests.active.has(Hunt))
	var goods:Dictionary = inv.items_in(state,"bag").filter(func(i):return i.definition_id=="scrap")[0]
	await kiosk()
	await select_task(Fetch)
	assert(shows_detail("仓库已存    1 / 2") and ledger.selected.stock.deposit==1)
	await audit("split")
	await use("打开背包")
	await frames(10)
	assert(not panel.visible and p.visible and p.remote_location()=="warehouse" and scrap()==1)
	await click_at(item(goods.id),true)
	await frames(6)
	assert(scrap()==3 and inv.count(state,"scrap","bag")==0)
	await hotkey(KEY_TAB)
	assert(not p.visible and panel.visible and panel.terminal and ledger.current==Fetch)
	assert(ledger.selected.ready and not command("确认交付").disabled)
	assert(shows_detail("交付地点") and not shows_detail("可以去这里找"))
	await audit("deliver")
	await use("确认交付")
	assert(scrap()==1 and not state.quests.active.has(Fetch))
	assert(state.player.growth.xp==90 and state.base.energy_store.energy==225)
	await use("关闭")

func deadlines():
	var offers:Array = state.quests.offers.keys()
	assert(offers.size() == 3)
	await kiosk()
	for id in offers:
		await select_task(id)
		await use("接取任务")
	assert(state.quests.active.size()==4)
	await use("关闭")
	state.day += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 50
	jobs.refresh(state,rng)
	var next:Array = state.quests.offers.keys()
	await kiosk()
	await select_task(offers[0])
	assert(ledger.selected.near and ledger.selected.days==1)
	await audit("lastday")
	for i in 2:
		await select_task(next[i])
		await use("接取任务")
	assert(state.quests.active.size()==6 and ledger.report.daily_count()==5)
	await select_task(next[2])
	assert(command("接取任务").disabled and ledger.selected.tag=="名额已满")
	await audit("limit")
	await use("关闭")
	await tracked()
	await select_task(offers[0])
	await use("放弃任务")
	await use("保留任务")
	assert(state.quests.active.has(offers[0]))
	await use("放弃任务")
	root.focus_exited.emit()
	await frames(3)
	root.focus_entered.emit()
	assert(not ledger.abandoning and state.quests.active.has(offers[0]))
	state.day += 1
	await frames(6)
	assert(ledger.selected.expired and find_button(panel.rows,"放弃任务")==null)
	assert(ledger.report.daily_count()==2)
	for label:Label in panel.rows.find_children("*","Label",true,false):
		assert(not label.text.contains("交付后储能"))
	assert(shows_detail("原任务区域") and not shows_detail("交付地点"))
	await audit("expired")
	jobs.refresh(state,rng)
	await frames(5)
	assert(not ledger.cards.has(offers[0]) and ledger.report.daily_count()==2)
	await use("关闭")
	return next[0]

func outdoors(id:String):
	assert(c.depart("armory","entrance").ok)
	shell.queue_mount()
	await mounted()
	for enemy in shell.arena.targets: enemy.set_physics_process(false)
	state = c.state
	panel = shell.arena.player.progression_panel
	ledger = panel.presentation.journal
	await tracked()
	await select_task(id)
	await audit("field")
	await use("放弃任务")
	await audit("abandon")
	var energy:float = state.base.energy_store.energy
	var xp:int = state.player.growth.xp
	await use("确认放弃")
	assert(not state.quests.active.has(id) and ledger.report.daily_count()==1)
	assert(state.base.energy_store.energy==energy and state.player.growth.xp==xp and not paused)
	await use("关闭")

func run():
	await prepare()
	await capacity()
	var id:String = await deadlines()
	await outdoors(id)
	print("RELAY_JOURNAL_PASS main, daily, capacity, deadlines, limit, abandonment, field ",root.size)
	shell.request_exit()
