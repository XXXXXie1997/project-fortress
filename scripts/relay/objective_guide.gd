extends RefCounted
## 只读行程。调查点可以精确定位，物资和感染者只给区域提示。
const Catalog = preload("res://scripts/content/catalog.gd")
const Road=preload("res://scripts/game/session/road_story.gd")
const Areas = {"suburbs":"城郊","armory":"武器库","city":"城区"}
const Actions = {
	"map_1_relay":"调查中继记录", "map_2_transmitter":"恢复通信",
	"survey_meter":"抄电表", "survey_water":"查农棚水表", "survey_camp":"翻值守簿",
	"survey_freight":"查签收单", "survey_repair":"查返修单", "survey_clinic":"查值班表",
}

static func action(d:Dictionary) -> String:
	match d.objective:
		"deliver": return "找"+Catalog.item_name(d.target)
		"kill": return "击败感染者"
	return Actions.get(d.target,d.title)

static func collect(state:Dictionary, defs:Dictionary) -> Array:
	var jobs := []
	var here:String = state.expedition.get("map_id","") if state.expedition.get("active",false) else ""
	for q in state.quests.active.values():
		if q.deadline>0 and state.day>=q.deadline: continue
		var d:Dictionary = defs[q.definition]
		var amount:int = q.progress
		if d.objective=="deliver":
			amount = supplies(state,d.target)
		var done:bool = amount>=d.count
		var main:bool = d.kind=="main"
		var area:String = "" if d.objective=="kill" else d.region
		var local := area==here or area.is_empty()
		jobs.append({"name":action(d),"target":d.target,"objective":d.objective,"area":area,
			"current":local,"done":done,"main":main,"days":int(q.deadline-state.day),
			"amount":mini(amount,d.count),"count":int(d.count),"order":int(q.instance)})
	jobs.sort_custom(func(a,b):
		if a.done!=b.done: return not a.done
		if a.current!=b.current: return a.current
		if a.main!=b.main: return a.main
		if a.days!=b.days: return a.days<b.days
		return a.order<b.order)
	return jobs

# 只汇总任务所需数量，不暴露物品实例或操作入口。随身和已存入的都能用于交付。
static func supplies(state:Dictionary, target:String) -> int:
	var count := 0
	for item in state.items.values():
		if item.definition_id==target and item.container_id in ["bag","warehouse"]:
			count+=int(item.quantity)
	return count

# 约见只补充出发提示，不占委托位，也不参与交付。
static func destination(state:Dictionary, jobs:Array, region:String) -> String:
	var text:=summary(jobs,region)
	if region=="armory" and Road.waiting(state).get("map_id")=="armory":
		if not text.is_empty():text+="  ·  "
		text+="林秋在东侧维修坪"
	return text

static func summary(jobs:Array, region:String) -> String:
	var entries := PackedStringArray()
	for job in jobs:
		if job.done or job.area!=region: continue
		var prefix := "主线 " if job.main else ""
		var amount := " ×%d"%(job.count-job.amount) if job.count>1 else ""
		entries.append(prefix+job.name+amount)
	return "  ·  ".join(entries)
