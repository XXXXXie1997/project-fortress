extends RefCounted
## 固定来源先发实物，学会后每趟只替换该柜的一份物资。
const Sources:={
	"calibration_case":"focus_ring",
	"garage_case":"quick_sight",
	"range_cabinet":"lance_plan",
}
const Tables:={
	"armory":[["rattle",1],["scrap",2],["focus_ring",1]],
	"city":[["light_stick",1],["medical_needle",1],["quick_sight",1]],
}

static func recipe(definition:Dictionary)->String:
	return definition.get("on_return",definition.get("learn",""))

static func owner(state:Dictionary,item:Dictionary,definitions:Dictionary)->String:
	if item.container_id!="plugin":return item.container_id
	var slot:String=definitions[item.definition_id].get("slot","")
	for weapon:Dictionary in state.items.values():
		if weapon.get("plugins",{}).get(slot)!=item.id:continue
		if definitions[weapon.definition_id].category!="ranged":return ""
		if weapon.container_id=="equipment" and weapon.id not in state.player.equipment.values():return ""
		return weapon.container_id
	return ""

static func register_carried(state:Dictionary,definitions:Dictionary)->void:
	var added:=[]
	for item:Dictionary in state.items.values():
		var tech:String=definitions[item.definition_id].get("on_return","")
		if tech.is_empty() or state.base.get("technology",{}).has(tech):continue
		if owner(state,item,definitions) not in ["bag","equipment"]:continue
		if not state.base.has("technology"):state.base.technology={}
		state.base.technology[tech]=true
		added.append(item.definition_id)
	if not added.is_empty():state.expedition.new_recipes=added

static func roll(expedition:Dictionary,area:String,source:String)->int:
	# Snapshot the seed at departure. Changing map order, reopening a case or
	# firing before reaching it must not reroll loot or advance the night RNG.
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash([expedition.get("supply_seed","0"),int(expedition.id),area,source])
	return rng.randi_range(0,99)

static func refill(area:String,result:int,known:Dictionary)->Array:
	var table:Array=Tables[area]
	if result>=90 and known.has(table[2][0]):return table[2]
	if result>=60 and result<90:return table[1]
	return table[0]
