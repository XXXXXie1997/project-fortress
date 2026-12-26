extends RefCounted
## 选择只是本地预览。实际落点及尚未播出的声音与本次地图一起保存。
const Resin=preload("res://scripts/world/enemies/resin_strip.gd")
const THROW_RANGE:=320.
const Delay:=.85
const Types:=["rattle","light_stick","glue_flask"]
const Flight:=.25
const Lifetime:={"light_stick":18.,"glue_flask":4.}
# Provisional floor radii in logical map units. Project exactly once for the mesh.
const Radius:={"light_stick":196.,"glue_flask":80.}
const GlueSpeed:=.70

static func active_zones(arena)->Array:
	var exp:Dictionary=arena.state.get("expedition",{})
	if not exp.get("active",false) or exp.map_id!=arena.loaded_map:return []
	return exp.maps[exp.map_id].get("zones",[])

static func covers(arena,point:Vector2,kind:String)->bool:
	for zone:Dictionary in active_zones(arena):
		if zone.kind!=kind or zone.left>Lifetime[kind] or zone.left<=0.:continue
		var p:GridProjection=arena.projection
		if zone.has("strip_start"):
			if Resin.inside(zone,p.world_to_logical(point)):return true
			continue
		var center:=Vector2(zone.at[0],zone.at[1])
		if p.world_to_logical(center).distance_squared_to(p.world_to_logical(point))<=Radius[kind]*Radius[kind] and arena.clear_line(center,point,1):return true
	return false

static func pace(arena,point:Vector2)->float:
	return GlueSpeed if covers(arena,point,"glue_flask") else 1.


static func valid(arena,point:Vector2)->bool:
	if not arena.state.expedition.get("active",false) or not arena.combat_map_ready():return false
	var start:Vector2=arena.player.global_position
	var distance:=start.distance_to(point)
	if not point.is_finite() or distance<22. or distance>THROW_RANGE or not arena.clear_line(start,point,9):return false
	var query:=PhysicsPointQueryParameters2D.new()
	query.position=point
	query.collision_mask=9
	return arena.get_world_2d().direct_space_state.intersect_point(query,1).is_empty()

static func toss(arena,point:Vector2,kind:="rattle")->bool:
	if kind not in Types or not valid(arena,point) or arena.state.player.vitals.hp<=0.:return false
	var region:Dictionary=arena.state.expedition.maps[arena.state.expedition.map_id]
	if not arena.inventory.consume(arena.state,kind,1):return false
	var p:Vector2=arena.player.position
	var item:={"from":[p.x,p.y],"at":[point.x,point.y],"left":Flight}
	if kind=="rattle":
		if not region.has("decoys"):region.decoys=[]
		item.count=0
		region.decoys.append(item)
	else:
		if not region.has("zones"):region.zones=[]
		item.kind=kind
		item.left+=Lifetime[kind]
		region.zones.append(item)
	if not arena.session_context.is_empty():arena.session_context.coordinator.request_save.call_deferred()
	return true

static func tick(arena,dt:float):
	var exp:Dictionary=arena.state.expedition
	if not exp.get("active",false) or exp.map_id!=arena.loaded_map:return
	var region:Dictionary=exp.maps[exp.map_id]
	if region.has("zones"):
		var zones:Array=region.zones
		for i in range(zones.size()-1,-1,-1):
			zones[i].left-=dt
			if zones[i].left<=0.:zones.remove_at(i)
		if zones.is_empty():region.erase("zones")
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
	for zone:Dictionary in active_zones(arena):
		var left:float=zone.left-Lifetime[zone.kind]
		if left<=0.:continue
		var t:=clampf(1.-left/Flight,0.,1.)
		var at:=Vector2(zone.at[0],zone.at[1])
		var pos:=Vector2(zone.from[0],zone.from[1]).lerp(at,t)-Vector2.DOWN*(32.*(1.-t)+sin(t*PI)*64.)
		surface.draw_texture_rect(preload("res://scripts/relay/supplies.gd").icon(zone.kind),Rect2(canvas*pos/factor-Vector2(11,18),Vector2(22,22)),false)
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
