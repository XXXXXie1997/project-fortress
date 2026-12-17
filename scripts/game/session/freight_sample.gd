extends RefCounted
const Road = preload("res://scripts/game/session/road_story.gd")
const ITEM := "freight_clock"
const POINT := "freight_sample"
const INSCRIPTION := "「十七路首车试响，响一声上车，响两声等人。」铭牌下面刻着一排小小的指印。"

static func entry(s:Dictionary) -> Dictionary:
	return s.world.get("story",{}).get("freight",{})

static func taken(s:Dictionary) -> bool:
	return s.world.get("clock_taken",false) or s.unique_items.has(ITEM)

static func specimen(s:Dictionary) -> Dictionary:
	var id:String = s.unique_items.get(ITEM,"")
	var item:Dictionary = s.items.get(id,{})
	return item if item.get("definition_id")==ITEM and item.get("id")==id else {}

static func displayed(s:Dictionary) -> bool:
	if specimen(s).get("container_id")!="warehouse": return false
	for building in s.base.buildings.values():
		if building.type=="warehouse" and building.durability>0: return true
	return false

static func decision(s:Dictionary,inv:InventoryService,action:String) -> Dictionary:
	if not s.expedition.get("active",false) or s.expedition.map_id!="armory":
		return {"ok":false,"reason":"location"}
	if not entry(s).is_empty() or action not in ["take","rub"]:
		return {"ok":false,"reason":"resolved"}
	var result := {"choice":action,"day":int(s.day)}
	if action=="take":
		if taken(s):
			return {"ok":false,"reason":"taken"}
		var item := inv.spawn(s,ITEM,"bag")
		if item.is_empty():
			var max_weight:float = s.containers.bag.maximum_weight
			var heavy:bool = max_weight>=0 and inv.weight(s,"bag")+inv.definitions[ITEM].weight>max_weight
			return {"ok":false,"reason":"weight" if heavy else "space"}
		result.item_id = item.id
		# Unlike the inventory's unique index this survives destruction and NG+.
		s.world.clock_taken = true
	Road.record(s).freight = result
	return {"ok":true}

static func in_drop(s:Dictionary,box:String) -> bool:
	return box.begins_with("death_") and specimen(s).get("container_id","")==box

static func location(s:Dictionary) -> String:
	var box:String = specimen(s).get("container_id","")
	if box=="warehouse":
		return "原件在仓库门前陈列。" if displayed(s) else "原件还在仓库，修复后会重新陈列。"
	if box=="bag": return "原件在背包。入库后会自动陈列。"
	if box.begins_with("death_"):
		var bag:Dictionary=s.world.get("exploration",{}).get("death_bags",{}).get(box,{})
		if bag.is_empty():return "原件留在遗物袋中，过期将遗失。"
		var place:String=preload("res://scripts/content/catalog.gd").AREAS.get(bag.map_id,"野外")
		return "原件在%s的遗物袋里，第 %d 天清晨消失。到达后按 M 找报站钟。"%[place,bag.expires_day]
	if box.begins_with("relics_"): return "原件在第 %s 任遗物箱里。"%box.trim_prefix("relics_")
	if box=="buyback": return "原件已出售，今天仍可回购。"
	if box=="ground": return "原件在基地地面箱。"
	if not box.is_empty(): return "原件已经移出陈列。"
	return "原件已经遗失。"

static func note(s:Dictionary) -> String:
	if entry(s).get("choice")=="rub":
		return INSCRIPTION+"\n"+("已拓印铭牌。"+location(s) if taken(s) else "只留下了一份拓印。")
	return INSCRIPTION+"\n"+location(s)
