extends "res://tests/test_relay_drive.gd"
## Forecasts must agree with the real fixture, not just with each other.

func photo(tag:String):
	await frames(14)
	assert(root.get_visible_rect().encloses(shell.panel.get_global_rect()))
	if DisplayServer.get_name()=="headless" or OS.get_environment("CHECKROOT").is_empty():return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("CHECKROOT")+"/"+tag+".png")

func inspect_capacitors():
	var initial:Dictionary=state.base.buildings[tower]
	assert(not initial.has("capacitor"))
	var empty:=Board.capacitor_view(initial,6.)
	assert(empty.needed==60. and empty.short==54. and not initial.has("capacitor"))
	for args in [[1.19,false,1,0],[1.2,false,1,1],[12.,false,12,10],[12.,true,0,0],[60.,false,60,50]]:
		var cap:={"energy":args[0],"capacity":60.,"charging":args[1]}
		var view:=Board.capacitor_view({"capacitor":cap},0.)
		assert(view.normal==args[2] and view.shots==args[3])
		assert(is_equal_approx(view.short,60.-cap.energy if view.shots==0 else 0.))
	var legacy:={"capacitor":{"energy":12.,"capacity":60.}}
	assert(Board.capacitor_view(legacy,48.).needed==48. and not legacy.capacitor.has("charging"))
	print("CAPACITOR_READONLY_PASS")

func overview():
	return shell.rows.find_children("*","Control",true,false).filter(func(x):return x is Board)[0]

func double_setup()->Dictionary:
	var t:=baseline.duplicate(true)
	var other:String=c.services.building.build(t,"turret",[18,11],Rect2i(0,0,24,18))
	assert(not other.is_empty())
	t.base.buildings[other].capacitor={"energy":12.,"capacity":60.,"charging":false}
	t.base.energy_store.energy=0.
	return {"state":t,"other":other}

func inspect_selection():
	var pair:=double_setup()
	await branch(pair.state)
	await hotkey(KEY_F1)
	await frames(15)
	var sketch=overview()
	var before:=WorldState.encode(state)
	await click_at(sketch.get_global_transform_with_canvas()*Vector2(40,38))
	await frames(12)
	assert(is_instance_valid(sketch) and WorldState.encode(state)==before)
	await click_at(sketch.get_global_transform_with_canvas()*sketch.dots[pair.other])
	await frames(15)
	var board=shell.rows.get_child(0)
	assert(board is Board and board.mode=="manual" and board.offer.tower==pair.other)
	assert(board.charge.shots==10 and board.charge.normal==12 and board.updated.power==0.)
	assert(board.coverage.size()==Board.Rays and not board.is_physics_processing())
	await photo("stored")
	var from:Vector2=board.positions[pair.other]
	var clip:=0
	var full:=0
	for p in board.coverage:
		var reach:=from.distance_to((p-board.center)/board.ratio)
		assert(reach>0. and reach<360.01)
		if reach<350.:clip+=1
		if absf(reach-360.)<.01:full+=1
	assert(clip>0 and full>0)
	var toward:Vector2=board.positions[tower]-from
	var blocked:Vector2=board.center+(from+toward.normalized()*minf(350.,toward.length()+64.))*board.ratio
	assert(not Geometry2D.is_point_in_polygon(blocked,board.coverage))
	await click_at(board.get_global_transform_with_canvas()*board.dots[tower])
	await frames(8)
	assert(board.offer.tower==tower and board.charge.short==60. and board.coverage.size()==Board.Rays)
	assert(WorldState.encode(state)==before)
	await photo("empty")
	# Only capacitor status changed. The automatic quote and inventory are unchanged.
	state.base.buildings[tower].capacitor={"energy":24.,"capacity":60.,"charging":false}
	await press(board.install)
	await frames(8)
	assert(is_instance_valid(board) and board.charge.shots==20 and shell.status.text.contains("塔内电量已变"))
	await press(board.back)
	await frames(8)
	assert(shell.rows.get_child(1).drive.is_empty() and state.items.has(part))
	await hotkey(KEY_ESCAPE)
	print("TOWER_SELECTION_PASS clipped=",clip," clear=",full)

func inspect_fee():
	var pair:=double_setup()
	var t:Dictionary=pair.state
	t.world.get_or_add("story",{})["clinic"]={"day":1,"period":"day"}
	t.base.energy_store.energy=66.
	await branch(t)
	await hotkey(KEY_F1)
	await press(find_button(shell.rows,"收录"))
	await frames(12)
	var board=await show_board()
	assert(board.charge.short==6. and board.updated.usable==54.)
	await photo("paid")
	await press(board.install)
	await frames(12)
	assert(shell.rows.find_children("*","Label",true,false).any(func(lbl):return lbl.text.contains("还缺 6 电")))
	await photo("mounted")
	await press(find_button(shell.rows,"取消收录"))
	await frames(12)
	assert(shell.rows.find_children("*","Label",true,false).any(func(lbl):return lbl.text.contains("多塔共用")))
	assert(state.items.has(part) and state.base.energy_store.energy==66.)
	await hotkey(KEY_ESCAPE)
	t.base.energy_store.energy=6.
	await branch(t)
	await hotkey(KEY_F2)
	board=await show_board()
	assert(board.mode=="rest" and board.coverage.is_empty() and board.updated.power<board.old.power)
	var forecast:Dictionary=board.updated.duplicate(true)
	await click_at(board.get_global_transform_with_canvas()*board.dots[pair.other])
	await frames(8)
	assert(board.offer.tower==pair.other and board.coverage.is_empty() and board.updated==forecast)
	await photo("automatic")
	await press(board.back)
	await frames(10)
	await hotkey(KEY_ESCAPE)
	print("TOWER_FEE_AUTO_PASS")

func blocked_spot():
	var pair:=double_setup()
	var t:Dictionary=pair.state
	t.base.buildings[pair.other].durability=0.
	t.base.energy_store.energy=200.
	for b in t.base.buildings.values():
		if b.type=="warehouse":b.durability=0.
	await branch(t)
	await hotkey(KEY_F1)
	await frames(12)
	var sketch=overview()
	var before:=WorldState.encode(state)
	await click_at(sketch.get_global_transform_with_canvas()*sketch.dots[pair.other])
	await frames(12)
	assert(is_instance_valid(sketch) and WorldState.encode(state)==before)
	var board=await show_board()
	assert(board.towers.size()==1 and board.updated.usable==0. and board.updated.store==200.)
	assert(board.charge.short==60.)
	await photo("broken")
	await press(board.back)
	await frames(12)
	await hotkey(KEY_ESCAPE)
	print("TOWER_BROKEN_PASS")

func actual(stored:bool):
	var t:=baseline.duplicate(true)
	t.base.energy_store.energy=0. if stored else 6.
	if stored:t.base.buildings[tower].capacitor={"energy":12.,"capacity":60.,"charging":false}
	await branch(t)
	await hotkey(KEY_F1)
	var board=await show_board()
	var shown:int=board.charge.shots
	var origin:Vector2=board.positions[tower]
	var predicted:PackedVector2Array=board.coverage
	var center:Vector2=board.center
	var scale:float=board.ratio
	if not stored:await photo("low")
	await press(board.install)
	await frames(12)
	await press(find_button(shell.rows,"确认行动"))
	await mounted()
	var arena=shell.arena
	var gun
	for f in arena.fixtures:
		if f.id==tower:gun=f
	assert(gun!=null and origin==gun.position)
	gun.set_physics_process(false)
	for enemy in arena.targets:
		enemy.set_physics_process(false)
		enemy.position=origin+Vector2(600,0)
	var actor=arena.targets[0]
	var checks:=0
	var misses:=0
	for i in 24:
		for distance in [160.,340.,375.]:
			actor.position=origin+Vector2.from_angle(TAU*i/24.)*distance
			var visible:bool=arena.nearest_enemy(origin,360)==actor
			assert(Geometry2D.is_point_in_polygon(center+actor.position*scale,predicted)==visible)
			checks+=1
			if not visible:misses+=1
	assert(misses>24 and misses<checks)
	actor.position=gun.position+Vector2(160,0)
	assert(arena.nearest_enemy(gun.position,360)==actor)
	for i in 300:gun._physics_process(1./60.)
	assert(state.cycle.night.get("drive_shots",0)==shown and shown==(10 if stored else 0))
	assert(gun.data().capacitor.charging and state.base.energy_store.energy==0.)
	print("TOWER_LIVE_PASS shots=",shown," rays=",checks," misses=",misses)

func run():
	await prepare_drive()
	inspect_capacitors()
	await inspect_selection()
	await inspect_fee()
	await blocked_spot()
	await actual(false)
	await actual(true)
	print("TOWER_POWER_VIEW_PASS")
	shell.request_exit()
