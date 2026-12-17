extends "res://tests/test_relay_journal.gd"

func batteries()->Array:
	return inv.items_in(state,"bag").filter(func(cell):return cell.is_battery)

func total()->float:
	var value:float=shell.arena.player.item().energy
	for cell in batteries():value+=cell.energy
	return value

func stored()->float:
	var value:float=state.base.energy_store.energy
	for item in state.items.values():value+=item.get("energy",0.)
	return value

func inspect_button()->Button:
	var action:Button=shell.rows.find_child("ChargeWeapon",true,false)
	assert(action and action.is_visible_in_tree())
	assert(root.get_visible_rect().grow(1).encloses(shell.panel.get_global_rect()))
	assert(shell.panel.get_global_rect().encloses(action.get_global_rect()))
	return action

func exercise(night:bool):
	var actor=shell.arena.player
	state.base.energy_store.energy=0
	var gun:Dictionary=actor.item()
	gun.energy=0.
	await hotkey(KEY_F3 if night else KEY_F1)
	var action:=inspect_button()
	var before:=total()
	var anchor:=action.position
	assert(not action.disabled and action.text=="R  充电" and not state.player.combat.charging)
	await snapshot("night" if night else "day")
	await press(action)
	await frames(12)
	assert(state.player.combat.charging and gun.energy>0 and action.text=="R  停止")
	var partial:float=gun.energy
	await frames(12)
	assert(is_equal_approx(gun.energy-partial,6.))
	assert(is_equal_approx(total(),before))
	assert(action.position==anchor)
	await physics_frame
	var bar=action.get_parent()
	assert(bar.warning.text.contains("够开 %d 枪"%floori(gun.energy/shell.arena.weapons[gun.definition_id].energy_cost)))
	assert(bar.cells.text==bar.LoadView.amount(before-gun.energy))
	await snapshot("progress")
	await hotkey(KEY_R)
	assert(not state.player.combat.charging and action.text=="R  充电")
	partial=gun.energy
	await frames(6)
	assert(gun.energy==partial)
	await hotkey(KEY_R)
	assert(state.player.combat.charging and gun.energy>partial)
	await press(action)
	assert(not state.player.combat.charging and gun.energy<gun.capacity)
	await press(action)
	await frames(130)
	assert(not state.player.combat.charging and gun.energy==gun.capacity)
	assert(action.disabled and action.text=="已充满" and is_equal_approx(total(),before))
	await hotkey(KEY_R)
	assert(not state.player.combat.charging and shell.panel.visible)
	await snapshot("full")
	await hotkey(KEY_ESCAPE)
	assert(not shell.panel.visible)
	print("CHARGE ",state.phase," total=",total()," gun=",gun.energy)

func station_route(night:bool):
	var arena=shell.arena
	var gun:Dictionary=arena.player.item()
	var backup:Dictionary={}
	for cell in batteries():
		backup[cell.id]=cell.energy
		cell.energy=0.
	gun.energy=0.
	state.base.energy_store.energy=60.
	var initial:=stored()
	await hotkey(KEY_F3 if night else KEY_F1)
	var bar=shell.rows.find_child("ChargeWeapon",true,false).get_parent()
	assert(bar.locate.is_visible_in_tree() and not bar.action.visible)
	assert(bar.warning.text.contains("仓库旁") and bar.alternatives.has(1))
	await hotkey(KEY_R)
	assert(shell.panel.visible and not arena.hud.navigator.visible and stored()==initial)
	await snapshot("empty-night" if night else "empty-day")
	state.base.energy_store.energy=0.
	await frames()
	assert(not bar.locate.visible and bar.action.disabled and bar.warning.text.contains("换成"))
	state.base.energy_store.energy=60.
	var station:Dictionary=state.base.buildings.values().filter(func(b):return b.type=="warehouse")[0]
	var hp:float=station.durability
	station.durability=0.
	await frames()
	assert(not bar.locate.visible and not bar.warning.text.contains("仓库旁"))
	station.durability=hp
	await frames()
	assert(bar.locate.visible)
	await press(bar.locate)
	await frames(14)
	var map=arena.hud.navigator
	assert(not shell.panel.visible and map.visible and map.pinned==station.id)
	assert(map.pinned_facility().is_empty() and stored()==initial)
	await snapshot("pin-night" if night else "pin-day")
	await hotkey(KEY_M)
	assert(not map.visible and map.pinned.is_empty())
	for cell in batteries():cell.energy=backup[cell.id]

func run():
	await start()
	await station_route(false)
	await exercise(false)
	await hotkey(KEY_F2)
	await mounted()
	bind()
	assert(state.phase=="dusk")
	await station_route(true)
	await exercise(true)
	var actor=shell.arena.player
	var gun:Dictionary=actor.item()
	gun.energy=0.
	for cell in batteries():cell.energy=0.
	var source:Dictionary=batteries()[0]
	source.energy=1.25
	await hotkey(KEY_F3)
	var action:=inspect_button()
	await hotkey(KEY_R)
	assert(action.disabled and not state.player.combat.charging and gun.energy==1.25 and total()==1.25)
	await hotkey(KEY_ESCAPE)
	source.energy=80.
	actor.request_inventory_charge(gun.id,source.id)
	await hotkey(KEY_F3)
	assert(inspect_button().disabled and actor.selected_charge_target==gun.id)
	await hotkey(KEY_R)
	assert(actor.selected_charge_battery==source.id and state.player.combat.charging)
	await hotkey(KEY_ESCAPE)
	await hotkey(KEY_R)
	assert(not state.player.combat.charging and actor.selected_charge_target.is_empty())
	await hotkey(KEY_F3)
	await hotkey(KEY_R)
	await hotkey(KEY_ESCAPE)
	assert(state.player.combat.charging and not shell.panel.visible)
	await hotkey(KEY_R)
	assert(not state.player.combat.charging)
	# 仓库同时补武器和电池，检查所有可充电物品与储能总和。
	actor.position=shell.arena.station+Vector2(0,60)
	state.base.energy_store.energy=100.
	gun.energy=0.
	var baseline:=stored()
	await hotkey(KEY_F3)
	await hotkey(KEY_R)
	assert(state.player.combat.charging and state.base.energy_store.energy<100.)
	assert(is_equal_approx(stored(),baseline))
	await physics_frame
	var bar=inspect_button().get_parent()
	assert(bar.cells.text==bar.LoadView.amount(total()-gun.energy))
	await snapshot("wireless")
	await hotkey(KEY_R)
	await hotkey(KEY_ESCAPE)
	# 充电中进入夜探确认。确认页不能再响应已离场的出发页按钮。
	state.base.energy_store.energy=0.
	gun.energy=0.
	source.energy=90.
	var supply:=total()
	await hotkey(KEY_F3)
	await press(inspect_button())
	await press(find_button(shell.rows,"城郊"))
	await frames(12)
	assert(state.player.combat.charging and not state.expedition.get("active",false))
	await hotkey(KEY_R)
	assert(state.player.combat.charging)
	await press(find_button(shell.rows,"确认行动"))
	await mounted()
	state=c.state
	assert(state.phase=="night" and state.expedition.active)
	assert(is_equal_approx(total(),supply))
	await frames(140)
	assert(not state.player.combat.charging and is_equal_approx(total(),supply))
	assert(shell.arena.player.item().energy==shell.arena.player.item().capacity)
	print("DEPARTURE_CHARGE_PASS day night stop full empty manual close wireless travel ",root.size)
	shell.request_exit()
