extends RefCounted
## The player sees current damage, the HUD never rolls a hypothetical result.
const Works = preload("res://scripts/relay/works.gd")
const Alert := Color("ff9981")
const Chassis := {"warehouse":"能源站","quest":"任务终端","technology":"科技终端","workstation":"工作站",
	"trade":"贸易站","generator":"发电厂","turret":"炮塔","farm":"农田"}

static func read(arena) -> Dictionary:
	var base:Dictionary=arena.state.base
	var start:Dictionary=arena.state.cycle.night.snapshot.base
	var living:=0
	var hurt:=0
	var returning:=0
	var charging:=0
	var lost:=0
	var refill:=0
	for r in start.get("residents",[]):
		if r.hp>0: lost+=1
	var spot:Vector2=arena.station+arena.grid.logical_vector_to_world(Vector2(0,90))
	for unit in arena.residents:
		var record:Dictionary=unit.data()
		if record.get("hp",0)<=0: continue
		living+=1
		if record.hp<record.max_hp: hurt+=1
		if not unit.returning: continue
		if unit.position.distance_to(spot)>12.: returning+=1
		else: charging+=1
	var ruins:=0
	var damaged:=0
	var worst:=1.
	var target:=""
	for b in base.buildings.values():
		if b.durability<=0:
			ruins+=1
			continue
		if b.type=="turret" and b.get("capacitor",{}).get("charging",false): refill+=1
		var ratio:float=b.durability/b.maximum
		if ratio>=1.: continue
		damaged+=1
		if ratio<worst:
			worst=ratio
			target=Chassis.get(b.type,"设施")
	return {"living":living,"hurt":hurt,"returning":returning,"charging":charging,
		"dead":maxi(0,lost-living),"ruins":ruins,"damaged":damaged,"refill":refill,
		"worst":target,"percent":ceili(worst*100.),"power":arena.station_active() and base.energy_store.energy>0,
		"broken":start.shield.energy>0 and base.shield.energy<=0}

static func squad(hud,y:int,data:Dictionary):
	var cells:=[]
	var supply:Color=hud.Ice if data.power else hud.Gold
	if data.hurt:cells.append(["heal",str(data.hurt),"受伤居民",Alert])
	if data.dead:cells.append(["fallen",str(data.dead),"阵亡居民",Alert])
	if data.returning:cells.append(["return",str(data.returning),"正在回站的居民",hud.Paper])
	if data.charging:cells.append(["wireless",str(data.charging),"居民补能中" if data.power else "居民等待供电",supply])
	if data.refill:cells.append(["emplacement",str(data.refill),"炮塔补能中" if data.power else "炮塔等待供电",supply])
	if data.damaged:cells.append(["condition","%d%%"%data.percent,data.worst+"剩余耐久",hud.Gold])
	hud.plate(24,y,222,52+32*((cells.size()+1)/2))
	for n in 3:
		var x:=30+71*n
		hud.draw_texture(Works.icon(["resident","repair","damage"][n]),Vector2(x,y+7))
		hud.caption(Vector2(x+38,y+30),str([data.living,data.damaged,data.ruins][n]),Alert if n==2 and data.ruins else hud.Paper,17,true)
		hud.hover(Rect2(x,y,70,45),["存活居民","受损设施","停用设施"][n])
	if cells.is_empty():return
	y+=46
	hud.draw_rect(Rect2(36,y-2,198,1),hud.Border)
	for i in cells.size():
		var cell:Array=cells[i]
		var x:=36+103*(i%2)
		var top:=y+32*(i/2)
		if cell[0]=="return":hud.draw_texture(Works.icon("return"),Vector2(x-4,top))
		else:hud.glyph(cell[0],Vector2(x,top+4))
		hud.caption(Vector2(x+34,top+23),cell[1],cell[3],17,true)
		hud.hover(Rect2(x-4,top,98,32),cell[2])

static func style_warning(label:Label):
	var theme=preload("res://scripts/relay/screen.gd")
	var style:=theme.flat(Color("0e1a21fa"),Alert,10)
	style.content_margin_left=54
	label.add_theme_stylebox_override("normal",style)
	label.add_theme_font_override("font",theme.headline())
	label.add_theme_color_override("font_color",Alert)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.position=Vector2(377,80)
	label.size=Vector2(526,44)
	var icon:=TextureRect.new()
	icon.texture=Works.icon("damage")
	icon.position=Vector2(14,6)
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_child(icon)

static func update_warning(hud,running:bool,scale_factor:float):
	var label:Label=hud.loss_warning
	if not label.visible:return
	var failed:bool=hud.warning_critical
	var instruction:="守住剩余设施" if running else "尽快修复废墟"
	var title:="已达到失守条件" if failed else "基地接近失守"
	if failed and running:instruction="本夜结束时结算"
	var px:=maxi(19,ceili(10./scale_factor))
	if label.get_theme_font_size("font_size")!=px:label.add_theme_font_size_override("font_size",px)
	label.text=title+"    /    "+instruction
