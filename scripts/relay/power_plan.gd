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
	if rate>config.generation:return {}
	for unit in state.base.buildings.values():
		if unit.type=="generator" and unit.durability<=0:return {"broken":true}
	return {"broken":false,"rate":rate,"increase":int(config.generation),
		"cost":int(config.types.generator.cost.scrap),
		"stock":services.inventory.count(state,"scrap","warehouse"),
		"carried":services.inventory.count(state,"scrap","bag")}

static func departure(state:Dictionary, services:Dictionary) -> String:
	var plan:=goal(state,services)
	if plan.is_empty():return ""
	if plan.broken:return "发电厂坏了。按 B 修好它，早晚才能照常发电。"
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
	if plan.is_empty() or plan.broken or plan.stock>=plan.cost:return ""
	var need:int=plan.cost-plan.stock-plan.carried
	if need>0:return "再找 %d 废料，回去就能建发电厂。"%need
	return "废料够了。回基地按 B 存入废料，就能建发电厂。"
