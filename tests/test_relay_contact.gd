extends "res://tests/test_relay_chart.gd"
## 隔离同一个路口，用实际移动输入从四面靠近同一个敌人。
const CENTER:=Vector2(-480,1416)
var player:CharacterBody2D
var enemy:CharacterBody2D

func drive(direction:Vector2):
	for key in ["move_up","move_down","move_left","move_right"]:Input.action_release(key)
	if direction.x>0:Input.action_press("move_right")
	if direction.x<0:Input.action_press("move_left")
	if direction.y>0:Input.action_press("move_down")
	if direction.y<0:Input.action_press("move_up")

func settle(n:int):
	for i in n:await physics_frame

func approach_body(v:Vector2,offset:float)->float:
	var radius:float=12.+enemy.spec.radius
	enemy.position=CENTER
	player.position=CENTER-v*50.+v.orthogonal()*offset
	await settle(2)
	drive(v)
	await physics_frame
	var first:=player.position
	for i in 38:
		# 保留零速度碰撞更新，防止把贴身角色当成脚下的移动平台。
		enemy.velocity=Vector2.ZERO
		enemy.move_and_slide()
		await physics_frame
		assert(player.position.distance_to(enemy.position)>=radius-.15)
		if i==18:first=player.position
		if i==18 and v==Vector2.UP and offset>0:await snapshot("side")
	drive(Vector2.ZERO)
	await physics_frame
	assert(enemy.position.distance_to(CENTER)<.4)
	var distance:float=(player.position-CENTER).dot(v)
	if offset==0:
		assert(absf(distance+radius)<.3 and player.position.distance_to(first)<.3)
		drive(-v)
		await settle(5)
		assert((player.position-first).dot(-v)>11.)
		drive(Vector2.ZERO)
	else:
		assert(distance>radius,"方向 %s，偏移 %s，走到 %s"%[v,offset,distance])
	return distance

func dodge():
	drive(Vector2.RIGHT)
	var stamina:float=state.player.combat.stamina
	await tap("dodge")
	await settle(3)
	drive(Vector2.ZERO)
	assert(state.player.combat.stamina<stamina)
	await settle(45)

func barriers():
	player.position=CENTER-Vector2(45,0)
	enemy.position=CENTER
	await settle(2)
	await dodge()
	assert(player.position.x>CENTER.x+27. and player.collision_mask==13)
	enemy.collision_layer=0
	var wall:=StaticBody2D.new()
	var hit:=CollisionShape2D.new()
	var shape:=RectangleShape2D.new()
	shape.size=Vector2(8,144)
	hit.shape=shape
	wall.add_child(hit)
	wall.position=CENTER
	a.add_child(wall)
	player.position=CENTER-Vector2(45,0)
	await settle(2)
	await dodge()
	assert(player.position.x<=CENTER.x-15.9 and player.position.x>=CENTER.x-16.5)
	wall.queue_free()
	print("CONTACT_DODGE_PASS")

func run():
	shell=load("res://scenes/relay/main.tscn").instantiate()
	root.add_child(shell)
	shell.tutorial_enabled=false
	c=shell.coordinator
	c.saver=SaveService.new("user://relay-contact-%d"%Time.get_ticks_usec())
	assert(c.create_world(928).ok)
	await mounted()
	assert(c.depart("suburbs","south").ok)
	shell.queue_mount()
	await mounted()
	player=a.player
	player.handling.refocus()
	enemy=a.targets.filter(func(e):return e.kind=="basic")[0]
	for other in a.targets:
		if other!=enemy:other.collision_layer=0
	for offset in [0.,6.,-6.]:
		var results:=PackedFloat32Array()
		for v in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
			results.append(await approach_body(v,offset))
		for distance in results:assert(absf(distance-results[0])<.5)
		print("CONTACT_AXIS ",offset," ",results)
	await barriers()
	print("RELAY_CONTACT_PASS")
	shell.request_exit()
