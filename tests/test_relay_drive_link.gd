extends "res://tests/test_relay_drive.gd"
const Status=preload("res://scripts/relay/tower_status.gd")
const Morning=preload("res://scripts/relay/morning_view.gd")
var area
var hud
var other:String
var first
var second

func snap(tag:String):
	await frames(12)
	if DisplayServer.get_name()=="headless" or OS.get_environment("CHECKROOT").is_empty():return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("CHECKROOT")+"/"+tag+".png")

func prepare_pair():
	var t:=baseline.duplicate(true)
	other=c.services.building.build(t,"turret",[15,9],Rect2i(0,0,24,18))
	assert(not other.is_empty())
	t.base.buildings[tower].capacitor={"energy":12.,"capacity":60.,"charging":false}
	t.base.buildings[other].capacitor={"energy":12.,"capacity":60.,"charging":true}
	t.base.energy_store.energy=0.
	await branch(t)
	await hotkey(KEY_F1)
	var board=await show_board()
	await press(board.install)
	await frames(12)
	await press(find_button(shell.rows,"确认行动"))
	await mounted()
	area=shell.arena
	hud=area.get_node("Compound").get_child(-1)
	assert(area.running and state.cycle.night.snapshot.drive.tower==tower)
	for unit in area.fixtures:
		if unit.id==tower:first=unit
		elif unit.id==other:second=unit
	if not is_instance_valid(first) or not is_instance_valid(second):assert(false)
	for unit in [first,second]:unit.set_physics_process(false)
	for enemy in area.targets:
		enemy.set_physics_process(false)
		enemy.position=first.position+Vector2(475,0)
	area.player.position=first.position+Vector2(-105,96)
	await frames(24)
	assert(first.data().capacitor.energy==12. and second.data().capacitor.energy==12.)
	assert(state.base.energy_store.energy==0.)

func hover(point:Vector2):
	if DisplayServer.get_name()!="headless" and not area.hud.full_map:
		Input.warp_mouse(root.get_stretch_transform()*point)
		await frames(6)
	var motion:=InputEventMouseMotion.new()
	motion.position=point
	motion.global_position=point
	root.push_input(motion,true)
	await frames(7)

func test_indicators():
	var saved:=WorldState.encode(state)
	var one:=Status.read(first.data(),true,false)
	var two:=Status.read(second.data(),false,false)
	assert(Status.assigned(state)==tower)
	assert(one.short=="10 发" and not one.blocked and not one.charge)
	assert(two.short=="20%" and two.blocked and two.charge)
	var small:Dictionary=first.data().duplicate(true)
	small.capacitor.energy=1.19
	assert(Status.read(small,true,false).blocked and Status.read(small,false,false).short=="1 发")
	small.capacitor.energy=1.2
	assert(Status.read(small,true,false).short=="1 发")
	small.capacitor.charging=true
	assert(Status.read(small,true,true).charge and not Status.read(small,true,true).blocked)
	assert(Status.read(small,true,false).detail.contains("断电"))
	assert(WorldState.encode(state)==saved)
	var cursor:Vector2=root.get_mouse_position()
	await snap("twins")
	if DisplayServer.get_name()!="headless":
		var targets:Dictionary=hud.markers.tower_pins
		assert(targets.size()==2 and targets[tower].label.contains("10 发") and targets[other].label.contains("断电"))
		assert(not targets[tower].rect.intersects(targets[other].rect))
		for id in [tower,other]:
			await hover(hud.get_global_transform_with_canvas()*targets[id].rect.get_center())
			print("HOVER ",id," ",hud.explanation," pointer=",hud.pointer," pin=",targets[id])
			assert(hud.explanation.contains("#07" if id==tower else "#08"))
		assert(hud.drive_dot.is_finite())
		await hover(hud.get_global_transform_with_canvas()*hud.drive_dot)
		assert(hud.explanation.contains("#07") and hud.explanation.contains("装匣"))
		await snap("minimap")
		Input.warp_mouse(root.get_stretch_transform()*cursor)
	await hotkey(KEY_M)
	var map=area.hud.navigator
	assert(map.visible)
	for gun in [first,second]:
		await hover(map.get_global_transform_with_canvas()*map.at(gun.position))
		assert(map.hovered_id==gun.id)
		assert(map.facility_detail.contains("装匣") if gun==first else map.facility_detail.contains("断电"))
		if gun==first:await snap("live-map")
	await hotkey(KEY_ESCAPE)
	assert(not map.visible)
	print("TOWER_MARKS_PASS")

func fire_once():
	var actor=area.targets[0]
	actor.position=first.position+Vector2(155,0)
	assert(area.nearest_enemy(first.position,360)==actor)
	first._physics_process(1./60.)
	assert(state.cycle.night.drive_shots==1)
	assert(Status.read(first.data(),true,false).short=="9 发")
	area.queue.clear()
	for enemy in area.targets:enemy.record().vitals.hp=0.
	await frames(6)
	await mounted()
	bind()
	assert(state.phase=="morning" and Status.assigned(state).is_empty())
	assert(state.cycle.last_report.damage.is_empty())
	assert(state.cycle.last_report.drive.shots==1 and is_equal_approx(state.cycle.last_report.drive.spent,1.2))
	print("TOWER_SHOT_SETTLED_PASS")

func link_button()->Button:
	shell.show_report()
	await frames(12)
	assert(shell.panel.visible and root.get_visible_rect().encloses(shell.panel.get_global_rect()))
	var link:Button=shell.rows.find_child("DriveTower",true,false)
	assert(is_instance_valid(link) and link.text.contains("#07"))
	var row:=link.get_parent()
	assert(shell.panel.get_global_rect().encloses(row.get_global_rect()))
	assert(row.get_child(1).text.contains("电容用电 1.2") or state.cycle.last_report.mode!="manual" or state.cycle.last_report.converted)
	return link

func follow():
	var link:=await link_button()
	assert(not link.disabled)
	var row=weakref(link.get_parent())
	var report:Dictionary=state.cycle.last_report
	var snapshot:=report.duplicate(true)
	var map=shell.arena.hud.navigator
	await snap("report")
	await press(link)
	await frames(12)
	assert(map.visible and map.pinned==tower and map.pinned_facility().id==tower)
	await snap("intact")
	await hotkey(KEY_ESCAPE)
	var bounds:=Rect2i(0,0,24,18)
	assert(c.services.building.move(state,tower,[8,10],bounds))
	await frames(8)
	link=await link_button()
	Morning.locate_drive(shell,report.id,{"id":tower,"type":"turret"},row)
	assert(not map.visible and shell.panel.visible)
	await press(link)
	await frames(10)
	assert(map.visible and map.pinned==tower and map.pinned_facility().cell==[8,10])
	assert(map.groups.turret.any(func(unit):return unit.id==tower and unit.logical_rect.position==Vector2(384,480)))
	assert(report==snapshot and report.drive.cell==[13,7])
	await click_at(map.get_global_transform_with_canvas()*map.Inspect.get_center())
	await frames(10)
	assert(shell.arena.management.selected_building==tower)
	await hotkey(KEY_ESCAPE)
	link=await link_button()
	assert(c.services.building.demolish(state,tower))
	assert(not inv.spawn(state,"scrap","warehouse",10).is_empty())
	var replacement:String=c.services.building.build(state,"turret",[8,10],bounds)
	assert(not replacement.is_empty() and replacement!=tower)
	await press(link)
	await frames(10)
	assert(shell.panel.visible and not map.visible)
	await hotkey(KEY_ESCAPE)
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	bind()
	link=await link_button()
	assert(link.disabled and link.text.contains("已拆") and state.cycle.last_report.drive.tower==tower)
	assert(state.base.buildings.has(replacement) and not state.base.buildings.has(tower))
	await snap("gone")
	await hotkey(KEY_ESCAPE)
	print("TOWER_LOCATE_LIVE_STALE_MOVED_REPLACED_PASS ",replacement)

func auto_report():
	await branch(baseline)
	await hotkey(KEY_F2)
	var board=await show_board()
	await press(board.install)
	await frames(12)
	await press(find_button(shell.rows,"确认行动"))
	await mounted()
	bind()
	var link:=await link_button()
	var desc:String=link.get_parent().get_child(1).text
	assert(desc.contains("全线自动防守") and not desc.contains("发"))
	await snap("automatic")
	await press(link)
	await frames(12)
	var map=shell.arena.hud.navigator
	assert(map.visible and map.pinned_facility().durability<100.)
	await hotkey(KEY_ESCAPE)
	print("TOWER_AUTOMATIC_PASS")

func handoff():
	await prepare_pair()
	first.receive_damage(1000)
	assert(Status.read(first.data(),true,false).short=="损毁")
	await snap("wreck")
	state.base.energy_store.energy=100.
	area.player.receive_damage(10000.,Vector2.ZERO)
	await frames(8)
	await mounted()
	bind()
	var link:=await link_button()
	assert(state.cycle.last_report.converted and state.cycle.last_report.drive.destroyed)
	assert(link.get_parent().get_child(1).text.contains("塔已毁"))
	await snap("handoff")
	await press(link)
	await frames(9)
	assert(shell.arena.hud.navigator.pinned_facility().durability==0.)
	print("TOWER_HANDOFF_PASS")

func run():
	await prepare_drive()
	await prepare_pair()
	await test_indicators()
	await fire_once()
	await follow()
	await auto_report()
	await handoff()
	print("TOWER_LINK_PASS")
	shell.request_exit()
