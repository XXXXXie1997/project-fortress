extends "res://tests/test_relay_pack.gd"
## Real hit resolution and inventory input. Fix enemy timing separately from live route tests.
var hero
var view
var area

func fresh_hit(source:String,direction:Vector2,amount:=3.)->Dictionary:
	state.player.combat.hurt_iframe=0.
	return hero.receive_attack({"damage":amount,"penetration":2.,"source":source},direction,source=="self_blast")

func held_drop():
	var battery:String=inv.items_in(state,"bag").filter(func(i):return i.is_battery)[0].id
	var at:=item(battery)
	var to:=tile(5,2,Vector2(inv.dimensions(state.items[battery]))*32)
	var button:=InputEventMouseButton.new()
	button.button_index=MOUSE_BUTTON_LEFT
	button.position=at
	button.pressed=true
	root.push_input(button,true)
	await process_frame
	for i in range(1,13):
		var move:=InputEventMouseMotion.new()
		move.position=at.lerp(to,i/12.)
		move.button_mask=MOUSE_BUTTON_MASK_LEFT
		root.push_input(move,true)
		await process_frame
		if i==6:
			assert(p.gesture.get("id")==battery and p.gesture.dragging)
			var result:=fresh_hit("round",Vector2.LEFT,5.)
			assert(view.recent_hit.side==0 and view.recent_hit.hp==result.hp_loss)
			assert(view.recent_hit.armor==result.armor_loss and p.gesture.id==battery)
			await snapshot("drag")
	button.position=to
	button.pressed=false
	root.push_input(button,true)
	await frames()
	assert(p.gesture.is_empty() and state.items[battery].cell==[5,2])
	print("PACK_HIT_DRAG_PASS")

func run():
	if DisplayServer.get_name()=="headless":root.size=Vector2i(640,360)
	shell=load("res://scenes/relay/main.tscn").instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://pack-hit-%d"%Time.get_ticks_usec())
	assert(c.create_world(206).ok)
	await mounted()
	shell.preferences.set_value("video","low_flash",true)
	inv=c.services.inventory
	p=shell.arena.management.inventory_panel
	await open()
	assert(p.at_base and p.presentation.recent_hit.is_empty())
	await dismiss()
	assert(c.depart("armory","entrance").ok)
	shell.queue_mount()
	await mounted()
	state=c.state
	area=shell.arena
	hero=area.player
	for enemy in area.targets:enemy.set_physics_process(false)
	hero.position=area.projection.logical_to_world(Vector2(920,1060))
	await frames(8)
	fresh_hit("melee",Vector2.RIGHT)
	area.hud.open_inventory("workbench")
	await frames(9)
	p=area.hud.inventory_panel
	view=p.presentation
	assert(hero.handling.impacts.fx.dim and view.recent_hit.is_empty())
	assert(view.loss_text(10.)=="-10" and view.loss_text(10.45)=="-10.45" and view.loss_text(5.7)=="-5.7")
	assert(p.visible and not paused and hero.inventory_movement_locked)
	var result:=fresh_hit("melee",Vector2(1,1),12.)
	assert(result.hp_loss>0 and result.armor_loss>0 and view.recent_hit.side==5)
	assert(is_equal_approx(view.recent_hit.hp,result.hp_loss) and is_equal_approx(view.recent_hit.armor,result.armor_loss))
	var before:Dictionary=view.recent_hit.duplicate()
	var blocked:Dictionary=hero.receive_hostile_round(35.,Vector2.RIGHT)
	assert(blocked.blocked and view.recent_hit==before)
	await frames(6)
	await snapshot("melee")
	for side in 8:
		fresh_hit("round",-Vector2.from_angle(side*PI/4.))
		assert(view.recent_hit.side==side)
		await process_frame
	assert(not state.expedition.has("last_hit"))
	await snapshot("round")
	assert(p.visible and state.expedition.search.box_id=="workbench")
	print("PACK_HIT_SIDES_PASS")
	await held_drop()
	assert(view.hit_left>0.)
	p.fail_transfer("无法放置，格子已被占用或超出边界")
	await frames()
	assert(p.feedback.visible and p.feedback.text.contains("无法放置") and view.hit_left>0.)
	await snapshot("conflict")
	p.close_panel()
	assert(view.recent_hit.is_empty() and view.hit_left==0.)
	area.hud.open_inventory("workbench")
	await frames(9)
	assert(view.recent_hit.is_empty())
	# Only the fixture lowers the minimum armor penetration to reach this boundary.
	var saved:float=area.config.minimum_damage_fraction
	area.config.minimum_damage_fraction=0.
	state.player.combat.hurt_iframe=0.
	var plate:Dictionary=hero.receive_attack({"damage":1.,"penetration":0.,"source":"round"},Vector2.DOWN)
	area.config.minimum_damage_fraction=saved
	assert(plate.hp_loss==0. and plate.armor_loss>0. and view.recent_hit.hp==0. and view.recent_hit.armor==plate.armor_loss)
	await snapshot("armor")
	fresh_hit("self_blast",Vector2.DOWN)
	assert(view.recent_hit.side==-1 and view.recent_hit.title.contains("自己"))
	await snapshot("blast")
	fresh_hit("",Vector2.LEFT)
	assert(view.recent_hit.side==-1 and view.recent_hit.title=="遭到攻击")
	await frames(116)
	assert(p.visible and view.recent_hit.is_empty() and view.hit_left==0.)
	assert(p.visible_items(p.remote_location()).size()==2)
	var count:=inv.count(state,"scrap","bag")
	fresh_hit("round",Vector2(0,-1))
	await press(p.loot_take)
	assert(p.visible and view.hit_left>0. and inv.count(state,"scrap","bag")==count+8)
	await dismiss()
	assert(view.recent_hit.is_empty() and not hero.inventory_movement_locked)
	area.hud.open_inventory()
	await frames(10)
	assert(p.box_id.is_empty() and not p.at_base and view.hit_left==0.)
	fresh_hit("melee",Vector2.ZERO)
	assert(view.recent_hit.side==-1)
	assert(c.finish_exploration(false,[],"escape").ok)
	shell.queue_mount()
	await mounted()
	p=shell.arena.management.inventory_panel
	await open()
	assert(p.at_base and p.presentation.recent_hit.is_empty())
	await dismiss()
	print("PACK_HIT_LIFETIME_PASS")
	shell.request_exit()
