extends "res://tests/test_relay_yard.gd"
## Check the invariants behind the frame optimizations, independent of GPU speed.
const Layout=preload("res://scripts/ui/pixel_layout.gd")

func check_text():
	var layer:=Control.new()
	layer.scale=Vector2.ONE*.5
	root.add_child(layer)
	for label in [Label.new(),Button.new(),RichTextLabel.new()]:
		var key:="normal_font_size" if label is RichTextLabel else "font_size"
		label.add_theme_font_size_override(key,14)
		layer.add_child(label)
		await steps(3)
		assert(label.get_theme_font_size(key)==Layout.readable_size(label,14))
		label.add_theme_font_size_override(key,34)
		await steps(3)
		assert(label.get_theme_font_size(key)==Layout.readable_size(label,34))
		layer.hide()
		label.add_theme_font_size_override(key,12)
		await steps(3)
		layer.show()
		await steps(3)
		assert(label.get_theme_font_size(key)==Layout.readable_size(label,12))
		layer.remove_child(label)
		layer.add_child(label)
		label.add_theme_font_size_override(key,8)
		label.free()
	layer.queue_free()
	await steps(3)

func check_stock():
	var id:String=arena.inventory.spawn(arena.state,"scrap","warehouse",2).id
	await steps(3)
	var revision:int=arena.warehouse_revision
	assert(revision>0)
	var item:Dictionary=arena.state.items[id]
	item.quantity=1
	await steps(3)
	assert(arena.warehouse_revision==revision+1)
	item.cell[0]+=1
	await steps(3)
	assert(arena.warehouse_revision==revision+2)
	item.cell[0]-=1
	await steps(10)
	assert(arena.warehouse_revision==revision+3)

func direct(point:Vector2,goal:Vector2)->Vector2:
	if arena.clear_line(point,goal,33):return point.direction_to(goal)
	var graph:AStar2D=arena.base_navigation
	var path:=graph.get_point_path(graph.get_closest_point(point),graph.get_closest_point(goal))
	for next in path:
		if point.distance_to(next)>10:return point.direction_to(next)
	return Vector2.ZERO

func compare():
	var nav:AStar2D=arena.base_navigation
	assert(nav.get_point_count()>0)
	for i in 28:
		var start:Vector2=arena.grid.logical_to_world(Vector2(520+i*29,150+i%6*80))
		for f in arena.fixtures:
			var to:Vector2=f.position+(f.position-start).normalized()*80.
			var expected:=direct(start,to)
			assert(arena.walk_direction(start,to)==expected)
			assert(arena.walk_direction(start,to)==expected)
	assert(not arena.routes.is_empty() and not arena.goals.is_empty())

func resample():
	arena.nav_timer=0.
	await steps(2)
	assert(arena.navigation_layout==arena.navigation_obstacles())
	assert(arena.goals.is_empty() and arena.routes.is_empty())

func check_navigation():
	compare()
	var initial:=int(arena.base_navigation.get_point_count())
	var layout:Array=arena.navigation_layout.duplicate()
	var unit
	for f in arena.fixtures:
		if f.kind=="generator":unit=f
	assert(unit!=null)
	var saved:float=unit.data().durability
	arena.nav_timer=0.
	await steps(3)
	assert(not arena.routes.is_empty())
	unit.receive_damage(saved)
	await steps(3)
	assert(unit.collision_layer==0 and arena.navigation_layout==layout)
	await resample()
	assert(arena.base_navigation.get_point_count()>initial)
	compare()
	unit.data().durability=saved
	await steps(3)
	await resample()
	assert(arena.base_navigation.get_point_count()==initial and arena.navigation_layout==layout)
	compare()
	arena.state.base.bounds[2]+=2
	await steps(3)
	await resample()
	assert(arena.navigation_layout!=layout)
	compare()
	assert(arena.physics_usec.is_empty() and arena.frame_usec.is_empty())

func check_placement():
	var bars=preload("res://scripts/relay/warnings.gd").new()
	var bodies:Array[Rect2]=[Rect2(616,270,48,96)]
	var taken:Array[Rect2]=[]
	for i in 100:bodies.append(Rect2(550+(i%10)*28,320+(i/10)*20,38,82))
	bars.begin_frame(bodies)
	assert(bars.crowded)
	for i in 100:
		var extent:=Vector2(57,24) if i%10==0 else Vector2(32,12)
		var box:Rect2=bars.place(bodies[i+1].position-Vector2(0,26),extent,bodies,taken)
		assert(not box.intersects(bodies[0]) and bars.Screen.encloses(box))
		for j in i:assert(not box.intersects(taken[j]))
	assert(taken.size()==100)
	bodies.resize(1)
	bars.begin_frame(bodies)
	assert(not bars.crowded)

func run():
	shell=Session.instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	var c=shell.coordinator
	c.saver=SaveService.new("user://relay-perf-%d"%Time.get_ticks_usec())
	assert(c.create_world(116).ok)
	await settle()
	for key in shell.phase_row.find_children("*","Label",true,false):
		assert(key.get_theme_font_size("font_size")>=Layout.readable_size(key,1))
	await check_text()
	await check_stock()
	await check_navigation()
	check_placement()
	print("RELAY_PERFORMANCE_PASS")
	shell.request_exit()
