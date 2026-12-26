extends RefCounted
## The same folded steel frame holds the route map and the night distribution board.
const Screen=preload("res://scripts/relay/screen.gd")
const Brass=Color("d8ae65")
const Pale=Color("ede3c8")
const Ink=Color("161c1b")
const Oil=Color("252e2b")
const Edge=Color("465049")

static func frame(shell,night:bool):
	var face:=Screen.frame()
	face.bg_color=Ink
	face.border_color=Edge
	face.set_border_width_all(2)
	face.border_width_top=6
	face.content_margin_top=14
	face.content_margin_bottom=13
	face.content_margin_left=24
	face.content_margin_right=24
	face.shadow_size=13
	shell.panel.add_theme_stylebox_override("panel",face)
	shell.rows.add_theme_constant_override("separation",8)
	var label:Label=shell.rows.get_child(0)
	label.custom_minimum_size.y=45
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color",Pale)
	label.add_theme_font_size_override("font_size",24)
	var rail:=Control.new()
	rail.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.add_child(rail)
	rail.draw.connect(paint_rail.bind(rail,night,int(shell.coordinator.state.day),label.text.length()))
	rail.resized.connect(rail.queue_redraw)

static func paint_rail(h:Control,night:bool,day:int,chars:int):
	var x:=float(chars)*24.+22.
	var end:=h.size.x-160.
	for i in 3:
		var p:=Vector2(x+12*i,12)
		h.draw_line(p+Vector2(-7,21),p,Brass,6.)
	h.draw_line(Vector2(x+40,22),Vector2(end,22),Edge,2.)
	h.draw_line(Vector2(x+40,25),Vector2(end,25),Color("070b0a"))
	for i in range(int(x)+48,int(end),18):h.draw_rect(Rect2(i,16,2,5),Edge)
	h.draw_string(Screen.headline(),Vector2(end+15,30),"第 %02d %s"%[day,"夜" if night else "天"],HORIZONTAL_ALIGNMENT_LEFT,-1,18,Pale)
	for i in 2:
		h.draw_rect(Rect2(h.size.x-49,12+12*i,43,8),Color("090f0e"))
		h.draw_rect(Rect2(h.size.x-47,13+12*i,39,4),Color("83bba8") if night else Brass)

static func button(b:Button,primary:bool=false,marked:bool=false):
	var fill:=Brass if primary else (Color("353d32") if marked else Oil)
	for key in ["normal","hover","pressed","disabled","focus"]:
		var focus:bool=key in ["focus","hover"]
		var s:=Screen.flat(Color("dbc69a") if focus else (Color("9c7640") if key=="pressed" else fill),Edge,10,SIDE_BOTTOM)
		s.border_color=Color("0f1211") if primary or focus else (Brass if marked else Color("48534e"))
		s.border_width_bottom=2
		s.corner_radius_top_left=2
		s.corner_radius_bottom_right=2
		b.add_theme_stylebox_override(key,s)
	for role in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:
		b.add_theme_color_override(role,Ink if primary or role!="font_color" else Pale)
	b.add_theme_font_size_override("font_size",18)
