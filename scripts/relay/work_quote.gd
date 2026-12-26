extends RefCounted
## Preview the actual modification on a throwaway world. Return only the
## displayed changes and the identities required to reject an outdated choice.
const Catalog=preload("res://scripts/content/catalog.gd")

# Read the same weapon and wear as a real attack, assuming every pellet lands.
static func performance(item:Dictionary)->String:
	var gun:=Catalog.weapon(item.definition_id)
	if gun.get("kind")!="ranged":return ""
	var hit:float=gun.damage*WeaponRules.durability_factor(item,gun)*gun.get("pellets",1)
	if hit<=0.:return "已损坏，修好后才能开火"
	var hp:float=Catalog.read("data/enemies.json").types.fast.hp
	var count:=int(gun.get("burst",1))
	var limit:=floori(item.capacity/(gun.energy_cost*count))
	var needs:=ceili(hp/hit)
	if count>1:return "快敌 %d 束　满电 %d 组"%[needs,limit]
	return ("全中快敌" if gun.get("pellets",1)>1 else "快敌")+" %d 发　满电 %d 发"%[needs,limit]

static func successor(shop: WorkstationService, source:String) -> String:
	var old:Dictionary=shop.config.tiers.get(source,{})
	if old.is_empty():return ""
	for key:String in shop.config.tiers:
		var tier:Dictionary=shop.config.tiers[key]
		if tier.family==old.family and int(tier.level)==int(old.level)+1:return key
	return ""

static func describe(ui:BaseManagementUI,station:String,action:String,id:String,target:String) -> Dictionary:
	var state:Dictionary=ui.state
	var shop:WorkstationService=ui.services.workstation
	var inv:InventoryService=ui.services.inventory
	var info:={"ok":false,"id":id,"action":action,"target":target,"reason":"","cost":"","summary":"","output":""}
	if not shop.allowed(state,station):
		info.reason="清晨或黄昏才能使用，工作站坏了要先修好"
		return info
	if not state.items.has(id) or not shop.owned(state,id):
		info.reason="这件物品已不在原处，请重新选"
		return info
	var item:Dictionary=state.items[id]
	var d:Dictionary=inv.definitions[item.definition_id]
	info.original=item.duplicate(true)
	info.output=item.definition_id
	match action:
		"study":
			info.output=d.get("learn","")
			if info.output.is_empty():info.reason="请选择图纸"
			elif state.base.get("technology",{}).has(info.output):info.reason="已经学会这张图纸"
			info.cost="消耗所选图纸 1 张"
			info.summary="以后可以在工作站制作这件装备。"
		"upgrade":
			if target.is_empty() or successor(shop,item.definition_id)!=target:
				info.reason="已达最高等级"
				return info
			var next:Dictionary=shop.config.tiers[target]
			var old:Dictionary=shop.config.tiers[item.definition_id]
			var bill:Dictionary={}
			for code in next.materials:
				var delta:int=int(next.materials[code])-int(old.materials.get(code,0))
				if delta>0:bill[code]=delta
			var power:float=next.energy-old.energy
			info.output=target
			info.cost=ui.facility_layout.cost(ui,bill)+"\n储能  %d"%power
			if next.get("requires",[]).any(func(k):return not state.base.get("technology",{}).has(k)):
				info.reason="需要仓储技术"
			elif not ui.missing_materials(bill).is_empty():info.reason=ui.missing_materials(bill)
			elif state.base.energy_store.energy<power:info.reason="基地储能不足"
		"repair":
			if item.durability>=d.get("durability",0):
				info.reason="耐久已满，无需维修"
				return info
			var cost:=maxi(1,ceili(shop.config.repair_scrap*(1.-float(item.durability)/d.durability)))
			info.cost="消耗废料 × %d"%cost
			info.reason=ui.missing_materials({"scrap":cost})
		"dismantle":
			info.output="scrap"
			info.cost="返还废料 × %d"%shop.config.dismantle_scrap
			if not item.plugins.is_empty(): info.reason="请先卸下全部插件"
		"install","uninstall":
			var module:String=target if action=="install" else item.plugins.get(target,"")
			if not state.items.has(module) or not shop.owned(state,module):
				info.reason="插件已变化，请重选"
				return info
			info.part=state.items[module].duplicate(true)
			info.output=info.part.definition_id
			var slot:String=inv.definitions[info.output].get("slot","")
			if action=="install" and item.plugins.has(slot):info.reason="此槽已占用，请先卸下原插件"
			info.cost="不消耗材料和储能"
			if action=="uninstall" and slot=="capacitor":
				var overflow:=maxf(0.,item.energy-d.capacity)
				if overflow>0.:
					var store:Dictionary=state.base.energy_store
					info.cost="向基地转回 %s 电"%String.num(overflow,2)
					if store.capacity-store.energy<overflow:info.reason="基地储能装不下，请先用掉一些电"
	if not info.reason.is_empty():return info
	var trial:=state.duplicate(true)
	if not shop.modify(trial,station,id,action,target,true):
		info.reason="请检查仓库空间和物品状态"
		if action=="upgrade":info.reason="请为升级后的装备腾出空间"
		if action=="uninstall":info.reason="仓库空间不足，无法卸下"
		return info
	info.ok=true
	var result:Dictionary=trial.items.get(id,{})
	match action:
		"dismantle":
			info.summary="拆除整件物品，无法撤回"
			if item.quantity>1:info.summary="拆除整组 %d 件，无法撤回"%item.quantity
			if state.player.equipment.backpack==id:
				var depot:=0
				var ground:=0
				for cargo in inv.items_in(state,"bag"):
					var where=trial.items.get(cargo.id,{}).get("container_id","warehouse")
					if where=="warehouse":depot+=1
					if where=="ground":ground+=1
				info.summary="背包缩至 3 × 2 格\n转入仓库 %d 件，地面箱 %d 件"%[depot,ground]
		"install": info.summary="装入所选装备    /    插件 %d 件"%result.plugins.size()
		"uninstall": info.summary="卸下后放回仓库"
		"repair","upgrade":
			var facts:=PackedStringArray()
			if result.durability>0:facts.append("耐久  %d → %d"%[item.durability,result.durability])
			if result.capacity>0:facts.append("电量  %d / %d    ·    保留插件 %d 件"%[result.energy,result.capacity,result.plugins.size()])
			if d.category=="backpack":
				var next:Dictionary=inv.definitions[result.definition_id]
				facts.append("背包  %d × %d 格    /    %d kg"%[next.bag_width,next.bag_height,next.bag_weight])
			info.summary="\n".join(facts)
	if d.category=="plugin" and action=="upgrade" and inv.definitions[target].has("benefit"):
		info.summary=inv.definitions[target].benefit
	if d.category=="ranged" and action!="dismantle":
		if action in ["install","uninstall"] and result.capacity!=item.capacity:
			info.summary="电容    %d → %d"%[item.capacity,result.capacity]
		if action=="upgrade":
			info.summary="耐久 %d　电量 %d/%d　保留插件"%[result.durability,result.energy,result.capacity]
		if action in ["upgrade","repair"] or result.capacity!=item.capacity:
			info.summary+="\n"+performance(result)
	return info
