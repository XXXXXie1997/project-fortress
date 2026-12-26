extends RefCounted
## 区域跟随本次探索保存。两端是逻辑地面坐标，交互、视线与碰撞使用投影后的坐标。
const Clearance:=18. # 12 世界单位玩家碰撞半径，菱形网格最窄方向约 0.707
const Mask:=9

static func point(v:Array)->Vector2:
	return Vector2(v[0],v[1])

static func inside(strip:Dictionary,p:Vector2)->bool:
	var nearest:=Geometry2D.get_closest_point_to_segment(p,point(strip.strip_start),point(strip.strip_end))
	return nearest.distance_squared_to(p)<=strip.radius*strip.radius

static func near(p:Vector2,a:Vector2,b:Vector2,reach:float)->bool:
	return p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,a,b))<=reach*reach

static func protected(arena,a:Vector2,b:Vector2,pad:float)->bool:
	var region:Dictionary=arena.catalog[arena.loaded_map]
	for entry in region.points.values():
		if near(point(entry.position),a,b,pad+(90. if entry.kind=="spawn" else 70.)):return true
	for entry in region.objectives+region.events:
		if near(point(entry.position),a,b,pad+70.):return true
	for room in region.rooms:
		var door:Rect2=arena.geometry.rect(room.door)
		if near(arena.projection.logical_to_world(door.get_center()),a,b,pad+85.):return true
		if room.has("shutter"):
			var rect:Rect2=arena.geometry.rect(room.shutter)
			var span:=Vector2(100.,rect.size.y*.5).length()*sqrt(2.)
			if near(arena.projection.logical_to_world(rect.get_center()),a,b,pad+span):return true
	var runtime:Dictionary=arena.state.expedition.maps[arena.loaded_map]
	for cache in runtime.containers.values():
		if near(point(cache.position),a,b,pad+64.):return true
	for bag in arena.state.world.exploration.death_bags.values():
		if bag.map_id==arena.loaded_map and near(point(bag.position),a,b,pad+64.):return true
	for npc in arena.state.world.get("recruitment",{}).get("candidates",{}).values():
		if npc.map_id==arena.loaded_map and not npc.accepted:
			if near(arena.projection.logical_to_world(point(npc.logical_position)),a,b,pad+70.):return true
	return false

# A conservative projected hull covers the entire landing area including rounded ends.
# Reject tight spaces instead of shrinking or rotating the strip behind the player's back.
static func open_rect(arena,a:Vector2,b:Vector2,edge:Vector2,side:Vector2)->bool:
	var hull:=ConvexPolygonShape2D.new()
	var corners:=PackedVector2Array()
	for p in [a-edge-side,b+edge-side,b+edge+side,a-edge+side]:
		corners.append(arena.projection.logical_to_world(p))
	hull.points=corners
	var query:=PhysicsShapeQueryParameters2D.new()
	query.shape=hull
	query.collision_mask=Mask
	return arena.get_world_2d().direct_space_state.intersect_shape(query,1).is_empty()

static func safe(actor,strip:Dictionary,bottle_radius:float)->bool:
	var arena=actor.arena
	if not arena.combat_map_ready() or not is_instance_valid(arena.geometry):return false
	var grid:GridProjection=arena.projection
	var a:=point(strip.strip_start)
	var b:=point(strip.strip_end)
	var front:=grid.logical_to_world(a)
	var back:=grid.logical_to_world(b)
	var radius:float=strip.radius
	var unit:=a.direction_to(b)
	if unit.is_zero_approx() or not arena.clear_line(actor.position,front,Mask) or not arena.clear_line(actor.position,back,Mask):return false
	if protected(arena,front,back,radius*sqrt(2.)):return false
	var side:=unit.orthogonal()
	if not open_rect(arena,a,b,unit*radius,side*radius):return false
	# Keep one continuous shoulder of dry ground wide enough to walk past the strip.
	for sign_y in [-1.,1.]:
		var offset:Vector2=side*sign_y*(radius+Clearance)
		if not open_rect(arena,a+offset,b+offset,unit*radius,side*Clearance):continue
		var clear:=true
		for zone in arena.state.expedition.maps[arena.loaded_map].get("zones",[]):
			if zone.kind!="glue_flask" or zone.left<=0.:continue
			var start:=a+offset-unit*radius
			var end:=b+offset+unit*radius
			if zone.has("strip_start"):
				var gap:=Geometry2D.get_closest_points_between_segments(start,end,point(zone.strip_start),point(zone.strip_end))
				if gap[0].distance_to(gap[1])<=zone.radius+Clearance:clear=false
			elif near(grid.world_to_logical(point(zone.at)),start,end,bottle_radius+Clearance):clear=false
			if not clear:break
		if clear:return true
	return false

static func prepare(actor,r:Dictionary,target:Vector2,bottle_radius:float)->bool:
	var arena=actor.arena
	if not arena.combat_map_ready():return false
	var grid:GridProjection=arena.projection
	var center:=grid.world_to_logical(target)
	var start:=grid.world_to_logical(actor.position)
	var offset:Vector2=start.direction_to(center)*actor.spec.half_length
	var a:=center-offset
	var b:=center+offset
	var strip:={"kind":"glue_flask","owner":actor.enemy_id,"at":[target.x,target.y],
		"strip_start":[a.x,a.y],"strip_end":[b.x,b.y],"radius":actor.spec.width*.5}
	if not safe(actor,strip,bottle_radius):return false
	r.resin=strip
	arena.emit_sfx("resin_draw",actor.position,true,actor.enemy_id)
	return true

static func land(actor,r:Dictionary,lifetime:float,bottle_radius:float)->bool:
	var strip:Dictionary=r.get("resin",{})
	r.erase("resin")
	if strip.is_empty() or r.vitals.hp<=0. or not safe(actor,strip,bottle_radius):return false
	var arena=actor.arena
	var region:Dictionary=arena.state.expedition.maps[arena.loaded_map]
	if not region.has("zones"):region.zones=[]
	strip.left=lifetime
	region.zones.append(strip)
	var at:=point(strip.at)
	if arena.clear_line(arena.player.position,at,1) and arena.perceived_brightness(at)>.12:
		arena.emit_sfx("resin_land",at,true,actor.enemy_id)
	return true
