extends "res://tests/test_relay_impacts.gd"
## 固定位置，走真实出刀、战场受击和反馈。对照同挥中两名方向相反的敌人。
const Guard=preload("res://scripts/combat/front_guard.gd")
var other
var fx
var first_id:String

func put(unit,delta:Vector2,face:Vector2):
	unit.position=actor.position+delta
	unit.velocity=Vector2.ZERO
	unit.push=Vector2.ZERO
	var r:Dictionary=unit.record()
	r.position=[unit.position.x,unit.position.y]
	r.guard=[face.x,face.y]
	r.attack_left=0.
	r.armor.durability=0.
	r.vitals.hp=100.
	r.action.dodge_left=0.
	unit.art_visual.facing=face

func ready_swing(kind:String,charge:float=3.,durability:float=100.):
	if actor.item().definition_id!=kind and kind=="trade_blade" and not first_id.is_empty():
		var old:String=actor.item().id
		assert(inv.equip(state,first_id,"weapon_1").ok)
		assert(inv.move(state,old,"warehouse").ok)
	else:equip(kind)
	if kind=="trade_blade":first_id=actor.item().id
	actor.item().energy=charge
	actor.item().durability=durability
	var combat:Dictionary=state.player.combat
	combat.stamina=100.
	combat.exhausted=false
	actor.cooldown=0.
	actor.handling.impacts.clear()
	point(Vector2(150,-27))
	await frames(6)
	sounds.clear()

func snapshot(tag:String):
	var out:=OS.get_environment("CHECKROOT")
	if out.is_empty():return
	await RenderingServer.frame_post_draw
	game.get_texture().get_image().save_png(out+"/"+tag+".png")

func focus_guard():
	actor.handling.blur()
	Input.action_press("fire")
	await frames(2)
	assert(actor.handling.focus_lost and actor.item().energy==3. and actor.cooldown==0.)
	actor.handling.refocus()
	await frames(2)
	assert(actor.handling.held and actor.item().energy==3. and actor.cooldown==0.)
	Input.action_release("fire")
	await frames(2)
	assert(actor.item().durability==100. and fx.contacts.is_empty())
	print("BLADE_BLUR_HELD_RELEASE_PASS")

func swing_once():
	# Simulate focus in this isolated input harness, never take OS focus.
	if actor.handling.focus_lost:
		print("BLADE_SIMULATED_REFOCUS")
		actor.handling.refocus()
	assert(not shell.interface_open())
	Input.action_press("fire")
	await frames(1)
	Input.action_release("fire")
	await frames(2)

func angles():
	var grid:GridProjection=shell.arena.projection
	for step in 8:
		var face:=Vector2.from_angle(step*PI/4.)
		for degrees in [-120.,-60.01,-60.,-45.,0.,45.,60.,60.01,90.,180.]:
			var hit:=grid.logical_vector_to_world(Guard.ground(grid,face).rotated(deg_to_rad(degrees)))
			assert(Guard.behind(grid,face,hit,120.)==(absf(degrees)<=60.),str([face,degrees]))
		assert(not Guard.behind(grid,Vector2.ZERO,face,120.))
		assert(not Guard.behind(grid,face,Vector2.ZERO,120.))
	print("REAR_8_HEADINGS_PROJECTION_PASS")

func ordinary():
	put(other,Vector2(-140,0),Vector2.LEFT)
	for row in [["trade_blade",3.,100.,Vector2.LEFT,24.],
			["trade_blade",3.,100.,Vector2.DOWN,24.],
			["trade_blade",2.99,100.,Vector2.RIGHT,12.],
			["trade_blade",0.,100.,Vector2.RIGHT,12.],
			["trade_blade",3.,19.,Vector2.RIGHT,27.3],
			["trade_blade",3.,20.,Vector2.RIGHT,42.],
			["trade_blade",3.,.1,Vector2.RIGHT,27.3],
			["trade_blade",3.,0.,Vector2.RIGHT,0.],
			["energy_blade",3.,100.,Vector2.RIGHT,24.],
			["knife_basic",0.,100.,Vector2.RIGHT,12.]]:
		put(victim,Vector2.RIGHT*54.,row[3])
		await ready_swing(row[0],row[1],row[2])
		assert(victim.art_visual.facing.is_equal_approx(row[3]))
		await swing_once()
		var loss:float=100.-victim.record().vitals.hp
		assert(is_equal_approx(loss,row[4]),str([row,loss]))
		assert(sounds.has("blade_rear")==(row[4]>24.))
		assert(is_equal_approx(actor.item().energy,row[1] if row[1]<3. or row[2]<=0. else 0.))
		if row[3]==Vector2.LEFT:await snapshot("front")
		if row[2]==20.:await snapshot("rear")
		print("BLADE_SAMPLE ",row[0]," face=",row[3]," energy=",row[1]," condition=",row[2]," hp_loss=",loss)
	print("FRONT_SIDE_WORN_EMPTY_ORDINARY_PASS")

func edges():
	for which in ["windup","guard","evasion","barrier","out","behind_player","exhausted","kill","blocked_hit","recovery"]:
		put(victim,Vector2.RIGHT*54.,Vector2.RIGHT)
		var data:Dictionary=victim.record()
		var old_kind:String=victim.kind
		var old_spec:Dictionary=victim.spec
		var expected:=0.
		match which:
			"windup":
				data.attack_left=.3
				data.attack_position=[actor.position.x,actor.position.y]
				expected=24.
			"guard":
				victim.kind="pavise"
				victim.spec=shell.arena.ai_config.types.pavise
				data.armor.durability=60.
				expected=42.
			"evasion":data.action.dodge_left=.4
			"barrier":barrier.position=actor.position+Vector2.RIGHT*30.
			"out":put(victim,Vector2.RIGHT*104.,Vector2.RIGHT)
			"behind_player":put(victim,Vector2.LEFT*48.,Vector2.LEFT)
			"kill":data.vitals.hp=40.;expected=40.
			"blocked_hit":data.vitals.hp=0.
			"recovery":data.cooldown=.7;expected=42.
		await ready_swing("trade_blade")
		data=victim.record()
		if which=="exhausted":
			state.player.combat.stamina=0.
			state.player.combat.exhausted=true
		var hp:float=data.vitals.hp
		await swing_once()
		assert(is_equal_approx(hp-data.vitals.hp,expected),str([which,hp,data.vitals.hp,expected]))
		assert(sounds.has("blade_rear")==(expected>24.),str([which,sounds]))
		if expected==0.:assert(fx.contacts.is_empty())
		if which=="guard":assert(data.armor.durability==60.)
		if which=="exhausted":assert(actor.item().energy==3. and actor.item().durability==100.)
		if which=="barrier":barrier.position=actor.position+Vector2.RIGHT*88.
		if which=="kill":
			assert(sounds.has("hit_final"))
			# 余下试验换用仍存活的敌人，不复活已结算的实例。
			victim=shell.arena.targets[2]
			continue
		victim.kind=old_kind
		victim.spec=old_spec
	print("WINDUP_PAVISE_DODGE_WALL_RANGE_MISS_EXHAUSTION_LETHAL_PASS")

func thrust():
	# 用攻击方向和受迫位移相反的静止对象，验证退让不会改变背击。
	put(victim,Vector2.RIGHT*54.,Vector2.LEFT)
	victim.record().attack_left=0.
	victim.record().cooldown=.9
	victim.record().mode="idle"
	victim.record().alerted=false
	victim.record().meter=0.
	victim.push=Vector2.RIGHT*25.
	victim._physics_process(1./60.)
	await frames(2)
	assert(victim.art_visual.facing==Vector2.LEFT)
	var restored:Dictionary=WorldState.decode(WorldState.encode(state))
	var book:Dictionary=restored.expedition.maps[restored.expedition.map_id].enemies
	assert(Guard.facing(book[victim.enemy_id].ai)==Vector2.LEFT)
	print("REAR_PUSH_AND_RESTORE_PASS")

func run():
	await field()
	fx=actor.handling.impacts.fx
	other=shell.arena.targets[1]
	put(victim,Vector2(53,-15),Vector2.RIGHT)
	put(other,Vector2(54,15),Vector2.LEFT)
	await ready_swing("trade_blade")
	await focus_guard()
	await swing_once()
	var losses:=[100.-victim.record().vitals.hp,100.-other.record().vitals.hp]
	print("DUAL_SWING ",losses," charge=",actor.item().energy," durability=",actor.item().durability," stamina=",state.player.combat.stamina," sounds=",sounds)
	assert(losses==[42.,24.],str(losses))
	assert(actor.item().energy==0. and is_equal_approx(actor.item().durability,99.75))
	assert(state.player.combat.stamina==88.)
	assert(fx.contacts.size()==2 and fx.contacts[0].volley==fx.contacts[1].volley)
	assert(fx.contacts[0].rear and not fx.contacts[1].rear and sounds.count("blade_rear")==1)
	await snapshot("double")
	print("REAR_DOUBLE_PASS")
	angles()
	await ordinary()
	await thrust()
	shell.preferences.set_value("video","low_flash",true)
	shell.preferences.set_value("video","low_particles",true)
	await edges()
	assert(fx.reduced and fx.dim)
	await snapshot("dim")
	await frames(48)
	assert(fx.contacts.is_empty() and fx.pending.is_empty())
	print("REAR_COMBAT_PASS")
	shell.request_exit()
