extends "res://scripts/relay/yard_markers.gd"
const Names={"starter_cache":"路边物资箱","road_parts":"公路零件箱","cottage_box":"民宅储物箱",
	"key_cache":"工具箱","supply_vault":"补给站保险箱","station_parts":"电站零件箱",
	"garden_seeds":"花园种子箱","farm_shed":"农舍储物箱",
	"calibration_case":"工坊校准柜","garage_case":"车库配件柜","clinic_locker":"诊所检修柜",
	"range_cabinet":"试射廊图纸柜","prototype_rack":"贯穿枪试用架","rack":"兵营存放架","workbench":"工坊零件箱","locker_key":"后勤寄存柜","sealed_rack":"密封储物架","loading_crate":"装卸货箱",
	"clinic_supplies":"医疗物资箱","market_stock":"市场货箱","apartment_key":"公寓寄存柜","garage_stock":"车库零件箱",
	"radio_vault":"通信站保险箱","botanical_lab":"实验样本箱","market_seeds":"市场种子箱"}

const Cases=preload("res://scripts/world/exploration/supply_cases.gd")
const Sample=preload("res://scripts/game/session/freight_sample.gd")
const Waypoints=preload("res://assets/runtime/relay/waypoints.png")

var clinic_door:=Vector2.INF

func current_task(target:String)->Dictionary:
	for job in arena.hud.navigator.jobs:
		if job.current and job.target==target and job.objective=="reach":return job
	return {}

func box_prompt(id:String)->String:
	var bags:Dictionary=arena.state.world.exploration.death_bags
	if bags.has(id):
		var left:=maxi(0,int(bags[id].expires_day)-int(arena.state.day))
		var title:="遗物袋已空" if arena.inventory.items_in(arena.state,bags[id].container_id).is_empty() else "搜刮遗物袋"
		if Sample.in_drop(arena.state,id):title+=" · 报站钟"
		return title+"    ·    剩 %d 天"%left
	if Cases.Sources.has(id):
		var code:String=Cases.Sources[id]
		var def:Dictionary=arena.inventory.definitions[code]
		if not arena.state.base.get("technology",{}).has(Cases.recipe(def)):
			var where:String=arena.exploration.plan_location(arena.state,code)
			if not where.is_empty():return def.name+"在"+where
	var label:String=Names.get(id,"遗留物" if id.begins_with("loot_") else "物资箱")
	if id.begins_with("loot_"):
		var enemy:Dictionary=arena.state.expedition.maps[arena.loaded_map].enemies.get(id.trim_prefix("loot_"),{})
		if enemy.get("type","")=="courier":label="工具包"
	var box:Dictionary=arena.exploration.box(arena.state,id)
	# 第一次打开时才排列箱内物品。没开过的箱子不提前显示内容。
	if box.is_empty() or (box.get("grid_layout_version",0)<2 and box.revealed.is_empty()):
		return "搜刮  "+label
	var remaining:=false
	for item:Dictionary in arena.state.items.values():
		if item.container_id!=box.container_id:continue
		if item.id not in box.revealed:return "继续搜  "+label
		remaining=true
	return label+("  ·  还有物资" if remaining else "  ·  已空")

var prompt_key:="F"

func prompt()->String:
	prompt_key="F"
	var candidate:String=arena.session_context.shell.near_candidate()
	var which:Dictionary=arena.nearby()
	if which.get("kind")=="box":
		var boxes:Array=arena.nearby_boxes()
		var label:=box_prompt(which.id)
		if boxes.size()>1:
			label="选择搜刮目标 · %d 处"%boxes.size()
			var deadlines:Array[int]=[]
			for id in boxes:
				var bag:Dictionary=arena.state.world.exploration.death_bags.get(id,{})
				if not bag.is_empty():deadlines.append(int(bag.expires_day))
			if not deadlines.is_empty():label+=" · 最少剩 %d 天"%maxi(0,deadlines.min()-int(arena.state.day))
		if not arena.nearby_point("extraction").is_empty():label+="    /    撤离"
		return label if candidate.is_empty() else "交谈    /    "+label
	if not candidate.is_empty():
		if which.get("kind")=="extraction":return "交谈    /    撤离"
		return "交谈  "+arena.state.world.recruitment.candidates[candidate].name
	if which.is_empty():return ""
	var id:String=which.id
	var map_id:String=arena.state.expedition.map_id
	var world:Dictionary=arena.state.world.exploration
	match which.kind:
		"objective":
			for obj in arena.catalog[map_id].objectives:
				if obj.id!=id:continue
				var job:=current_task(obj.quest_target)
				if job.is_empty():break
				if id=="survey_clinic":
					if not job.done:return "委托  ·  核对值班表"
					prompt_key=""
					return "已核对  ·  回基地交任务"
				if job.done:return "已调查  ·  "+obj.label
				return ("主线  ·  " if job.main else "委托  ·  ")+job.name
			if id=="survey_clinic":
				if arena.state.world.get("story",{}).has("clinic"):
					prompt_key="J"
					return "已抄录  ·  在站务簿重读"
				return "查看应急灯下的值班表" if arena.state.expedition.period=="night" else "查看推车旁的值班表"
		"event":
			if id==Sample.POINT:
				if not Sample.entry(arena.state).is_empty():return "重读报站钟铭文"
				if arena.state.world.get("clock_taken",false):return "查看留下的铭牌"
				return "查看报站钟"
		"travel":
			if world.travel.has(map_id+":"+id):return "快速旅行    ·    每次 15 电"
			var scrap:int=arena.inventory.count(arena.state,"scrap","bag")
			return "修复传送点    ·    废料 %d / 3"%scrap
		"shutter":return "工坊卷门"
		"door":
			var key:String=arena.catalog[map_id].doors[id]
			var name_text:String=arena.inventory.definitions[key].get("display_name","专用钥匙")
			return ("开锁    ·    消耗 " if arena.inventory.count(arena.state,key,"bag")>0 else "开锁    ·    缺少 ")+name_text
		"exit":
			var to:String=arena.catalog[map_id].points[id].target_map
			return ("出口    ·    " if to in world.unlocked else "未解锁    ·    ")+which.label
		"extraction":return "撤离    ·    返回基地"
		"spawn":return "出发点    ·    "+which.label
	return which.label

func _draw():
	if not is_instance_valid(arena) or not arena.ready_world or arena.session_context.shell.interface_open() or arena.hud.menu.visible:return
	obstacles.assign([Rect2(576,265,128,118),Rect2(995,17,267,262),Rect2(12,12,211,202),
		Rect2(14,535,269,172),Rect2(285,634,345,69),Rect2(938,640,334,66)])
	tactical_marks()
	combat_marks(true,true)
	draw_guidance()
	var chart=arena.hud.navigator
	chart.home_path.draw_field(self,chart.route_color())
	var pos:Vector2=arena.player.get_global_transform_with_canvas().origin/factor
	draw_dodge_hint(pos)
	var title:=prompt()
	if title.is_empty():return
	var width:=ceilf(face.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,text_size).x)+69.
	var origin:=hint_origin(pos,width)
	draw_colored_polygon(PackedVector2Array([origin+Vector2(6,1),origin+Vector2(width,1),origin+Vector2(width,32),origin+Vector2(width-7,39),origin+Vector2(0,39),origin+Vector2(0,7)]),Color("191d19ea"))
	draw_rect(Rect2(origin+Vector2(6,5),Vector2(32,29)),Color("e6d4a3"))
	draw_rect(Rect2(origin+Vector2(7,32),Vector2(31,3)),Color("a37649"))
	if prompt_key.is_empty():
		draw_polyline(PackedVector2Array([origin+Vector2(15,20),origin+Vector2(21,26),origin+Vector2(31,14)]),shade,3.)
	else:
		draw_string(face,origin+Vector2(7,26),prompt_key,HORIZONTAL_ALIGNMENT_CENTER,32,text_size,shade)
	draw_string(face,origin+Vector2(48,26),title,HORIZONTAL_ALIGNMENT_LEFT,-1,text_size,pale)

# 地图、路面和目标标记共用当前步骤。实际交互仍由场景按原坐标判定。
func guidance_point(obj:Dictionary)->Vector2:
	var point:=Vector2(obj.position[0],obj.position[1])
	if obj.id=="survey_clinic" and clinic_door.is_finite() and not arena.geometry.scenery.visible_at(point):
		return clinic_door
	return current_task(obj.quest_target).get("step_point",point)

func guidance_title(job:Dictionary,point:Vector2)->String:
	return "诊所入口" if point==clinic_door else job.get("step_title",job.name)

func draw_guidance():
	if arena.hud.navigator.jobs.is_empty() or arena.hud.full_map:return
	var canvas:Transform2D=arena.get_canvas_transform()
	var player:Vector2=canvas*arena.player.position/factor
	var closest:=INF
	var toward:=Vector2.ZERO
	var visible_point:=false
	var zone:=Rect2(24,100,1232,500)
	for obj in arena.catalog[arena.state.expedition.map_id].objectives:
		var job:=current_task(obj.quest_target)
		if job.is_empty() or job.done:continue
		var target:=guidance_point(obj)
		var title:=guidance_title(job,target)
		var foot:Vector2=canvas*target/factor
		var pin:=foot-Vector2(0,78)
		var distance:=foot.distance_to(player)
		if not zone.has_point(pin) or (pin.x>975 and pin.y<420) or (pin.x<236 and pin.y<172):
			if distance<closest:
				closest=distance
				toward=foot-player
			continue
		visible_point=true
		var gold:=Color("ffda69")
		var ring:=PackedVector2Array()
		for i in 5:
			ring.append(foot+Vector2.from_angle(i*PI*.5)*Vector2(29,15))
		draw_polyline(ring,shade,5.)
		draw_polyline(ring,gold,2.)
		if absf(foot.x-player.x)<55 and absf(foot.y-player.y)<90:
			pin.x+=67. if foot.x>=player.x else -67.
		var center:=badge_center(pin,title)
		draw_line(center,foot-Vector2(0,16),shade,4.)
		draw_line(center,foot-Vector2(0,16),gold,1.5)
		badge(center,title,gold)
	# 玩家选过路线时，保留附近的调查标记，但不要同时指向另一个远处目标。
	if not arena.hud.navigator.home_path.points.is_empty():return
	if visible_point or closest==INF or toward.is_zero_approx():return
	var dir:=toward.normalized()
	var edge:=Vector2(640,360)+dir/maxf(absf(dir.x)/327.,absf(dir.y)/222.)
	var end:=edge+dir*23.
	var fin:=dir.orthogonal()*7.
	var arrow:=PackedVector2Array([end-dir*8.+fin,end,end-dir*8.-fin])
	draw_polyline(arrow,shade,7.)
	draw_polyline(arrow,Screen.AMBER,3.)
	badge(edge,"",Screen.AMBER)

func badge_center(pin:Vector2,title:String)->Vector2:
	var width:=face.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,text_size).x+25.
	return Vector2(clampf(pin.x,22.,(988. if pin.y<420 else 1268.)-width),pin.y)

func badge(point:Vector2,title:String,hue:Color):
	var width:=0. if title.is_empty() else face.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,text_size).x+9.
	var plate:=Rect2(point.round()-Vector2(16,16),Vector2(32+width,32))
	obstacles.append(plate)
	draw_rect(plate,shade)
	draw_rect(Rect2(plate.position,Vector2(2,32)),hue)
	draw_texture_rect_region(Waypoints,Rect2(plate.position+Vector2(2,2),Vector2(28,28)),Rect2(140,0,28,28))
	if width>0:draw_string(face,plate.position+Vector2(32,22),title,HORIZONTAL_ALIGNMENT_LEFT,-1,text_size,hue)

var dodge_rect:=Rect2()

func draw_dodge_hint(pos:Vector2):
	dodge_rect=Rect2()
	var handling=arena.player.handling
	if not is_instance_valid(handling) or not handling.dodge_tip or handling.notice_left>0 or handling.focus_lost:return
	var aim:Vector2=handling.dodge_guide.direction
	var side:bool=aim.dot(handling.movement().normalized())<.95
	var keys:Array[int]=[]
	if side:
		if absf(aim.y)>.3:keys.append(InputBindings.KEYS.move_up if aim.y<0 else InputBindings.KEYS.move_down)
		if absf(aim.x)>.3:keys.append(InputBindings.KEYS.move_left if aim.x<0 else InputBindings.KEYS.move_right)
	var width:=160.+keys.size()*48.
	var at:=hint_origin(pos,width)
	var area:=Rect2(at,Vector2(width,40))
	if obstacles.any(func(r):return area.intersects(r)):return
	dodge_rect=area
	obstacles.append(area)
	draw_rect(area,shade)
	var center:=at+Vector2(21,20)
	var point:=center+aim*11.
	var wing:=aim.orthogonal()*7.
	draw_line(center-aim*10.,point,Screen.ICE,3.)
	draw_polyline(PackedVector2Array([point-aim*9.+wing,point,point-aim*9.-wing]),Screen.ICE,3.)
	var x:=41.
	for code in keys:
		draw_rect(Rect2(at+Vector2(x,6),Vector2(30,28)),Screen.ICE)
		draw_string(face,at+Vector2(x,26),OS.get_keycode_string(code),HORIZONTAL_ALIGNMENT_CENTER,30,text_size,shade)
		draw_string(face,at+Vector2(x+30,26),"+",HORIZONTAL_ALIGNMENT_CENTER,18,text_size,pale)
		x+=48.
	var key:="空格" if InputBindings.KEYS.dodge==KEY_SPACE else OS.get_keycode_string(InputBindings.KEYS.dodge)
	draw_rect(Rect2(at+Vector2(x,6),Vector2(55,28)),Screen.ICE)
	draw_string(face,at+Vector2(x,26),key,HORIZONTAL_ALIGNMENT_CENTER,55,text_size,shade)
	draw_string(face,at+Vector2(x+55,26),"侧闪" if side else "闪避",HORIZONTAL_ALIGNMENT_CENTER,61,text_size,pale)

func hint_origin(pos:Vector2,width:float)->Vector2:
	var bounds:=Vector2(966-width,549)
	var size_px:=Vector2(width,40)
	var half:=-width*.5
	var best:=Vector2.ZERO
	var least:=INF
	for offset in [Vector2(half,38),Vector2(half,-153),Vector2(55,-35),Vector2(-55-width,-35),
			Vector2(half,117),Vector2(half,-218)]:
		var start:Vector2=(pos+offset).clamp(Vector2(310,149),bounds).round()
		var area:=Rect2(start,size_px).grow(5.)
		var blocked:=0.
		for obstacle in obstacles:blocked+=area.intersection(obstacle).get_area()
		if blocked<=0.:return start
		if blocked<least:
			best=start
			least=blocked
	return best
