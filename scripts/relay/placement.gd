extends RefCounted
## Non-mutating read of the same footprint, visibility and material checks as construction.
const Perimeter=preload("res://scripts/base/base_geometry.gd")
var arena
var mesh:MeshInstance3D
var cell:=Vector2i.ZERO
var valid:=false
var reason:=""
var purchase_key:=""
var affordable:=false
var polygon:=PackedVector2Array()
var kind:=""

func sync(stage):
	kind=arena.placing_type
	if kind.is_empty():
		if is_instance_valid(mesh):mesh.visible=false
		return
	if not is_instance_valid(mesh):
		mesh=MeshInstance3D.new()
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.transparency=.46
		stage.add_child(mesh)
	arena.management.facility_layout.feedback_left=0.
	mesh.visible=true
	mesh.mesh=stage.parts[stage.Models[kind]]
	cell=arena.mouse_build_cell()
	var bounds:Array=arena.state.base.bounds
	var extent:Array=arena.building.config.types[kind].size
	var rect:=Rect2(Vector2(cell)*48.,Vector2(extent[0],extent[1])*48.)
	mesh.position=stage.flat(arena.grid.logical_to_world(rect.get_center()))
	polygon=arena.grid.rect_polygon(rect)
	var in_view:=true
	for p in polygon:
		if not arena.get_viewport_rect().has_point(arena.get_canvas_transform()*p):in_view=false
	var area:=Rect2i(bounds[0],bounds[1],bounds[2],bounds[3])
	var key:String=kind+"|"+arena.moving_id+"|"+arena.warehouse_signature
	if key!=purchase_key:
		purchase_key=key
		affordable=not arena.moving_id.is_empty() or arena.inventory.exchange(arena.state,arena.building.config.types[kind].cost,{},false).ok
	reason=""
	if not in_view:reason="把整栋建筑移到画面内"
	elif not arena.building.preparation(arena.state):reason="清晨或黄昏才能建"
	elif not area.encloses(Rect2i(cell,Vector2i(extent[0],extent[1]))):reason="超出基地范围"
	elif rect.intersects(Perimeter.entrance_reservation(bounds)):reason="入口通道需保持畅通"
	elif not arena.building.valid_position(arena.state,kind,[cell.x,cell.y],area,arena.moving_id):reason="这里有东西挡着或禁止建造"
	elif not affordable:
		var price:Dictionary=arena.building.config.types[kind].cost
		var hint:String=arena.management.facility_layout.shortage(price,arena.inventory.count(arena.state,"scrap","warehouse"),
			arena.inventory.count(arena.state,"scrap","bag"),"仓库缺材料")
		reason="仅预览，"+hint
	valid=reason.is_empty()

func draw(canvas:Control):
	if kind.is_empty():return
	var t:Transform2D=arena.get_canvas_transform()
	t=Transform2D.IDENTITY.scaled(Vector2.ONE/canvas.factor)*t
	var ink:=Color("8acaad") if valid else Color("f0936f")
	var bounds:Array=arena.state.base.bounds
	for zone in arena.building.config.forbidden:
		var r=Rect2(zone[0]*48,zone[1]*48,zone[2]*48,zone[3]*48)
		canvas.draw_colored_polygon(t*arena.grid.rect_polygon(r),Color("eb834347"))
	canvas.draw_colored_polygon(t*arena.grid.rect_polygon(Perimeter.entrance_reservation(bounds)),Color("eb834347"))
	var points:PackedVector2Array=t*polygon
	canvas.draw_colored_polygon(points,Color(ink,.32))
	points.append(points[0])
	canvas.draw_polyline(points,ink,3.)
	var title:String=canvas.Text[kind]+"    "+("左键放置" if valid else reason)+"    Esc 取消"
	var width:=ceilf(canvas.face.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,canvas.text_size).x)+32.
	canvas.draw_rect(Rect2(640-width*.5,533,width,42),canvas.shade)
	canvas.draw_string(canvas.face,Vector2(640-width*.5,561),title,HORIZONTAL_ALIGNMENT_CENTER,width,canvas.text_size,ink)
