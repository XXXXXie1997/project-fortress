extends "res://tests/test_relay_shutter.gd"
## The scene stays live. Drive the real buttons through the game's private viewport.
func choice(text:String)->Button:
	for b:Button in shell.rows.find_children("*","Button",true,false):
		if b.text.begins_with(text):return b
	assert(false,"missing switch "+text)
	return null

func move_over(b:Button):
	var p:Vector2=b.get_global_transform_with_canvas()*(b.size*.5)
	var event:=InputEventMouseMotion.new()
	event.global_position=p
	event.position=p
	game.push_input(event,true)
	await frames(4)
	return p

func activate(b:Button):
	var p:Vector2=await move_over(b)
	for down in [true,false]:
		var click:=InputEventMouseButton.new()
		click.position=p
		click.global_position=p
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=down
		game.push_input(click,true)
		await frames(4)
	await frames(9)

func open_controls():
	a.interact()
	await frames(12)
	assert(not paused and shell.panel.visible and shell.field_alert.visible)
	assert(shell.winch_active and shell.curtain.self_modulate.a==0.)
	var panel:Rect2=shell.panel.get_global_rect()
	var badge:Rect2=shell.field_alert.get_global_rect().grow_individual(0,18*shell.panel.scale.y,0,18*shell.panel.scale.y)
	var view:=Rect2(Vector2.ZERO,Vector2(game.size))
	assert(view.encloses(panel) and view.encloses(badge))
	assert(not panel.intersects(badge) and panel.position.y>view.size.y*.70)
	assert(choice("升门").size==choice("拆走").size)
	assert(choice("离开").has_focus())
	var console=shell.rows.get_child(0)
	var nameplate:Label=console.get_child(0)
	assert(nameplate.text=="工坊卷门" and nameplate.get_rect().end.y<choice("升门").position.y)
	for child in console.get_children():
		assert(console.get_global_rect().encloses(child.get_global_rect()))

func bag_rules()->bool:
	var trial:=state.duplicate(true)
	for item in inv.items_in(trial,"bag"):trial.items.erase(item.id)
	trial.containers.bag=InventoryService.container(1,2,2.)
	var before:=WorldState.encode(trial)
	assert(Winch.room_warning(trial,inv).is_empty() and before==WorldState.encode(trial))
	assert(Winch.choose(trial,inv,trial.expedition.id,"removed").ok)
	var drive:Dictionary=inv.items_in(trial,"bag").front()
	assert(drive.rotated and drive.definition_id=="drive")
	trial=state.duplicate(true)
	for item in inv.items_in(trial,"bag"):trial.items.erase(item.id)
	trial.containers.bag=InventoryService.container(2,2,100.)
	for cell in [[1,0],[0,1]]:
		var piece:Dictionary=inv.spawn(trial,"battery_basic","bag")
		assert(not piece.is_empty())
		piece.cell=cell
	before=WorldState.encode(trial)
	assert(Winch.room_warning(trial,inv).contains("相邻"))
	assert(not Winch.choose(trial,inv,trial.expedition.id,"removed").ok and before==WorldState.encode(trial))
	return true

func uses()->bool:
	var drive=preload("res://scripts/base/turret_drive.gd")
	var base:Dictionary=state.base.duplicate(true)
	assert(drive.usage(base,false).contains("先建") and drive.usage(base,true).contains("下个黄昏"))
	base.buildings["offline"]={"type":"turret","durability":0.}
	assert(drive.usage(base,false).contains("修好"))
	base.buildings["live"]={"type":"turret","durability":1.}
	assert(drive.usage(base,false).contains("费电") and drive.usage(base,true).contains("下个黄昏"))
	return true

func run():
	await armory()
	actor.handling.refocus()
	actor.position=w(1308,1128)
	await frames(14)
	assert(bag_rules() and uses())
	var limit:float=state.containers.bag.maximum_weight
	state.containers.bag.maximum_weight=inv.weight(state,"bag")+1.
	await open_controls()
	assert(choice("拆走").disabled and shell.status.text.contains("太重"))
	await activate(choice("拆走"))
	assert(shell.panel.visible and inv.count(state,"drive")==0)
	await activate(choice("离开"))
	assert(not shell.panel.visible and not state.expedition.maps.armory.has("shutter"))
	state.containers.bag.maximum_weight=limit
	await open_controls()
	assert(not choice("拆走").disabled)
	await move_over(choice("升门"))
	assert(shell.status.text.contains("惊动"))
	await move_over(choice("拆走"))
	assert(shell.status.text.contains("先建一座炮塔"))
	var remaining:float=actor.item().energy
	actor.receive_damage(14.,Vector2.LEFT)
	await frames(3)
	assert(shell.field_alert.recent>0. and shell.field_alert.health==state.player.vitals.hp)
	await activate(choice("拆走"))
	assert(not shell.panel.visible and state.expedition.maps.armory.shutter=="removed")
	assert(inv.count(state,"drive")==1 and is_equal_approx(actor.item().energy,remaining))
	assert(actor.handling.feedback.contains("先建一座炮塔"))
	var scale_factor:=preload("res://scripts/ui/pixel_layout.gd").ui_scale(Vector2(game.size))
	var center:Vector2=actor.get_global_transform_with_canvas().origin/scale_factor
	assert(actor.handling.notice_rect(center,scale_factor).size.x>256.)
	shell.show_pause()
	await frames(10)
	assert(not shell.winch_active and not shell.field_alert.visible and shell.curtain.self_modulate.a==1.)
	assert(shell.panel.get_global_rect().has_point(Vector2(game.size)*.5))
	shell.cancel_overlay()
	await frames(12)
	print("SWITCH_PANEL_LOAD_HOVER_DAMAGE_CANCEL_CLICK_PASS ",game.size)
	shell.request_exit()
