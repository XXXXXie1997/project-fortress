extends RefCounted
## A prop represents one resident's recorded history, not an inventory item.
const Road = preload("res://scripts/game/session/road_story.gd")
const PLATE_OWNER := "field:suburbs:survivor_1"
const Stories = {
	"ticket":{
		"name":"林秋", "object":"回程车票",
		"met":"林秋把车票夹在两指间。她说，最后一张总得有人收。",
		"join":"林秋把那张没剪角的回程票夹在任务终端旁。",
		"watch":"「我以前开末班车，最怕终点站一盏灯都没有。」"},
	"plate":{
		"name":"迷路的幸存者", "object":"旧门牌",
		"met":"他擦了擦捡来的 17 号门牌。「要是有地方住了，我就在这块板上画间小屋。」",
		"join":"路边的木板上多了一间粉笔画的小屋。那块 17 号旧门牌，如今挂在任务终端旁。",
		"watch":"「站了一夜才看清。这边的门牌也少了一个角。」"},
	"tag":{
		"name":"来访的幸存者", "object":"手写仓签",
		"met":"来人提着一捆空麻袋。每一只都缝好了破口。",
		"join":"来人把缝好的麻袋放下，给任务终端挂了张手写仓签。",
		"watch":"「昨晚轮到我守门，才想好第一袋装什么。装明天要带走的东西。」"}
}

static func category(source:String) -> String:
	if source == Road.DRIVER: return "ticket"
	if source == PLATE_OWNER: return "plate"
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
	var origin:=""
	match kind:
		"plate":origin="城郊公路"
		"tag":origin="基地门口"
		"ticket":
			match Road.bus(s).get("route",""):
				"road":origin="武器库维修坪"
				"broadcast":origin="基地门口"
	var place:=" · "+origin if not origin.is_empty() else ""
	var note := "第 %d 天%s　%s" % [entry.day,place,facts.met if entry.day==s.day else facts.join]
	var status := state_of(s,entry)
	if entry.has("watch"):
		note += "\n第 %d 夜首次守夜。" % entry.watch
		if status=="alive": note += "　"+facts.watch
	if status!="alive":
		note += "　" if entry.has("watch") else "\n"
		note += "后来离开了基地。" if status=="left" else "已阵亡。值班簿上留下了一道黑线。"
	return note

static func badge_number(person:Dictionary) -> String:
	var id:=str(person.id)
	if not id.begins_with("resident:") or not id.get_slice(":",1).is_valid_int():return ""
	return "%02d"%int(id.get_slice(":",1))

# An object belongs to the specific original owner, even when another guest has the same name.
static func identity(s:Dictionary,person:Dictionary) -> String:
	var source:String=person.get("source_id","")
	var kind:=category(source)
	var candidate:Dictionary=s.world.get("recruitment",{}).get("candidates",{}).get(source,{})
	var title:String=candidate.get("name",Stories.get(kind,{}).get("name","居民"))
	var number:=badge_number(person)
	if not number.is_empty():title+="（"+number+" 号）"
	var entry:Dictionary=records(s).get(kind,{})
	if entry.get("resident")==person.id and entry.get("source")==source and entry.day<s.day:
		return title+"  /  "+Stories[kind].object
	return title

static func display_name(s:Dictionary) -> String:
	var mask:=display_mask(s)
	if mask==0:return ""
	var items:=PackedStringArray()
	for i in Stories.size():
		if mask & (1<<i):items.append(Stories[Stories.keys()[i]].object)
	return items[0] if items.size()==1 else "纪念物 ×%d"%items.size()

static func display_mask(s:Dictionary) -> int:
	var bits := 0
	var entries := records(s)
	for i in Stories.size():
		var key:String = Stories.keys()[i]
		if entries.has(key) and int(entries[key].day)<int(s.day): bits |= 1<<i
	return bits
