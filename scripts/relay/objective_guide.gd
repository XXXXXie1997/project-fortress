extends RefCounted
## 只读行程。调查点可以精确定位，物资和感染者只给区域提示。
const Catalog = preload("res://scripts/content/catalog.gd")
const Road=preload("res://scripts/game/session/road_story.gd")
const Letters=preload("res://scripts/game/session/letters.gd")
const Areas = Catalog.AREAS
const Leads={
	"suburbs":["bus","听十七路电台"],
	"city":["clinic","查诊所值班表"],
	"armory":["freight","看装卸区的报站钟"]
}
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
	for id in state.quests.active:
		var q:Dictionary=state.quests.active[id]
		if q.deadline>0 and state.day>=q.deadline: continue
		var d:Dictionary = defs[q.definition]
		var amount:int = q.progress
		var stock:=delivery_stock(state,d,amount)
		if d.objective=="deliver":amount=stock.found
		var done:bool = amount>=d.count
		var main:bool = d.kind=="main"
		var area:String = "" if d.objective=="kill" else d.region
		var local := area==here or area.is_empty()
		jobs.append({"id":id,"name":action(d),"target":d.target,"objective":d.objective,"area":area,
			"current":local,"done":done,"stock":stock,"deposit":stock.get("deposit",0),"main":main,"days":int(q.deadline-state.day),
			"amount":mini(amount,d.count),"count":int(d.count),"order":int(q.instance)})
	jobs.sort_custom(func(a,b):
		if a.done!=b.done: return not a.done
		if a.current!=b.current: return a.current
		if a.main!=b.main: return a.main
		if a.days!=b.days: return a.days<b.days
		return a.order<b.order)
	return jobs

# 调查完成后才显示附带的物资要求。调查进度和库存分开，不能用废料代替调查。
static func delivery_stock(state:Dictionary,d:Dictionary,progress:int)->Dictionary:
	if d.objective=="deliver":return supplies(state,d.target,d.count)
	if progress<d.count or d.materials.size()!=1:return {}
	var material:String=d.materials.keys()[0]
	return supplies(state,material,d.materials[material])

# 找齐就不必再搜，但任务终端只从仓库扣除物资。
static func supplies(state:Dictionary, target:String, required:int) -> Dictionary:
	var stored:=0
	var carried:=0
	for item in state.items.values():
		if item.definition_id!=target: continue
		if item.container_id=="warehouse": stored+=int(item.quantity)
		elif item.container_id=="bag": carried+=int(item.quantity)
	var found:=mini(stored+carried,required)
	return {"material":target,"required":required,"missing":required-found,"found":found,"stored":stored,"carried":carried,"deposit":maxi(0,required-stored) if found==required else 0}

# 只提示尚可调查的来信。已有证据就能回信，不能再引导玩家去重复调查。
static func letter_lead(state:Dictionary,jobs:Array,region:String)->String:
	if not Leads.has(region):return ""
	var topic:String=Leads[region][0]
	var letter:Dictionary=Letters.inbox(state).get(topic,{})
	if letter.is_empty() or letter.has("answer") or not Letters.answer(state,topic).is_empty():return ""
	if topic=="bus" and (Road.locked(state) or not Road.waiting(state).is_empty()):return ""
	if topic=="freight" and Letters.Sample.taken(state):return "拓印装卸区的铭牌"
	if topic=="clinic" and jobs.any(func(j):return not j.done and j.target=="survey_clinic"):
		return "值班表也能用来回信"
	return Leads[region][1]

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
		if job.area!=region:continue
		if job.done:
			if job.stock.get("missing",0)>0:
				entries.append("主线 找%s ×%d"%[Catalog.item_name(job.stock.material),job.stock.missing])
			continue
		var prefix := "主线 " if job.main else ""
		var amount := " ×%d"%(job.count-job.amount) if job.count>1 else ""
		entries.append(prefix+job.name+amount)
	return "  ·  ".join(entries)
