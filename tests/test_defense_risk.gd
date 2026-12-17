extends SceneTree
## 同一组新档首夜后分支。测试物资只用于对照设施和维修，不代表新档能免费建造。
const Bundle=preload("res://scripts/game/session/service_bundle.gd")
const Dusk=preload("res://scripts/relay/dusk.gd")
const Cases=["none","shield","recruit","both","warehouse","generator","both_core","turret","armed","two_turrets"]
var sv:=Bundle.create()
var cycle:DayCycle=sv.cycle
var counts:={}

func branch(source:Dictionary,kind:String):
	var s:=source.duplicate(true)
	if kind in ["recruit","both","armed"]:
		assert(ResidentService.new(sv.inventory).recruit(s,"test-visitor").ok)
	if kind in ["shield","both"]:
		EnergyService.transfer(s.base.energy_store,s.base.shield,s.base.shield.capacity)
		assert(s.base.shield.energy==s.base.shield.capacity)
	if kind in ["warehouse","generator","both_core","turret","armed","two_turrets"]:
		assert(not sv.inventory.spawn(s,"scrap","warehouse",20).is_empty())
		if kind in ["warehouse","generator","both_core"]:
			for b in s.base.buildings.values():
				if b.type==kind or (kind=="both_core" and b.type in ["warehouse","generator"]):
					assert(sv.building.repair(s,b.id))
		else:
			assert(not sv.building.build(s,"turret",[13,7],Rect2i(0,0,24,18)).is_empty())
			if kind=="two_turrets":
				assert(not sv.building.build(s,"turret",[15,7],Rect2i(0,0,24,18)).is_empty())
	var rng=s.rng_state
	var plan:=Dusk.assess(s,cycle)
	assert(s.rng_state==rng)
	var table:Dictionary=counts.get_or_add(kind,{"lost":0,"collapse":0,"red":0,"weak":0,"critical":0,"advantage":0})
	table[plan.rating]+=1
	if plan.warning:table.red+=1
	assert(cycle.begin_night(s,"rest",true).ok)
	var result:=cycle.finish_night(s)
	assert(result.ok)
	if not result.held:table.lost+=1
	if plan.collapse:
		table.collapse+=1
		assert(not result.held)
	assert(plan.collapse==(kind in ["none","shield","recruit","both","warehouse","generator","turret"]))

func boundaries():
	var s:Dictionary=Bundle.fresh(sv,42).state
	var snap:=cycle.defense.capture(s,20,"edge")
	var score:=cycle.defense.evaluate(snap)
	var check:=cycle.defense
	assert(not check.automatic_collapse(snap,score))
	for b in snap.base.buildings.values():
		if b.type in ["warehouse","generator"]:b.durability=b.maximum*0.5
	assert(check.automatic_collapse(snap,score) and not check.lost(snap))
	score.power=17.
	assert(not check.automatic_collapse(snap,score))
	score.power=16.99
	assert(check.automatic_collapse(snap,score))
	for b in snap.base.buildings.values():
		if b.type=="warehouse":b.durability+=0.001
	assert(not check.automatic_collapse(snap,score))

func _init():
	boundaries()
	var n:=256
	for seed_id in range(1,n+1):
		var s:Dictionary=Bundle.fresh(sv,seed_id).state
		assert(sv.quests.accept(s,"main_1",true).ok)
		sv.quests.record(s,"reach","map_1_relay","visit")
		assert(sv.quests.deliver(s,"main_1",true).ok)
		assert(cycle.to_dusk(s) and cycle.begin_night(s,"rest",true).ok)
		assert(cycle.finish_night(s).held and s.day==2 and s.threat.stage==2)
		assert(cycle.to_dusk(s))
		for kind in Cases:branch(s,kind)
	for kind in Cases:print(kind," ",counts[kind])
	print("RISK_PASS seeds=",n)
	quit()
