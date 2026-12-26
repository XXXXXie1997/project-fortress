extends RefCounted
## 玩家主动开启的撤离或调查指引。只查询静态地图，不把敌人当作路障。
const Road=preload("res://scripts/game/session/road_story.gd")
# 非任务路线不使用任务实例编号，-1 为撤离或未选。
const STORY:=-2
const DROP:=-3
const Bags=preload("res://scripts/relay/recovery_bags.gd")
var region:=""
var target:=Vector2.ZERO
var objective:Dictionary={}
var order:=-1
var title:=""
var points:=PackedVector2Array()
var origin:=Vector2.INF
var elapsed:=0.
var door_count:=-1
var sweep:=PhysicsShapeQueryParameters2D.new()

func _init():
	var body:=CircleShape2D.new()
	body.radius=12.
	sweep.shape=body
	sweep.collision_mask=9

func clear():
	region=""
	objective={}
	order=-1
	title=""
	points.clear()
	origin=Vector2.INF
	door_count=-1
	elapsed=0.

func toggle_job(map:Dictionary,entry:Dictionary):
	var active:bool=region==map.id and order==entry.order and objective.get("id")==entry.id
	clear()
	if active:return
	region=map.id
	objective=entry.objective
	order=entry.order
	title=entry.title

func follows(entry:Dictionary)->bool:
	return not region.is_empty() and entry.get("order",-1)==order and entry.id==objective.get("id","")

func toggle_drop(map:Dictionary,state:Dictionary,id:String):
	if not Bags.has_cargo(state,id,map.id):return
	var bag:Dictionary=state.world.exploration.death_bags[id]
	toggle_job(map,{"id":id,"order":DROP,"title":"找回遗物袋","objective":{"id":id,"position":bag.position.duplicate()}})

func toggle(map:Dictionary):
	var active:bool=region==map.id and objective.is_empty()
	clear()
	if active:return
	for entry in map.points.values():
		if entry.kind=="extraction":
			region=map.id
			target=Vector2(entry.position[0],entry.position[1])
			return

func straight(space:PhysicsDirectSpaceState2D,a:Vector2,b:Vector2)->bool:
	if a.is_equal_approx(b):return true
	sweep.transform=Transform2D(0.,a)
	sweep.motion=b-a
	return space.cast_motion(sweep)[0]>=1.

func update(arena:Node2D,dt:float):
	if region.is_empty():return
	var trip:Dictionary=arena.state.expedition
	if not trip.get("active",false) or trip.map_id!=region:
		clear()
		return
	if not arena.ready_world or arena.loaded_map!=region or not is_instance_valid(arena.geometry):return
	if order==DROP:
		if not Bags.has_cargo(arena.state,objective.id,region):
			clear()
			return
		var pos:Array=arena.state.world.exploration.death_bags[objective.id].position
		if pos!=objective.position:
			objective.position=pos.duplicate()
			origin=Vector2.INF
		if not origin.is_finite():target=Vector2(pos[0],pos[1])
	elif order==STORY:
		var radio:bool=region=="suburbs" and objective.id==Road.STOP and Road.signal_known(arena.state)
		var driver:bool=region=="armory" and objective.id==Road.DRIVER and Road.waiting(arena.state).get("map_id")==region
		if not radio and not driver:
			clear()
			return
		if not origin.is_finite():
			target=Vector2(objective.position[0],objective.position[1])
			# 固定维修坪从入口侧靠近，在林秋身旁停下。留出抵达误差，仍须满足交谈视线。
			if driver:
				var beside:=target+Vector2.LEFT*40.
				if arena.clear_line(beside,target,41) and straight(arena.get_world_2d().direct_space_state,beside,target):
					target=beside
	elif not objective.is_empty():
		var layer=arena.geometry.scenery.indicators
		var job:Dictionary=layer.current_task(objective.quest_target)
		if job.is_empty() or job.done or job.order!=order:
			clear()
			return
		var goal:Vector2=layer.guidance_point(objective)
		title=layer.guidance_title(job,goal)
		if not goal.is_equal_approx(target):
			target=goal
			origin=Vector2.INF
	var start:Vector2=arena.player.position
	elapsed+=dt
	# 回来时卷门会复位。门状态变化后，即使人没动也要重新计算。
	var doors:int=2*arena.geometry.doors.size()+int(is_instance_valid(arena.geometry.shutter))
	if arena.navigation.is_dirty():
		points.clear()
		origin=Vector2.INF
		return
	if origin.is_finite() and doors==door_count and elapsed<.12 and start.distance_squared_to(origin)<2304.:return
	elapsed=0.
	if origin.is_finite() and doors==door_count and start.distance_squared_to(origin)<64.:return
	var space:=arena.get_world_2d().direct_space_state
	# 沿首段继续走时只验证新起点，拐过弯直接跳过走完的路段。
	if not points.is_empty() and doors==door_count and start.distance_to(origin)<96.:
		var next:Vector2=points[0]
		var deviated:=Geometry2D.get_closest_point_to_segment(start,origin,next).distance_to(start)
		if deviated<22.:
			if points.size()>1 and start.distance_to(next)<96. and straight(space,start,points[1]):
				points.remove_at(0)
				origin=start
				return
			if (points.size()==1 or start.distance_to(next)>14.) and straight(space,start,next):
				origin=start
				return
	origin=start
	door_count=doors
	# 卷门每次出发都会复位。若袋子恰好压在门板上，保留原坐标，只走到能按 F 的一侧。
	var blocked_drop:=false
	if order==DROP and is_instance_valid(arena.geometry.shutter):
		blocked_drop=arena.geometry.shutter_rect.has_point(arena.projection.world_to_logical(target))
		if blocked_drop:
			var endpoint:=doorstep(space,start)
			if endpoint.is_finite():
				points=PackedVector2Array([endpoint])
				return
	points=trace(space,start,arena.find_path(start,target),blocked_drop)
	if not points.is_empty() or arena.navigation.is_dirty():return
	# 贴着门框时最近格心可能隔墙。只从玩家能直接走到的相邻格重新接入。
	var cell:Vector2i=arena.projection.world_to_cell(start)
	for delta in [Vector2i.DOWN,Vector2i.RIGHT,Vector2i.UP,Vector2i.LEFT,Vector2i(-1,-1),Vector2i(1,1),Vector2i(-1,1),Vector2i(1,-1)]:
		var neighbor:Vector2i=cell+delta
		if not arena.navigation.region.has_point(neighbor) or arena.navigation.is_point_solid(neighbor):continue
		var pt:Vector2=arena.projection.cell_to_world(neighbor)
		if not straight(space,start,pt):continue
		points=trace(space,start,arena.find_path(pt,target),blocked_drop)
		if not points.is_empty():return

func doorstep(space:PhysicsDirectSpaceState2D,at:Vector2)->Vector2:
	if at.distance_to(target)<60.:return at
	sweep.transform=Transform2D(0.,at)
	sweep.motion=target-at
	var step:=maxf(0.,sweep.motion.length()*space.cast_motion(sweep)[0]-2.)
	var point:=at.move_toward(target,step)
	return point if point.distance_to(target)<60. and straight(space,at,point) else Vector2.INF

func trace(space:PhysicsDirectSpaceState2D,start:Vector2,grid:PackedVector2Array,blocked_drop:=false)->PackedVector2Array:
	var result:=PackedVector2Array()
	if grid.is_empty():return result
	grid.append(target)
	# 跨过冗余格点前先让角色大小的圆扫过整段，避免在门框处切角。
	var anchor:=start
	var next:=0
	while next<grid.size():
		var end:=grid.size()-1
		while end>=next and not straight(space,anchor,grid[end]):end-=1
		if end<next:
			if blocked_drop:
				var point:=doorstep(space,anchor)
				if point.is_finite():
					result.append(point)
					return result
			# 相邻格心都能站人，连线却可能擦过小树。两段都能走才显示绕行。
			var mid:=anchor.lerp(grid[next],.5)
			var side:=anchor.direction_to(grid[next]).orthogonal()*32.
			for turn:Vector2 in [mid+side,mid-side]:
				if straight(space,anchor,turn) and straight(space,turn,grid[next]):
					result.append(turn)
					end=next
					break
			if end<next:return PackedVector2Array()
		anchor=grid[end]
		result.append(anchor)
		next=end+1
	return result

func draw_map(chart:Control,color:Color):
	if points.is_empty():return
	var line:=PackedVector2Array([chart.player_at])
	for point in points:line.append(chart.map_point(point))
	var width:=3. if chart.expanded else 1.5
	chart.draw_polyline(line,Color("071f21"),width+2.)
	chart.draw_polyline(line,color,width)
	if chart.expanded:
		for i in range(1,line.size()-1):chart.draw_circle(line[i],3.5,color)

func draw_field(layer:Control,color:Color):
	if points.is_empty():return
	var canvas:Transform2D=layer.arena.get_canvas_transform()
	var at:Vector2=canvas*layer.arena.player.position/layer.factor
	if points.size()==1 and (objective.is_empty() or order in [STORY,DROP]):
		var goal:Vector2=canvas*target/layer.factor
		if Rect2(32,82,1216,520).has_point(goal):
			var ring:=PackedVector2Array()
			for i in 5:ring.append(goal+Vector2.from_angle(i*PI*.5)*Vector2(33,17))
			layer.draw_polyline(ring,layer.shade,5.)
			layer.draw_polyline(ring,color,2.)
			layer.obstacles.append(Rect2(goal-Vector2(33,17),Vector2(66,34)))
	var remaining:=64.
	var count:=0
	for world in points:
		var end:Vector2=canvas*world/layer.factor
		var direction:=at.direction_to(end)
		var length:=at.distance_to(end)
		while length>=remaining and count<4:
			var tip:Vector2=at+direction*remaining
			var tail:=tip-direction*9.
			var side:=direction.orthogonal()*7.
			var shape:=PackedVector2Array([tail-side,tip,tail+side])
			var area:=Rect2(tip-Vector2(12,12),Vector2(24,24))
			if not layer.obstacles.any(func(r):return r.intersects(area)):
				layer.draw_polyline(shape,layer.shade,7.)
				layer.draw_polyline(shape,color,3.)
				layer.obstacles.append(area)
			remaining+=44.
			count+=1
		if count==4:return
		remaining-=length
		at=end
