extends RefCounted
## 只读估算。存入、建造和实际结算仍分别走原来的服务。
static func output(state:Dictionary, config:Dictionary) -> int:
	var total:=0
	for unit in state.base.buildings.values():
		if unit.type=="generator" and unit.durability>0:
			total+=int(unit.level)*int(config.generation)
	return total

static func goal(state:Dictionary, services:Dictionary) -> Dictionary:
	var config:Dictionary=services.building.config
	var rate:=output(state,config)
	var repair:={}
	# 战败时即使损伤最低也会被摧毁的供电设施优先。报价覆盖建设页同一批设施。
	for unit in state.base.buildings.values():
		if unit.type in ["warehouse","generator"] and unit.durability<=unit.maximum*DefenseResolution.MIN_DEFEAT_DAMAGE:
			repair=preload("res://scripts/relay/maintenance.gd").power_quote(state)
			break
	if repair.is_empty() and rate>config.generation:return {}
	return {"repair":repair.get("title",""),"rate":rate,"increase":int(config.generation),
		"cost":int(config.types.generator.cost.scrap if repair.is_empty() else repair.bill.price.scrap),
		"stock":services.inventory.count(state,"scrap","warehouse"),
		"carried":services.inventory.count(state,"scrap","bag")}

static func pending_scrap(state:Dictionary)->int:
	var total:=0
	for reward in state.get("cycle",{}).get("pending_loot",{}).values():
		total+=int(reward.get("scrap",0))
	return total

static func departure(state:Dictionary, services:Dictionary) -> String:
	var plan:=goal(state,services)
	if plan.is_empty():return ""
	if not plan.repair.is_empty():
		var gap:int=plan.cost-plan.stock-plan.carried
		var bill:="修%s要 %d 废料"%[plan.repair,plan.cost]
		if gap>0:
			var pending:=pending_scrap(state)
			var hint:="%s，还缺 %d"%[bill,gap]
			if pending>0:hint+="，战利品待领 %d"%pending
			if state.phase=="dusk":hint+="。夜探物资明早才能用"
			return hint+"。"
		if plan.stock<plan.cost:return "%s。按 B 存入背包废料再修。"%bill
		return "%s。仓库够用，按 B 维修。"%bill
	var action:="加建" if plan.rate>0 else "建"
	var need:int=plan.cost-plan.stock
	var lead:="按 B 花 %d 废料%s发电厂"%[plan.cost,action]
	if need>plan.carried:
		lead="再带回 %d 废料就够%s发电厂了"%[need-plan.carried,action]
	elif need>0:
		lead="废料够了。按 B 存入背包里的废料，再%s发电厂"%action
	return "%s，早晚各多发 %d 电。"%[lead,plan.increase]

static func pickup(state:Dictionary, services:Dictionary) -> String:
	var plan:=goal(state,services)
	if plan.is_empty() or plan.stock>=plan.cost:return ""
	var need:int=plan.cost-plan.stock-plan.carried
	if not plan.repair.is_empty():
		if state.expedition.get("period")=="night":return "夜探物资明早才能用，回去再核对维修费。"
		if need>0:
			var pending:=pending_scrap(state)
			var extra:="，战利品待领 %d"%pending if pending>0 else ""
			return "修%s还差 %d 废料%s。"%[plan.repair,need,extra]
		return "废料够修%s了。回基地按 B 存入再修。"%plan.repair
	if need>0:return "再找 %d 废料，回去就能建发电厂。"%need
	return "废料够了。回基地按 B 存入废料，就能建发电厂。"
