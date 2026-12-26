extends Control
## 野外对话遮住常规 HUD，但战斗继续。独立绘制，不移动对话按钮或拦截点击。
const Art=preload("res://scripts/relay/supplies.gd")
const Screen=preload("res://scripts/relay/screen.gd")
const Red=Color("ff856d")
var winch:=false
var health:=-1.
var maximum:=1.
var recent:=0.

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=TEXTURE_FILTER_NEAREST
	size=Vector2(148,100)
	hide()

func sync(shell,dt:float):
	if not shell.panel.visible or shell.overlay_mode not in ["stage","player"] or get_tree().paused \
			or shell.mounting or shell.mount_queued or shell.exiting \
			or not shell.coordinator.state.get("expedition",{}).get("active",false):
		hide()
		recent=0.
		health=-1.
		return
	var vitals:Dictionary=shell.coordinator.state.player.vitals
	var handling=shell.arena.player.handling
	var hit:bool=vitals.hp<health or (is_instance_valid(handling) and handling.damage_flash>0.)
	recent=1.8 if hit else maxf(0.,recent-dt)
	# 角色页已有实时数值和平时的关闭提示，仅在受击时加强提醒。
	if shell.overlay_mode=="player" and recent<=0.:
		health=vitals.hp
		hide()
		return
	health=vitals.hp
	maximum=maxf(vitals.max_hp,1.)
	winch=shell.winch_active
	scale=shell.panel.scale
	position=shell.panel.position-Vector2((size.x+10)*scale.x,0)
	if winch:position.y+=18.*scale.y
	show()
	queue_redraw()

func _draw():
	var font:=Screen.headline()
	var danger:=recent>0.
	var ink:=Red if danger or health<=maximum*.3 else Screen.PAPER
	var border:=Red if danger else Screen.AMBER
	if winch:
		draw_panel(font,danger,ink)
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("0e1c26fa"))
	draw_rect(Rect2(0,0,size.x,3),border)
	draw_texture_rect(Art.icon("hud_heart"),Rect2(8,8,30,30),false)
	draw_string(font,Vector2(40,30),"%d / %d"%[ceili(health),maximum],HORIZONTAL_ALIGNMENT_CENTER,100,18,ink)
	draw_rect(Rect2(10,42,128,4),Color("30414b"))
	draw_rect(Rect2(10,42,roundf(128*clampf(health/maximum,0.,1.)),4),ink)
	draw_string(font,Vector2(0,69),"遭到攻击" if danger else "野外未暂停",HORIZONTAL_ALIGNMENT_CENTER,size.x,17,border)
	draw_string(font,Vector2(0,91),"Esc  关闭",HORIZONTAL_ALIGNMENT_CENTER,size.x,16,Screen.PAPER)

func draw_panel(font:Font,danger:bool,ink:Color):
	var glow:=Red if danger else Color("e4b364")
	draw_rect(Rect2(0,-18,148,138),Color("101615"))
	draw_rect(Rect2(3,-15,142,128),Color("485451"))
	draw_rect(Rect2(6,-12,136,122),Color("252f2d"))
	draw_rect(Rect2(12,-2,124,53),Color("0e1515"))
	draw_rect(Rect2(16,4,26,26),Color("9f4634"))
	for rect in [Rect2(26,8,6,18),Rect2(20,14,18,6)]:draw_rect(rect,Screen.PAPER)
	draw_string(font,Vector2(43,25),"%d"%ceili(health),HORIZONTAL_ALIGNMENT_CENTER,58,20,ink)
	draw_string(font,Vector2(94,24),"/%d"%maximum,HORIZONTAL_ALIGNMENT_LEFT,42,15,ink)
	for j in 12:
		var x:=16+j*10
		draw_rect(Rect2(x,36,7,9),Color("53372b"))
		draw_rect(Rect2(x,36,roundf(7.*clampf(12.*health/maximum-j,0.,1.)),9),Red)
	draw_string(font,Vector2(0,79),"遭到攻击" if danger else "野外未暂停",HORIZONTAL_ALIGNMENT_CENTER,148,20,glow)
	for i in 5:draw_rect(Rect2(18+23*i,92,19,5),glow if danger else Color("5d6458"))
