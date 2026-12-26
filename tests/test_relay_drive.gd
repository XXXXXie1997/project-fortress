extends "res://tests/test_relay_dusk.gd"
const Drive=preload("res://scripts/base/turret_drive.gd")
const Board=preload("res://scripts/relay/drive_board.gd")
var tower:String
var part:String

func prepare_drive():
	await start()
	cycle=c.services.cycle
	await hotkey(KEY_F2)
	await frames(34)
	assert(state.phase=="dusk")
	part=inv.spawn(state,"drive","bag").id
	assert(not part.is_empty() and Drive.offer(state,"building_1").is_empty())
	var stock=state.duplicate(true)
	var before=inv.count(stock,"scrap","warehouse")
	assert(c.services.workstation.modify(stock,Station,part,"dismantle"))
	assert(inv.count(stock,"scrap","warehouse")==before+2 and not stock.items.has(part))
	await hotkey(KEY_F2)
	assert(find_button(shell.rows,"驱动匣留用").disabled)
	await hotkey(KEY_ESCAPE)
	tower=c.services.building.build(state,"turret",[13,7],Rect2i(0,0,24,18))
	assert(not tower.is_empty())
	baseline=state.duplicate(true)

func automatic():
	var t:=baseline.duplicate(true)
	var drive:=Drive.offer(t,tower)
	var defense:=cycle.defense
	for energy in [100.,6.,0.,7.2,8.64,10.8]:
		t.base.energy_store.energy=energy
		var snap:=defense.capture(t,18.,"test")
		var normal:=defense.evaluate(snap)
		var before:=defense.resolve(snap)
		assert(normal.raw_power==15. and is_equal_approx(normal.power,minf(energy*2.,15.)))
		assert(is_equal_approx(before.result.energy_spent,minf(7.5,energy)))
		var upgraded:=snap.duplicate(true)
		upgraded.drive=drive
		var boosted:=defense.evaluate(upgraded)
		var result:=defense.resolve(upgraded)
		assert(boosted.raw_power==18.75 and is_equal_approx(boosted.power,minf(18.75,energy/.6)))
		assert(is_equal_approx(result.result.energy_spent,minf(energy,10.8)))
		assert(defense.resolve(snap)==before and result.base.energy_store.energy>=0.)
		print("COST ",energy," ",normal.power,"/",before.result.energy_spent," -> ",boosted.power,"/",result.result.energy_spent," ",boosted.rating)
	var mixed:=defense.capture(t,18.,"second")
	mixed.drive=drive
	var second:Dictionary=mixed.base.buildings[tower].duplicate(true)
	second.id="tower2"
	mixed.base.buildings.tower2=second
	mixed.base.residents=[{"id":"r","hp":10,"power":5}]
	var score:=defense.evaluate(mixed)
	assert(score.raw_power==38.75 and is_equal_approx(score.power,10.8*38.75/(20.*.5+18.75*.6)))
	mixed.base.buildings[tower].durability=0
	score=defense.evaluate(mixed)
	assert(score.raw_power==20. and score.unit_cost==.5 and score.power==20.)
	for b in mixed.base.buildings.values():
		if b.type=="warehouse":b.durability=0
	assert(defense.evaluate(mixed).power==0.)
	print("DRIVE_WEIGHTED_BROKEN_OUTAGE_PASS")

func settlement():
	for mode in ["manual","rest","explore"]:
		for source in ["warehouse","bag"]:
			var t:=baseline.duplicate(true)
			if source=="warehouse":assert(inv.move(t,part,source).ok)
			var offer:=Drive.offer(t,tower)
			assert(offer.source==source)
			var frozen:=WorldState.encode(t)
			assert(not cycle.begin_night(t,mode,false,"suburbs","south",{},offer).ok)
			assert(WorldState.encode(t)==frozen)
			var view:=Dusk.assess(t,cycle,0,offer)
			assert(view.raw==18.75 and view.cost==6.)
			assert(cycle.begin_night(t,mode,true,"suburbs","south",{},offer).ok)
			assert(not cycle.begin_night(t,mode,true,"suburbs","south",{},offer).ok and not t.items.has(part))
			assert(Drive.live(t,tower))
			if mode=="explore":
				var night_item:String=inv.spawn(t,"drive","bag").id
				assert(c.services.exploration.finish(t,false,[],3,"escape").ok)
				assert(t.items.has(night_item))
			var result:=cycle.finish_night(t,{"enemy_power":10.})
			assert(result.ok and is_equal_approx(result.report.energy_spent,view.cost))
			var report:Dictionary=t.cycle.last_report
			assert(report.drive.tower==tower and report.converted==(mode=="manual") and report.drive.shots==0)
			assert(not cycle.finish_night(t).ok and not Drive.live(t,tower))
	var damaged:=baseline.duplicate(true)
	assert(cycle.begin_night(damaged,"manual",true,"","",{},Drive.offer(damaged,tower)).ok)
	damaged.base.energy_store.energy=37.
	damaged.base.buildings[tower].durability=0.
	assert(not Drive.live(damaged,tower))
	assert(cycle.finish_night(damaged,{"enemy_power":5.}).report.energy_spent==0.)
	assert(damaged.cycle.last_report.after==37. and damaged.cycle.last_report.drive.destroyed)
	print("DRIVE_BAG_WAREHOUSE_MANUAL_REST_EXPLORE_HANDOFF_PASS")

func rejected():
	await branch(baseline)
	var bid:=Drive.offer(state,tower)
	var stale_inventory=state.duplicate(true)
	assert(inv.move(stale_inventory,part,"warehouse").ok)
	assert(not cycle.begin_night(stale_inventory,"manual",true,"","",{},bid).ok and stale_inventory.items.has(part))
	stale_inventory.base.buildings[tower].durability=0.
	assert(Drive.offer(stale_inventory,tower).is_empty())
	for key in ["tower","item","source","day"]:
		var stale:=bid.duplicate(true)
		stale[key]=99 if key=="day" else "fake"
		assert(not c.begin_night("rest",true,"","",{},stale).ok and state.items.has(part))
	assert(not c.begin_night("explore",true,"unknown","bad",{},bid).ok and state.items.has(part))
	assert(c.saver.flush().ok)
	c.saver.fail_next="write"
	assert(not c.begin_night("rest",true,"","",{},bid).ok and c.saver.pending.is_empty())
	assert(state.phase=="dusk" and state.items.has(part))
	assert(c.begin_night("rest",true,"","",{},bid).ok)
	assert(c.shutdown().ok and c.restore().ok)
	assert(c.state.phase=="night" and not c.state.items.has(part))
	var restored:Dictionary=c.state.cycle.night.snapshot.drive
	assert(restored.tower==tower and restored.item==part and restored.day==bid.day and restored.source==bid.source)
	assert(restored.cell[0]==13 and restored.cell[1]==7)
	await mounted()
	assert(c.state.day==2 and c.state.phase=="morning" and c.state.cycle.results.size()==1)
	assert(c.state.cycle.last_report.drive.tower==tower and not c.state.items.has(part))
	print("DRIVE_STALE_WRITE_RELOAD_PASS")

func show_board():
	var button:Button=find_button(shell.rows,"预装驱动匣")
	await press(button)
	await frames(10)
	var board=shell.rows.get_child(0)
	assert(board is Board and board.offer.tower==tower)
	assert(root.get_visible_rect().encloses(shell.panel.get_global_rect()))
	await snapshot("board")
	return board

func clicks():
	var low:=baseline.duplicate(true)
	low.base.energy_store.energy=6.
	await branch(low)
	await hotkey(KEY_F2)
	var board=await show_board()
	assert(board.updated.power==10 and board.old.power==12.)
	await press(board.install)
	await frames(12)
	assert(shell.rows.get_child(1).drive.tower==tower and state.items.has(part))
	await press(find_button(shell.rows,"炮塔"))
	await frames(10)
	await press(shell.rows.get_child(0).back)
	await frames(10)
	assert(shell.rows.get_child(1).drive.is_empty() and state.items.has(part))
	await hotkey(KEY_ESCAPE)
	assert(state.phase=="dusk" and state.items.has(part))
	await branch(baseline)
	await hotkey(KEY_F1)
	board=await show_board()
	await press(board.install)
	await frames(12)
	await press(find_button(shell.rows,"确认行动"))
	await mounted()
	assert(state.phase=="night" and not state.items.has(part) and shell.arena.running)
	print("DRIVE_UI_CANCEL_RELEASE_CONFIRM_PASS")

func shooting():
	var arena=shell.arena
	var gun
	for fixture in arena.fixtures:
		if fixture.id==tower:gun=fixture
	assert(gun!=null)
	gun.set_physics_process(false)
	for unit in arena.targets:unit.set_physics_process(false)
	var actor=arena.targets[0]
	actor.position=gun.position+Vector2(160,0)
	var b:Dictionary=gun.data()
	var night:Dictionary=state.cycle.night
	var store:Dictionary=state.base.energy_store
	assert(arena.nearest_enemy(gun.position,360)!=null)
	for charge in [1.,1.19,1.2]:
		var before:float=store.energy
		b.capacitor={"energy":charge,"capacity":60.,"charging":false}
		gun.cooldown=0.
		var count:int=night.get("drive_shots",0)
		gun._physics_process(1./60.)
		if charge<1.2:
			assert(b.capacitor.charging and is_equal_approx(b.capacitor.energy,charge+.5))
			assert(is_equal_approx(before-store.energy,.5) and night.get("drive_shots",0)==count)
		else:
			assert(is_zero_approx(b.capacitor.energy) and store.energy==before and night.drive_shots==count+1)
			assert(is_equal_approx(gun.cooldown,.2))
	var prior:int=night.drive_shots
	gun.cooldown=0.
	b.capacitor={"energy":60.,"capacity":60.,"charging":false}
	for i in 60:
		gun._physics_process(1./60.)
		assert(night.drive_shots==prior+1+int(i/12),"shot drift "+str(i))
	assert(night.drive_shots==prior+5 and is_equal_approx(b.capacitor.energy,54.),str([night.drive_shots,b.capacitor]))
	var remaining:float=store.energy
	var total:int=night.drive_shots
	state.player.vitals.hp=0.
	assert(c.finish_night({"enemy_power":5.}).ok)
	var report:Dictionary=state.cycle.last_report
	assert(report.drive.shots==total and is_equal_approx(report.drive.spent,total*1.2))
	assert(report.converted and report.downed and is_equal_approx(report.after,remaining-3.))
	print("DRIVE_REAL_FIXTURE_THRESHOLD_5SHOTS_DOWNED_PASS ",report.drive)

func run():
	await prepare_drive()
	automatic()
	settlement()
	await rejected()
	await clicks()
	shooting()
	print("RELAY_DRIVE_PASS")
	shell.request_exit()
