extends "res://tests/test_relay_power.gd"
## 首日实战。只通过输入移动、开火、搜刮、建造，不改物资、位置、生命或敌人。
var game:=SubViewport.new()
var start_frame:int
var encounters:Dictionary={}
var stats:Dictionary={}

func click_at(point:Vector2,double_click:=false):
	var motion:=InputEventMouseMotion.new()
	motion.position=point
	game.push_input(motion,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		e.position=point
		e.double_click=down and double_click
		game.push_input(e,true)
		await process_frame

func snapshot(tag:String):
	if OS.get_environment("CHECKROOT").is_empty():return
	await RenderingServer.frame_post_draw
	var folder:=OS.get_environment("CHECKROOT")
	game.get_texture().get_image().save_png(folder.path_join(OS.get_environment("RUN")+"-"+tag+".png"))

func key(code:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
		game.push_input(e,true)
		await frames(2)
	await frames(9)

func steer(step:Vector2):
	for direction in ["move_left","move_right","move_up","move_down"]:Input.action_release(direction)
	if absf(step.x)>.1:Input.action_press("move_left" if step.x<0 else "move_right",absf(step.x))
	if absf(step.y)>.1:Input.action_press("move_up" if step.y<0 else "move_down",absf(step.y))

func log_stage(label:String):
	var weapon:Dictionary=shell.arena.player.item()
	var cells:=0.
	for entry in inv.items_in(state,"bag"):
		if entry.get("is_battery",false):cells+=entry.energy
	stats[label]={"time":snappedf((Engine.get_physics_frames()-start_frame)/60.,.1),"hp":state.player.vitals.hp,"weapon":weapon.energy,"cells":cells,"base":state.base.energy_store.energy,"bag":inv.count(state,"scrap","bag"),"stock":scrap()}
	print("STAGE ",label," ",stats[label])

func stop_route(reason:String):
	steer(Vector2.ZERO)
	Input.action_release("fire")
	Input.action_release("aim")
	print("ROUTE_STOP ",reason)
	await snapshot("stop")
	shell.request_exit()
	while true:await process_frame

func engage()->bool:
	var a=shell.arena
	var player=a.player
	var target
	var distance:=350.
	for enemy in a.targets:
		if not is_instance_valid(enemy) or enemy.record().vitals.hp<=0:continue
		var view:Dictionary=a.geometry.scenery.stage.people.views.get(enemy.get_instance_id(),{})
		if view.is_empty() or not view.fig.visible or not a.enemy_visible_to_player(enemy):continue
		var d:float=player.position.distance_to(enemy.position)
		if d<distance and a.clear_line(player.position,enemy.position,41):
			target=enemy
			distance=d
	if target==null:
		Input.action_release("fire")
		Input.action_release("aim")
		return false
	if not encounters.has(target.enemy_id):
		encounters[target.enemy_id]=player.item().energy
		print("AIM ",target.enemy_id," range=",distance," hp=",target.record().vitals.hp," gun=",player.item().energy)
	var mouse:=InputEventMouseMotion.new()
	mouse.position=a.get_canvas_transform()*preload("res://scripts/combat/body_geometry.gd").center(target)
	mouse.global_position=mouse.position
	game.push_input(mouse,true)
	assert(game.get_mouse_position().distance_to(mouse.position)<1.)
	Input.action_press("aim")
	Input.action_press("fire")
	return true

func walk(coords:Array):
	var goal:=Vector2(coords[0],coords[1])
	var a=shell.arena
	var path:PackedVector2Array=[]
	var shooting:=0
	for tick in 1800:
		if not state.expedition.get("active",false):await stop_route("失去行动能力")
		var pos:Vector2=a.player.position
		if engage():
			steer(Vector2.ZERO)
			shooting+=1
			if shooting==15:await snapshot("fight")
			if shooting==55:await snapshot("second")
			if a.player.item().energy<2:await stop_route("用完一整管电")
		else:
			if pos.distance_to(goal)<30:
				steer(Vector2.ZERO)
				await frames(4)
				return
			if tick%6==0:path=a.find_path(pos,goal)
			var next:=goal
			for waypoint in path.slice(1):
				if pos.distance_to(waypoint)>19:
					next=waypoint
					break
			steer(pos.direction_to(next))
		await physics_frame
	await stop_route("寻路超时 "+str(a.player.position)+" -> "+str(goal))

func loot_box(id:String):
	var box:Dictionary=c.services.exploration.box(state,id)
	await walk(box.position)
	log_stage(id+"-arrival")
	await key(KEY_F)
	if shell.panel.visible:
		var search:Button=find_button(shell.rows,"搜刮")
		if not search:
			for b in shell.rows.find_children("*","Button",true,false):print("CHOICE ",b.text)
			await stop_route("搜刮选项 "+id)
		await press(search)
		await frames(8)
	p=shell.arena.hud.inventory_panel
	if not p.visible or p.box_id!=id:await stop_route("未打开 "+id)
	for i in 200:
		var active:Dictionary=c.services.exploration.box(state,id)
		if active.revealed.size()==inv.items_in(state,active.container_id).size():break
		await physics_frame
	await press(p.loot_take)
	await key(KEY_ESCAPE)
	log_stage(id)
	await snapshot(id)

func run():
	shell=load("res://scenes/relay/main.tscn").instantiate()
	game.size=Vector2i(root.get_visible_rect().size)
	game.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(game)
	game.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://first-sortie-%d"%Time.get_ticks_usec())
	assert(c.create_world(11).ok)
	await mounted()
	inv=c.services.inventory
	state=c.state
	game.size=Vector2i(root.get_visible_rect().size)
	await frames(6)
	seed(11)
	start_frame=Engine.get_physics_frames()
	log_stage("morning")
	await key(KEY_F1)
	await key(KEY_R)
	await frames(122)
	await press(find_button(shell.rows,"城郊"))
	await mounted()
	log_stage("south")
	await loot_box("starter_cache")
	var destination:="road_parts" if "road" in OS.get_cmdline_user_args() else "cottage_box"
	await loot_box(destination)
	var refill:bool=destination=="cottage_box" and "refill" in OS.get_cmdline_user_args()
	assert(stats[destination].cells==stats.south.cells+(10 if destination=="cottage_box" else 0))
	if refill:
		var cells:=inv.items_in(state,"bag").filter(func(item):return item.get("is_battery",false) and item.energy==10)
		assert(cells.size()==1)
		await key(KEY_R)
		await frames(60)
		log_stage("refilled")
		assert(state.items[cells[0].id].energy==0 and stats.refilled.weapon==60)
		assert(is_equal_approx(stats.refilled.cells+stats.refilled.weapon,stats.cottage_box.cells+stats.cottage_box.weapon))
		await snapshot("refilled")
	await walk(shell.arena.catalog.suburbs.points.escape.position)
	await key(KEY_F)
	await mounted()
	if state.session.location!="base":await stop_route("撤回")
	log_stage("dusk")
	var carried:=14 if destination=="road_parts" else 11
	assert(stats.starter_cache.bag==6 and stats.dusk.bag==carried)
	assert(encounters.has("s_home") and encounters.has("s_road1"))
	assert(stats.south.weapon==60)
	if refill:
		assert(stats.dusk.weapon==stats.refilled.weapon and stats.dusk.cells==stats.refilled.cells)
	else:
		assert(stats.dusk.weapon>=34 and stats.dusk.weapon<=40 and stats.dusk.cells==stats[destination].cells)
	assert(stats.dusk.base==stats.morning.base+30)
	ui=shell.arena.management
	await key(KEY_B)
	await choose("存入背包废料")
	await choose("建造发电厂")
	var a=shell.arena
	var at:Vector2=a.get_canvas_transform()*a.grid.cell_to_world(Vector2i(14,7))
	await click_at(at)
	await frames(12)
	log_stage("built")
	if Power.output(state,c.services.building.config)!=60:await stop_route("发电厂未建成")
	assert(stats.built.stock==carried-10 and stats.built.bag==0)
	assert(stats.built.base==stats.dusk.base)
	await snapshot("built")
	await key(KEY_F2)
	await press(find_button(shell.rows,"确认行动"))
	await mounted()
	log_stage("dawn")
	assert(state.day==2 and state.phase=="morning")
	assert(stats.dawn.base==stats.built.base+60)
	await snapshot("dawn")
	print("SORTIE_PASS ",encounters)
	shell.request_exit()
