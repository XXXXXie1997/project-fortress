extends RefCounted
## 选择只是本地预览。实际落点及尚未播出的声音与本次地图一起保存。
const THROW_RANGE:=320.
const Delay:=.85

static func valid(arena,point:Vector2)->bool:
	if not arena.state.expedition.get("active",false) or not arena.combat_map_ready():return false
	var start:Vector2=arena.player.global_position
	var distance:=start.distance_to(point)
	if not point.is_finite() or distance<22. or distance>THROW_RANGE or not arena.clear_line(start,point,9):return false
	var query:=PhysicsPointQueryParameters2D.new()
	query.position=point
	query.collision_mask=9
	return arena.get_world_2d().direct_space_state.intersect_point(query,1).is_empty()

static func toss(arena,point:Vector2)->bool:
	if not valid(arena,point) or arena.state.player.vitals.hp<=0.:return false
	var region:Dictionary=arena.state.expedition.maps[arena.state.expedition.map_id]
	if not arena.inventory.consume(arena.state,"rattle",1):return false
	if not region.has("decoys"):region.decoys=[]
	var p:Vector2=arena.player.position
	region.decoys.append({"from":[p.x,p.y],"at":[point.x,point.y],"left":.25,"count":0})
	if not arena.session_context.is_empty():arena.session_context.coordinator.request_save.call_deferred()
	return true

static func tick(arena,dt:float):
	var exp:Dictionary=arena.state.expedition
	if not exp.get("active",false) or exp.map_id!=arena.loaded_map:return
	var region:Dictionary=exp.maps[exp.map_id]
	if not region.has("decoys"):return
	var list:Array=region.decoys
	for i in range(list.size()-1,-1,-1):
		var item:Dictionary=list[i]
		item.left-=dt
		if item.left>0.:continue
		var at:=Vector2(item.at[0],item.at[1])
		arena.emit_sfx("rattle",at,true,"decoy")
		for enemy in arena.targets:
			if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():continue
			if enemy.position.distance_to(at)>arena.ai_config.hearing_range*.7:continue
			var r:Dictionary=enemy.record()
			if r.vitals.hp<=0. or r.alerted or r.call_left>0. or r.attack_left>0.:continue
			enemy.hear(at)
		item.count+=1
		if item.count>=2:list.remove_at(i)
		else:item.left+=Delay
	if list.is_empty():region.erase("decoys")

static func draw(surface,arena,canvas:Transform2D,factor:float):
	var exp:Dictionary=arena.state.expedition
	if not exp.get("active",false):return
	for item in exp.maps[exp.map_id].get("decoys",[]):
		var at:=Vector2(item.at[0],item.at[1])
		var t:=clampf(1.-float(item.left)/.25,0.,1.)
		var pos:=at
		if item.count==0:
			pos=Vector2(item.from[0],item.from[1]).lerp(at,t)-Vector2.DOWN*(32.*(1.-t)+sin(t*PI)*64.)
		elif item.left>Delay-.28:
			var delta:float=(Delay-item.left)/.28
			surface.draw_arc(canvas*at/factor,8.+15.*delta,0.,TAU,18,Color("f3bc74",1.-delta),1.5)
		surface.draw_texture_rect(preload("res://scripts/relay/supplies.gd").icon("rattle"),Rect2(canvas*pos/factor-Vector2(11,18),Vector2(22,22)),false)
