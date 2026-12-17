extends RefCounted
## Use the individual service transactions on a copy, so a stale quote or
## shortage cannot charge for part of the selection.
static func quote(state: Dictionary, power_only:=false) -> Dictionary:
	var price := {}
	var damaged := {}
	for id: String in state.base.buildings:
		var facility: Dictionary = state.base.buildings[id]
		if power_only and facility.type not in ["warehouse","generator"]:continue
		if facility.durability >= facility.maximum: continue
		var cost := BuildingService.repair_cost(facility)
		damaged[id] = cost
		for material in cost:
			price[material] = int(price.get(material,0)) + int(cost[material])
	return {"price":price, "damaged":damaged}

# 仅当分开修有意义时展示第二份报价。发电厂按实例逐座计费。
static func power_option(state:Dictionary, full:Dictionary)->Dictionary:
	var option:=power_quote(state)
	if option.is_empty() or option.bill.damaged.size()==full.damaged.size():return {}
	return option

static func power_quote(state:Dictionary)->Dictionary:
	var subset:=quote(state,true)
	if subset.damaged.is_empty():return {}
	if subset.price.size()!=1 or not subset.price.has("scrap"):return {}
	var warehouse:=false
	var generators:=0
	for id in subset.damaged:
		if state.base.buildings[id].type=="warehouse":warehouse=true
		else:generators+=1
	var title:="仓库" if warehouse else ""
	if generators>0:
		if warehouse:title+="和"
		title+=("%d 座"%generators if generators>1 else "")+"电厂"
	return {"title":title,"bill":subset}

static func apply(state:Dictionary, service:BuildingService, displayed:Dictionary, power_only:=false) -> bool:
	if displayed.damaged.is_empty() or not service.preparation(state): return false
	if displayed != quote(state,power_only): return false
	var trial := state.duplicate(true)
	for id: String in displayed.damaged:
		if not service.repair(trial,id): return false
	InventoryService.commit(state,trial)
	return true

static func upgrade_limit(ui, b:Dictionary) -> String:
	if not ui.services.building.preparation(ui.state): return "清晨或黄昏可升级"
	if b.durability <= 0: return "先原位重建"
	var definition: Dictionary = ui.services.building.config.types[b.type]
	if b.level >= definition.max_level or (b.type == "warehouse" and b.level >= 2):
		return "已达等级上限"
	if b.type == "warehouse" and not ui.state.base.get("technology",{}).has("storage"):
		return "先研究仓储科技"
	return ui.missing_materials(definition.cost)

static func removal_limit(ui, b:Dictionary, refund:Dictionary) -> String:
	if b.preset: return "初始设施不能拆"
	if not ui.services.building.preparation(ui.state): return "清晨或黄昏可拆除"
	if b.has("order"): return "请先完成或取消订单"
	if not b.get("batches",[]).is_empty(): return "田里还有作物"
	if not ui.services.inventory.exchange(ui.state,{},refund,false).ok: return "仓库装不下退回的材料"
	return ""
