extends SceneTree
const Session = preload("res://scripts/game/session/session_coordinator.gd")
const Road = preload("res://scripts/game/session/road_story.gd")
const Props = preload("res://scripts/relay/story_props.gd")
var c
var sv:Dictionary

func choose(action:String) -> Dictionary:
	return c.commit_story(func(t): return Road.select(t,sv,action))

func dawn() -> bool:
	return c.to_dusk().ok and c.begin_night("manual").ok and c.finish_night({"enemy_power":0},true).get("held",false)

func fresh(slot:String) -> bool:
	c.slot = slot
	if not c.create_world(43).ok: return false
	if not sv.inventory.spawn(c.state,"scrap","warehouse",100): return false
	for cell in [[3,7],[5,7],[7,7],[9,7]]:
		assert(not sv.building.build(c.state,"turret",cell,Rect2i(0,0,24,18)).is_empty())
	return true

func _init():
	c = Session.new("user://road_%s"%Time.get_ticks_usec())
	sv = c.services
	assert(broadcast())
	assert(depot())
	assert(capacity())
	assert(night())
	assert(c.shutdown().ok)
	print("ROAD_STORY_PASS")
	quit()

func broadcast() -> bool:
	assert(fresh("broadcast"))
	assert(dawn() and dawn() and c.state.day==3)
	assert(c.depart("suburbs","south").ok)
	var s:Dictionary = c.state
	var before := WorldState.encode(s)
	assert(not Road.locked(s) and Road.bus(s).is_empty())
	assert(Props.signal_level(s,.1)>1 and Props.signal_level(s,.3)<1 and Props.signal_level(s,.5)>1)
	var prop := Node3D.new()
	var sign := Props.stop(prop)
	Props.update_stop(sign,s,.1,.016)
	var front:Vector3 = sign.pivot.transform.basis.z
	assert(not choose("leave").ok)
	assert(WorldState.encode(s)==before)
	assert(c.saver.flush().ok)
	c.saver.fail_next = "before_replace"
	assert(choose("broadcast").get("reason")=="save")
	assert(WorldState.encode(s)==before and c.saver.pending.is_empty())
	assert(c.restore().ok and Road.bus(c.state).is_empty())
	s = c.state
	assert(choose("broadcast").ok)
	assert(s.threat.events.distress.day==5 and s.threat.events.distress.strength==7)
	for n in 60: Props.update_stop(sign,s,n/60.,1./60.)
	assert(front.dot(sign.pivot.transform.basis.z)<-.99 and is_equal_approx(sign.lamp.emission_energy_multiplier,1.7))
	var loaded := Props.stop(prop)
	Props.update_stop(loaded,s,0.,0.)
	assert(front.dot(loaded.pivot.transform.basis.z)<-.99)
	prop.free()
	assert(Road.bus(s).outcome=="pending" and not s.world.recruitment.candidates.has(Road.DRIVER))
	before = WorldState.encode(s)
	assert(not choose("broadcast").ok and not choose("road").ok)
	assert(before==WorldState.encode(s))
	assert(c.restore().ok and Road.bus(c.state).outcome=="pending")
	assert(c.finish_exploration(true,[220,360]).ok)
	assert(c.begin_night("rest",true).ok and c.finish_night().held)
	s = c.state
	assert(s.day==4 and Road.bus(s).outcome=="arrived" and not Road.update_arrival(s).is_empty())
	assert(s.world.recruitment.candidates[Road.DRIVER].map_id=="base")
	assert(not Road.has_driver(s))
	sv.recruitment.create_candidate(s,"test-other","base",[1090,470],"来访者")
	assert(s.world.recruitment.candidates[Road.DRIVER].logical_position!=[1090,470])
	assert(sv.recruitment.accept(s,Road.DRIVER,sv.inventory).ok)
	assert(not sv.recruitment.accept(s,Road.DRIVER,sv.inventory).ok)
	assert(not s.world.recruitment.candidates["test-other"].accepted)
	assert(dawn() and s.day==5)
	assert(sv.cycle.threat.strength(s)==34)
	assert(ResidentService.new(sv.inventory).dismiss(s,s.base.residents[0].id))
	assert(c.depart("suburbs","south").ok and not choose("road").ok)
	assert(c.shutdown().ok and c.restore().ok)
	assert(Road.has_driver(c.state) and c.state.base.residents.is_empty())
	print("D3 broadcast, D4 visitor, D5 power=34, rollback and reload: pass")
	return true

func depot() -> bool:
	assert(fresh("depot"))
	assert(not choose("road").ok)
	assert(c.depart("suburbs","south").ok)
	var s:Dictionary = c.state
	var spawns:Dictionary = s.world.exploration.spawns.duplicate(true)
	assert(choose("road").ok and s.threat.events.is_empty())
	assert(not choose("broadcast").ok and not choose("road").ok)
	assert(not sv.recruitment.accept(s,Road.DRIVER,sv.inventory).ok)
	assert(c.shutdown().ok and c.restore().ok)
	s = c.state
	assert(sv.exploration.exit_map(s,"armory_road"))
	assert(s.world.exploration.spawns==spawns)
	assert(sv.recruitment.accept(s,Road.DRIVER,sv.inventory).ok)
	assert(c.finish_exploration(true,[300,500]).ok)
	assert(c.shutdown().ok and c.restore().ok)
	assert(c.state.base.residents.size()==1 and c.state.base.residents[0].source_id==Road.DRIVER)
	assert(c.state.threat.events.is_empty())
	print("depot, manual recruitment, failure retention: pass")
	return true

func capacity() -> bool:
	assert(fresh("full") and c.depart("suburbs","south").ok)
	var s:Dictionary = c.state
	s.base.resident_capacity = 0
	assert(choose("broadcast").reason=="full" and not Road.locked(s))
	s.base.resident_capacity = 1
	assert(choose("broadcast").ok)
	assert(ResidentService.new(sv.inventory).recruit(s,"other").ok)
	assert(c.finish_exploration(true,[390,610]).ok)
	assert(c.begin_night("manual").ok and c.finish_night({"enemy_power":0},true).held)
	assert(Road.bus(s).outcome=="letter" and not Road.update_arrival(s).is_empty())
	assert(ResidentService.new(sv.inventory).dismiss(s,s.base.residents[0].id))
	assert(dawn())
	assert(s.threat.events.has("distress") and not s.world.recruitment.candidates.has(Road.DRIVER))
	print("no reservation, letter and no wait list: pass")
	return true

func night() -> bool:
	assert(fresh("night") and c.to_dusk().ok)
	assert(c.begin_night("explore",true,"suburbs","south").ok)
	var s:Dictionary = c.state
	var before := JSON.stringify(s.cycle.night)
	assert(choose("broadcast").ok)
	assert(s.threat.events.distress.day==3 and before==JSON.stringify(s.cycle.night))
	var fail:Dictionary = s.duplicate(true)
	fail.run_failed = true
	var next:Dictionary = sv.restart.plus(fail)
	assert(next.ok and Road.bus(next.state).is_empty() and next.state.threat.events.is_empty())
	assert(c.finish_exploration(true,[358,920]).held)
	assert(s.day==2 and Road.bus(s).outcome=="arrived")
	assert(c.shutdown().ok and c.restore().ok)
	var stable := WorldState.encode(c.state)
	sv.recruitment.refresh(c.state)
	assert(stable==WorldState.encode(c.state))
	print("night snapshot, next run and reload: pass")
	return true
