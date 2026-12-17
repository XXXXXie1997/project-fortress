extends SceneTree
const Dusk = preload("res://scripts/relay/dusk.gd")
const Bundle = preload("res://scripts/game/session/service_bundle.gd")
var sv := Bundle.create()

func _init():
	var s:Dictionary = Bundle.fresh(sv,514).state
	assert(not sv.inventory.spawn(s,"scrap","warehouse",120).is_empty())
	for cell in [[3,7],[5,7],[7,7],[9,7]]:
		assert(not sv.building.build(s,"turret",cell,Rect2i(0,0,24,18)).is_empty())
	var cycle:DayCycle = sv.cycle
	var t := cycle.threat
	for stage in [1,2,3]:
		for day in range(1,21):
			s.threat.stage = stage
			s.day = day
			for extra in [0.,7.,300.]:
				s.threat.events = {"distress":{"day":day,"strength":extra},"future":{"day":day+1,"strength":9}}
				var before := WorldState.encode(s)
				var d := Dusk.assess(s,cycle)
				assert(WorldState.encode(s)==before)
				var base:float = stage*minf(30,10+(day-1)*2)
				assert(d.enemy==minf(2*base,base*(1.5 if day%5==0 else 1.)+extra))
				assert(d.disturbance==(extra>0) and d.broadcast==d.disturbance and d.surge==(day%5==0))
				assert(Dusk.broadcast_notice(s).is_empty()==(extra==0.))
				assert(Dusk.signs(d).contains("广播")==d.broadcast)
				assert(Dusk.signs(d).contains("周期")==d.surge)
	s.threat.stage = 1
	s.day=3
	s.threat.events.clear()
	assert(t.schedule(s,"distress",true,false))
	var scheduled:=WorldState.encode(s)
	assert(Dusk.broadcast_notice(s).contains("第 5 夜"))
	assert(WorldState.encode(s)==scheduled)
	s.day=4
	assert(Dusk.broadcast_notice(s).contains("第 5 夜"))
	s.day=6
	assert(Dusk.broadcast_notice(s).is_empty())
	s.day=5
	assert(Dusk.broadcast_notice(s).begins_with("今晚"))
	assert(cycle.to_dusk(s))
	assert(Dusk.signs(Dusk.assess(s,cycle))=="周期 + 广播回声")
	for mode in ["manual","rest","explore"]:
		var copy:Dictionary = s.duplicate(true)
		var expected := cycle.defense.capture(copy,34,"night:5")
		var after:Dictionary = cycle.begin_night(copy,mode,true,"suburbs","south")
		assert(after.ok and copy.cycle.night.snapshot==expected)
		if mode=="explore":
			assert(t.schedule(copy,"night_extra",true,true))
			assert(sv.exploration.finish(copy,true,[1,1]).ok)
		assert(cycle.finish_night(copy,{"enemy_power":0},mode=="manual").held)
		assert(copy.cycle.last_report.signals.enemy==34)
		assert(Dusk.signs(copy.cycle.last_report.signals)=="周期 + 广播回声")
	print("FORECAST_PASS 180 combinations, 3 modes, snapshot equality")
	quit()
