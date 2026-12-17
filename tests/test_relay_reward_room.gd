extends "res://tests/test_relay_journal.gd"
const Runner=preload("res://tests/playtest/run.gd")

func shown(fragment:String)->bool:
	return panel.rows.find_children("*","Label",true,false).any(func(l):return l.text.contains(fragment))

func alternatives(id:String):
	var saved:=state.duplicate(true)
	var gun:String=state.player.equipment.weapon_1
	var shop:Dictionary=inv.items_in(state,"shop")[0]
	var original:=WorldState.encode(state)
	var empty:=state.duplicate(true)
	for key in ChargingService.wireless_targets(empty):
		empty.items.erase(key)
	assert(ChargingService.wireless_targets(empty).is_empty())
	assert(preload("res://scripts/relay/quest_quote.gd").new(empty,inv).wireless_room()==0)
	assert(shown("贸易站") and shown("80 电") and not shown("仓库旁"))
	await audit("charged")
	assert(WorldState.encode(state)==original)
	var trade:TradeService=shell.arena.management.services.trade
	var trial:=state.duplicate(true)
	assert(trade.transact(trial,[],[shop.id],"warehouse").ok)
	assert(jobs.deliver(trial,id,true).ok and trial.base.energy_store.energy==935)
	var quantity:int=shop.quantity
	shop.quantity=10000
	await frames(6)
	assert(not shown("贸易站"))
	shop.quantity=quantity
	state.items[gun].energy-=11
	await frames(6)
	assert(shown("F4 先补盾") and shown("充 11 电") and not shown("贸易站"))
	await audit("combined")
	state.items[gun].energy-=4
	await frames(6)
	assert(shown("自动充电") and not shown("先补盾"))
	await audit("wireless")
	trial=state.duplicate(true)
	assert(ChargingService.wireless(trial,1,15,true,true,false)==15)
	assert(jobs.deliver(trial,id,true).ok and trial.base.energy_store.energy==1000)
	var depot:Dictionary=panel.presentation.facility("warehouse")
	var hp:float=depot.durability
	depot.durability=0
	await frames(6)
	assert(not shown("仓库旁") and shown("贸易站"))
	depot.durability=hp
	state.items[gun].energy+=15
	assert(inv.destroy(state,shop.id))
	await frames(6)
	assert(not shown("贸易站") and not shown("仓库旁") and shown("别错过期限"))
	await audit("no-shop")
	var cell:Dictionary=inv.items_in(state,"bag").filter(func(it):return it.is_battery)[0]
	cell.energy=0
	assert(inv.move(state,cell.id,"warehouse").ok)
	await frames(10)
	var before:=WorldState.encode(state)
	assert(shown("按 Tab") and shown("充入 100 电"))
	await audit("battery")
	assert(WorldState.encode(state)==before)
	trial=state.duplicate(true)
	assert(inv.move(trial,cell.id,"bag").ok and jobs.deliver(trial,id,true).ok)
	assert(trial.base.energy_store.energy==915)
	InventoryService.commit(state,saved)
	await frames(10)
	assert(WorldState.encode(state)==original)
	print("REWARD_OPTIONS_PASS shop=80 shield=4 wireless=11+4 battery=100")

func run():
	shell=Runner.TrialSession.new()
	shell.tutorial_enabled=false
	root.add_child(shell)
	c=shell.coordinator
	assert(await Runner.launch(shell,"P04B"))
	await mounted()
	bind()
	panel=shell.arena.player.progression_panel
	ledger=panel.presentation.journal
	jobs=c.services.quests
	# 固定一张交付废料的委托，不依赖当天随机板。
	state.quests.offers.clear()
	state.quests.posted.clear()
	var id:="daily:2:0"
	state.quests.offers[id]="daily_scrap"
	var hunt:="daily:2:1"
	state.quests.offers[hunt]="daily_kill"
	state.quests.posted.append(jobs.board.key(jobs.config.definitions.daily_scrap))
	assert(not id.is_empty() and state.base.energy_store.energy==1000)
	state.quests.posted.append(jobs.board.key(jobs.config.definitions.daily_kill))
	await kiosk()
	await select_task("main_1")
	await audit("offer")
	assert(not shown("1020 / 1000") and shown("可先接取") and shown("最多留 980 电"))
	await use("接取任务")
	await select_task(id)
	await use("接取任务")
	await audit("full")
	var before:=WorldState.encode(state)
	assert(command("确认交付").disabled)
	await press(command("确认交付"))
	assert(not jobs.deliver(state,id,true).ok and WorldState.encode(state)==before)
	print("BLOCKED ",ledger.selected.reason," stock=",scrap())
	assert(shown("最多留 985 电") and shown("F4 补盾会用 100 电") and shown("领奖后剩 915"))
	assert(not shown("交付后储能"))
	var xp:int=state.player.growth.xp
	var stock:=scrap()
	state.base.shield.energy=96
	await frames(6)
	assert(not shown("补盾会用") and shown("贸易站"))
	await audit("partial-shield")
	await alternatives(id)
	state.base.energy_store.energy=985.25
	await frames(6)
	assert(command("确认交付").disabled and shown("F4 补盾会用 4 电"))
	await audit("fraction")
	state.base.energy_store.energy=985.001
	await frames(6)
	assert(command("确认交付").disabled and shown("略高于 985"))
	await audit("tiny")
	state.base.energy_store.energy=985.
	await frames(6)
	assert(not command("确认交付").disabled and shown("1000 / 1000"))
	await audit("exact")
	var trial:=state.duplicate(true)
	assert(jobs.deliver(trial,id,true).ok and trial.base.energy_store.energy==1000.)
	state.base.energy_store.energy=1000.
	state.base.shield.energy=0.
	await frames(6)
	await hotkey(KEY_ESCAPE)
	await hotkey(KEY_F4)
	assert(state.base.energy_store.energy==900 and state.base.shield.energy==100)
	await kiosk()
	await select_task(id)
	assert(shown("915 / 1000"))
	await use("确认交付")
	assert(state.base.energy_store.energy==915 and scrap()==stock-2 and state.player.growth.xp==xp+40)
	await hotkey(KEY_ESCAPE)
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	bind()
	assert(not state.quests.active.has(id) and not jobs.deliver(state,id,true).ok)
	assert(state.base.energy_store.energy==915 and scrap()==stock-2 and state.player.growth.xp==xp+40)
	panel=shell.arena.player.progression_panel
	ledger=panel.presentation.journal
	assert(c.to_dusk().ok)
	await mounted()
	bind()
	panel=shell.arena.player.progression_panel
	ledger=panel.presentation.journal
	jobs.record(state,"reach","map_1_relay","reward-room")
	state.base.energy_store.energy=1000.
	state.base.shield.energy=75.
	await frames(10)
	await kiosk()
	await select_task("main_1")
	await audit("dusk")
	assert(shown("F5 补盾会用 25 电") and shown("领奖后剩 995"))
	await hotkey(KEY_ESCAPE)
	await hotkey(KEY_F5)
	assert(state.base.energy_store.energy==975)
	await kiosk()
	await select_task("main_1")
	await use("确认交付")
	assert(state.base.energy_store.energy==995 and state.quests.completed.has("main_1"))
	# 能源和物资奖励必须同时装得下，不能只解决其中一项。
	await select_task(hunt)
	await use("接取任务")
	for i in 3:jobs.record(state,"kill","infected","combined-%d"%i)
	assert(inv.consume(state,"scrap",scrap(),"warehouse"))
	fill()
	state.base.shield.energy=50.
	await frames(12)
	assert(shown("仓库也放不下") and not shown("补盾会用"))
	await audit("both-full")
	assert(inv.destroy(state,inv.items_in(state,"warehouse")[0].id))
	await frames(12)
	assert(not shown("仓库也放不下") and shown("F5 补盾会用 50 电"))
	await audit("room-made")
	state.base.shield.energy=state.base.shield.capacity
	var gun:String=state.player.equipment.weapon_1
	var reward:float=ledger.selected.reward.energy
	var required:float=state.base.energy_store.energy+reward-state.base.energy_store.capacity
	assert(required>0 and required<=state.items[gun].energy)
	state.items[gun].energy-=required
	await frames(8)
	assert(shown("自动充电") and command("确认交付").disabled)
	await audit("hunt-charge")
	await hotkey(KEY_ESCAPE)
	shell.arena.player.position=shell.arena.station+Vector2(0,60)
	await frames(180)
	assert(state.base.energy_store.energy==state.base.energy_store.capacity-reward)
	await kiosk()
	await select_task(hunt)
	assert(not command("确认交付").disabled)
	await audit("hunt-ready")
	await use("确认交付")
	assert(state.base.energy_store.energy==1000 and not state.quests.active.has(hunt))
	print("REWARD_WIRELESS_PASS amount=",required)
	print("REWARD_ROOM_PASS ",root.size)
	shell.request_exit()
