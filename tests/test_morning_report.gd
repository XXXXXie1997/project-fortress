extends SceneTree
const Session = preload("res://scripts/game/session/session_coordinator.gd")
const Report = preload("res://scripts/base/morning_report.gd")
var c := Session.new("user://reports_%d"%Time.get_ticks_usec())

func _init():
	for mode in ["manual","rest","explore","converted"]:
		assert(night(mode))
	print("MORNING_REPORT_PASS")
	quit()

func night(mode:String) -> bool:
	c.slot = mode
	assert(c.create_world(312).ok)
	var s:Dictionary = c.state
	assert(Report.current(s).is_empty())
	var sv:Dictionary = c.services
	assert(not sv.inventory.spawn(s,"scrap","warehouse",90).is_empty())
	for cell in [[3,7],[5,7],[7,7],[9,7]]:
		assert(not sv.building.build(s,"turret",cell,Rect2i(0,0,24,18)).is_empty())
	assert(ResidentService.new(sv.inventory).recruit(s,"fixture").ok)
	assert(c.to_dusk().ok)
	var action := "manual" if mode=="converted" else mode
	assert(c.begin_night(action,true,"suburbs","south").ok)
	var starting:Dictionary = s.cycle.night.snapshot.base
	var outcome:Dictionary
	match mode:
		"manual":
			s.base.energy_store.energy -= 8
			s.base.shield.energy -= 4
			outcome = c.finish_night({"enemy_power":0},true)
		"converted":
			s.base.energy_store.energy -= 9
			s.base.residents[0].hp = 0
			s.player.vitals.hp = 0
			outcome = c.finish_night({"enemy_power":3},false)
		"rest": outcome = c.finish_night()
		"explore":
			assert(sv.recruitment.accept(s,"field:suburbs:survivor_1",sv.inventory).ok)
			outcome = c.finish_exploration(true,[11,11])
	assert(outcome.ok and outcome.held)
	var report := Report.current(s)
	assert(report.day==1 and report.mode==action and report.guards.size()==1)
	assert(not report.has("kills") and not report.has("paths"))
	assert(report.shield.before==starting.shield.energy and report.shield.after==s.base.shield.energy)
	assert(report.before==starting.energy_store.energy and report.automatic==outcome.report.energy_spent)
	assert(report.before-report.after==report.automatic+{"converted":9,"manual":8}.get(mode,0))
	assert(report.after<=s.base.energy_store.energy)
	assert(report.converted==(mode=="converted"))
	assert(report.fallen==int(mode=="converted"))
	if mode=="manual":
		assert(report.damage.is_empty())
	else:
		assert(not report.damage.is_empty())
		for hit in report.damage:
			assert(hit.before==starting.buildings[hit.id].durability and hit.after==s.base.buildings[hit.id].durability)
		var moved:Dictionary = s.duplicate(true)
		var first:Dictionary = report.damage[0]
		moved.base.buildings[first.id].cell=[8,10]
		assert(Report.locate(moved,first).cell==[8,10])
		moved.base.buildings.erase(first.id)
		assert(Report.locate(moved,first).is_empty())
	var before := WorldState.encode(s)
	assert(not c.finish_night().ok and before==WorldState.encode(s))
	assert(c.shutdown().ok and c.restore().ok and c.restore().ok)
	assert(Report.current(c.state).id==report.id)
	assert(c.to_dusk().ok and c.begin_night("manual").ok)
	assert(c.shutdown().ok and c.restore(true).ok)
	assert(c.state.phase=="morning" and Report.current(c.state).id==report.id)
	print(mode," net=",report.before-report.after," lost=",report.fallen," damage=",report.damage.size())
	return true
