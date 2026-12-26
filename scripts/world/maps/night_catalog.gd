extends RefCounted
## Only prepare a fresh copy for a new trip. A resumed expedition owns its saved catalog.
## This sequence is the original roll order, independent of the map and box display order.
const Sources:={"suburbs":"farm_shed","armory":"loading_crate","city":"market_seeds"}

static func source(region:Dictionary,box_id:String)->Dictionary:
	var found:Dictionary={}
	for box:Dictionary in region.get("containers",[]):
		if box.id!=box_id:continue
		if not found.is_empty():return {}
		found=box
	return found

static func validate(maps:Dictionary)->Array:
	var errors:=[]
	for area:String in Sources:
		if source(maps.get(area,{}),Sources[area]).is_empty():
			errors.append("night_source:"+area+":"+Sources[area])
	return errors

static func prepare(maps:Dictionary,previous:String)->String:
	var rng:=RandomNumberGenerator.new()
	rng.state=int(previous)
	for region:Dictionary in maps.values():
		region.enemies.append_array(region.night_enemies)
	for area:String in Sources:
		if not maps.has(area):continue
		var region:Dictionary=maps[area]
		if region.containers.is_empty() or rng.randf()>=.7:continue
		var box:=source(region,Sources[area])
		if not box.is_empty():box.loot.append({"definition_id":"catalyst","quantity":1})
	return str(rng.state)
