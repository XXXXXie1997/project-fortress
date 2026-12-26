extends Node2D
## MapGeometry owns the anchors and collision bodies. This adapter owns the depth pass.
const Area=preload("res://scripts/relay/field.gd")
const Anchor=preload("res://scripts/art/hd_rig_actor.gd")
const Icons={"spawn":"Camp","extraction":"Evac","travel":"Relay","exit":"Sign",
	"objective":"Record","event":"Distress","cache":"Strongbox","prototype_rack":"Salvage",
	"calibration_case":"Strongbox","garage_case":"Strongbox","clinic_locker":"Strongbox","crate":"Salvage","satchel":"Satchel","loot":"Satchel","courier_pack":"Satchel"}
var geometry
var arena
var layer:=CanvasLayer.new()
var view:=SubViewport.new()
var stage:Area
var surface:=TextureRect.new()
var props:={}
var sample_gun:MeshInstance3D
var landmarks:={}
var anchors:={}
var indicators
const Details = preload("res://scripts/relay/story_props.gd")
var road_sign:Dictionary
var freight_clock:Node3D
const People=preload("res://scripts/game/session/resident_memories.gd")
var roadside:Dictionary={}
var signal_time := 0.

func setup(map:Node2D):
	geometry=map
	arena=map.arena
	process_priority=89
	layer.layer=-2
	add_child(layer)
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	layer.add_child(view)
	resize()
	get_window().size_changed.connect(resize)
	stage=Area.new() if geometry.content.id=="suburbs" else preload("res://scripts/relay/district_field.gd").new()
	stage.arena=arena
	stage.geometry=geometry
	view.add_child(stage)
	surface.texture=view.get_texture()
	surface.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	surface.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	surface.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.add_child(surface)
	arena.child_entered_tree.connect(encounter)
	for room in geometry.content.rooms:
		var flag:=Node2D.new()
		add_child(flag)
		geometry.roofs.append({"rect":geometry.rect(room.rect),"node":flag})
	if geometry.content.id!="suburbs":arena.player.visual.modulate.a=0.
	indicators=preload("res://scripts/relay/field_markers.gd").new()
	indicators.arena=arena
	indicators.stage=stage
	layer.add_child(indicators)
	var meters=preload("res://scripts/relay/field_meters.gd").new()
	meters.arena=arena
	layer.add_child(meters)

func resize():
	var window:=Vector2(get_window().size)
	var ratio:=minf(1.,minf(1920./maxf(1.,window.x),1080./maxf(1.,window.y)))
	view.size=Vector2i((window*ratio).round()).maxi(2)

func encounter(node:Node):
	if node.get_script()==preload("res://scripts/game/session/survivor_encounter.gd"):
		stage.people.add_visitor.call_deferred(node)

func add_landmarks():
	var data:Dictionary=arena.catalog[geometry.content.id]
	if data.id=="suburbs":
		var owner:Dictionary=arena.state.world.get("recruitment",{}).get("candidates",{}).get(People.PLATE_OWNER,{})
		if not owner.is_empty():
			var point:Vector2=arena.projection.logical_to_world(Vector2(owner.logical_position[0],owner.logical_position[1]))
			roadside=Details.roadside_board(stage,stage.flat(point)+Vector3(-1.67,.055,.38))
			update_board()
	for id in data.points:
		var entry:Dictionary=data.points[id]
		landmarks[id]=add_prop(entry.kind,Vector2(entry.position[0],entry.position[1]))
	for group in ["objectives","events"]:
		for entry in data[group]:
			var anchor:=add_prop("objective" if group=="objectives" or entry.id=="freight_sample" else "event",Vector2(entry.position[0],entry.position[1]))
			if entry.id=="freight_sample":
				freight_clock=Details.clock_model(props[anchor],Vector3(-.67,0,.48))
			landmarks[entry.id]=anchor
			if entry.id=="survey_clinic":
				var night:bool=arena.state.expedition.period=="night"
				Details.clinic(props[anchor],night)
				for room in geometry.content.rooms:
					if room.id!="clinic":continue
					var door:Rect2=geometry.rect(room.door)
					var threshold:Vector2=geometry.projection.logical_to_world(Vector2(door.get_center().x,door.end.y))
					indicators.clinic_door=threshold
					Details.clinic_entrance(stage,stage.flat(threshold),night)
					break

func update_board():
	var joined:bool=People.PLATE_OWNER in arena.state.base.get("recruited_sources",[])
	roadside.plate.visible=not joined
	roadside.chalk.visible=joined

func add_prop(id:String,point:Vector2)->Node2D:
	var anchor:=Node2D.new()
	geometry.add_child(anchor)
	anchor.position=point
	var pt:=stage.flat(point)
	var obj:=stage.unique(Icons[id],pt.x,pt.z)
	if id in ["calibration_case","garage_case","clinic_locker"]:kit_lid(obj,id)
	if id=="prototype_rack":sample_gun=preload("res://scripts/relay/armory_models.gd").display_rack(obj)
	if id=="event" and geometry.content.id=="suburbs":
		road_sign=Details.stop(obj)
	obj.position.y=.047
	if id=="loot":obj.scale=Vector3.ONE*.55
	if id=="courier_pack":
		obj.mesh=preload("res://scripts/relay/infected_parts.gd").pack()
		obj.rotation=Vector3(-.38,.7,.19)
		obj.position.y=.39
	if id=="spawn":
		obj.position-=Vector3(1.39,0,1.39)
	if id in ["spawn","exit","travel"]:stage.hide_when_near(obj)
	props[anchor]=obj
	anchor.tree_exiting.connect(release.bind(anchor),CONNECT_ONE_SHOT)
	return anchor

func kit_lid(obj:MeshInstance3D,id:String):
	var bounds:=obj.mesh.get_aabb()
	var top:=bounds.get_center()
	top.y=bounds.end.y
	var trim:=Color("d48739") if id=="calibration_case" else Color("68b9ae")
	var width:=bounds.size.x
	var depth:=bounds.size.z
	var iron:=Color("283439")
	var ivory:=Color("f1e2ba")
	var bars:Array[MeshInstance3D]=[]
	for side in [-1,1]:
		var offset:=Vector3(width*.36*side,0.,0.)
		bars.append(Details.block(obj,top+offset,Vector3(.094,.05,depth+.02),trim))
		bars.append(Details.block(obj,top+offset+Vector3(0,-.13,depth*.5),Vector3(.094,.29,.035),trim))
	bars.append(Details.block(obj,top+Vector3.UP*.045,Vector3(width*.57,.084,depth*.76),iron))
	if id=="clinic_locker":
		bars.append(Details.block(obj,top+Vector3.UP*.1,Vector3(.42,.04,.13),ivory))
		bars.append(Details.block(obj,top+Vector3.UP*.1,Vector3(.13,.041,.42),ivory))
	else:
		# Spring-loaded gauge for the ring, an upright aperture for the sight.
		var h:=.08 if id=="calibration_case" else .19
		for side in [-1,1]:
			bars.append(Details.block(obj,top+Vector3(.19*side,h,0),Vector3(.085,h*1.7,.29),trim))
		bars.append(Details.block(obj,top+Vector3(0,h*1.85,-.1),Vector3(.46,.08,.09),ivory))
		bars.append(Details.block(obj,top+Vector3(0,.105,.1),Vector3(.32,.04,.1),trim))
	obj.set_meta("kit_lid",bars)

func release(anchor:Node2D):
	if props.has(anchor):
		if is_instance_valid(props[anchor]):props[anchor].queue_free()
		props.erase(anchor)

func visible_at(point:Vector2)->bool:
	var feet:Vector2=geometry.projection.world_to_logical(arena.player.position)
	var dst:Vector2=geometry.projection.world_to_logical(point)
	for roof in geometry.roofs:
		if roof.rect.has_point(dst) and not roof.rect.grow(8).has_point(feet):return false
	return true

func ground_point(p:Vector2)->Vector3:
	return stage.flat(p)

# The old suburbs rig also controls combat capsule sizes and origin samples.
# Retain that calculation only for this map. Its meshes never enter the visible pass.
func sample(actor:CharacterBody2D,kind:String,dt:float):
	if actor.is_queued_for_deletion():return
	if not anchors.has(actor):
		var rig:=Anchor.new()
		rig.hide()
		stage.add_child(rig)
		rig.configure(actor,self,kind)
		anchors[actor]=rig
		actor.tree_exiting.connect(drop_anchor.bind(actor),CONNECT_ONE_SHOT)
	if kind=="survivor":anchors[actor].advance(dt)

func drop_anchor(actor:Node):
	if anchors.has(actor):
		if is_instance_valid(anchors[actor]):anchors[actor].queue_free()
		anchors.erase(actor)

func _process(dt:float):
	if geometry.is_queued_for_deletion() or arena.geometry!=geometry or not is_instance_valid(arena.player):return
	if geometry.content.id=="suburbs":
		sample(arena.player,"survivor",dt)
		for actor in arena.targets:
			if is_instance_valid(actor):sample(actor,actor.kind,dt)
	surface.size=get_viewport_rect().size
	stage.update_field(dt)
	if not roadside.is_empty():update_board()
	if is_instance_valid(sample_gun):sample_gun.visible=not arena.state.world.exploration.get("collected",{}).has("armory_sample")
	if freight_clock: freight_clock.visible=not arena.state.world.get("clock_taken",false)
	if not road_sign.is_empty():
		signal_time += dt
		Details.update_stop(road_sign,arena.state,signal_time,dt)
	for anchor in props:
		var obj:MeshInstance3D=props[anchor]
		obj.visible=anchor.visible and visible_at(anchor.position)
		if obj.material_override==null:
			var delta:Vector2=anchor.position-arena.player.position
			obj.transparency=.91 if absf(delta.x)<34. and delta.y>=-8. and delta.y<obj.mesh.get_aabb().size.y*60. else 0.

		if obj.has_meta("kit_lid"):
			for part in obj.get_meta("kit_lid"):part.transparency=obj.transparency
	if is_instance_valid(sample_gun):sample_gun.transparency=sample_gun.get_parent().transparency

func _exit_tree():
	if is_instance_valid(arena) and is_instance_valid(arena.player) and is_instance_valid(arena.player.visual):
		if not is_instance_valid(arena.geometry) or arena.geometry.content.id=="suburbs" or arena.geometry.presentation==null:
			arena.player.visual.modulate.a=1.
