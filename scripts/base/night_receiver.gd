extends RefCounted
## A committed order freezes one fragment of a record already found. No map
## generation or random roll is used at order time or at morning settlement.
const Road = preload("res://scripts/game/session/road_story.gd")
const Catalog = preload("res://scripts/content/catalog.gd")
static var settings:Dictionary = Catalog.read("data/receiver.json")

static func offer(s:Dictionary) -> Dictionary:
	if s.phase!="dusk" or s.get("expedition",{}).get("active",false): return {}
	var story:Dictionary = s.world.get("story",{})
	var paid:Dictionary = story.get("bulletins",{})
	var price:int = settings.cost
	for code in settings.messages:
		if paid.has(code): continue
		var discovered:bool = story.get("surveys",{}).has(code) or story.has(code)
		if code=="main_1": discovered = s.quests.get("completed",{}).has(code)
		if not discovered: continue
		var text:Array = settings.messages[code]
		var powered := false
		for b in s.base.buildings.values():
			if b.type=="warehouse" and b.durability>0: powered = true
		return {"code":code,"title":text[0],"body":text[1],"fee":price,"day":int(s.day),
			"enabled":powered and s.base.energy_store.energy>=price}
	return {}

static func debit(s:Dictionary, order:Dictionary) -> bool:
	if order.is_empty(): return true
	var live := offer(s)
	if live.is_empty() or live!=order or not live.enabled: return false
	s.base.energy_store.energy -= live.fee
	return true

static func deliver(s:Dictionary, order:Dictionary) -> void:
	if order.is_empty(): return
	var story := Road.record(s)
	if not story.has("bulletins"): story.bulletins = {}
	if not story.bulletins.has(order.code):
		story.bulletins[order.code] = order.duplicate(true)
