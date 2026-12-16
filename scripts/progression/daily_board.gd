extends RefCounted
## Board identities are actions at a target. Quantity, copy and rewards do not
## create another slot for the same action. Only the supplied RNG draws offers.
const Catalog = preload("res://scripts/content/catalog.gd")
const LIMIT := 5
var sources := {}

static func key(d:Dictionary) -> String:
	return "%s:%s" % [d.objective,d.target]

func index_sources() -> void:
	for region in ["suburbs", "armory", "city"]:
		var area := Catalog.read("data/maps/content/%s.json" % region)
		var targets := {}
		for point in area.objectives:
			targets["reach:" + point.quest_target] = true
		for box in area.containers:
			for item in box.loot:
				if item.get("quantity",1) > 0:
					targets["deliver:" + item.definition_id] = true
		if not area.enemies.is_empty():
			targets["kill:infected"] = true
		sources[region] = targets

func available(s:Dictionary, d:Dictionary) -> bool:
	var regions:Array = s.get("world",{}).get("exploration",{}).get("unlocked",["suburbs","armory"])
	if d.region not in regions: return false
	if sources.is_empty(): index_sources()
	return sources.get(d.region,{}).has(key(d))

static func occupied(s:Dictionary, definitions:Dictionary) -> Array:
	var targets := []
	for task in s.quests.active.values():
		if task.deadline > 0 and s.day >= task.deadline: continue
		var d:Dictionary = definitions[task.definition]
		if d.kind == "daily": targets.append(key(d))
	return targets

func restriction(s:Dictionary, d:Dictionary, definitions:Dictionary) -> String:
	var taken := occupied(s,definitions)
	if key(d) in taken: return "duplicate_target"
	if taken.size() >= LIMIT: return "limit"
	if not available(s,d): return "unavailable"
	return ""

func draw(s:Dictionary, config:Dictionary, rng:RandomNumberGenerator) -> void:
	var q:Dictionary = s.quests
	var previous:Array = q.get("posted",[]) if int(q.refresh_day) == int(s.day)-1 else []
	var taken := occupied(s,config.definitions)
	var pool := {}
	for id in config.definitions:
		var d:Dictionary = config.definitions[id]
		if d.kind != "daily" or not available(s,d): continue
		var target := key(d)
		if target not in taken and not pool.has(target): pool[target] = id
	# Preserve the full slate, even after all five cards leave the terminal.
	q.refresh_day = s.day
	q.offers = {}
	q.posted = []
	var types := {}
	var areas := {}
	for slot in mini(int(config.daily_count),pool.size()):
		var best := -1
		var ties := []
		for target in pool:
			var d:Dictionary = config.definitions[pool[target]]
			var score := 0 if target in previous else 10
			if not types.has(d.objective): score += 4
			if not areas.has(d.region): score += 2
			if score > best:
				best = score
				ties.clear()
			if score == best: ties.append(target)
		var chosen:String = ties[rng.randi_range(0,ties.size()-1)]
		var selected:Dictionary = config.definitions[pool[chosen]]
		q.offers["daily:%d:%d" % [s.day,slot]] = pool[chosen]
		q.posted.append(chosen)
		types[selected.objective] = true
		areas[selected.region] = true
		pool.erase(chosen)
	s.rng_state = str(rng.state)
