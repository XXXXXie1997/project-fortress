extends RefCounted
## 地图里的路线点使用逻辑坐标。通过体积检测后保存投影坐标，存读不重新选路或多发物品。
const Guard=preload("res://scripts/combat/front_guard.gd")
const Tools=preload("res://scripts/world/maps/field_tools.gd")

static func point(pair:Array)->Vector2:
	return Vector2(pair[0],pair[1])

static func clear_leg(arena,a:Vector2,b:Vector2,radius:float)->bool:
	var shape:=CapsuleShape2D.new()
	shape.radius=radius
	shape.height=2.*radius+a.distance_to(b)
	var query:=PhysicsShapeQueryParameters2D.new()
	query.shape=shape
	query.transform=Transform2D((b-a).angle()-PI*.5,(a+b)*.5)
	query.collision_mask=9
	return arena.get_world_2d().direct_space_state.intersect_shape(query,1).is_empty()

# 先验证直线。若道路被掩体切断，逐段核验现有导航网格的绕行路线，不能只测格心。
static func route(arena,from:Vector2,goals:Array,radius:float)->Array:
	var path:=[]
	var last:=from
	for pair:Array in goals:
		var end:=point(pair)
		if not clear_leg(arena,last,end,radius):
			var via:PackedVector2Array=arena.find_path(last,end)
			if via.is_empty():return []
			for p in via:
				if last.is_equal_approx(p):continue
				if not clear_leg(arena,last,p,radius):return []
				path.append([p.x,p.y])
				last=p
			if not clear_leg(arena,last,end,radius):return []
		if not last.is_equal_approx(end):path.append([end.x,end.y])
		last=end
	return path

static func arrive(arena):
	var region:Dictionary=arena.state.expedition.maps[arena.loaded_map]
	if not region.has("courier"):return
	var order:Dictionary=region.courier
	region.erase("courier")
	if region.enemies.has(order.id):return
	var radius:float=arena.ai_config.types.courier.radius
	var start:Vector2=arena.projection.logical_to_world(point(order.start))
	var paths:=[]
	for itinerary:Array in order.routes:
		var goals:=[]
		for stop:Array in itinerary:
			var p:Vector2=arena.projection.logical_to_world(point(stop))
			goals.append([p.x,p.y])
		var path:=route(arena,start,goals,radius+1.)
		if not path.is_empty():paths.append(path)
	if paths.size()<maxi(1,order.get("required_routes",1)):return
	var entry:={"type":"courier","id":order.id,"position":[start.x,start.y],"cargo":order.cargo,"routes":paths}
	region.enemies[entry.id]=entry
	arena.spawn_enemy(entry)

static func start_run(actor,r:Dictionary,entry:Dictionary):
	var away:Vector2=actor.arena.player.position.direction_to(actor.position)
	var best:=-INF
	var choice:=0
	var exits:=[]
	for i in entry.routes.size():
		var path:Array=entry.routes[i]
		exits.append(path.back())
		var initial:Vector2=actor.position.direction_to(point(path.front()))
		var score:=away.dot(initial)
		if score>best:
			best=score
			choice=i
	r.flight={"path":entry.routes[choice].duplicate(true),"exits":exits,"exit":choice,"previous":r.position.duplicate(),
		"brace":actor.spec.windup,"stalled":0.,"replans":0,"stride":0.}
	r.alerted=true
	r.mode="flee"
	r.meter=1.
	actor.arena.emit_sfx("pack_clink",actor.position,true,actor.enemy_id)

static func reroute(actor,f:Dictionary):
	f.stalled=0.
	if f.replans>=actor.spec.replans:return
	f.replans+=1
	# 道路被挡时尝试另一个口。没有通路就留在地面，可堵住或击杀。
	var next:int=(int(f.exit)+int(f.replans))%f.exits.size()
	# 优先回到另一条已勘察的路。自出口向回核验，不能越过中途新增的墙体。
	var entry:Dictionary=actor.arena.state.expedition.maps[actor.arena.loaded_map].enemies[actor.enemy_id]
	var stops:Array=entry.routes[next].duplicate(true)
	stops.push_front(entry.position)
	for i in range(stops.size()-1,-1,-1):
		var p:=point(stops[i])
		if i+1<stops.size() and not clear_leg(actor.arena,p,point(stops[i+1]),actor.spec.radius):break
		if clear_leg(actor.arena,actor.position,p,actor.spec.radius):
			f.path=stops.slice(i)
			f.exit=next
			return
	# 贴墙时最近导航格可能在墙后。先沿已经走过的路退一格，再走备选路。
	var retreat:Vector2=actor.position.move_toward(point(f.previous),48.)
	if not clear_leg(actor.arena,actor.position,retreat,actor.spec.radius):return
	var path:=route(actor.arena,retreat,[f.exits[next]],actor.spec.radius)
	if not path.is_empty():
		path.push_front([retreat.x,retreat.y])
		f.exit=next
		f.path=path

static func clatter(actor):
	var arena=actor.arena
	arena.emit_sfx("pack_clink",actor.position,true,actor.enemy_id)
	for other in arena.targets:
		if other==actor or other.kind in ["courier","boss"] or other.is_queued_for_deletion():continue
		if other.position.distance_to(actor.position)>actor.spec.clatter_radius:continue
		var r:Dictionary=other.record()
		if r.vitals.hp<=0. or r.alerted or r.call_left>0. or r.attack_left>0.:continue
		other.hear(actor.position)

static func escape(actor,entry:Dictionary):
	var arena=actor.arena
	entry.escaped=true
	actor.collision_layer=0
	actor.collision_mask=0
	actor.process_mode=Node.PROCESS_MODE_DISABLED
	actor.hide()
	arena.targets.erase(actor)
	actor.queue_free()
	if not arena.session_context.is_empty():arena.session_context.coordinator.request_save.call_deferred()

static func tick(actor,r:Dictionary,dt:float):
	var arena=actor.arena
	var entry:Dictionary=arena.state.expedition.maps[arena.loaded_map].enemies[actor.enemy_id]
	if not r.has("flight"):
		if not r.alerted:
			if actor.position.distance_to(arena.player.position)>actor.spec.range or not actor.see_player():return
			if arena.state.player.vitals.hp<=0.:return
		start_run(actor,r,entry)
	var f:Dictionary=r.flight
	arena.telemetry.engaged+=1
	while not f.path.is_empty() and actor.position.distance_to(point(f.path.front()))<=3.:
		f.previous=f.path.pop_front()
	if f.path.is_empty():
		escape(actor,entry)
		return
	var before:Vector2=actor.position
	var goal:=point(f.path.front())
	var heading:=before.direction_to(goal)
	Guard.remember(r,heading)
	f.brace=maxf(0.,f.brace-dt)
	var speed:=0. if f.brace>0. else minf(actor.spec.speed*Tools.pace(arena,before),before.distance_to(goal)/dt)
	actor.velocity=heading*speed+actor.push
	actor.push=actor.push.move_toward(Vector2.ZERO,500.*dt)
	actor.move_infected()
	r.position=[actor.position.x,actor.position.y]
	var covered:float=before.distance_to(actor.position)
	if covered>.01:arena.telemetry.moving+=1
	if speed<=0.:return
	f.stride+=covered
	if f.stride>=actor.spec.clatter_stride:
		f.stride-=actor.spec.clatter_stride
		clatter(actor)
	if before.distance_to(goal)-actor.position.distance_to(goal)<speed*dt*.15:
		f.stalled+=dt
		if f.stalled>=.36:reroute(actor,f)
	else:f.stalled=0.
