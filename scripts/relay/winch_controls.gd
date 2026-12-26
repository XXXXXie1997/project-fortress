extends Control
## 现场控制盒。沿用外层面板的取消、焦点和提交，世界继续运行。
const Screen=preload("res://scripts/relay/screen.gd")
const Paper=Color("eee4c8")
const Black=Color("0f1516")
const Metal=Color("485451")
const Amber=Color("e4b364")
const Size=Vector2(746,138)
var rig=preload("res://scripts/relay/rig_hud.gd").new()
var status:Label
var preview:=""

func fit(shell,up:Button,salvage:Button,leave:Button,room:String):
	name="WinchControls"
	custom_minimum_size=Size
	mouse_filter=MOUSE_FILTER_IGNORE
	shell.panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	shell.panel.custom_minimum_size=Size
	shell.rows.add_child(self)
	var title:Label=shell.rows.get_child(0)
	title.reparent(self,false)
	title.autowrap_mode=TextServer.AUTOWRAP_OFF
	title.custom_minimum_size=Vector2.ZERO
	title.add_theme_font_size_override("font_size",20)
	title.add_theme_color_override("font_color",Paper)
	title.position=Vector2(48,9)
	title.size=Vector2(144,36)
	title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	status=shell.status
	status.reparent(self,false)
	status.autowrap_mode=TextServer.AUTOWRAP_OFF
	status.position=Vector2(188,9)
	status.size=Vector2(472,36)
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	status.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size",18)
	status.add_theme_color_override("font_color",Color("ffca90"))
	status.text=room
	salvage.disabled=not room.is_empty()
	if salvage.disabled:salvage.tooltip_text=room
	switch_key(up,24,256)
	switch_key(salvage,292,256)
	switch_key(leave,560,162,true)
	# The readout replaces delayed tooltips. Transaction and capacity errors take priority.
	for b:Button in [up,salvage]:
		var info:=b.tooltip_text
		b.accessibility_description=info
		b.tooltip_text=""
		b.mouse_entered.connect(show_hint.bind(info))
		b.focus_entered.connect(show_hint.bind(info))
		b.mouse_exited.connect(clear_hint.bind(info))
		b.focus_exited.connect(clear_hint.bind(info))
	# Confirm cannot operate either irreversible option until one has been selected.
	leave.grab_focus()
	shell.panel.size=Size

func show_hint(info:String):
	if status.text!=preview:return
	preview=info
	status.text=preview
	queue_redraw()

func clear_hint(info:String):
	if preview==info:show_hint("")

func switch_key(b:Button,x:int,w:int,exit:=false):
	b.reparent(self,false)
	b.custom_minimum_size=Vector2(w,62)
	b.position=Vector2(x,51)
	b.size=b.custom_minimum_size
	b.add_theme_font_override("font",Screen.headline())
	b.add_theme_font_size_override("font_size",20)
	b.add_theme_constant_override("h_separation",9)
	b.add_theme_constant_override("icon_max_width",40)
	b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.alignment=HORIZONTAL_ALIGNMENT_CENTER
	for role in ["normal","disabled","pressed","hover","focus","hover_pressed"]:
		var raised:bool=role in ["hover","pressed","hover_pressed"] or (not exit and role=="focus")
		var ink:=Color("2b3433") if exit else Color("45524e")
		if role=="disabled":ink=Color("212928")
		elif raised:ink=Color("a78146") if role in ["pressed","hover_pressed"] else Color("e7c68a")
		var s:=Screen.flat(ink,Color("161d1c"),16,SIDE_BOTTOM)
		s.border_width_bottom=2 if role in ["pressed","hover_pressed"] else 5
		s.corner_radius_top_left=4
		s.corner_radius_bottom_right=4
		s.content_margin_bottom=4
		if role=="focus":
			s.draw_center=false
			s.set_border_width_all(2)
			s.border_color=Color("829084") if exit else Amber
		b.add_theme_stylebox_override(role,s)
	b.add_theme_color_override("font_color",Paper)
	b.add_theme_color_override("font_disabled_color",Color("a2a79b"))
	b.add_theme_color_override("font_focus_color",Paper)
	for key in ["font_hover_color","font_hover_pressed_color","font_pressed_color"]:
		b.add_theme_color_override(key,Black)

func screw(x:int,y:int):
	var p:=Vector2(x,y)
	draw_circle(p,5,Black)
	draw_circle(p,3,Color("a7a992"))
	draw_line(p-Vector2(2,1),p+Vector2(2,1),Metal,2.)

func _draw():
	rig.plate(self,Rect2(0,5,746,136),Color("040909b2"),14)
	rig.plate(self,Rect2(0,0,746,137),Black,14)
	rig.plate(self,Rect2(3,3,740,128),Metal,13)
	rig.plate(self,Rect2(6,6,734,122),Color("252f2d"),11)
	draw_rect(Rect2(20,47,706,70),Black)
	draw_rect(Rect2(142,14,524,26),Color("18201f"))
	draw_line(Vector2(142,14),Vector2(666,14),Black,2.)
	draw_line(Vector2(142,41),Vector2(666,41),Metal,1.)
	for i in 3:draw_rect(Rect2(151+7*i,21,4,12),Metal)
	if status.text.is_empty():
		for x in range(184,650,12):draw_rect(Rect2(x,25,6,3),Color("35403c"))

	for i in 3:
		draw_rect(Rect2(26+6*i,18,3,17),Amber)
	for x in [14,732]:
		screw(x,26)
		screw(x,112)
	for i in 5:
		draw_line(Vector2(683+7*i,34),Vector2(690+7*i,17),Amber,4.)
	for i in 24:draw_line(Vector2(29+30*i,119),Vector2(27+30*i,124),Metal,4.)
