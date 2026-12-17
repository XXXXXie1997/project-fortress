extends Control
## Fixed title diorama. Only the beacon is animated on the canvas.
const Kit=preload("res://scripts/ui/keeper_theme.gd")
const PAPER:=Color("fff3d8")
const AMBER:=Color("ffb354")
const ICE:=Color("80e0dd")
const INK:=Color("0b1722")
var title_scene:=true
var show_logo:=true
var loss_frame:Texture2D
var clock:=0.
var shade:=GradientTexture1D.new()
static var heavy:FontVariation
var vista:SubViewport
var district:Node3D
var beacon:=Vector2.ZERO

func _ready():
	size=Vector2(1280,720)
	mouse_filter=Control.MOUSE_FILTER_STOP
	shade.gradient=Gradient.new()
	shade.gradient.offsets=PackedFloat32Array([0.,.19,.32,.54,.78,1.])
	shade.gradient.colors=PackedColorArray([Color("07131ff9"),Color("091721fa"),Color("091b28ef"),Color("0b1c2d60"),Color("07152204"),Color("0b203507")])
	visibility_changed.connect(refresh)
	refresh()

func refresh():
	if not is_inside_tree():return
	if title_scene and visible:
		if not is_instance_valid(vista):
			vista=SubViewport.new()
			vista.own_world_3d=true
			vista.msaa_3d=Viewport.MSAA_2X
			add_child(vista)
			district=preload("res://scripts/relay/block_world.gd").new()
			vista.add_child(district)
			district.camera.size=760./district.CELL
			district.use_light(2)
			district.lights[4].light_energy=3.75
			district.update_frame(Vector2.ZERO,Vector2(-224,-62),Vector2.ZERO,0.)
			texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
			_render_title()
	elif is_instance_valid(vista):
		vista.render_target_update_mode=SubViewport.UPDATE_DISABLED
		if not visible:
			vista.queue_free()
			vista=null
			district=null
	queue_redraw()

func _render_title() -> void:
	# PixelLayout scales the UI in integer tiers. Keep the 3D layer at output resolution.
	var resolution:=get_window().size
	if resolution.x<2 or resolution.y<2:return
	vista.size=resolution
	vista.render_target_update_mode=SubViewport.UPDATE_ONCE
	beacon=district.camera.unproject_position(Vector3(-2.69,4.45,-2.47))*size/Vector2(vista.size)

static func headline()->Font:
	if heavy==null:
		heavy=Kit.pixel_font().duplicate()
		heavy.variation_opentype={TextServerManager.get_primary_interface().name_to_tag("wght"):900.}
	return heavy

func _process(delta:float):
	if not is_visible_in_tree() or not title_scene or not is_instance_valid(district):return
	clock+=delta
	if vista.size!=get_window().size:_render_title()
	queue_redraw()

func _draw():
	var bounds=Rect2(Vector2.ZERO,size)
	if title_scene and is_instance_valid(vista):
		draw_texture_rect(vista.get_texture(),bounds,false)
		draw_texture_rect(shade,bounds,false)
		var flash:=pow(maxf(0.,sin(clock*2.8)),10)
		for i in range(1,9):
			draw_circle(beacon,float(i*2),Color(1,.21,.04,flash*.095))
		draw_circle(beacon,3.,Color(1,.4,.17,.6+flash*.4))
	if not show_logo:
		if loss_frame != null and not title_scene:
			draw_texture_rect(loss_frame,bounds,false,Color("e3b097"))
		draw_rect(bounds,Color("040b13bb"))
		return
	var face=headline()
	draw_string(face,Vector2(73,178),"幸存者基地",HORIZONTAL_ALIGNMENT_LEFT,-1,72,PAPER)
	for i in 5:
		var h:int=[4,12,22,12,4][i]
		draw_rect(Rect2(82+i*6,213-h*.5,3,h),AMBER)
	draw_string(face,Vector2(128,219),"P R O J E C T    F O R T R E S S",HORIZONTAL_ALIGNMENT_LEFT,-1,16,AMBER)
	draw_line(Vector2(82,254),Vector2(437,254),Color("abc9d160"),1)

static func flat(fill:Color, edge:Color=Color.TRANSPARENT, pad:int=0, side:int=SIDE_LEFT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width(side,3)
	style.content_margin_left = pad
	style.content_margin_right = pad
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	return style

static func frame() -> StyleBoxFlat:
	var style := flat(Color("101e29"),AMBER,28,SIDE_TOP)
	style.content_margin_top = 22
	style.content_margin_bottom = 24
	style.shadow_size = 16
	style.shadow_color = Color("030b1290")
	return style

static func style_button(b:Button, primary:=false, compact:=false) -> void:
	b.custom_minimum_size.y = 35 if compact else 46
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",16 if compact else 19)
	b.add_theme_stylebox_override("normal",flat(AMBER if primary else Color("192d3bed"),Color("ffd899") if primary else Color("466371"),14))
	b.add_theme_stylebox_override("hover",flat(Color("ffdc9a") if primary else Color("304c59"),PAPER,14))
	b.add_theme_stylebox_override("pressed",flat(ICE,Color.WHITE,14))
	b.add_theme_stylebox_override("disabled",flat(Color("172532af"),Color("394753"),14))
	var border:=flat(Color.TRANSPARENT,ICE)
	border.set_border_width_all(2)
	b.add_theme_stylebox_override("focus",border)
	for role in ["font_color","font_hover_color","font_focus_color"]:
		b.add_theme_color_override(role,INK if primary else PAPER)
	b.add_theme_color_override("font_pressed_color",INK)

static func line(parent:Node, caption:String, color:Color, pixels:int=18) -> Label:
	var l := Label.new()
	l.text = caption
	l.add_theme_color_override("font_color",color)
	l.add_theme_font_size_override("font_size",pixels)
	parent.add_child(l)
	return l

static func slot_info(saver:SaveService, id:String, maps:Dictionary) -> Dictionary:
	var snapshot := saver.load_snapshot(id)
	if not snapshot.ok:
		var path := saver.root.path_join(id).path_join("latest.json")
		var exists := FileAccess.file_exists(path) or FileAccess.file_exists(path+".bak")
		return {"empty":not exists,"ok":false,"text":"进度损坏，请换一个存档位" if exists else "空存档"}
	var s:Dictionary = snapshot.state
	var phase:String = {"morning":"清晨","day":"白天","dusk":"黄昏","night":"夜晚"}.get(s.get("phase",""),"")
	var place:String = "避难所"
	if s.get("expedition",{}).get("active",false):
		var region:String = s.expedition.get("map_id","")
		place = preload("res://scripts/content/catalog.gd").AREAS.get(region,maps.get(region,{}).get("title","野外"))
	var recovered:bool = snapshot.get("recovered",false)
	var note := "  ·  备份" if recovered else ""
	return {"empty":false,"ok":true,"recovered":recovered,"text":"第 %d 天  /  %s  /  %s%s" % [s.day,phase,place,note]}
