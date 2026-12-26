extends "res://tests/test_relay_drive.gd"
## 真实命中、搜刮与阶段结算。只固定人物位置、生命和出手时机。
const Bags=preload("res://scripts/relay/recovery_bags.gd")
const LastHit=preload("res://scripts/world/exploration/last_hit.gd")
var zone
var pawn
var attacker

func prepare_case(key:String):
	assert(c.create_world(331).ok)
	await mounted()
	bind()
	if key=="blast":
		for cargo in inv.items_in(state,"bag"):assert(inv.move(state,cargo.id,"warehouse").ok)
		await hotkey(KEY_F2)
		assert(c.begin_night("explore",true,"armory","entrance").ok)
	else:assert(c.depart("armory","entrance").ok)
	shell.queue_mount()
	await mounted()
	zone=shell.arena
	pawn=zone.player
	state=c.state
	for enemy in zone.targets:
		enemy.set_physics_process(false)
		if enemy.enemy_id==("a_barracks" if key=="melee" else "a_guard2"):attacker=enemy
	assert(is_instance_valid(attacker))
	pawn.position=zone.projection.logical_to_world(Vector2(920,1060))
	attacker.position=pawn.position+(Vector2.UP*30. if key=="melee" else Vector2.RIGHT*92.)
	await frames(8)
	state.player.combat.hurt_iframe=.25
	assert(pawn.receive_damage(1000.,Vector2.RIGHT).blocked)
	state.player.combat.hurt_iframe=0.
	assert(pawn.receive_damage(2.,Vector2.LEFT).hp_loss>0.)
	assert(not state.expedition.has("last_hit"))
	if key in ["search","melee","restore"]:
		zone.hud.open_inventory("workbench")
		await frames(8)
		assert(zone.hud.inventory_panel.visible and state.expedition.search.box_id=="workbench")
		if key=="melee":
			await hotkey(KEY_ESCAPE)
			assert(state.expedition.search.is_empty())
	state.player.combat.hurt_iframe=0.
	state.player.vitals.hp=1.5 if key!="blast" else .05

func verify_home(key:String):
	await frames(50)
	await mounted()
	bind()
	assert(not state.expedition.active and state.session.location=="base",key)
	var bag:=Bags.recent(state)
	assert(not bag.is_empty() and bag.has("last_hit"),key)
	var text:=Bags.recap(bag)
	var hud=shell.arena.get_node("Compound").get_child(-1)
	print("DEFEAT ",key," ",text," ",hud.lost_bag)
	assert(hud.last_hit==text and hud.recap_left>0. and "受击前" in text)
	assert(bag.last_hit.searching==(key=="search") and ("搜刮时" in text)==(key=="search"))
	assert(is_equal_approx(bag.last_hit.loss,.05 if key=="blast" else 1.5))
	match key:
		"search","restore":assert("右侧" in text and "子弹" in text)
		"melee":assert("上方" in text and "近身" in text)
		"blast":
			assert(state.day==2 and "榴弹" in text and "不足 0.1" in text)
			assert("未掉落" in hud.lost_bag and Bags.collect(state).is_empty())
		"unknown":assert("1.5" in text and not bag.last_hit.has("source") and not bag.last_hit.has("bearing"))
	var old:=bag.duplicate(true)
	old.erase("last_hit")
	assert(Bags.recap(old).is_empty())
	var copy:=state.duplicate(true)
	copy.cycle.failed=true
	assert(Bags.recent(copy).is_empty())
	copy.cycle.failed=false
	copy.day=bag.expires_day
	assert(Bags.recent(copy).is_empty())
	if key in ["search","blast"]:await snapshot(key)
	if key=="search":
		hud.recap_left=.01
		await frames(3)
		assert(hud.recap_left==0.)
		await snapshot("compact")
		assert(c.shutdown().ok and c.restore().ok)
		await mounted()
		bind()
		assert(Bags.recap(Bags.recent(state))==text)
		shell.show_departures(true)
		await frames(12)
		var preview=shell.rows.find_child("DispatchMap",true,false)
		for b in shell.rows.find_children("*","Button",true,false):
			if b.get_meta("entry","")=="entrance":b.grab_focus()
		await frames(8)
		assert(preview.tag.is_visible_in_tree() and text in preview.tag.tooltip_text)
		await hotkey(KEY_ESCAPE)
		assert(c.begin_night("explore",true,"armory","entrance").ok)
		shell.queue_mount()
		await mounted()
		assert(not c.state.expedition.has("last_hit") and Bags.recent(c.state).is_empty())
		assert(c.finish_exploration(false,[],"escape").ok)
		shell.queue_mount()
		await mounted()
		assert(Bags.recent(c.state).is_empty() and Bags.collect(c.state).armory.size()==1)
	print("LAST_HIT_PASS ",key)

func verify_bearings():
	var s:=state.duplicate(true)
	s.player.vitals.hp=0.
	s.expedition={"active":true,"map_id":"armory","search":{"box_id":"old"}}
	var expected:=["右侧","右下方","下方","左下方","左侧","左上方","上方","右上方"]
	for i in 8:
		var bag:={"map_id":"armory"}
		LastHit.remember(s,2.,"round",-Vector2.from_angle(i*PI/4.),"other")
		LastHit.settle(s,bag)
		assert(expected[i] in Bags.recap(bag) and "搜刮时" not in Bags.recap(bag))
		assert(not s.expedition.has("last_hit"))
	var elsewhere:={"map_id":"city"}
	LastHit.remember(s,3.,"melee",Vector2.ZERO,"")
	LastHit.settle(s,elsewhere)
	assert(elsewhere.size()==1)
	s.expedition.active=false
	LastHit.remember(s,4.,"round",Vector2.RIGHT,"")
	assert(not s.expedition.has("last_hit"))
	print("BEARINGS_AND_REGION_PASS")

func run():
	await start()
	verify_bearings()
	for key in ["search","melee","blast","unknown","restore"]:
		await prepare_case(key)
		match key:
			"search","melee","restore":
				attacker.resolve_attack(pawn.position)
				if key=="restore":
					assert(c.shutdown().ok and c.restore().ok)
					assert(not c.state.session.runtime.projectiles.is_empty())
					await mounted()
				if key=="melee":
					assert(state.player.vitals.hp<=0.)
					assert(pawn.receive_hostile_round(1000.,Vector2.LEFT).blocked)
			"blast":pawn.tactical.explode(pawn.position+Vector2(18,0))
			"unknown":
				state.expedition.search={"box_id":"workbench","elapsed":1.}
				pawn.receive_damage(9999.,Vector2.DOWN)
		await verify_home(key)
	print("RELAY_LAST_HIT_PASS ",root.size)
	shell.request_exit()
