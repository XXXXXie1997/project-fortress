extends "res://tests/test_relay_lance.gd"
func w(x:float,y:float)->Vector2:return a.projection.logical_to_world(Vector2(x,y))

func graybox():
	var route:=w(1752,1128)
	var origin:=w(1056,1128)
	var inside:=w(1308,1128)
	assert(a.geometry.doors.has("vault") and not a.clear_line(w(1416,790),w(1416,610)))
	assert(a.clear_line(w(1056,1300),origin))
	assert(not a.clear_line(origin,route))
	var rim=a.find_path(w(1240,1350),route)
	var closed=a.find_path(inside,route)
	var entry=a.find_path(w(220,1660),origin)
	assert(not rim.is_empty() and not closed.is_empty() and not entry.is_empty())
	var shot=Body.player_ray(actor,origin-Body.TO_FLOOR,route-Body.TO_FLOOR)
	assert(shot.collider==a.geometry.shutter)
	a.geometry.open_shutter()
	await frames(2)
	var open=a.find_path(inside,route)
	assert(a.clear_line(origin,route) and not open.is_empty() and open.size()<closed.size())
	shot=Body.player_ray(actor,origin-Body.TO_FLOOR,route-Body.TO_FLOOR)
	assert(shot.collider.enemy_id=="a_fast")
	assert(a.geometry.doors.has("vault") and not a.clear_line(w(1416,790),w(1416,610)))
	print("GRAYBOX_PASS entry=",entry.size()," rim=",rim.size()," closed=",closed.size()," open=",open.size())
const Winch=preload("res://scripts/world/maps/shutter.gd")
const Tools=preload("res://scripts/world/maps/field_tools.gd")
func press_choice(label:String):
	for child in shell.rows.find_children("*","Button",true,false):
		if child is Button and child.text.begins_with(label):
			assert(child.visible)
			child.pressed.emit()
			return
	assert(false,"missing choice "+label)

func branches():
	var trip=state.expedition.id
	var t=state.duplicate(true)
	t.containers.bag.maximum_weight=0.
	var original:=WorldState.encode(t)
	assert(not Winch.choose(t,inv,trip,"removed").ok and WorldState.encode(t)==original)
	t=state.duplicate(true)
	t.containers.bag.width=1
	t.containers.bag.height=1
	original=WorldState.encode(t)
	assert(not Winch.choose(t,inv,trip,"removed").ok and WorldState.encode(t)==original)
	assert(not Winch.choose(state,inv,trip+1,"removed").ok)
	t=state.duplicate(true)
	assert(Winch.choose(t,inv,trip,"removed").ok and inv.count(t,"drive")==1)
	assert(not Winch.choose(t,inv,trip,"raised").ok and not Winch.choose(t,inv,trip,"removed").ok)
	var exp=c.services.exploration
	assert(exp.exit_map(t,"road") and exp.exit_map(t,"armory_road"))
	assert(t.expedition.maps.armory.shutter=="removed" and not Winch.choose(t,inv,trip,"raised").ok)
	assert(exp.finish(t,true,[7.,8.]).ok and inv.count(t,"drive")==0)
	assert(inv.count(t,"drive",t.world.exploration.death_bags.keys()[0])==1)
	print("BAG_WEIGHT_GRID_REPEAT_TRANSIT_LOSS_PASS")
	actor.position=w(1308,1128)
	await frames(8)
	assert(a.nearby().get("kind")=="shutter",str(a.nearby()))
	a.interact()
	await frames(10)
	assert(shell.panel.visible)
	press_choice("离开")
	await frames(10)
	assert(not shell.panel.visible and not state.expedition.maps.armory.has("shutter"))
	a.interact()
	await frames(8)
	press_choice("升门")
	await frames(15)
	assert(state.expedition.maps.armory.get("shutter")=="raised",str(shell.status.text))
	assert(not is_instance_valid(a.geometry.shutter) and stage.winch.lift==1.)
	assert(a.clear_line(actor.position,w(1752,1128)) and reports.count("shutter_raise")==1)
	for enemy in a.targets:
		if enemy.enemy_id=="a_fast":
			assert(enemy.record().mode=="investigate" and enemy.record().last_known==[252.,1254.],str(enemy.record().last_known))
	assert(not Winch.choose(state,inv,trip,"removed").ok)
	print("CANCEL_RAISE_NOISE_PASS")

func plans():
	var exp=c.services.exploration
	var cabinet=exp.box(state,"range_cabinet")
	var t=state.duplicate(true)
	assert(exp.open_search(t,"range_cabinet"))
	exp.tick_search(t,1.)
	assert(exp.take_all(t,"range_cabinet").size()==1 and inv.count(t,"lance_plan")==1)
	var copy=t.duplicate(true)
	assert(exp.finish(copy,true,[300,1200]).ok)
	assert(exp.start(copy,"armory","entrance","night"))
	assert(exp.plan_location(copy,"lance_plan").contains("遗物袋"))
	assert(inv.items_in(copy,exp.box(copy,"range_cabinet").container_id).is_empty())
	assert(exp.finish(copy,true,[0,0]).ok)
	copy.day+=4
	exp.expire(copy,copy.day)
	assert(exp.start(copy,"armory","entrance","day"))
	assert(inv.items_in(copy,exp.box(copy,"range_cabinet").container_id).size()==1)
	assert(exp.finish(t,false,[],3,"escape").ok)
	t.phase="dusk"
	var shop=c.services.workstation
	var paper:String=inv.items_in(t,"bag").filter(func(e):return e.definition_id=="lance_plan")[0].id
	assert(inv.spawn(t,"scrap","warehouse",24).size()>0)
	t.base.energy_store.energy=100.
	assert(not shop.craft(t,Station,"lance",1) and not c.services.production.order(t,Station,"lance",1))
	assert(shop.modify(t,Station,paper,"study"))
	assert(not shop.modify(t,Station,paper,"study") and not t.items.has(paper) and t.base.technology.has("lance"))
	assert(shop.craft(t,Station,"lance",1) and t.base.energy_store.energy==76.)
	assert(exp.start(t,"armory","entrance","night"))
	assert(inv.items_in(t,exp.box(t,"range_cabinet").container_id)[0].definition_id=="rattle")
	print("BLUEPRINT_LOST_REPLACED_LEARNED_RECIPE_PASS ",cabinet.container_id)

func throw_test():
	var origin:=w(1308,1128)
	actor.position=origin
	var p:=origin+Vector2(-120,0)
	assert(not inv.spawn(state,"rattle","bag",2).is_empty())
	state.player.quick[2]="rattle"
	assert(not Tools.toss(a,w(1500,1128)))
	assert(not Tools.toss(a,origin-Vector2(400,0)))
	assert(inv.count(state,"rattle")==2)
	place(line[0],p+Vector2(31,0))
	place(line[1],p-Vector2(41,0))
	line[1].record().alerted=true
	line[1].record().mode="attack"
	var old=line[1].record().last_known.duplicate()
	point(p-origin)
	await frames(9)
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.physical_keycode=KEY_3
		event.keycode=KEY_3
		event.pressed=down
		game.push_input(event,true)
	await frames(2)
	assert(actor.handling.throw_map=="armory")
	click(MOUSE_BUTTON_RIGHT)
	await frames(3)
	assert(actor.handling.throw_map=="" and inv.count(state,"rattle")==2)
	actor.handling.prepare_throw()
	click(MOUSE_BUTTON_LEFT)
	await frames(22)
	assert(inv.count(state,"rattle")==1 and reports.count("rattle")==1,str([reports,actor.handling.feedback]))
	assert(line[0].record().mode=="investigate" and line[1].record().last_known==old)
	var resumed:=WorldState.decode(WorldState.encode(state))
	assert(resumed.expedition.maps.armory.decoys[0].count==1)
	await frames(58)
	assert(reports.count("rattle")==2 and not state.expedition.maps.armory.has("decoys"))
	assert(not reports.has("shot_rifle"))
	print("DECOY_CANCEL_BLOCKED_TWO_SOUNDS_NO_AGGRO_RESET_PASS")

func click(which:MouseButton):
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=which
		event.pressed=down
		event.position=game.get_mouse_position()
		game.push_input(event,true)

func run():
	await armory()
	await graybox()
	await a.rebuild_map()
	await frames(10)
	stage=a.geometry.scenery.stage
	for enemy in a.targets:enemy.set_physics_process(false)
	await plans()
	await throw_test()
	await branches()
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	await frames(6)
	assert(c.state.expedition.maps.armory.shutter=="raised" and not is_instance_valid(shell.arena.geometry.shutter))
	assert(shell.arena.geometry.doors.has("vault"))
	print("SHUTTER_RELOAD_PASS")
	shell.request_exit()
