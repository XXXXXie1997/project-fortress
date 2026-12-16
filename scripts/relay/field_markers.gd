extends "res://scripts/relay/yard_markers.gd"
const Names={"starter_cache":"路边物资箱","road_parts":"公路零件箱","cottage_box":"民宅储物箱",
	"key_cache":"工具箱","supply_vault":"补给站保险箱","station_parts":"电站零件箱",
	"garden_seeds":"花园种子箱","farm_shed":"农舍储物箱",
	"rack":"兵营存放架","workbench":"工坊零件箱","locker_key":"后勤寄存柜","sealed_rack":"密封储物架","loading_crate":"装卸货箱",
	"clinic_supplies":"医疗物资箱","market_stock":"市场货箱","apartment_key":"公寓寄存柜","garage_stock":"车库零件箱",
	"radio_vault":"通信站保险箱","botanical_lab":"实验样本箱","market_seeds":"市场种子箱"}

func prompt()->String:
	var candidate:String=arena.session_context.shell.near_candidate()
	if not candidate.is_empty():
		return "交谈  "+arena.state.world.recruitment.candidates[candidate].name
	var which:Dictionary=arena.nearby()
	if which.is_empty():return ""
	var id:String=which.id
	var map_id:String=arena.state.expedition.map_id
	var world:Dictionary=arena.state.world.exploration
	match which.kind:
		"objective":
			if id=="survey_clinic":
				return "透过应急灯读值班表" if arena.state.expedition.period=="night" else "沿轮印核对值班表"
		"box":
			if world.death_bags.has(id):
				var left:=maxi(0,int(world.death_bags[id].expires_day)-int(arena.state.day))
				return "搜刮遗物袋    ·    剩 %d 天"%left
			return "搜刮  "+Names.get(id,"遗留物" if id.begins_with("loot_") else "物资箱")
		"travel":
			if world.travel.has(map_id+":"+id):return "快速旅行    ·    每次 15 电"
			var scrap:int=arena.inventory.count(arena.state,"scrap","bag")
			return "修复传送点    ·    废料 %d / 3"%scrap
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
		Rect2(14,520,261,190),Rect2(434,617,410,92),Rect2(938,640,334,66)])
	tactical_marks()
	combat_marks(true,true)
	var title:=prompt()
	if title.is_empty():return
	var width:=ceilf(face.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,text_size).x)+92.
	var pos:Vector2=arena.player.get_global_transform_with_canvas().origin/factor
	var origin:=hint_origin(pos,width)
	draw_rect(Rect2(origin,Vector2(width,40)),shade)
	draw_rect(Rect2(origin+Vector2(7,6),Vector2(32,28)),Screen.ICE)
	draw_string(face,origin+Vector2(7,26),"F",HORIZONTAL_ALIGNMENT_CENTER,32,text_size,shade)
	draw_string(face,origin+Vector2(54,26),title,HORIZONTAL_ALIGNMENT_LEFT,-1,text_size,pale)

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
