extends RefCounted
## 只在已经受阻时检查落点。沿用玩家本体和移动遮罩，不查视野外的敌人。
var query:=PhysicsShapeQueryParameters2D.new()
var direction:=Vector2.ZERO
var next_check:=0.

func clear_landing(actor,offset:Vector2)->bool:
	var space:PhysicsDirectSpaceState2D=actor.get_world_2d().direct_space_state
	query.transform=actor.global_transform
	query.motion=offset
	query.collision_mask=actor.collision_mask_for_action(true)
	if space.cast_motion(query)[0]<1.:return false
	query.motion=Vector2.ZERO
	query.transform=actor.global_transform.translated(offset)
	query.collision_mask=actor.collision_mask_for_action(false) & ~query.collision_mask
	for result in space.intersect_shape(query):
		var body=result.collider
		if body in actor.arena.targets and actor.arena.enemy_visible_to_player(body):return false
	return true

func choose(actor,move:Vector2,dt:float)->Vector2:
	if query.shape==null:
		var id:int=actor.get_shape_owners()[0]
		query.shape=actor.shape_owner_get_shape(id,0)
	# 移动前先扣除本次物理步的闪避时间。
	var ticks:=ceili(float(actor.effective_config().dodge_duration)/dt)-1
	var reach:float=ticks*dt*actor.DODGE_SPEED*actor.encumbrance().speed_factor
	if reach<=0.:return Vector2.ZERO
	for turns:int in [0,-1,1,-2,2]:
		var aim:=move.normalized().rotated(turns*PI*.25)
		if clear_landing(actor,aim*reach):return aim
	return Vector2.ZERO
