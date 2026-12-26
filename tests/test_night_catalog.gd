extends SceneTree
const Night=preload("res://scripts/world/maps/night_catalog.gd")
const Session=preload("res://scripts/game/session/session_coordinator.gd")
const Catalog=preload("res://scripts/content/catalog.gd")
const Expected:={"suburbs":"farm_shed","armory":"loading_crate","city":"market_seeds"}

func _init():
	assert(permutations())
	assert(malformed())
	assert(session_restore())
	print("NIGHT_CATALOG_PASS")
	quit()

func permutations()->bool:
	var day:Dictionary=Session.Bundle.projected_maps()
	assert(Night.validate(day).is_empty())
	# Freeze the last box in each pre-expansion list. New cabinets remain in
	# the test maps and must never receive that box's night bonus.
	var original:={}
	for key:String in Expected:
		var prior:Array=day[key].containers.filter(func(box):
			return box.id not in ["calibration_case","garage_case","clinic_locker"])
		assert(prior.back().id==Expected[key])
		original[key]=day[key].containers.find(prior.back())
	var changed:Dictionary={}
	for key in ["city","armory","suburbs"]:
		changed[key]=day[key].duplicate(true)
		changed[key].containers.reverse()
		changed[key].containers.append({"id":"future_fixture","loot":[]})
	var counts:={"suburbs":0,"armory":0,"city":0}
	for n in range(1,1025):
		var rng:=RandomNumberGenerator.new()
		rng.seed=n
		var start:=str(rng.state)
		var old:=day.duplicate(true)
		for key:String in Expected:
			var region:Dictionary=old[key]
			region.enemies.append_array(region.night_enemies)
			if rng.randf()<.7:
				counts[key]+=1
				region.containers[original[key]].loot.append({"definition_id":"catalyst","quantity":1})
		var normal:=day.duplicate(true)
		assert(Night.prepare(normal,start)==str(rng.state) and normal==old)
		var alternate:=changed.duplicate(true)
		assert(Night.prepare(alternate,start)==str(rng.state))
		for key:String in Expected:
			var actual:Dictionary=alternate[key]
			assert(actual.containers.pop_back().loot.is_empty())
			actual.containers.reverse()
			assert(actual==old[key])
	assert(day==Session.Bundle.projected_maps())
	print("NIGHT_PARITY_1024 ",counts)
	return true

func malformed()->bool:
	var day:Dictionary=Session.Bundle.projected_maps()
	var rng:=RandomNumberGenerator.new()
	rng.seed=1
	var baseline:=day.duplicate(true)
	var after:=Night.prepare(baseline,str(rng.state))
	assert(baseline.suburbs.containers!=day.suburbs.containers)
	for duplicate in [false,true]:
		var changed:=day.duplicate(true)
		var boxes:Array=changed.suburbs.containers
		if duplicate:boxes.append(boxes.back().duplicate(true))
		else:boxes.pop_back()
		var before:=boxes.duplicate(true)
		assert(Night.validate(changed)==["night_source:suburbs:farm_shed"])
		assert(Night.prepare(changed,str(rng.state))==after)
		assert(boxes==before and changed.armory==baseline.armory and changed.city==baseline.city)
	print("MISSING_DUPLICATE_NO_REDIRECT_PASS")
	return true

func session_restore()->bool:
	var path:="user://night_catalog_%s"%Time.get_ticks_usec()
	var file:="data/maps/content/suburbs.json"
	var shuffled:=Catalog.read(file)
	shuffled.containers.reverse()
	Catalog._cache[file]=shuffled
	var c:=Session.new(path)
	assert(c.create_world(131).ok and c.to_dusk().ok)
	var rng:=RandomNumberGenerator.new()
	rng.seed=1
	c.state.rng_state=str(rng.state)
	var before:=WorldState.encode(c.state)
	var source:Dictionary=c.services.exploration.maps.duplicate(true)
	assert(not c.begin_night("explore",true,"city","missing").ok)
	assert(WorldState.encode(c.state)==before and c.services.exploration.maps==source)
	assert(c.begin_night("explore",true,"suburbs","south").ok)
	var box:Dictionary=c.services.exploration.box(c.state,"farm_shed")
	assert(c.services.inventory.count(c.state,"catalyst",box.container_id)==1)
	var saved_rng:String=c.state.rng_state
	# Match the on-disk representation. Godot decodes all JSON numbers as floats.
	var entries:Dictionary=JSON.parse_string(WorldState.encode(c.state.expedition.catalog))
	assert(c.shutdown().ok)
	Catalog._cache.erase(file)
	var resumed:=Session.new(path)
	assert(resumed.restore().ok and resumed.state.rng_state==saved_rng)
	assert(resumed.services.exploration.maps==entries)
	resumed.services.exploration.ensure_map(resumed.state,"suburbs")
	assert(resumed.services.inventory.count(resumed.state,"catalyst",box.container_id)==1)
	assert(resumed.shutdown().ok)
	print("REVERSED_SESSION_CANCEL_LOAD_PASS")
	return true
