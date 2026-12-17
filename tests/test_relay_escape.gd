extends "res://tests/test_relay_dodge_contact.gd"

var group: Array=[]
var checked:=0
var center:Vector2

func run():
	shell=load("res://scenes/relay/main.tscn").instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://escape-%d"%Time.get_ticks_usec())
	assert(c.create_world(65).ok)
	await mounted()
	inv=c.services.inventory
	assert(c.depart("suburbs","south").ok)
	shell.queue_mount()
	await mounted()
	var point:Array=a.projection.project_array([680,1500])
	center=Vector2(point[0],point[1])
	await jump(point)
	print("LOAD ",inv.weight(state,"bag")," / ",state.containers.bag.maximum_weight," units ",a.targets.map(func(e):return e.kind))
	for i in 4:
		var id="clump_"+str(i)
		var spec={"id":id,"type":"basic","position":[center.x,center.y]}
		state.expedition.maps.suburbs.enemies[id]=spec
		a.spawn_enemy(spec)
		var foe=a.targets.back()
		foe.set_physics_process(false)
		group.append(foe)
	for foe in a.targets:foe.position=center+Vector2(500,500)
	for kind in ["light","heavy","full"]:
		if kind!="light":
			for item in inv.items_in(state,"bag"):assert(inv.move(state,item.id,"ground").ok)
			var count:=roundi(float(state.containers.bag.maximum_weight)/inv.definitions.scrap.weight)
			if kind=="heavy":count=roundi(.9*count)
			assert(not inv.spawn(state,"scrap","bag",count).is_empty())
		print("LOAD ",kind," ",inv.weight(state,"bag")," ",a.player.encumbrance())
		assert(is_equal_approx(a.player.encumbrance().speed_factor,{"light":1.,"heavy":.85,"full":.7}[kind]))
		for dir in [Vector2.RIGHT,Vector2.LEFT,Vector2.DOWN,Vector2.UP]:
			await trial(kind+"-ring",dir,"ring")
		for mode in ["line","wall","open","trap"]:
			await trial(kind+"-"+mode,Vector2.RIGHT,mode)
	await trial("last",Vector2.RIGHT,"line")
	assert(checked==25)
	print("RELAY_ESCAPE_PASS ",root.size," trials=",checked)
	shell.request_exit()

func trial(tag:String,d:Vector2,mode:String):
	var p=a.player
	var offsets=[]
	match mode:
		"ring":offsets=[d*29.,-d*34.,d.orthogonal()*34.,-d.orthogonal()*34.]
		"line":offsets=[d*29.,d*62.,d*95.]
		"wall","trap":offsets=[d*29.]
	var walls:Array=[]
	if mode in ["wall","trap"]:
		for side in ([Vector2.RIGHT] if mode=="wall" else [Vector2.RIGHT,Vector2.UP,Vector2.DOWN]):
			var wall:=StaticBody2D.new()
			var shape:=CollisionShape2D.new()
			var rectangle:=RectangleShape2D.new()
			rectangle.size=Vector2(10,140)
			shape.shape=rectangle
			wall.add_child(shape)
			wall.position=center+side*54.
			wall.rotation=side.angle()
			a.add_child(wall)
			walls.append(wall)
	for i in group.size():
		var foe=group[i]
		foe.set_physics_process(false)
		foe.position=center+offsets[i] if i<offsets.size() else center+Vector2(500,400)
		var r:Dictionary=foe.record()
		r.mode="idle"
		r.alerted=false
		r.called=false
		r.call_left=0.
		r.attack_left=0.
		r.cooldown=0.
		foe.path.clear()
		foe.path_timer=0.
		foe.velocity=Vector2.ZERO
	state.player.combat=ActionRules.fresh(a.config)
	var combat:Dictionary=state.player.combat
	state.player.vitals.hp=100.
	p.handling.dodge_tip_delay=0.
	p.position=center
	await frames(8)
	var key:String={Vector2.RIGHT:"move_right",Vector2.LEFT:"move_left",Vector2.UP:"move_up",Vector2.DOWN:"move_down"}[d]
	for i in offsets.size():
		group[i].set_physics_process(true)
		group[i].hear(center,true)
	Input.action_press(key)
	for i in (38 if mode!="open" else 1):await physics_frame
	var before:Vector2=p.position
	if tag=="last":
		combat.stamina=1.
		combat.recovery_delay=.4
	var tip:bool=p.handling.dodge_tip
	var aim:Vector2=p.handling.dodge_guide.direction if tip else Vector2.ZERO
	if mode in ["trap","open"]:assert(not tip)
	else:assert(tip,tag)
	if mode=="wall":assert(absf(aim.dot(d))<.1)
	if mode=="line" and tag in ["full-line","last"]:assert(aim.dot(d)<.95)
	var pics:=d==Vector2.RIGHT and mode in ["line","ring","wall"]
	if pics:
		await snapshot(tag+"-before")
		if DisplayServer.get_name()!="headless":
			var layer=a.geometry.scenery.indicators
			assert(layer.dodge_rect.has_area() and layer.obstacles.has(layer.dodge_rect),tag)
			for other in layer.obstacles:
				assert(other==layer.dodge_rect or not layer.dodge_rect.intersects(other),tag)
	if tip:
		Input.action_release(key)
		if absf(aim.x)>.3:Input.action_press("move_left" if aim.x<0 else "move_right")
		if absf(aim.y)>.3:Input.action_press("move_up" if aim.y<0 else "move_down")
	await dodge()
	for i in 11:await physics_frame
	var cost:float=(1. if tag=="last" else 100.)-combat.stamina
	var expected:float=1. if tag=="last" else (24.*p.encumbrance().stamina_factor)
	assert(is_equal_approx(cost,expected) and not p.handling.dodge_tip)
	if tag=="last":assert(combat.exhausted and combat.stamina==0.)
	var distance:float=(aim if tip else d).dot(p.position-before)
	if mode=="trap":assert(distance<40.)
	else:assert(distance>60. and distance<116.,str([tag,distance]))
	for i in 12:await physics_frame
	for input in ["move_right","move_left","move_up","move_down"]:Input.action_release(input)
	var nearest:=INF
	for i in offsets.size():nearest=minf(nearest,p.position.distance_to(group[i].position))
	if tip:assert(nearest>30.,str([tag,nearest]))
	print(tag," ",d," aim=",aim," distance=",snappedf(distance,.1)," cost=",cost," nearest=",snappedf(nearest,.1))
	if pics:await snapshot(tag+"-after")
	checked+=1
	for wall in walls:wall.queue_free()
	await frames(5)
