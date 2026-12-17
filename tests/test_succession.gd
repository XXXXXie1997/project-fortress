extends SceneTree
const Session = preload("res://scripts/game/session/session_coordinator.gd")
const Road = preload("res://scripts/game/session/road_story.gd")
const Sample = preload("res://scripts/game/session/freight_sample.gd")
const Letters = preload("res://scripts/game/session/letters.gd")
const Book = preload("res://scripts/relay/station_book.gd")
const Legacy = preload("res://scripts/game/session/succession.gd")
var c := Session.new("user://succession_%s" % Time.get_ticks_usec())
var sv:Dictionary = c.services

func _init():
	for choice in ["latest","morning","new","plus"]:
		assert(recover(choice))
	for destination in ["warehouse","bag","death"]:
		assert(clock(destination))
	assert(mail())
	assert(c.shutdown().ok)
	print("SUCCESSION_PASS")
	quit()

func lose() -> bool:
	if c.state.phase=="morning": assert(c.to_dusk().ok)
	assert(c.begin_night("manual").ok)
	for b in c.state.base.buildings.values(): b.durability = 0
	assert(not c.finish_night({"enemy_power":0},true).held)
	assert(c.state.run_failed and c.shutdown().ok)
	return true

func recover(choice:String) -> bool:
	c.slot = "choice_"+choice
	assert(c.create_world(11).ok)
	var s:Dictionary = c.state
	assert(not Book.available(s))
	assert(sv.quests.accept(s,"main_1",true).ok)
	assert(c.depart("suburbs","south").ok)
	assert(Road.select(s,sv,"broadcast").ok)
	assert(sv.recruitment.accept(s,"field:suburbs:survivor_1",sv.inventory).ok)
	var survivor:Dictionary = s.base.residents[0]
	var dead := ResidentService.new(sv.inventory).recruit(s,"test-casualty")
	assert(dead.ok)
	s.base.residents[1].hp=0
	assert(not sv.inventory.spawn(s,"scrap","bag",3).is_empty())
	assert(sv.exploration.repair_travel(s,"relay",{"scrap":3}))
	assert(sv.exploration.exit_map(s,"armory_road"))
	assert(Sample.decision(s,sv.inventory,"rub").ok)
	assert(c.finish_exploration(false,[0,0],"escape").ok)
	var stock:Dictionary = sv.inventory.spawn(s,"scrap","warehouse",7)
	assert(not stock.is_empty())
	var backpack:String = s.player.equipment.backpack
	assert(lose())
	assert(s.threat.events.has(Road.STOP))
	if choice=="plus":
		var before := WorldState.encode(s)
		c.saver.fail_next = "write"
		assert(not c.failure_choice(choice).ok and WorldState.encode(c.state)==before)
		assert(c.saver.is_failure_locked(c.slot) and c.saver.pending.is_empty())
	assert(c.failure_choice(choice).ok)
	s = c.state
	assert(not s.run_failed and not s.cycle.failed)
	if choice=="latest":
		assert(s.phase=="night" and s.threat.events.has(Road.STOP))
		assert(Road.bus(s).outcome=="pending" and not s.world.has("archives"))
	elif choice=="plus":
		assert(s.phase=="morning" and s.run_number==2 and s.day==1)
		assert(s.quests.active.is_empty() and s.quests.ending.is_empty())
		assert(not s.world.has("story") and s.threat.events.is_empty())
		assert(s.world.handover.contains("旧电站传送器") and s.world.handover.contains("迷路的幸存者"))
		assert(not s.world.handover.contains("02 号") and Book.available(s))
		assert(Legacy.pages(s).size()==1 and Legacy.pages(s)[0][2]==Sample.INSCRIPTION)
		assert(s.items[backpack].container_id=="relics_1" and s.items[stock.id].quantity==7)
		assert(s.base.residents.size()==1 and s.base.residents[0].id==survivor.id)
		assert(not s.world.recruitment.candidates.has(Road.DRIVER))
		assert(c.restore(true).ok and c.state.world.handover==s.world.handover)
		assert(sv.inventory.equip(c.state,backpack,"backpack").ok)
		assert(lose() and c.failure_choice("plus").ok)
		s = c.state
		assert(s.run_number==3 and s.base.residents.size()==1 and s.base.residents[0].id==survivor.id)
		assert(s.items[backpack].container_id=="relics_2" and s.items[stock.id].quantity==7)
		assert(s.world.handover.contains("第 1 任遗物箱") and s.world.handover.contains("第 2 任遗物箱"))
		assert(sv.inventory.count(s,"scrap","warehouse")==7 and s.world.archives.size()==1)
		assert(s.threat.events.is_empty() and s.world.exploration.travel.size()==1)
		for building in s.base.buildings.values(): assert(building.durability==0)
	else:
		assert(s.day==1 and s.run_number==1 and s.phase=="morning")
		assert(not Book.available(s) and s.world.exploration.travel.is_empty() and s.threat.events.is_empty())
		for building in s.base.buildings.values(): assert(building.durability>0)
	assert(c.shutdown().ok)
	print(choice," run=",s.run_number," phase=",s.phase," events=",s.threat.events.size())
	return true

func clock(where:String) -> bool:
	c.slot = "sample_"+where
	assert(c.create_world(17).ok and c.depart("armory","entrance").ok)
	var s:Dictionary = c.state
	assert(Sample.decision(s,sv.inventory,"take").ok)
	var id:String = Sample.specimen(s).id
	assert(c.finish_exploration(where=="death",[78,120],"escape").ok)
	if where=="warehouse": assert(sv.inventory.move(s,id,"warehouse").ok)
	for run in [2,3]:
		assert(lose() and c.failure_choice("plus").ok)
		assert(c.shutdown().ok and c.restore().ok)
		s=c.state
		assert(s.run_number==run and not s.world.has("archives") and not s.world.has("story"))
		assert(s.world.clock_taken and s.world.exploration.death_bags.is_empty())
		assert(not s.world.handover.contains("留守") and not s.world.handover.contains("已修通"))
		if where=="death":
			assert(Sample.specimen(s).is_empty() and not s.items.has(id))
			assert(not s.world.handover.contains("报站钟"))
		else:
			assert(Sample.specimen(s).id==id and s.world.handover.count("报站钟")==1)
			assert(s.items[id].container_id==("warehouse" if where=="warehouse" else "relics_1"))
			if where=="warehouse": assert(not Sample.displayed(s) and Sample.location(s).contains("修复"))
	assert(c.depart("armory","entrance").ok and not Sample.decision(s,sv.inventory,"take").ok)
	assert(Sample.decision(s,sv.inventory,"rub").ok)
	var place:String={"bag":"第 1 任遗物箱","death":"已经遗失","warehouse":"还在仓库"}[where]
	assert(Sample.note(s).contains(place) and Sample.note(s).contains(Sample.INSCRIPTION))
	assert(c.shutdown().ok)
	print("clock ",where," after two successors, copies=",s.world.handover.count("报站钟"))
	return true

func mail() -> bool:
	c.slot="mail"
	assert(c.create_world(19).ok)
	var s:Dictionary = c.state
	assert(c.depart("suburbs","south").ok and Road.select(s,sv,"broadcast").ok)
	s.base.resident_capacity=0
	assert(c.finish_exploration(false,[0,0],"escape").ok)
	assert(c.begin_night("manual").ok and c.finish_night({"enemy_power":0},true).held)
	assert(Road.bus(s).outcome=="letter")
	s.quests.ending="contact_restored"
	Letters.receive(s)
	assert(Letters.send(s,"bus",Letters.UNKNOWN).ok)
	assert(lose() and c.failure_choice("plus").ok)
	s=c.state
	assert(Letters.inbox(s).is_empty() and not Letters.send(s,"bus",Letters.UNKNOWN).ok)
	assert(Legacy.pages(s).size()==4 and not str(Legacy.pages(s)).contains(Letters.UNKNOWN))
	assert(not str(Legacy.pages(s)).contains("拓印") and str(Legacy.pages(s)).contains("平安到站"))
	assert(lose() and c.failure_choice("plus").ok and Legacy.pages(c.state).size()==4)
	var empty:Dictionary = c.state.duplicate(true)
	empty.items.clear()
	assert(Legacy.handover(empty).is_empty())
	print("archived only the three inquiries and driver's letter")
	return true
