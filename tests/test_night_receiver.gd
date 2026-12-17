extends SceneTree
const Session = preload("res://scripts/game/session/session_coordinator.gd")
const Bundle = preload("res://scripts/game/session/service_bundle.gd")
const Receiver = preload("res://scripts/base/night_receiver.gd")
const Records = preload("res://scripts/game/session/field_records.gd")
const Dusk = preload("res://scripts/relay/dusk.gd")
const Road = preload("res://scripts/game/session/road_story.gd")
var c := Session.new("user://receiver_%s"%Time.get_ticks_usec())
var sv:Dictionary = c.services

func _init():
	for mode in ["manual","rest","explore"]:
		assert(boundaries(mode))
	for kind in ["towers","power","residents","low"]:
		assert(compare(kind))
	print("RECEIVER_PASS")
	quit()

func towers(s:Dictionary) -> bool:
	assert(not sv.inventory.spawn(s,"scrap","warehouse",120).is_empty())
	for cell in [[3,7],[5,7],[7,7],[9,7]]:
		assert(not sv.building.build(s,"turret",cell,Rect2i(0,0,24,18)).is_empty())
	return true

func boundaries(mode:String) -> bool:
	c.slot = mode
	assert(c.create_world(514).ok)
	var s:Dictionary = c.state
	assert(towers(s))
	assert(c.depart("suburbs","south").ok)
	var meter:Dictionary = sv.exploration.maps.suburbs.objectives[1]
	assert(not Records.examine(s,sv.quests,meter).is_empty())
	assert(c.finish_exploration(false,[0,0],"escape").ok)
	s.base.energy_store.energy = 16
	var original := WorldState.encode(s)
	var bid := Receiver.offer(s)
	assert(bid.enabled and bid.code=="survey_meter")
	var preview := Dusk.assess(s,sv.cycle,bid.fee)
	assert(preview.cost==4 and preview.remaining==0)
	assert(preview.store==4 and preview.power==8 and preview.rating=="critical")
	assert(Dusk.assess(s,sv.cycle).rating=="advantage" and original==WorldState.encode(s))
	var forged := bid.duplicate()
	forged.fee = 0
	assert(not c.begin_night(mode,true,"suburbs","south",forged).ok)
	assert(not c.begin_night(mode,false,"suburbs","south",bid).ok)
	assert(not c.begin_night("explore",true,"city","west",bid).ok)
	assert(WorldState.encode(s)==original)
	var bad := s.duplicate(true)
	bad.base.energy_store.energy = 11
	assert(not Receiver.offer(bad).enabled and not sv.cycle.begin_night(bad,mode,true,"suburbs","south",bid).ok)
	assert(bad.base.energy_store.energy==11)
	bad.world.erase("story")
	assert(Receiver.offer(bad).is_empty())
	assert(c.saver.flush().ok)
	c.saver.fail_next="write"
	assert(not c.begin_night(mode,true,"suburbs","south",bid).ok)
	assert(c.saver.pending.is_empty() and original==WorldState.encode(s))
	assert(c.begin_night(mode,true,"suburbs","south",bid).ok)
	assert(s.cycle.night.snapshot.base.energy_store.energy==preview.store)
	assert(not c.begin_night(mode,true,"suburbs","south",bid).ok)
	assert(c.shutdown().ok and c.restore().ok)
	s = c.state
	assert(not s.world.story.has("bulletins"))
	var result:Dictionary
	if mode=="explore": result = c.finish_exploration(true,[120,150])
	else: result = c.finish_night({"enemy_power":0},mode=="manual")
	assert(result.ok and result.held)
	assert(s.world.story.bulletins.size()==1 and s.cycle.last_report.bulletin.code==bid.code)
	var rows := preload("res://scripts/relay/morning_view.gd").energy_rows(s.cycle.last_report)
	assert(rows[0][1]==16 and rows[1][1]==-bid.fee and rows[2][1]==-result.report.energy_spent)
	assert(rows[-1][1]==s.base.energy_store.energy and rows[-2][1]==rows[-1][1]-s.cycle.last_report.after)
	assert(c.shutdown().ok and c.restore().ok and c.to_dusk().ok)
	assert(Receiver.offer(c.state).is_empty() and c.state.world.story.bulletins.size()==1)
	assert(c.shutdown().ok)
	return true

func compare(kind:String) -> bool:
	var initial:Dictionary = Bundle.fresh(sv,42).state
	assert(towers(initial))
	if kind=="power":
		assert(not sv.building.build(initial,"generator",[11,7],Rect2i(0,0,24,18)).is_empty())
	if kind=="residents":
		for i in 3: assert(ResidentService.new(sv.inventory).recruit(initial,"group_%d"%i).ok)
	if kind=="low": initial.base.energy_store.energy=0
	# Provide all nine prior facts for sustained test coverage. The source gate
	# is exercised independently above with a real single investigation.
	var story := Road.record(initial)
	story.surveys={}
	for code in Receiver.settings.messages:
		if code=="main_1": initial.quests.completed.main_1=true
		elif code.begins_with("survey_"): story.surveys[code]={"title":"旧记录","body":"存根"}
		else: story[code]={"day":1}
	var without := initial.duplicate(true)
	var paid := initial.duplicate(true)
	var cost := 0
	for day in range(1,16):
		for s in [without,paid]:
			assert(sv.cycle.to_dusk(s))
			if kind=="low": s.base.energy_store.energy=minf(s.base.energy_store.energy,12.5+sv.cycle.threat.strength(s)*.6)
			var order := Receiver.offer(s) if is_same(s,paid) else {}
			var before:float = s.base.energy_store.energy
			var fee:int = order.get("fee",0)
			var plan:=Dusk.assess(s,sv.cycle,fee)
			assert(sv.cycle.begin_night(s,"rest",true,"","",order).ok)
			assert(before-fee==s.cycle.night.snapshot.base.energy_store.energy)
			assert(sv.cycle.finish_night(s).held)
			assert(s.cycle.last_report.automatic==plan.cost and s.cycle.last_report.after==plan.remaining)
			cost+=fee
		assert(paid.rng_state==without.rng_state and paid.items==without.items)
		assert(paid.base.energy_store.energy<=without.base.energy_store.energy)
		assert(paid.base.buildings==without.base.buildings)
	assert(cost==9*Receiver.settings.cost and paid.world.story.bulletins.size()==9)
	print(kind," days=",paid.day-1," paid=",cost," end energy ",paid.base.energy_store.energy," skip ",without.base.energy_store.energy)
	return true
