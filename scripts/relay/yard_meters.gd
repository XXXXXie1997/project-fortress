extends Control
## Live base readouts. They read the same inventory and HUD bindings as the session.
const Signals=preload("res://scripts/relay/signals.gd")
var markers
var pointer:=Vector2.ZERO
var explanation:=""
const Art=preload("res://scripts/relay/supplies.gd")
const Screen=preload("res://scripts/relay/screen.gd")
const Kit=preload("res://scripts/ui/keeper_theme.gd")
const Geometry=preload("res://scripts/base/base_geometry.gd")
const PLATE_INK=Color("0e1a21ee")
const Border=Color("6173768b")
const Dim=Color("b1b9b4")
const Red=Color("df796a")
const Ice=Color("75d7d5")
const Paper=Color("f4edda")
const Gold=Color("edb669")
var arena
var factor:=1.
var hud
const Overview=preload("res://scripts/relay/compound_map.gd")
const Catalog=preload("res://scripts/content/catalog.gd")
var total:=0.
var charging_item:Dictionary={}
var quantities:Dictionary={}
var regular:Font
var strong:Font
var tasks:=[]
var last_tasks:=[]
const Dusk=preload("res://scripts/relay/dusk.gd")
const Works=preload("res://scripts/relay/works.gd")
const Watch=preload("res://scripts/relay/watch.gd")
var lost_bag:=""
var watch:={}
var defense:={}
var assessment_left:=0.
const Guide=preload("res://scripts/relay/objective_guide.gd")


func _ready():
	connect_overlay()
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	regular=Kit.pixel_font()
	strong=Screen.headline()
	hud=arena.hud
	lost_bag=return_notice(arena)
	hud.navigator=Overview.new()
	hud.add_child(hud.navigator)
	Watch.style_warning(hud.loss_warning)
	_process(0.)

func connect_overlay():
	arena.session_context.shell.panel.visibility_changed.connect(clear_overlay)

func clear_overlay():
	# A paused scene will not get another process tick to clear its previous HUD.
	if arena.session_context.shell.panel.visible:hide()

static func return_notice(world) -> String:
	var s:Dictionary=world.state
	var id:="death_%s"%s.expedition.get("id","")
	# Old saves decode numeric session IDs as floats while the bag key is a string.
	if not s.world.exploration.death_bags.has(id) and typeof(s.expedition.get("id"))==TYPE_FLOAT:
		id="death_%d"%s.expedition.id
	var bag:Dictionary=s.world.exploration.death_bags.get(id,{})
	if bag.is_empty() or s.phase=="night" or bag.expires_day<=s.day: return ""
	if world.inventory.items_in(s,id).is_empty():return "探索失败    /    随身背包为空，未掉落物品"
	var maps:Dictionary=world.session_context.coordinator.services.exploration.maps
	var place:String=Guide.Areas.get(bag.map_id,maps.get(bag.map_id,{}).get("title","野外"))
	return "遗物袋留在%s    /    第 %d 天清晨消失    /    到达后按 M 定位"%[place,bag.expires_day]

# Quick bindings are definition IDs. Sum each bag stack once, including
# duplicates, without reading back the previous frame's hidden label text.
func read_bag():
	total=0.
	charging_item={}
	if arena.state.player.combat.charging:
		charging_item=arena.state.items.get(arena.player.selected_charge_target,arena.player.item())
	quantities.clear()
	for id in arena.state.items:
		var entry:Dictionary=arena.state.items[id]
		if entry.container_id!="bag":continue
		if entry.get("is_battery",false):total+=entry.energy
		var kind:String=entry.definition_id
		quantities[kind]=quantities.get(kind,0)+int(entry.quantity)

func resize_hud():
	var viewport:=get_viewport_rect().size
	var next:=preload("res://scripts/ui/pixel_layout.gd").ui_scale(viewport)
	if factor==next and size==viewport/next:return
	factor=next
	scale=Vector2.ONE*factor
	size=viewport/factor

func refresh_tasks():
	var state:Dictionary=arena.state
	var store:Dictionary=state.base.energy_store
	var active:Dictionary=state.quests.active
	if active.is_empty():
		tasks.clear()
		if markers:markers.ready_count=0
		last_tasks.clear()
		return
	var key:=[state.day,arena.warehouse_signature,store.energy,store.capacity]
	for id in active:key.append([id,active[id].definition,active[id].progress,active[id].deadline])
	key.append(quantities.hash())
	if key==last_tasks:return
	last_tasks=key
	tasks.clear()
	for id in active:
		var q:Dictionary=hud.quest_service.status(state,id)
		var d:Dictionary=q.definition_data
		var main:bool=d.kind=="main"
		var count:int=arena.inventory.count(state,d.target,"warehouse") if d.objective=="deliver" else int(q.progress)
		var progress:="%d/%d"%[mini(count,int(d.count)),d.count]
		var text:String=Guide.action(d)
		if d.objective=="deliver":text=Catalog.item_name(d.target)
		var tag:="主线" if main else "%d天"%q.days_remaining
		var color:=Gold if main else (Red if q.near_deadline else Dim)
		if q.expired:
			tag="过期"
			color=Red
		elif count>=d.count and store.energy+d.reward.energy<=store.capacity and arena.inventory.exchange(state,d.materials,d.reward.materials,false).ok:
			tag="可交"
			color=Ice
		elif d.objective=="deliver" and count<d.count and count+quantities.get(d.target,0)>=d.count:
			progress="存仓库"
			color=Gold
		elif count>=d.count and d.objective=="reach" and not d.materials.is_empty():
			var stock:=Guide.delivery_stock(state,d,count)
			if stock.get("missing",0)>0:
				text="找"+Catalog.item_name(stock.material)
				progress="缺%d"%stock.missing
			elif stock.get("deposit",0)>0:
				text=Catalog.item_name(stock.material)
				progress="存仓库"
		elif count<d.count and d.objective=="reach":
			progress=Guide.Areas[d.region]
		tasks.append({"main":main,"tag":tag,"color":color,"title":text,"progress":progress,"order":int(q.instance),"ready":tag=="可交"})
	if markers:markers.ready_count=tasks.filter(func(job):return job.ready).size()
	tasks.sort_custom(func(a,b):return a.main if a.main!=b.main else a.order<b.order)

func tracker():
	if tasks.is_empty():return
	var limit:=tasks.size()
	var panel:Control=arena.session_context.shell.phases
	if panel.visible:limit=clampi(floori((panel.position.y/factor-250.)/28.),1,limit)
	plate(1000,201,256,44+28*limit)
	var subtitle:="任务追踪" if limit==tasks.size() else "任务追踪    +%d"%(tasks.size()-limit)
	caption(Vector2(1012,228),subtitle,Paper,17,true)
	caption(Vector2(1212,228),"[ J ]",Gold,16)
	for n in limit:
		var row=tasks[n]
		var y=256+28*n
		if row.get("local",false):
			draw_rect(Rect2(1000,y-18,3,23),Gold)
			draw_rect(Rect2(1003,y-18,253,23),Color("efb66312"))
		caption(Vector2(1010,y),row.tag,row.color,16,true)
		caption(Vector2(1060,y),row.title,Paper if row.get("local",true) else Dim,16,false,122)
		caption(Vector2(1182,y),row.progress,row.color,16,true,64,HORIZONTAL_ALIGNMENT_RIGHT)

func _process(_delta):
	resize_hud()
	Watch.update_warning(hud,arena.running,factor)
	visible=not arena.session_context.shell.interface_open()
	if not visible:return
	read_bag()
	refresh_tasks()
	assessment_left-=_delta
	if arena.running:
		watch=Watch.read(arena)
	else:
		watch.clear()
	if arena.state.phase!="dusk":
		defense.clear()
		assessment_left=0.
	elif assessment_left<=0.:
		var cycle=arena.session_context.coordinator.services.cycle
		defense=Dusk.assess(arena.state,cycle)
		assessment_left=.5
	queue_redraw()

func caption(p:Vector2,t:String,c:Color,px:=16,bold:=false,w:=-1.,align:=HORIZONTAL_ALIGNMENT_LEFT):
	var font=strong if bold else regular
	draw_string(font,p,t,align,w,maxi(px,ceili(10./factor)),c)

func plate(x:int,y:int,w:int,h:int):
	var r=Rect2(x,y,w,h)
	draw_rect(Rect2(x,y+3,w,h),Color("020b1236"))
	draw_rect(r,PLATE_INK)
	draw_rect(r,Border,false,1.)
	draw_rect(Rect2(x,y,17,2),Color("bac2acb0"))

func bar(x:int,y:int,w:int,ratio:float,c:Color):
	draw_rect(Rect2(x,y,w,6),Color("344149"))
	draw_rect(Rect2(x,y,round(w*clampf(ratio,0.,1.)),6),c)

func glyph(id:String,where:Vector2):
	var graphic:=Art.icon(id) if id.begins_with("hud_") else Signals.icon(id)
	draw_texture(graphic,where)

func hover(area:Rect2,title:String):
	if area.has_point(pointer):explanation=title

func start_strip():
	pointer=get_local_mouse_position()
	explanation=""
	if markers!=null:
		for kind in markers.pins:hover(markers.pins[kind],markers.Text[kind])

func finish_strip():
	if explanation.is_empty():return
	var px:=maxi(17,ceili(10./factor))
	var width:=ceili(strong.get_string_size(explanation,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)+26
	var pos:=Vector2(pointer.x+16,pointer.y+19)
	if pos.x+width>1260:pos.x=pointer.x-width-16
	if pos.y>643:pos.y=pointer.y-53
	if pointer.x<286:
		pos=Vector2(295,pointer.y-18)
	elif pointer.x>=990 and pointer.y<208:
		pos=Vector2(976-width,pointer.y-18)
	elif pointer.x>845 and pointer.y>650:
		pos=Vector2(860-width,568)
	elif pointer.y>633:
		pos.y=586
	pos=pos.clamp(Vector2(10,10),Vector2(1270-width,670)).round()
	plate(int(pos.x),int(pos.y),width,36)
	caption(pos+Vector2(13,24),explanation,Paper,px,true)

func stat(y:int,key:String,tip:String,value:String,tint:Color,ratio:=-1.):
	glyph(key,Vector2(34,y))
	caption(Vector2(62,y+19),value,tint,18,true,142,HORIZONTAL_ALIGNMENT_RIGHT)
	if ratio>=0.:bar(36,y+28,168,ratio,Red if key=="hud_heart" else Ice)
	hover(Rect2(24,y-3,192,36 if ratio>=0. else 29),tip)

func vitals(field:=false):
	var state:Dictionary=arena.state
	var hp:Dictionary=state.player.vitals
	var armor:Dictionary=state.items.get(state.player.equipment.armor,{})
	var height:=(86 if field else 122)+(31 if not armor.is_empty() else 0)
	plate(24,24,192,height)
	stat(33,"hud_heart","生命值","%d / %d"%[ceili(hp.hp),hp.max_hp],Paper,hp.hp/hp.max_hp)
	var y:=74
	if not armor.is_empty():
		stat(y,"armor","护甲耐久",str(ceili(armor.durability)),Red if armor.durability<=0 else Paper)
		y+=31
	if field:
		var night:bool=state.expedition.period=="night"
		stat(y,"moon" if night else "sun","夜间探索" if night else "白天探索","第 %d 天"%state.day,Ice if night else Gold)
	else:
		var store:Dictionary=state.base.energy_store
		var rate:=preload("res://scripts/relay/power_plan.gd").output(state,arena.building.config)
		stat(y,"hud_station","基地存电    /    早晚各发 %d 电"%rate,"%d / %d"%[int(store.energy),int(store.capacity)],Ice,store.energy/maxf(store.capacity,1.))
		y+=40
		var shield:Dictionary=state.base.shield
		var broken:bool=watch.get("broken",false)
		stat(y,"shield","护盾已破" if broken else ("护盾未启用" if shield.energy<=0 else "护盾门"),"%d / %d"%[shield.energy,shield.capacity],Ice if shield.energy>0 else (Watch.Alert if broken else Gold))
	var notes:=[]
	if not field:
		if not arena.station_active():notes.append(["hud_station","停用","能源站停用",Red])
		elif state.base.energy_store.energy<=0:notes.append(["hud_station","耗尽","基地储能已耗尽",Red])
		elif arena.player.position.distance_to(arena.station)<80.:notes.append(["wireless","","无线供电范围内",Ice])
		if watch.get("broken",false):notes.append(["shield","已破","护盾已破",Red])
	if not arena.player.heals.is_empty():notes.append(["heal","","正在治疗",Ice])
	if state.player.combat.exhausted:notes.append(["exhausted","力竭","等待体力恢复",Red])
	y=24+height+8
	var x:=24
	for note in notes:
		var width:=38 if note[1]=="" else 86
		if x+width>284:
			x=24
			y+=42
		plate(x,y,width,36)
		glyph(note[0],Vector2(x+7,y+6))
		if width>38:caption(Vector2(x+36,y+25),note[1],note[3],16,true)
		hover(Rect2(x,y,width,36),note[2])
		x+=width+5
	if field:return
	if not notes.is_empty():y+=44
	if not watch.is_empty():Watch.squad(self,y,watch)
	if not defense.is_empty():
		var signs:=Dusk.sources(defense)
		var tint:=Dusk.tone(defense)
		plate(24,y,226,74+27*signs.size())
		draw_texture(Works.icon("manual"),Vector2(32,y+5))
		caption(Vector2(70,y+28),Dusk.number(defense.power),Paper,18,true)
		draw_texture(Works.icon("wave"),Vector2(106,y+5))
		caption(Vector2(146,y+28),Dusk.number(defense.enemy),Gold,18,true)
		caption(Vector2(186,y+28),defense.label,tint,17,true,54,HORIZONTAL_ALIGNMENT_RIGHT)
		hover(Rect2(24,y,226,40),"自动防守    /    我方战力与怪潮强度")
		draw_rect(Rect2(36,y+41,202,1),Border)
		caption(Vector2(36,y+64),defense.reason,tint,16)
		for i in signs.size():
			draw_texture_rect(Works.icon(signs[i][0]),Rect2(34,y+71+27*i,24,24),false)
			caption(Vector2(64,y+90+27*i),signs[i][1],Gold)

func equipment():
	var gear:Dictionary=arena.player.item()
	var extra:Dictionary=arena.player.tactical.battery()
	var charging:=not charging_item.is_empty()
	var active:=charging_item if charging else gear
	var left:int=int(active.get("energy",0.))
	var cap:int=int(active.get("capacity",0.))
	var tinted:=Gold if charging else Ice
	var y:=564 if not extra.is_empty() else 599
	plate(24,y,240,696-y)
	if not extra.is_empty():
		draw_texture_rect(Art.icon(extra.definition_id),Rect2(32,y+2,32,32),false)
		caption(Vector2(74,y+25),"V",Gold,16,true)
		var level:=int(extra.energy)
		caption(Vector2(101,y+25),"开" if arena.player.tactical.enabled else "关",Ice if arena.player.tactical.enabled else Dim,16,true)
		caption(Vector2(135,y+25),"%d / %d"%[level,int(extra.capacity)],Ice if level else Red,17,true,115,HORIZONTAL_ALIGNMENT_RIGHT)
		hover(Rect2(24,y,240,35),"V    "+Catalog.item_name(extra.definition_id)+"    /    装置电量")
		draw_rect(Rect2(34,599,218,1),Border)
	if not gear.is_empty():
		draw_texture_rect(Art.icon(gear.definition_id),Rect2(32,606,40,40),false)
		hover(Rect2(24,600,51,62),Catalog.item_name(gear.definition_id))
		glyph("condition",Vector2(83,607))
		caption(Vector2(116,627),str(ceili(gear.durability)),Red if gear.durability<=0 else Paper,16,true)
		hover(Rect2(78,600,115,31),"装备耐久")
	else:
		caption(Vector2(38,630),"空槽",Dim,17,true)
	caption(Vector2(170,626),"Q   %d   E"%arena.player.slot,Dim,16,true,80,HORIZONTAL_ALIGNMENT_RIGHT)
	hover(Rect2(168,602,96,30),"Q / E    切换装备")
	if cap>0:
		glyph("charge" if charging else "capacitor",Vector2(83,635))
		if charging and active.id!=gear.get("id",""):
			draw_texture_rect(Art.icon(active.definition_id),Rect2(110,634,26,26),false)
		caption(Vector2(137,654),"%d / %d"%[left,cap],tinted,18,true,113,HORIZONTAL_ALIGNMENT_RIGHT)
		bar(36,662,216,float(left)/cap,tinted)
		hover(Rect2(78,632,183,36),("正在充电    " if charging else "剩余电量    ")+Catalog.item_name(active.definition_id))
	glyph("hud_battery",Vector2(34,670))
	caption(Vector2(67,689),str(int(total)),Ice,17,true)
	hover(Rect2(24,669,131,30),"背包电池总电量")
	if cap>0:
		caption(Vector2(189,689),"R",Gold if charging else Paper,16,true)
		if charging:draw_rect(Rect2(219,676,12,12),Gold)
		else:glyph("charge",Vector2(215,670))
		hover(Rect2(178,670,83,26),"R    停止充电" if charging else "R    充电")

func strip(field:=false):
	for i in 6:
		var x:=455+i*62
		var key:String=arena.state.player.quick[i]
		var count:int=quantities.get(key,0)
		var graphic:=Art.icon(key)
		plate(x,635,56,61)
		caption(Vector2(x+7,655),str(i+1),Gold if graphic!=null else Dim,14,true)
		if graphic!=null:
			draw_texture_rect(graphic,Rect2(x+9,643,40,40),false,Color.WHITE if count>0 else Color("607079"))
			caption(Vector2(x+3,689),str(count),Paper if count>0 else Gold,14,true,45.,HORIZONTAL_ALIGNMENT_RIGHT)
			hover(Rect2(x,635,56,61),"%d    %s    × %d"%[i+1,Catalog.item_name(key),count])
		else:
			draw_rect(Rect2(x+22,668,12,2),Border)
			hover(Rect2(x,635,56,61),"在背包内拖放消耗品绑定")
	var start:=1256-(5 if field else 6)*58-24
	plate(start,656,1256-start,40)
	var left:=start+3
	for entry in Signals.Shortcuts:
		if field and entry[1]=="base":continue
		var width:=76 if entry[0]=="Tab" else 58
		var rect:=Rect2(left,657,width,38)
		if rect.has_point(pointer):draw_rect(rect,Color("27414a"))
		caption(Vector2(left+2,683),entry[0],Paper,16,true,width-30,HORIZONTAL_ALIGNMENT_CENTER)
		glyph(entry[1],Vector2(left+width-28,664))
		hover(rect,entry[0]+"    "+entry[2])
		left+=width

func pressure_strip():
	var rect:Rect2=markers.Pressure
	var danger:bool=markers.breached>0
	var tint:=Color("ff9981") if danger else Gold
	plate(int(rect.position.x),int(rect.position.y),int(rect.size.x),int(rect.size.y))
	draw_rect(Rect2(rect.position,Vector2(3,44)),tint)
	for i in 3:
		var x:int=int(rect.position.x)+96*i
		var value:int
		var tip:String
		if i>0:draw_rect(Rect2(x,33,1,22),Border)
		match i:
			0:
				glyph("breach" if danger else "gate",Vector2(x+12,32))
				value=markers.breached if danger else markers.near_gate
				tip="已闯入基地" if danger else "门外近敌"
			1:
				draw_texture(Works.icon("wave"),Vector2(x+8,28))
				value=markers.alive
				tip="场内敌人"
			2:
				glyph("pending",Vector2(x+12,32))
				value=arena.queue.size()
				tip="待入场敌人"
		caption(Vector2(x+41,51),str(value),tint if i==0 else Paper,18,true,46,HORIZONTAL_ALIGNMENT_CENTER)
		hover(Rect2(x,22,96,44),tip)

func minimap():
	var actual:Rect2=Geometry.bounds_rect(arena.state.base.bounds)
	var box:Rect2=arena.grid.world_bounds(actual)
	var zoom:=minf(190./box.size.x,109./box.size.y)
	var center:=Vector2(1144,92)
	var origin:=center-box.get_center()*zoom
	plate(1032,24,224,163)
	var rim=PackedVector2Array()
	for pt in arena.grid.rect_polygon(actual):rim.append(origin+pt*zoom)
	draw_colored_polygon(rim,Color("314144"))
	rim.append(rim[0])
	draw_polyline(rim,Color("7e8f83"),1.8,true)
	var road:Vector2=origin+arena.grid.logical_to_world(Vector2(0,470))*zoom
	var door:Vector2=origin+arena.grid.logical_to_world(Geometry.GATE)*zoom
	draw_line(road,door,Color("556361"),6.5)
	for obj in arena.fixtures:
		if obj.retired:continue
		var c:Color={"shield":Ice,"quest":Gold,"warehouse":Ice}.get(obj.kind,Dim)
		if obj.data().get("durability",1.)<=0:c=Red
		var poly:=PackedVector2Array()
		for p in arena.grid.rect_polygon(obj.logical_rect):poly.append(origin+p*zoom)
		draw_colored_polygon(poly,c)
	draw_circle(door,4.,Ice if arena.state.base.shield.energy>0 else Gold)
	var p:Vector2=origin+arena.player.global_position*zoom
	draw_circle(p,6.8,PLATE_INK)
	draw_circle(p,4.3,Paper)
	for obj in arena.targets:
		if not Overview.seen(arena,obj):continue
		var where:Vector2=origin+obj.global_position*zoom
		if Rect2(1036,30,214,120).has_point(where):draw_circle(where,3.,Red)
	draw_rect(Rect2(1045,151,196,1),Border)
	var phase:String=arena.state.phase
	if phase=="dusk":draw_texture(Works.icon("dusk"),Vector2(1046,152))
	else:glyph("moon" if phase=="night" else "sun",Vector2(1050,157))
	hover(Rect2(1032,151,224,36),{"morning":"清晨","dusk":"黄昏","night":"守夜"}.get(phase,"基地"))
	caption(Vector2(1080,176),"第 %d 天"%arena.state.day,Gold,17,true)
	caption(Vector2(1188,176),"M",Paper,16,true)
	glyph("chart",Vector2(1213,157))

func _draw():
	if not is_instance_valid(arena) or arena.session_context.shell.interface_open():return
	start_strip()
	vitals()
	equipment()
	strip()
	minimap()
	if arena.running and markers!=null and not arena.session_context.shell.save_notice.visible:pressure_strip()
	tracker()
	if not lost_bag.is_empty() and not arena.running and not arena.session_context.shell.save_notice.visible:
		plate(307,23,666,46)
		draw_texture(Works.icon("relics"),Vector2(316,30))
		caption(Vector2(352,53),lost_bag,Gold,17,true,610,HORIZONTAL_ALIGNMENT_CENTER)
	finish_strip()
