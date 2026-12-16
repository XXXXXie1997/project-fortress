extends RefCounted
## Persist facts only. Descriptions, markers and lamps are derived on demand.
const DRIVER := "road:driver"
const STOP := "distress"
const DEPOT := [1704,1320]
const Catalog = preload("res://scripts/content/catalog.gd")

static func record(s:Dictionary) -> Dictionary:
	if not s.world.has("story"): s.world.story = {"version":1}
	return s.world.story

static func bus(s:Dictionary) -> Dictionary:
	return s.world.get("story",{}).get("bus",{})

static func full(s:Dictionary) -> bool:
	var available := int(s.base.get("resident_capacity",0))
	for person in s.base.get("residents",[]):
		if person.hp > 0: available -= 1
	return available <= 0

static func has_driver(s:Dictionary) -> bool:
	return DRIVER in s.base.get("recruited_sources",[])

static func locked(s:Dictionary) -> bool:
	return not bus(s).is_empty() or has_driver(s) or s.threat.events.has(STOP)

static func select(s:Dictionary, services:Dictionary, action:String) -> Dictionary:
	# Invoked on a private trial by the coordinator, after checking proximity.
	if not s.expedition.get("active",false) or s.expedition.map_id!="suburbs":
		return {"ok":false,"reason":"location"}
	if action not in ["broadcast","road"] or locked(s) or s.world.recruitment.candidates.has(DRIVER):
		return {"ok":false,"reason":"resolved"}
	var entry := {"route":action,"day":int(s.day)}
	if action=="broadcast":
		if full(s): return {"ok":false,"reason":"full"}
		if not services.cycle.threat.schedule(s,STOP,true,s.expedition.period=="night"):
			return {"ok":false,"reason":"schedule"}
		entry.arrival_day = int(s.day)+1
		entry.outcome = "pending"
	else:
		if "armory" not in s.world.exploration.unlocked:
			return {"ok":false,"reason":"location"}
		services.recruitment.create_candidate(s,DRIVER,"armory",DEPOT,"林秋")
		entry.outcome = "depot"
	record(s).bus = entry
	return {"ok":true,"route":action}

static func visitor_position(s:Dictionary) -> Array:
	# Stay away from the ordinary guest at [1090,470] and moved facilities.
	var types:Dictionary = Catalog.read("data/buildings.json").types
	for point in [[984,456],[1080,600],[1080,312],[936,600],[936,312],[840,552],[792,408]]:
		var free := true
		for building in s.base.buildings.values():
			var dims:Array = types[building.type].size
			var area := Rect2(building.cell[0]*48,building.cell[1]*48,dims[0]*48,dims[1]*48)
			if area.grow(24).has_point(Vector2(point[0],point[1])):
				free = false
				break
		if free: return point
	return [1116,408]

static func morning(s:Dictionary, recruitment) -> void:
	var entry := bus(s)
	if s.phase!="morning" or entry.get("outcome")!="pending" or s.day<entry.arrival_day: return
	if full(s):
		entry.outcome = "letter"
	else:
		entry.outcome = "arrived"
		recruitment.create_candidate(s,DRIVER,"base",visitor_position(s),"林秋")

static func update_arrival(s:Dictionary) -> String:
	var entry := bus(s)
	if entry.get("arrival_day",-1)!=s.day or s.phase!="morning": return ""
	match entry.get("outcome",""):
		"letter": return "林秋来信　「我已平安到站，别给我留床位了。」"
		"arrived":
			if not has_driver(s): return "十七路到站　林秋在基地东门附近等你。"
	return ""

static func description(s:Dictionary) -> String:
	if has_driver(s):
		if bus(s).is_empty(): return "上一任已经接过这趟班车。现在只有电台的杂音。"
		return "车灯亮过两次。驾驶座上只留下一张旧车票。"
	match bus(s).get("outcome",""):
		"letter": return "林秋来信　「我已平安到站，别给我留床位了。」"
		"depot": return "纸条上写着「武器库，东侧维修坪」。她还在等人。"
		"pending": return "车灯闪了两次。林秋明早到，远处也传来了回声。"
		"arrived": return "报站灯常亮。林秋已经到了基地东门。"
	return "广播已经结束，只剩下杂音。"

static func reset_for_successor(s:Dictionary) -> void:
	s.world.erase("story")
	s.world.get("recruitment",{}).get("candidates",{}).erase(DRIVER)
