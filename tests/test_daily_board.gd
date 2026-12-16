extends SceneTree
## Fast service tests. No rendered scene or user save required.
const Bundle = preload("res://scripts/game/session/service_bundle.gd")
const Quote = preload("res://scripts/relay/quest_quote.gd")
const View = preload("res://scripts/ui/progression/quest_presentation.gd")
const Journal = preload("res://scripts/relay/journal.gd")
const Board = preload("res://scripts/progression/daily_board.gd")
var services := Bundle.create()
var q:QuestService = services.quests
var inv:InventoryService = services.inventory
var rng := RandomNumberGenerator.new()

func _init():
	var s:Dictionary = Bundle.fresh(services,67).state
	var initial := []
	for id in q.config.definitions:
		var d:Dictionary = q.config.definitions[id]
		if d.kind == "daily" and q.board.available(s,d): initial.append(id)
	assert(initial.size()==10)
	assert(combos(initial))
	assert(rotation())
	assert(limits(s.duplicate(true)))
	assert(deliveries(s.duplicate(true)))
	assert(locations(s.duplicate(true)))
	print("DAILY_BOARD_PASS")
	quit()

func fixture(s:Dictionary, key:String) -> String:
	var id := "daily:%d:%d" % [s.day,s.quests.next_id]
	s.quests.refresh_day = s.day
	s.quests.offers[id] = key
	assert(q.accept(s,id,true).ok)
	return id

func combos(keys:Array) -> bool:
	var cases := 0
	for mask in 1024:
		var held := []
		for bit in keys.size():
			if mask & (1<<bit): held.append(keys[bit])
		if held.size() > 5: continue
		var s := WorldState.fresh()
		s.quests = q.fresh()
		for id in held: fixture(s,id)
		assert(q.accept(s,"main_1",true).ok)
		s.day = 2
		rng.seed = mask
		q.refresh(s,rng)
		assert(s.quests.offers.size()==5)
		var seen := {}
		for id in s.quests.offers.values():
			assert(id in keys and id not in seen and id not in held)
			seen[id] = true
		if held.size()==5:
			assert(q.accept(s,"daily:2:0",true).reason=="limit")
			q.abandon(s,"daily:1:1")
			assert(q.accept(s,"daily:2:0",true).ok)
		cases += 1
	assert(cases==638)
	print("initial board with 0..5 held + main: ",cases)
	return true

func rotation() -> bool:
	var all_seen := {}
	for n in range(1,1025):
		var s := WorldState.fresh()
		rng.seed = n
		q.refresh(s,rng)
		var yesterday:Array = s.quests.posted
		assert(yesterday.size()==5)
		for target in yesterday: all_seen[target] = true
		var first:String = s.quests.offers["daily:1:0"]
		assert(q.accept(s,"daily:1:0",true).ok)
		var encoded := WorldState.encode(s)
		var old_rng := rng.state
		var reloaded := WorldState.decode(encoded)
		assert(reloaded.quests.offers==s.quests.offers and reloaded.quests.posted==s.quests.posted)
		assert(int(reloaded.quests.active["daily:1:0"].deadline)==3)
		s = reloaded
		encoded = WorldState.encode(s)
		q.refresh(s,rng)
		assert(WorldState.encode(s)==encoded and rng.state==old_rng)
		s.day = 2
		q.refresh(s,rng)
		assert(first not in s.quests.offers.values())
		assert(s.quests.posted.size()==5)
		for target in yesterday: assert(target not in s.quests.posted)
	assert(all_seen.size()==10)
	print("seeds 1..1024: no repeat, no carry overlap or reload reroll")
	return true

func limits(s:Dictionary) -> bool:
	s.quests = q.fresh()
	var active := fixture(s,"daily_kill")
	for n in 2: assert(q.record(s,"kill","infected","old%d"%n))
	s.day = 2
	q.refresh(s,rng)
	s.quests.offers.repeat = "daily_kill"
	assert(q.accept(s,"repeat",true).reason=="duplicate_target")
	s = WorldState.decode(WorldState.encode(s))
	assert(q.record(s,"kill","infected","last"))
	assert(s.quests.active[active].progress==3)
	assert(not q.record(s,"kill","infected","last"))
	var alias:Dictionary = q.config.definitions.daily_kill.duplicate(true)
	alias.count = 1
	q.config.definitions.copy = alias
	s.quests.offers.forged = "copy"
	assert(q.accept(s,"forged",true).reason=="duplicate_target")
	s.quests.offers.forged = "daily_clinic"
	assert(q.accept(s,"forged",true).reason=="unavailable")
	assert(q.deliver(s,active,true).ok and s.player.growth.xp==50)
	assert(not q.deliver(s,active,true).ok)
	var rest:Dictionary = s.quests.offers.duplicate()
	q.refresh(s,rng)
	assert(s.quests.offers==rest)
	assert(q.board.restriction(s,q.config.definitions.daily_kill,q.config.definitions).is_empty())
	assert(q.accept(s,"repeat",true).ok)
	q.abandon(s,"repeat")
	assert(q.board.restriction(s,q.config.definitions.daily_kill,q.config.definitions).is_empty())
	s.quests = q.fresh()
	var expiring := fixture(s,"daily_meter")
	assert(q.record(s,"reach","survey_meter","meter"))
	s.day += 2
	assert(not q.deliver(s,expiring,true).ok)
	q.refresh(s,rng)
	assert(s.quests.active.is_empty())
	var small := QuestService.new(inv)
	small.config.definitions.clear()
	for id in ["daily_kill","copy","daily_scrap","daily_camp","daily_water","daily_clinic"]:
		small.config.definitions[id] = q.config.definitions[id]
	q.config.definitions.erase("copy")
	s.day += 1
	small.refresh(s,rng)
	assert(s.quests.offers.size()==4)
	small.config.definitions.clear()
	s.day += 1
	small.refresh(s,rng)
	assert(s.quests.offers.is_empty())
	print("duplicate/alias/ready/expiry/full/short/empty: pass")
	return true

func deliveries(s:Dictionary) -> bool:
	s.quests = q.fresh()
	var id := fixture(s,"daily_medicine")
	var quote := Quote.new(s,inv)
	assert(quote.describe(id,true,true).reason.contains("背包转入仓库"))
	var before := WorldState.encode(s)
	assert(not q.deliver(s,id,true).ok and before==WorldState.encode(s))
	assert(not inv.spawn(s,"medical_needle","warehouse",2).is_empty())
	assert(quote.describe(id,true,true).ready)
	s.base.energy_store.energy = s.base.energy_store.capacity
	before = WorldState.encode(s)
	assert(not q.deliver(s,id,true).ok and before==WorldState.encode(s))
	s.base.energy_store.energy = 200
	assert(q.deliver(s,id,true).ok)
	assert(inv.count(s,"medical_needle","warehouse")==0)
	assert(inv.count(s,"medical_needle","bag")==5)
	assert(not q.deliver(s,id,true).ok)
	print("inventory and rewards: pass")
	return true

func locations(s:Dictionary) -> bool:
	var defs:Dictionary = q.config.definitions
	s.quests = q.fresh()
	assert(q.accept(s,"main_1",true).ok)
	assert(q.record(s,"reach","map_1_relay","suburbs_contact"))
	assert(q.deliver(s,"main_1",true).ok)
	assert(services.cycle.to_dusk(s))
	assert(services.cycle.begin_night(s,"manual",true).ok)
	assert(services.cycle.finish_night(s,{"enemy_power":0},true).held)
	assert("city" in s.world.exploration.unlocked)
	var points := 0
	for key in defs:
		var d:Dictionary = defs[key]
		if d.kind != "daily": continue
		assert(q.board.available(s,d))
		assert(View.title(key)==d.title and not d.goal.is_empty())
		s.quests = q.fresh()
		var id := fixture(s,key)
		var task:Dictionary = Quote.new(s,inv).describe(id,true,true)
		assert(task.active and task.goal==d.goal and task.target==d.target)
		if d.objective != "reach": continue
		assert(q.accept(s,"main_1",true).ok)
		var area:Dictionary = services.exploration.maps[d.region]
		var found := false
		for obj in area.objectives:
			if obj.quest_target != d.target: continue
			assert(not found and obj.label==d.title)
			found = true
			var pos := Vector2(obj.position[0],obj.position[1])
			for container in area.containers:
				assert(pos.distance_to(Vector2(container.position[0],container.position[1]))>70)
			for p in area.points.values():
				assert(pos.distance_to(Vector2(p.position[0],p.position[1]))>100)
			var old := WorldState.encode(s)
			var records:Dictionary = s.world.exploration.duplicate(true)
			assert(q.record(s,"reach",obj.quest_target,obj.id))
			assert(not q.record(s,"reach",obj.quest_target,obj.id))
			assert(s.quests.active.main_1.progress==0 and s.world.exploration==records)
			assert(WorldState.encode(s)!=old and s.quests.active[id].progress==1)
			assert(q.deliver(s,id,true).ok)
			points += 1
		assert(found)
	assert(points==6)
	print("city unlocked, goals 12, survey points ",points)
	return true
