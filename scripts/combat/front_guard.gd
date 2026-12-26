extends RefCounted
## 保留世界朝向，防护角按地面角度计算。俯视图的纵轴有压缩。
static func facing(r:Dictionary)->Vector2:
	var pair:Array=r.get("guard",[0.,1.])
	return Vector2(pair[0],pair[1]).normalized()

static func ground(grid:GridProjection,v:Vector2)->Vector2:
	return grid.world_to_logical(grid.origin+v).normalized()

# 预警、人物与背击读取同一朝向。普通敌人只跟随主动行进或攻击意图，
# 分离推力和击退不能把正面受击者转成背对玩家。
static func remember(r:Dictionary,intent:Vector2):
	if intent.is_zero_approx():return
	var face:=intent.normalized()
	r.guard=[face.x,face.y]

static func heading(actor,record:Dictionary)->Vector2:
	if actor.kind=="pavise":return facing(record)
	if record.attack_left>0.:
		if "base_target" in actor:
			if is_instance_valid(actor.base_target):return actor.position.direction_to(actor.base_target.position)
		elif record.has("attack_position"):
			var point:Array=record.attack_position
			if point.size()>=2:return actor.position.direction_to(Vector2(point[0],point[1]))
	return facing(record)

static func behind(grid:GridProjection,face:Vector2,incoming:Vector2,arc:float)->bool:
	if face.is_zero_approx() or incoming.is_zero_approx():return false
	var dot:=ground(grid,face).dot(ground(grid,incoming))
	return dot>=cos(deg_to_rad(arc*.5))-.00001

static func protects(grid:GridProjection,spec:Dictionary,r:Dictionary,incoming:Vector2)->bool:
	if not spec.has("front_arc"):return true
	if incoming.is_zero_approx():return false
	var normal:=ground(grid,facing(r))
	return normal.dot(ground(grid,-incoming))>=cos(deg_to_rad(spec.front_arc*.5))-.00001

static func recovering(spec:Dictionary,r:Dictionary)->bool:
	return spec.has("front_arc") and r.cooldown>spec.interval-spec.recovery

static func turn(grid:GridProjection,spec:Dictionary,r:Dictionary,offset:Vector2,dt:float)->bool:
	if r.attack_left>0. or recovering(spec,r) or offset.is_zero_approx():return false
	var target:=ground(grid,offset)
	var next:=Vector2.from_angle(rotate_toward(ground(grid,facing(r)).angle(),target.angle(),spec.turn_rate*dt))
	var v:=grid.logical_vector_to_world(next).normalized()
	r.guard=[v.x,v.y]
	return target.dot(next)>.9999
