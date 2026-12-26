extends Control
## Screen-space names stay above the roof while their anchors follow the physical fixture.
const Body=preload("res://scripts/combat/body_geometry.gd")
const Screen=preload("res://scripts/relay/screen.gd")
const Text={"warehouse":"仓库能源站","quest":"任务终端","technology":"科技终端","workstation":"工作站","trade":"贸易站","generator":"发电厂","turret":"炮塔","farm":"农田","shield":"护盾门"}
const Elevation={"warehouse":120,"quest":192,"technology":148,"workstation":119,"trade":109,"generator":154,"turret":103,"farm":65,"shield":144}
var arena
var stage
var preview
const Works=preload("res://scripts/relay/works.gd")
const Gate=preload("res://scripts/base/base_geometry.gd")
var talk_boxes:Dictionary={}
var pins:Dictionary={}
var tower_pins:Dictionary={}
var tower_hover:Dictionary={}
const Tower=preload("res://scripts/relay/tower_status.gd")
const Signals=preload("res://scripts/relay/signals.gd")
const Pressure=Rect2(496,22,288,44)
var ready_count:=0
var near_gate:=0
var alive:=0
var breached:=0
const Art=preload("res://scripts/relay/supplies.gd")
var order_signature:=[]
var order_free:=false
var warnings=preload("res://scripts/relay/warnings.gd").new()
var factor:=1.
var obstacles:Array[Rect2]=[]
var text_size:=16
var face:Font
var shade:=Color("0b171de8")
var pale:=Color("ddd3b8")

# 序号沿用基地建造顺序，拆除或搬迁时不重排。
static func facility_name(kind:String,id:String)->String:
	var title:String=Text.get(kind,"设施")
	if kind not in ["generator","turret","farm"] or not id.begins_with("building_"):return title
	var serial:=id.trim_prefix("building_")
	return title+" #%02d"%int(serial) if serial.is_valid_int() else title

func _ready():
	arena.session_context.shell.panel.visibility_changed.connect(refresh_visibility)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	face=Screen.headline()

func refresh_visibility():
	visible=not arena.session_context.shell.panel.visible

func _process(_dt):
	var viewport:=get_viewport_rect().size
	if size*factor!=viewport:
		factor=preload("res://scripts/ui/pixel_layout.gd").ui_scale(viewport)
		scale=Vector2.ONE*factor
		size=viewport/factor
		text_size=maxi(16,ceili(10./factor))
	queue_redraw()

func order_ready(record:Dictionary) -> bool:
	# Inventory exchange checks actual stack limits and item footprints. Never
	# simulate a delivery every frame or charge the materials a second time.
	var key:=[record.order.recipe,arena.warehouse_signature,arena.state.containers.warehouse.width,arena.state.containers.warehouse.height]
	if key!=order_signature:
		order_signature=key
		var recipe:Dictionary=arena.management.services.production.recipes[record.order.recipe]
		order_free=arena.inventory.exchange(arena.state,{},recipe.output,false).ok
	return order_free

# 只标出实际露在台前的物件，投影与终端模型一起移动。
func keepsake_hint(unit)->String:
	if arena.running or arena.player.position.distance_to(unit.position)>=100.:return ""
	var model=stage.models.get(unit.get_instance_id(),{}).get("mesh")
	if not is_instance_valid(model):return ""
	var rail:Node3D=model.get_node_or_null("Keepsakes")
	if not rail or not rail.is_visible_in_tree() or rail.get_child_count()<2:return ""
	var caption:=preload("res://scripts/game/session/resident_memories.gd").display_name(arena.state)
	if caption.is_empty():return ""
	var point:Vector3=rail.get_child(1).global_position.lerp(rail.get_child(-1).global_position,.5)
	var pixel:Vector2=stage.camera.unproject_position(point)*size/Vector2(stage.get_viewport().size)
	var tip:=pixel.round()+Vector2.UP*12.
	var arrow:=PackedVector2Array([tip+Vector2(-6,-5),tip,tip+Vector2(6,-5)])
	draw_polyline(arrow,shade,6.)
	draw_polyline(arrow,Screen.ICE,3.)
	return caption

func mark(unit):
	var kind:String=unit.kind
	var pos:Vector2=(arena.get_canvas_transform()*unit.position)/factor
	var local:Vector2=arena.player.position-unit.position
	var gate:=kind=="shield"
	var is_quest:=kind=="quest"
	var boosted:bool=arena.running and kind=="turret" and unit.id==Tower.assigned(arena.state)
	if arena.running and (gate or is_quest or (not boosted and not hovered(unit) and local.length()>175.)):return
	var primary:=is_quest or gate or kind=="warehouse"
	var zoom:float=arena.player.camera.zoom.x/factor
	var indicator:=pos-Vector2(0,Elevation[kind]*zoom)
	var visible_here:=Rect2(0,0,1280,720).has_point(indicator)
	if gate and not Rect2(48,32,1184,626).has_point(pos) and not arena.running:return
	if not primary and not visible_here and local.length()>128.:return
	if not primary and not boosted and local.length()>350 and not hovered(unit):return
	var caption:=facility_name(kind,unit.id)
	var graphic:Texture2D
	var nearby:bool=hovered(unit) or local.length()<225.
	var d:Dictionary=unit.data()
	if local.length()<100. and kind in ["quest","technology"] and d.durability>0:caption="[ F ]  "+caption
	if kind=="warehouse" and local.length()<80. and d.durability>0:
		caption="无线充能范围内" if arena.state.base.energy_store.energy>0 else "仓库能源站  ·  储能耗尽"
	var tower_info:Dictionary={}
	var hue:=Screen.AMBER if is_quest else (Screen.ICE if gate or kind=="warehouse" else pale)
	if gate:
		caption+="  %d / %d"%[int(d.energy),int(d.capacity)]
		if d.energy<=0:hue=Color("e1a471")
	elif kind=="turret" and arena.running:
		tower_info=Tower.read(d,boosted,stage.power_level>0)
		hue=Color("ffa17f") if tower_info.blocked else (Screen.ICE if tower_info.charge else pale)
		graphic=Art.icon("drive") if boosted else Signals.icon("emplacement")
		caption=tower_info.short
	elif d.durability<=0:
		caption+="  ·  废墟"
		hue=Color("ee8e6d")
		if nearby:graphic=Works.icon("damage")
	elif kind=="turret" and nearby:
		caption+="  ·  待命"
	elif kind=="farm":
		var plots:Array=d.get("batches",[])
		var waiting:=0
		for row in plots:
			if not row.harvest.is_empty():waiting+=1
		if waiting:
			caption+="  ·  待入库 %d"%waiting
			hue=Screen.AMBER
			graphic=Works.icon("collect")
		elif nearby:
			caption+="  ·  空田" if plots.is_empty() else "  ·  生长中"
			graphic=Works.icon("plant")
	elif kind=="workstation" and d.has("order"):
		var output:Dictionary=arena.management.services.production.recipes[d.order.recipe].output
		graphic=Art.icon(output.keys()[0])
		if order_ready(d):
			caption+="  ·  剩 %d 份"%d.order.remaining
			hue=Screen.ICE
		else:
			caption+="  ·  满仓暂停"
			hue=Screen.AMBER
	elif kind=="generator" and nearby:
		caption+="  ·  早晚各发 %d 电"%(arena.building.config.generation*d.level)
		graphic=Works.icon("power")
	elif hovered(unit):
		caption+="  Ⅰ" if d.level==1 else ("  Ⅱ" if d.level==2 else "  Ⅲ")
	if primary and not nearby:
		graphic=Works.icon({"warehouse":"warehouse","quest":"plans","shield":"shield"}[kind])
		caption="%d / %d"%[int(d.energy),int(d.capacity)] if gate else ("废墟" if d.durability<=0 else "")
	if is_quest and ready_count>0 and d.durability>0:
		caption+=("  ·  " if not caption.is_empty() else "")+"可交 %d 项"%ready_count
		hue=Screen.ICE
	if is_quest and d.durability>0:
		var item:=keepsake_hint(unit)
		if not item.is_empty():caption+="  ·  "+item
	var extra:=32 if graphic!=null else 0
	if tower_info.get("charge",false):extra+=26
	var extent:=Vector2(ceilf(face.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,text_size).x)+31.+extra,32.)
	if caption.is_empty():extent.x=40.
	var center:=indicator
	if not visible_here or indicator.y < 25:
		if not primary and local.length()>128.:return
		var ray:=pos-Vector2(640,360)
		var reach:=maxf(absf(ray.x)/531.,absf(ray.y)/314.)
		if reach>0:center=Vector2(640,360)+ray/reach
	var start:Vector2=(center-extent*.5).clamp(Vector2(25,20),Vector2(1255,700)-extent).round()
	var slot:=Rect2()
	for offset in [Vector2.ZERO,Vector2.UP*40,Vector2.DOWN*40,Vector2.LEFT*extent.x,
			Vector2.RIGHT*extent.x,Vector2(-extent.x,-40),Vector2(extent.x,-40),
			Vector2(-extent.x,40),Vector2(extent.x,40),Vector2(0,80),Vector2(-extent.x,80)]:
		var candidate:=Rect2(start+offset,extent)
		if not Rect2(10,10,1260,700).encloses(candidate):continue
		var blocked:=false
		for rect in obstacles:
			if rect.grow(5).intersects(candidate):
				blocked=true
				break
		if not blocked:
			slot=candidate
			break
	if not slot.has_area():return
	obstacles.append(slot)
	if primary and not nearby:pins[kind]=slot
	if not tower_info.is_empty():
		tower_pins[unit.id]={"rect":slot,"label":facility_name("turret",unit.id)+"  "+tower_info.detail,
			"body":hovered(unit),"anchor":indicator}
	if not visible_here or indicator.y<25 or absf(slot.position.x-start.x)>8.:
		var direction:=(pos-slot.get_center()).normalized()
		var mid:=slot.get_center()
		var tip:=mid+direction*(minf(extent.x*.5/maxf(absf(direction.x),.001),16./maxf(absf(direction.y),.001))+9.)
		var side:=direction.orthogonal()*5.
		draw_colored_polygon(PackedVector2Array([tip,tip-direction*9.-side,tip-direction*9.+side]),hue)
	else:
		var bottom:=slot.get_center()+Vector2.DOWN*16
		draw_line(bottom,bottom+Vector2.DOWN*9,Color(shade),3)
		draw_line(bottom,bottom+Vector2.DOWN*9,hue,1)
	draw_rect(slot,shade)
	draw_rect(Rect2(slot.position,Vector2(3,extent.y)),hue)
	if graphic!=null and graphic.get_width()==24:draw_texture(graphic,slot.position+Vector2(10,4))
	elif graphic!=null:draw_texture_rect(graphic,Rect2(slot.position+Vector2(5 if caption.is_empty() else 8,0),Vector2(32,32)),false)
	if tower_info.get("charge",false):
		var plug:=slot.position+Vector2(42,4)
		draw_texture(Signals.icon("charge"),plug)
		if tower_info.blocked:
			draw_line(plug+Vector2(0,24),plug+Vector2(24,0),shade,5.)
			draw_line(plug+Vector2(0,24),plug+Vector2(24,0),hue,3.)
	if not caption.is_empty():draw_string(face,slot.position+Vector2(15+extra,22),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,text_size,hue)
	if not gate and d.durability>0 and d.durability<d.maximum:
		draw_rect(Rect2(slot.position+Vector2(0,extent.y),Vector2(extent.x*d.durability/d.maximum,3)),Color("c98750"))

func hovered(unit) -> bool:
	return unit.logical_rect.has_point(arena.grid.world_to_logical(arena.get_global_mouse_position()))

func combat_marks(protect_bodies:=false,separate_prompt:=false):
	var zoom:float=arena.player.camera.zoom.x/factor
	var canvas:Transform2D=arena.get_canvas_transform()
	if arena.player.handling!=null:
		var cursor:Vector2=arena.player.handling.render_cursor/factor
		obstacles.append(Rect2(cursor-Vector2(32,26),Vector2(64,58)))
	alive=0
	var guarding:bool=arena.get("running")==true
	near_gate=0
	breached=0
	var bodies:Array[Rect2]=[]
	var bars:Array[Rect2]=[]
	var hero:Vector2=canvas*arena.player.global_position/factor
	bodies.append(Rect2(hero-Vector2(24,92)*zoom,Vector2(48,96)*zoom))
	talk_boxes.clear()
	if "residents" in arena:
		for resident in arena.residents:
			if is_instance_valid(resident) and resident.is_visible_in_tree():
				var pt:Vector2=canvas*resident.global_position/factor
				bodies.append(Rect2(pt-Vector2(22,82)*zoom,Vector2(44,86)*zoom))
	for pair in stage.people.visitors:
		if not is_instance_valid(pair[0]) or not pair[1].visible:continue
		var pt:Vector2=canvas*pair[0].global_position/factor
		bodies.append(Rect2(pt-Vector2(22,82)*zoom,Vector2(44,86)*zoom))
	for actor in arena.targets:
		if not is_instance_valid(actor) or not actor.visible or not actor.art_visual.visible or actor.get_meta("hp",0)<=0:continue
		var base:Vector2=canvas*actor.global_position/factor
		var size_px:=Vector2(58,110) if actor.kind=="boss" else (Vector2(52,91) if actor.kind=="armored" else Vector2(38,82))
		if not Rect2(-64,-32,1408,880).has_point(base):continue
		bodies.append(Rect2(base-Vector2(size_px.x*.5,size_px.y)*zoom,size_px*zoom))
	var pressure:bool=guarding and not arena.session_context.shell.save_notice.visible
	if pressure:obstacles.append(Pressure)
	warnings.begin_frame(bodies)
	if pressure:
		bars.append(Pressure)
		if warnings.crowded:warnings.occupied.reserve(Pressure)
	for actor in arena.targets:
		if not is_instance_valid(actor) or not actor.visible or not actor.art_visual.visible or actor.get_meta("hp",0)<=0:continue
		var d:Dictionary=actor.record()
		if d.vitals.hp<=0:continue
		alive+=1
		if guarding:
			var point:Vector2=arena.grid.world_to_logical(actor.global_position)
			if point.x<Gate.GATE.x-Gate.WALL:breached+=1
			elif point.distance_squared_to(Gate.GATE)<=pow(3.*Gate.CELL,2):near_gate+=1
		var at:Vector2=canvas*actor.global_position/factor
		if not Rect2(-64,-32,1408,880).has_point(at):continue
		warnings.draw(self,actor,d,at,zoom,bodies,bars)
		obstacles.append(bars[-1].grow(4))
	if protect_bodies or not stage.people.visitors.is_empty():obstacles.append_array(bodies)
	var primary:String=arena.session_context.shell.near_candidate()
	for pair in stage.people.visitors:
		if not is_instance_valid(pair[0]) or not pair[1].visible:continue
		var visitor=pair[0]
		var pos:Vector2=canvas*visitor.position/factor
		var close:bool=visitor.label.text.contains("[F]")
		if close and (separate_prompt or primary!=visitor.candidate_id):continue
		if not Rect2(0,0,1280,720).has_point(pos):continue
		var caption:String="[ F ]  交谈" if close else visitor.label.text
		var width:=clampf(ceilf(face.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,text_size).x)+50.,134.,296.)
		var start:=pos-Vector2(width*.5,87.*zoom+36.)
		var box:=Rect2()
		for offset in [Vector2.ZERO,Vector2(0,-40),Vector2(0,-80),Vector2(0,-120),
				Vector2(0,87.*zoom+54.),Vector2(width*.5+42.,44.),Vector2(-width*.5-42.,44.)]:
			var area:=Rect2((start+offset).clamp(Vector2(16,14),Vector2(1264-width,673)).round(),Vector2(width,32))
			var free:=true
			for obstacle in obstacles:
				if area.grow(4.).intersects(obstacle):
					free=false
					break
			if free:
				box=area
				break
		if not box.has_area():continue
		talk_boxes[visitor.candidate_id]=box
		draw_rect(box,shade)
		draw_texture(Works.icon("resident"),box.position+Vector2(3,0))
		draw_string(face,box.position+Vector2(36,22),caption,HORIZONTAL_ALIGNMENT_CENTER,width-42,text_size,Screen.ICE)
		obstacles.append(box)
	var handling=arena.player.handling
	if handling!=null:
		if handling.notice_left>0.:obstacles.append(handling.notice_rect(hero,factor))
		if not handling.impacts.events.is_empty():handling.impacts.draw(self,zoom,bodies)

# Labels yield to the crosshair. Preserve the actual hit rectangle while the
# pointer stays on it, but drop it if the camera or the player moves away.
func update_tower_hover():
	var pointer:=get_local_mouse_position()
	if not tower_hover.is_empty():
		var current:Dictionary=tower_pins.get(tower_hover.id,{})
		if current.is_empty() or not tower_hover.rect.has_point(pointer) or current.anchor.distance_to(tower_hover.anchor)>20.:
			tower_hover.clear()
	for id in tower_pins:
		var pin:Dictionary=tower_pins[id]
		if pin.rect.has_point(pointer):
			tower_hover={"id":id,"rect":pin.rect,"anchor":pin.anchor}
			break

func _draw():
	pins.clear()
	if is_instance_valid(arena) and arena.running:update_tower_hover()
	else:tower_hover.clear()
	tower_pins.clear()
	if not is_instance_valid(arena) or arena.session_context.shell.interface_open():return
	if not arena.placing_type.is_empty():
		preview.draw(self)
		return
	obstacles.assign([Rect2(12,10,282,496 if arena.running else (390 if arena.state.phase=="dusk" else 288)),Rect2(990,10,282,194 if arena.state.quests.active.is_empty() else 241+28*arena.state.quests.active.size()),Rect2(10,514,298,197),
		Rect2(428,595,423,120),Rect2(870,646,400,67),Rect2(566,262,148,123)])
	var phases:Control=arena.session_context.shell.phases
	if phases.visible:
		obstacles.append(Rect2(phases.position/factor-Vector2(23,16),phases.size+Vector2(42,33)))
	var shell=arena.session_context.shell
	if not arena.running and not arena.state.world.exploration.death_bags.is_empty():
		obstacles.append(Rect2(307,23,666,46))
	if shell.save_notice.visible:obstacles.append(Rect2(372,12,536,54))
	if shell.phase_note.visible:obstacles.append(Rect2(shell.phase_note.position/factor,Vector2(510,44)))
	if arena.hud.loss_warning.visible:obstacles.append(Rect2(328,76,624,56))
	tactical_marks()
	combat_marks()
	for first in [true,false]:
		for unit in arena.fixtures:
			if not is_instance_valid(unit) or unit.retired:continue
			if (unit.kind in ["quest","warehouse","shield"])==first:mark(unit)

func tactical_marks():
	var player=arena.player
	if not is_instance_valid(player.tactical) or not arena.combat_map_ready():return
	var tool=player.tactical
	var canvas:Transform2D=arena.get_canvas_transform()
	stage.people.shots.draw(self,canvas,factor,stage)
	if player.handling!=null:player.handling.impacts.fx.draw(self,canvas,factor,stage)
	if arena.state.expedition.get("active",false):
		preload("res://scripts/world/maps/field_tools.gd").draw(self,arena,canvas,factor)
	if player.handling!=null and not player.handling.throw_map.is_empty():return
	if tool.light.enabled:light_falloff(player,canvas)
	if tool.enabled and tool.mode==1 and tool.battery().get("energy",0)>0:
		var start:Vector2=Body.safe_muzzle(player,player.shot_origin(player.visual.aim),Body.TO_FLOOR)
		var end:Vector2=start+player.shot_direction(start,player.visual.aim)*600.
		var hit:=Body.player_ray(player,start,end)
		if not hit.is_empty():end=hit.position
		draw_line(canvas*start/factor,canvas*end/factor,Color("d95448ae"),1.6)
	if tool.enabled and tool.mode==2 and not tool.battery().is_empty():
		# Both footprints use the simulation's existing clipped polygon in tool space.
		footprint(tool,tool.landing,120.,Color("f8b257"),.07)
		footprint(tool,tool.landing,55.,Color("ed7644"),.14)
	if tool.flight>0:
		var t:float=1.-tool.flight/.5
		var location:Vector2=tool.flight_start.lerp(tool.destination,t)+Vector2.UP*100.*sin(t*PI)
		var where:Vector2=(canvas*location/factor).round()
		draw_rect(Rect2(where-Vector2(5,5),Vector2(10,10)),shade)
		draw_rect(Rect2(where-Vector2(3,3),Vector2(6,6)),Screen.AMBER)
	if tool.pulse>0:
		footprint(tool,tool.destination,120.,Color("ff953e"),tool.pulse*.95,tool.pulse*4.)

func footprint(tool,point:Vector2,radius:float,color:Color,fill:float,edge:=.75):
	var shape:PackedVector2Array=tool.get_global_transform_with_canvas()*tool.polygon(point,radius)
	var center:Vector2=arena.get_canvas_transform()*point/factor
	var valid:=false
	for i in shape.size():
		shape[i]/=factor
		if shape[i].distance_squared_to(center)>4.:valid=true
	if not valid:return
	draw_colored_polygon(shape,Color(color,fill))
	shape.append(shape[0])
	draw_polyline(shape,Color(color,edge),1.7)

func light_falloff(player,canvas:Transform2D):
	# The floor glow follows the original cone in 2D, including its clipped edges.
	var pos:Vector2=player.global_position
	var aim:Vector2=pos.direction_to(player.get_global_mouse_position())
	var space:=get_world_2d().direct_space_state
	var bundle:=PackedVector2Array()
	var start:=canvas*pos/factor
	for i in range(25):
		var end:=pos+aim.rotated(-.35+i*.7/24.)*280.
		var hit:=space.intersect_ray(PhysicsRayQueryParameters2D.create(pos,end,1))
		if not hit.is_empty():end=hit.position
		bundle.append(canvas*end/factor)
	for band in range(4,0,-1):
		var cone:=PackedVector2Array([start])
		for p in bundle:cone.append(start.lerp(p,.25*band))
		if start.distance_squared_to(cone[12])>2.:
			draw_colored_polygon(cone,Color(1.,.86,.54,.037))
