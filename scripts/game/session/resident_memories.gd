extends RefCounted
## A prop represents one resident's recorded history, not an inventory item.
const Road = preload("res://scripts/game/session/road_story.gd")
const Stories = {
	"ticket":{
		"name":"林秋", "object":"回程车票",
		"met":"林秋把车票夹在两指间。她说，最后一张总得有人收。",
		"join":"一张没剪角的回程票压在电台下。",
		"watch":"「我以前开末班车，最怕终点站一盏灯都没有。」"},
	"plate":{
		"name":"迷路的幸存者", "object":"旧门牌",
		"met":"他在路边捡起一块门牌，先擦掉了上面的泥。",
		"join":"他把旧门牌钉在了任务台边，号码朝外。",
		"watch":"「站了一夜才看清。这边的门牌也少了一个角。」"},
	"tag":{
		"name":"来访的幸存者", "object":"手写仓签",
		"met":"来人提着一捆空麻袋。每一只都缝好了破口。",
		"join":"来人给第一只空袋写了仓签，品名一栏留着空。",
		"watch":"「昨晚轮到我守门，才想好第一袋装什么。装明天要带走的东西。」"}
}

static func category(source:String) -> String:
	if source == Road.DRIVER: return "ticket"
	if source == "field:suburbs:survivor_1": return "plate"
	if source.begins_with("visitor:"): return "tag"
	return ""

static func records(s:Dictionary) -> Dictionary:
	return s.world.get("story",{}).get("people",{})

static func meeting(s:Dictionary,source:String) -> String:
	var kind := category(source)
	if kind.is_empty() or records(s).has(kind): return ""
	return Stories[kind].met

static func joined(s:Dictionary,source:String,id:String) -> void:
	var kind := category(source)
	if kind.is_empty() or records(s).has(kind): return
	var story := Road.record(s)
	if not story.has("people"): story.people = {}
	story.people[kind] = {"source":source, "resident":id, "day":int(s.day)}

static func state_of(s:Dictionary,entry:Dictionary) -> String:
	for person in s.base.get("residents",[]):
		if person.id==entry.resident and person.get("source_id")==entry.source:
			return "alive" if person.hp>0 else "dead"
	return "left"

static func settled(s:Dictionary, snapshot:Dictionary) -> void:
	# A resident recruited during night exploration did not defend this night.
	for entry in records(s).values():
		if entry.has("watch") or state_of(s,entry)!="alive": continue
		for person in snapshot.base.get("residents",[]):
			if person.id==entry.resident and person.get("source_id")==entry.source and person.hp>0:
				entry.watch = int(s.day)
				break

static func watch_count(s:Dictionary,night:int) -> int:
	var count := 0
	for entry in records(s).values():
		if entry.get("watch",-1)==night: count+=1
	return count

static func text(s:Dictionary,kind:String) -> String:
	var entry:Dictionary = records(s).get(kind,{})
	if entry.is_empty(): return ""
	var facts:Dictionary = Stories[kind]
	var note := "第 %d 天　%s" % [entry.day,facts.join]
	var status := state_of(s,entry)
	if entry.has("watch"):
		note += "\n第 %d 夜首次守夜。" % entry.watch
		if status=="alive": note += "　"+facts.watch
	if status!="alive":
		note += "　" if entry.has("watch") else "\n"
		note += "后来离开了基地。" if status=="left" else "已阵亡。值班簿上留下了一道黑线。"
	return note

static func display_mask(s:Dictionary) -> int:
	var bits := 0
	var entries := records(s)
	for i in Stories.size():
		var key:String = Stories.keys()[i]
		if entries.has(key) and int(entries[key].day)<int(s.day): bits |= 1<<i
	return bits
