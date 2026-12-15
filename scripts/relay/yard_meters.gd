extends Control
## Live base readouts. They read the same inventory and HUD bindings as the session.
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
var keys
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
const Quests=preload("res://scripts/ui/progression/quest_presentation.gd")


func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	regular=Kit.pixel_font()
	strong=Screen.headline()
	hud=arena.hud
	lost_bag=return_notice(arena)
	hud.task_tracker.set_meta("minimal_hud",true)
	for item in [hud.loss_warning,hud.label,hud.card,hud.quick,hud.task_tracker,hud.weapon_icon,hud.tactical_icon,hud.mini_widget,arena.management.resource_status]:
		item.modulate.a=0.
		if item is Control:item.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for node in arena.session_context.shell.overlay.get_children():
		if node.get_script()==preload("res://scripts/ui/action_shortcuts.gd"):
			keys=node
			keys.modulate.a=0.
	_process(0.)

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
	var place:String=maps.get(bag.map_id,{}).get("title","野外").get_slice("：",0)
	return "遗物袋留在%s    /    第 %d 天清晨消失    /    到达后按 M 定位"%[place,bag.expires_day]

func _exit_tree():
	if is_instance_valid(keys):keys.modulate.a=1.

func refresh_tasks():
	var state:Dictionary=arena.state
	var store:Dictionary=state.base.energy_store
	var active:Dictionary=state.quests.active
	if active.is_empty():
		tasks.clear()
		last_tasks.clear()
		return
	var key:=[state.day,arena.warehouse_signature,store.energy,store.capacity]
	for id in active:key.append([id,active[id].progress,active[id].deadline])
	if key==last_tasks:return
	last_tasks=key
	tasks.clear()
	for id in active:
		var q:Dictionary=hud.quest_service.status(state,id)
		var d:Dictionary=q.definition_data
		var main:bool=d.kind=="main"
		var count:int=arena.inventory.count(state,d.target,"warehouse") if d.objective=="deliver" else int(q.progress)
		var progress:="%d/%d"%[mini(count,int(d.count)),d.count]
		var text:String=Quests.title(q.definition)
		var tag:="主线" if main else "%d天"%q.days_remaining
		var color:=Gold if main else (Red if q.near_deadline else Dim)
		if q.expired:
			tag="过期"
			color=Red
		elif count>=d.count and store.energy+d.reward.energy<=store.capacity and arena.inventory.exchange(state,d.materials,d.reward.materials,false).ok:
			tag="可交"
			color=Ice
		tasks.append({"main":main,"tag":tag,"color":color,"title":text,"progress":progress,"order":int(q.instance)})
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
		caption(Vector2(1012,y),row.tag,row.color,16,true)
		caption(Vector2(1064,y),row.title,Paper,16)
		caption(Vector2(1190,y),row.progress,row.color,16,true,52,HORIZONTAL_ALIGNMENT_RIGHT)

func _process(_delta):
	factor=preload("res://scripts/ui/pixel_layout.gd").ui_scale(get_viewport_rect().size)
	scale=Vector2.ONE*factor
	size=get_viewport_rect().size/factor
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

func icon(id:String,pos:Vector2):
	draw_texture(Art.icon("hud_"+id),pos)

func vitals():
	var hp:Dictionary=arena.state.player.vitals
	var store:Dictionary=arena.state.base.energy_store
	var armor:Dictionary=arena.state.items.get(arena.state.player.equipment.armor,{})
	plate(24,24,258,146 if armor.is_empty() else 175)
	icon("heart",Vector2(36,32))
	caption(Vector2(68,53),"生命",Paper,16,true)
	caption(Vector2(106,53),"%d / %d"%[ceili(hp.hp),hp.max_hp],Paper,20,true,160.,HORIZONTAL_ALIGNMENT_RIGHT)
	bar(41,64,224,hp.hp/hp.max_hp,Red)
	icon("station",Vector2(36,77))
	caption(Vector2(68,97),"基地储能",Dim)
	caption(Vector2(147,97),"%d / %d"%[int(store.energy),int(store.capacity)],Ice,16,true,119.,HORIZONTAL_ALIGNMENT_RIGHT)
	bar(41,109,224,store.energy/maxf(store.capacity,1.),Ice)
	var shield:Dictionary=arena.state.base.shield
	var text:="护盾门" if shield.energy>0 else "护盾未启用"
	if watch.get("broken",false):text="护盾已破"
	caption(Vector2(41,149),text,Ice if shield.energy>0 else (Watch.Alert if watch.get("broken",false) else Gold),16,true)
	caption(Vector2(151,149),"%d / %d"%[shield.energy,shield.capacity],Paper,16,true,115.,HORIZONTAL_ALIGNMENT_RIGHT)
	var notes:=[]
	if not arena.station_active():notes.append("能源站停用")
	elif store.energy<=0:notes.append("储能已耗尽")
	elif arena.player.position.distance_to(arena.station)<80.:notes.append("无线供电范围内")
	if not armor.is_empty():
		caption(Vector2(41,179),"护甲耐久",Dim)
		caption(Vector2(148,179),str(ceili(armor.durability)),Red if armor.durability<=0 else Paper,16,true,118.,HORIZONTAL_ALIGNMENT_RIGHT)
	if not arena.player.heals.is_empty():notes.append("正在治疗")
	if arena.state.player.combat.exhausted:notes.append("力竭    等待体力恢复")
	if not notes.is_empty():
		plate(24,207,258,13+28*notes.size())
		for i in notes.size():
			caption(Vector2(39,235+i*28),notes[i],Gold,16,true)

	var y:=207+(21+notes.size()*28 if not notes.is_empty() else 0)
	if not watch.is_empty():Watch.squad(self,y,watch)
	if not defense.is_empty():
		var signs:=Dusk.signs(defense).split("    /    ",false)
		var tint:=Dusk.tone(defense)
		plate(24,y,258,108+27*signs.size())
		draw_texture(Works.icon("manual"),Vector2(35,y+5))
		caption(Vector2(74,y+28),"自动防守",Paper,17,true)
		caption(Vector2(185,y+28),defense.label,tint,19,true,81,HORIZONTAL_ALIGNMENT_RIGHT)
		draw_rect(Rect2(40,y+40,226,1),Border)
		caption(Vector2(40,y+65),"战力 "+Dusk.number(defense.power),Paper,16,true)
		caption(Vector2(150,y+65),"怪潮 "+Dusk.number(defense.enemy),Gold,16,true,116,HORIZONTAL_ALIGNMENT_RIGHT)
		caption(Vector2(40,y+92),defense.reason,tint,16)
		for i in signs.size():
			caption(Vector2(40,y+119+27*i),signs[i],Gold)

func equipment():
	var gear: Dictionary=arena.player.item()
	var charging: bool=arena.state.player.combat.charging
	if not gear.is_empty():
		plate(24,531,276,165)
		caption(Vector2(40,557),"耐久  %d"%ceili(gear.durability),Red if gear.durability<=0 else Dim)
		if not arena.player.tactical.battery().is_empty():
			caption(Vector2(153,557),"装置开启" if arena.player.tactical.enabled else "装置关闭",Ice,16,true,130.,HORIZONTAL_ALIGNMENT_RIGHT)
		draw_rect(Rect2(39,566,244,1),Border)
	else:plate(24,566,276,130)
	if not gear.is_empty():
		draw_texture_rect(Art.icon(gear.definition_id),Rect2(39,574,40,40),false)
		var extra:Dictionary=arena.player.tactical.battery()
		if not extra.is_empty():draw_texture_rect(Art.icon(extra.definition_id),Rect2(244,574,40,40),false)
	caption(Vector2(94,601),"空槽位" if gear.is_empty() else hud.weapon_title.text,Paper,19,true)
	var left:float=gear.get("energy",0.)
	var cap:float=gear.get("capacity",0.)
	caption(Vector2(39,633),"充电中" if charging else "电容",Gold if charging else Dim)
	caption(Vector2(149,633),"%d / %d"%[int(left),int(cap)],Gold if charging else Ice,20,true,134.,HORIZONTAL_ALIGNMENT_RIGHT)
	bar(40,644,243,left/maxf(cap,1.),Ice if not charging else Gold)
	icon("battery",Vector2(35,659))
	var total:=0.
	for item in arena.inventory.items_in(arena.state,"bag"):
		if item.get("is_battery",false):total+=item.energy
	caption(Vector2(67,679),"随身 %d"%int(total),Ice,17,true)
	if cap>0 or charging:
		caption(Vector2(163,679),"[ R ] 停止" if charging else "[ R ] 充电",Paper,16,false,120.,HORIZONTAL_ALIGNMENT_RIGHT)

func strip(field:=false):
	for i in 6:
		var x=455+i*62
		var current:Label=hud.quick_slots[i]
		var graphic:=Art.icon(arena.state.player.quick[i])
		plate(x,635,56,61)
		caption(Vector2(x+7,655),str(i+1),Gold if graphic!=null else Dim,14,true)
		if graphic!=null:
			draw_texture_rect(graphic,Rect2(x+9,643,40,40),false,Color.WHITE if arena.inventory.quick_count(arena.state,i)>0 else Color("607079"))
			caption(Vector2(x+3,689),current.get_node("Amount").text,Paper,14,true,45.,HORIZONTAL_ALIGNMENT_RIGHT)
		else:
			draw_rect(Rect2(x+22,668,12,2),Border)
	plate(853,656,403,40)
	var x:=863.
	for text in ["Tab  背包","P  玩家","M  地图" if field else "B  经营","J  任务","T  天赋"]:
		caption(Vector2(x,682),text,Dim,15,false)
		x+=99. if text.begins_with("Tab") else 74.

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
		if not is_instance_valid(obj) or not obj.visible or obj.get_meta("hp",0)<=0:continue
		if not get_viewport_rect().has_point(arena.get_canvas_transform()*obj.global_position):continue
		if not arena.clear_line(arena.player.global_position,obj.global_position):continue
		var where:Vector2=origin+obj.global_position*zoom
		if Rect2(1036,30,214,120).has_point(where):draw_circle(where,3.,Red)
	draw_rect(Rect2(1045,151,196,1),Border)
	caption(Vector2(1049,176),"幸存者基地",Paper,16,true)
	caption(Vector2(1150,176),"第%d天"%arena.state.day,Gold,16,true,88.,HORIZONTAL_ALIGNMENT_RIGHT)

func _draw():
	if not is_instance_valid(arena) or arena.session_context.shell.interface_open():return
	vitals()
	equipment()
	strip()
	minimap()
	tracker()
	Watch.warning(self)
	if not lost_bag.is_empty() and not arena.running:
		plate(307,23,666,46)
		draw_texture(Works.icon("relics"),Vector2(316,30))
		caption(Vector2(352,53),lost_bag,Gold,17,true,610,HORIZONTAL_ALIGNMENT_CENTER)
