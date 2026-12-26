extends RefCounted
## 随身仪表。共享相同数据与输入，乙版只把枪上电容移到玩家脚下。
const Art=preload("res://scripts/relay/supplies.gd")
const Signals=preload("res://scripts/relay/signals.gd")
const Catalog=preload("res://scripts/content/catalog.gd")
const Paper=Color("f2e5c6")
const Ochre=Color("d7c496")
const Edge=Color("0e1313")
const Steel=Color("3e4949")
const Shadow=Color("090e10be")
const Copper=Color("c98142")
const Mint=Color("a6f5db")
const Alert=Color("ff875e")
const Digits=[0x3f,0x06,0x5b,0x4f,0x66,0x6d,0x7d,0x07,0x7f,0x6f]
const Strokes=[Rect2(1,0,9,2),Rect2(9,2,2,7),Rect2(9,11,2,7),Rect2(1,18,9,2),Rect2(0,11,2,7),Rect2(0,2,2,7),Rect2(1,9,9,2)]
var expanded_until:=0.
var key_until:=0.
var gear_until:=0.
var tasks_until:=0.
var equipped:=""
var clock:=0.
var foot_rect:=Rect2()
var visible_slots:=0
var lens:=false

func tick(dt:float,item:Dictionary):
	clock+=dt
	var id:String=item.get("id","")
	if id!=equipped:
		if equipped!="":gear_until=clock+1.7
		equipped=id
	for n in 6:
		if Input.is_action_just_pressed("quick_%d"%(n+1)):expanded_until=clock+1.8

func plate(h,box:Rect2,color:Color,cut:int=7):
	var a:=box.position
	var b:=box.end
	h.draw_colored_polygon(PackedVector2Array([a+Vector2(cut,0),Vector2(b.x,a.y),b-Vector2(0,cut),b-Vector2(cut,0),Vector2(a.x,b.y),a+Vector2(0,cut)]),color)

func screw(h,p:Vector2):
	h.draw_circle(p,3.5,Edge)
	h.draw_circle(p,2.5,Color("899188"))
	h.draw_line(p-Vector2(1,1),p+Vector2(1,1),Edge,1.)

func digits(h,origin:Vector2,n:int,color:Color):
	var value:=str(maxi(n,0)).pad_zeros(2)
	for i in value.length():
		var bits:int=Digits[int(value[i])]
		for j in 7:
			var part:Rect2=Strokes[j]
			part.position+=origin+Vector2(14*i,0)
			h.draw_rect(part,color if bits & (1<<j) else Color("233331"))

func vitals(h,field:=true):
	var player:Dictionary=h.arena.state.player
	var hp:Dictionary=player.vitals
	var ratio:=clampf(float(hp.hp)/hp.max_hp,0.,1.)
	var danger:=ratio<=.25
	var armor:Dictionary=h.arena.state.items.get(player.equipment.armor,{})
	# Woven tourniquet, enamel buckle, replaceable ceramic plates.
	plate(h,Rect2(21,24,193,41),Shadow)
	plate(h,Rect2(20,20,194,41),Edge)
	plate(h,Rect2(22,22,190,37),Color("8c3526") if danger else Steel)
	h.draw_rect(Rect2(59,24,146,33),Edge)
	h.draw_rect(Rect2(26,25,28,30),Color("a8422d"))
	for pair in [Rect2(36,30,8,20),Rect2(30,36,20,8)]:h.draw_rect(pair,Paper)
	for i in 12:
		var x:=65+i*8
		var fill:=clampf(ratio*12.-i,0.,1.)
		h.draw_rect(Rect2(x,31,6,19),Color("4e332d"))
		h.draw_rect(Rect2(x,31,roundf(6.*fill),19),Alert if danger else Color("eb7356"))
	h.caption(Vector2(161,48),str(ceili(hp.hp)),Alert if danger else Paper,18,true,41,HORIZONTAL_ALIGNMENT_RIGHT)
	h.hover(Rect2(20,20,194,41),"生命  %d / %d"%[ceili(hp.hp),hp.max_hp] if field else "生命值")
	var x:=32
	if not armor.is_empty():
		plate(h,Rect2(27,60,92,27),Shadow,4)
		h.glyph("armor",Vector2(30,61))
		var level:=ceili(armor.durability)
		h.caption(Vector2(58,80),str(level),Paper if level>0 else Alert,16,true)
		h.hover(Rect2(27,60,92,27),"护甲耐久")
		x=121
	if not field:return
	var night:bool=h.arena.state.expedition.period=="night"
	plate(h,Rect2(x,60,83,27),Shadow,4)
	h.glyph("moon" if night else "sun",Vector2(x+3,61))
	h.caption(Vector2(x+31,80),"%02d"%h.arena.state.day,Paper,16,true)
	h.hover(Rect2(x,60,83,27),"第 %d 天"%h.arena.state.day+("  夜间" if night else "  白天"))
	if not h.arena.player.heals.is_empty():h.glyph("heal",Vector2(24,91))
	if player.combat.exhausted:
		plate(h,Rect2(53,91,83,30),Edge,3)
		h.glyph("exhausted",Vector2(54,93))
		h.caption(Vector2(81,113),"力竭",Alert,16,true)

func reservoir(h,pos:Vector2,left:int,cap:int,low:bool,charging:bool,small:=false):
	var color:=Alert if low else (Paper if charging else Mint)
	var width:=71 if small else 120
	var body:=Rect2(pos,Vector2(width+49,31))
	h.draw_rect(body,Edge)
	digits(h,pos+Vector2(3 if left>=100 else 8,5),left,color)
	var steps:=9 if small else 15
	var filled:=clampi(ceili(float(left)/maxi(1,cap)*steps),0,steps)
	for i in steps:
		var x:=int(pos.x)+46+i*8
		var height:=19 if i%5==4 else 15
		h.draw_rect(Rect2(x,pos.y+24-height,6,height),color if i<filled else Color("34423e"))
		if low and i==0:h.draw_rect(Rect2(x-2,pos.y+26,10,2),Alert)
	if charging:h.draw_line(pos+Vector2(46,27),pos+Vector2(45+width,27),Copper,2.)
	h.hover(body,("充电中" if charging else "武器电容")+"  %d / %d"%[left,cap])

func equipment(h):
	var actor=h.arena.player
	var gear:Dictionary=actor.item()
	var charging:bool=not h.charging_item.is_empty()
	var active:Dictionary=h.charging_item if charging else gear
	var id:String=active.get("definition_id","")
	var cap:=int(active.get("capacity",0))
	var left:=int(active.get("energy",0))
	var cost:float=h.arena.weapons.get(id,{}).get("energy_cost",0)
	var low:=cap>0 and (left<cost or left<=cap*.15)
	var small:=lens and cap>0
	var w:=149 if small else 259
	var cursor:Vector2=h.pointer
	var expanded:=clock<gear_until or Rect2(18,603,w+8,99).has_point(cursor)
	var extra:Dictionary=actor.tactical.battery()
	# Cast metal frame. The pack cell has its own plug and always stays at the edge.
	plate(h,Rect2(20,634,w,69),Shadow,11)
	plate(h,Rect2(19,629,w,70),Edge,11)
	plate(h,Rect2(21,631,w-4,66),Steel,10)
	plate(h,Rect2(24,634,w-10,60),Color("222b2b"),8)
	h.draw_rect(Rect2(28,637,52,54),Edge)
	if not id.is_empty():
		h.draw_texture_rect(Art.icon(id),Rect2(30,640,48,48),false)
		h.hover(Rect2(23,633,58,61),Catalog.item_name(id)+"    Q / E 切换")
	for i in 3:h.draw_rect(Rect2(33+i*15,637,12,3),Ochre if actor.slot==i+1 else Steel)
	for i in 2:h.draw_rect(Rect2(18,651+i*11,6,7),Copper)
	screw(h,Vector2(w+10,638))
	screw(h,Vector2(w+5,688))
	foot_rect=Rect2()
	var feet:Vector2=(actor.get_global_transform_with_canvas().origin/h.factor).round()
	if small:
		var at:Vector2=feet+Vector2(-60,6)
		foot_rect=Rect2(at,Vector2(120,31))
		reservoir(h,at,left,cap,low,charging,true)
	elif cap>0:
		reservoir(h,Vector2(88,636),left,cap,low,charging)
		# 没电仍可出刀。近战只在左下显示电量，以免插头挡住受击侧。
		if low and not charging and h.arena.weapons.get(id,{}).get("kind","")=="ranged":
			var p:=feet+Vector2(23,-57)
			plate(h,Rect2(p,Vector2(29,27)),Edge,4)
			h.hover(Rect2(p,Vector2(29,27)),"电量低，按 R 充电")
			h.glyph("charge",p+Vector2(2,1))
			h.draw_rect(Rect2(p+Vector2(2,25),Vector2(24,2)),Alert)
	elif not gear.is_empty():
		h.caption(Vector2(91,659),Catalog.item_name(id),Paper,18,true,152)
	else:h.caption(Vector2(91,659),"空槽",Ochre,18,true)
	var y:=644 if small else 668
	h.glyph("hud_battery",Vector2(86,y))
	h.caption(Vector2(113,y+19),str(int(h.total)),Paper,16,true,61)
	h.hover(Rect2(84,y,86,24),"背包备用电量")
	if not small:
		if cap>0:
			h.glyph("charge",Vector2(176,668))
			h.caption(Vector2(202,688),"R",Alert if low else Paper,16,true)
			h.hover(Rect2(174,667,50,26),"停止充电" if charging else "给武器充电")
		for i in 4:
			h.draw_line(Vector2(229+i*7,672),Vector2(224+i*7,687),Copper if low else Steel,3.)
	if expanded or (not gear.is_empty() and gear.durability<20):
		plate(h,Rect2(22,594,177,34),Shadow,5)
		h.glyph("condition",Vector2(29,598))
		h.caption(Vector2(57,618),str(ceili(gear.get("durability",0))),Alert if gear.get("durability",0)<20 else Paper,17,true)
		h.caption(Vector2(108,618),"Q  %d  E"%actor.slot,Paper,16,true)
		h.hover(Rect2(24,594,80,34),"装备耐久")
	if not extra.is_empty():
		var top:=551 if expanded or gear.get("durability",100)<20 else 585
		plate(h,Rect2(24,top,167,41),Shadow,6)
		h.draw_texture_rect(Art.icon(extra.definition_id),Rect2(27,top+2,36,36),false)
		h.caption(Vector2(64,top+27),"V  %s  %d"%["开" if actor.tactical.enabled else "关",int(extra.energy)],Mint if actor.tactical.enabled else Paper,16,true)
		h.hover(Rect2(24,top,167,41),Catalog.item_name(extra.definition_id)+"  %d / %d"%[int(extra.energy),int(extra.capacity)])

func belt(h,field:=true):
	var keys:Array=h.arena.state.player.quick
	var x:=298 if not lens else 188
	if Rect2(x,643,336 if clock<expanded_until else 56*maxi(visible_slots,1),56).has_point(h.pointer):expanded_until=clock+1.6
	var all:=clock<expanded_until
	visible_slots=0
	for i in 6:
		var key:String=keys[i]
		if key.is_empty() and not all:continue
		var count:int=h.quantities.get(key,0)
		var rect:=Rect2(x,645,53,52)
		plate(h,rect,Shadow,6)
		h.draw_rect(Rect2(x+6,646,42,2),Copper if count>0 else Steel)
		h.caption(Vector2(x+3,665),str(i+1),Ochre,15,true)
		if not key.is_empty():
			h.draw_texture_rect(Art.icon(key),Rect2(x+9,650,37,37),false,Color.WHITE if count>0 else Color("69706b"))
			h.caption(Vector2(x+2,692),str(count),Paper if count>0 else Alert,16,true,46,HORIZONTAL_ALIGNMENT_RIGHT)
			h.hover(rect,Catalog.item_name(key)+" × %d"%count)
		else:h.hover(rect,"在背包拖动消耗品绑定")
		x+=56
		visible_slots+=1
	var edge:=1165 if field else 1098
	if Rect2(edge,657,1260-edge,40).has_point(h.pointer):key_until=clock+1.6
	if clock<key_until:
		if Rect2(880,640,387,66).has_point(h.pointer):key_until=clock+.7
		h.shortcuts(field)
	else:
		plate(h,Rect2(edge,661,1257-edge,35),Shadow)
		if not field:
			h.glyph("base",Vector2(1106,666))
			h.caption(Vector2(1136,686),"B",Paper,16,true)
		h.glyph("pack",Vector2(1172,666))
		h.caption(Vector2(1201,686),"Tab",Paper,16,true)

func mission(h):
	if h.tasks.is_empty():return
	var row:Dictionary=h.tasks[0]
	for task in h.tasks:
		if task.get("local",false):
			row=task
			break
	var zone:=Rect2(1000,190,256,42)
	if zone.has_point(h.pointer):tasks_until=clock+.7
	if clock<tasks_until:
		if Rect2(1000,201,256,44+28*h.tasks.size()).has_point(h.pointer):tasks_until=clock+.7
		h.tracker()
		return
	plate(h,zone,Shadow)
	h.glyph("journal",Vector2(1007,198))
	h.caption(Vector2(1036,218),row.title,Paper,17,true,125)
	h.caption(Vector2(1155,218),row.progress,Ochre,16,true,90,HORIZONTAL_ALIGNMENT_RIGHT)
	h.draw_line(Vector2(1008,191),Vector2(1060,191),Copper,3.)
