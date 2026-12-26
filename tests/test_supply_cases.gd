extends SceneTree
const Bundle=preload("res://scripts/game/session/service_bundle.gd")
const Catalog=preload("res://scripts/content/catalog.gd")
const Cases=preload("res://scripts/world/exploration/supply_cases.gd")
const Station="building_4"
var service:=Bundle.create()
var inv:InventoryService=service.inventory
var trip:ExplorationService=service.exploration
var shop:WorkstationService=service.workstation
var baseline:Dictionary

func _initialize():
	call_deferred("run")

func contents(s:Dictionary,box:String)->Array:
	return inv.items_in(s,trip.box(s,box).container_id)

func extract(s:Dictionary,box:String,code:String):
	var items:=contents(s,box)
	assert(items.size()==1 and items[0].definition_id==code)
	var id:String=items[0].id
	assert(trip.open_search(s,box))
	trip.tick_search(s,2.)
	var full:=s.duplicate(true)
	full.containers.bag.maximum_weight=0.
	assert(not trip.pickup(full,box,id) and full.items[id].container_id==trip.box(full,box).container_id)
	assert(trip.pickup(s,box,id) and not trip.pickup(s,box,id))
	assert(s.items[id].container_id=="bag" and not s.base.get("technology",{}).has(code))
	return id

func case_path(area:String,spawn:String,source:String,code:String,slot:String):
	var s:=baseline.duplicate(true)
	s.base.energy_store.energy=200.
	assert(not inv.spawn(s,"scrap","warehouse",45).is_empty())
	assert(not shop.craft(s,Station,code,1) and not service.production.order(s,Station,code,1))
	assert(trip.start(s,area,spawn,"day"))
	var id:String=extract(s,source,code)
	assert(trip.exit_map(s,"road") and trip.exit_map(s,area+"_road"))
	assert(contents(s,source).is_empty() and not trip.finish(s,false,[],3,"unknown").ok)
	s=WorldState.decode(WorldState.encode(s))
	assert(contents(s,source).is_empty() and not s.base.get("technology",{}).has(code))
	var dropped:=s.duplicate(true)
	assert(trip.finish(dropped,true,[100,200]).ok)
	assert(not dropped.base.get("technology",{}).has(code))
	assert(trip.start(dropped,area,spawn,"night"))
	assert(contents(dropped,source).is_empty() and trip.plan_location(dropped,code).contains("剩 3 天"))
	var recovered:=dropped.duplicate(true)
	var bag:String=recovered.items[id].container_id
	assert(trip.open_search(recovered,bag) and trip.pickup(recovered,bag,id))
	assert(trip.finish(recovered,false,[],3,"escape").ok)
	assert(recovered.base.technology.has(code) and recovered.items[id].container_id=="bag")
	assert(trip.finish(dropped,true).ok)
	dropped.day+=4
	trip.expire(dropped,dropped.day)
	assert(not dropped.items.has(id) and trip.start(dropped,area,spawn,"day"))
	assert(contents(dropped,source)[0].definition_id==code)
	var attached:=s.duplicate(true)
	var weapon:String=s.player.equipment.weapon_1
	attached.items[weapon].plugins[slot]=id
	attached.items[id].container_id="plugin"
	assert(trip.plan_location(attached,code)=="已装备的枪上")
	assert(trip.finish(attached,false,[],3,"escape").ok)
	assert(attached.base.technology.has(code))
	for where in ["ground","warehouse","relics_1"]:
		var held:=baseline.duplicate(true)
		if where=="relics_1":held.containers[where]=InventoryService.container(0,0,-1)
		assert(not inv.spawn(held,code,where).is_empty())
		assert(trip.start(held,area,spawn,"day"))
		assert(contents(held,source).is_empty())
	var lost:=s.duplicate(true)
	assert(inv.destroy(lost,id) and trip.finish(lost,false,[],3,"escape").ok)
	assert(not lost.base.get("technology",{}).has(code) and trip.start(lost,area,spawn,"night"))
	assert(contents(lost,source).size()==1)
	assert(trip.finish(s,false,[],3,"escape").ok)
	assert(s.base.technology[code] and s.expedition.new_recipes==[code])
	assert(shop.modify(s,Station,weapon,"install",id) and s.items[id].container_id=="plugin")
	assert(WeaponRules.fitted(s.items,s.items[weapon],slot,code))
	var second:String=inv.spawn(s,slot+"_basic","warehouse").id
	assert(not shop.modify(s,Station,weapon,"install",second))
	assert(not shop.modify(s,Station,weapon,"dismantle","",true))
	assert(not service.trade.transact(s,[id],[],"warehouse",true).ok)
	assert(shop.modify(s,Station,weapon,"uninstall",slot) and s.items[id].container_id=="warehouse")
	assert(not WeaponRules.fitted(s.items,s.items[weapon],slot,code))
	var energy:float=s.base.energy_store.energy
	assert(shop.craft(s,Station,code,1))
	assert(s.base.energy_store.energy==energy-16. and inv.count(s,"scrap","warehouse")==37)
	assert(service.production.settle(s,code) and not service.production.settle(s,code))
	assert(inv.count(s,code,"warehouse")==2)
	var sold:=s.duplicate(true)
	assert(service.trade.transact(sold,[id],[],"warehouse",true).ok)
	assert(sold.items[id].container_id=="buyback" and service.trade.transact(sold,[],[id],"warehouse",true).ok)
	assert(sold.items[id].container_id=="warehouse" and sold.base.technology[code])
	var failed:=s.duplicate(true)
	failed.cycle.failed=true
	var next:Dictionary=service.restart.plus(failed)
	assert(next.ok and next.state.base.technology.has(code))
	assert(not Bundle.fresh(Bundle.create(),131).state.base.get("technology",{}).has(code))
	assert(trip.start(s,area,spawn,"night"))
	var reward:=contents(s,source)
	assert(reward.size()==1 and reward[0].definition_id in ["medical_needle","light_stick","quick_sight","rattle","scrap","focus_ring"])
	assert(reward[0].quantity==(2 if reward[0].definition_id=="scrap" else 1))
	print("CASE_LOSS_RECOVERY_RETURN_INSTALL_TRADE_CRAFT_INHERIT_PASS ",code)

func rolls():
	var known:={"focus_ring":true,"quick_sight":true}
	for area in ["city","armory"]:
		var table:Array=Cases.Tables[area]
		for i in 100:
			var j:=0 if i<60 else (1 if i<90 else 2)
			assert(Cases.refill(area,i,known)==table[j])
			assert(Cases.refill(area,i,{})==table[j%2])
		var counts:=[0,0,0]
		for i in 1024:
			var e:={"supply_seed":str(i),"id":1}
			var n:=Cases.roll(e,area,"case")
			assert(n==Cases.roll(e,area,"case") and n>=0 and n<100)
			counts[table.find(Cases.refill(area,n,known))]+=1
		assert(counts.min()>50)
		print("REFILL_1024 ",area," ",counts)
	for area in ["armory","city"]:
		var copy:=ExplorationService.new(inv,Bundle.projected_maps())
		copy.maps[area].containers.reverse()
		var spawn:String=trip.maps[area].initial_spawn
		for period in ["day","night"]:
			for i in 8:
				var t:=baseline.duplicate(true)
				t.base.technology={"focus_ring":true,"quick_sight":true,"lance":true}
				t.rng_state=str(i)
				var u:=t.duplicate(true)
				assert(trip.start(t,area,spawn,period) and copy.start(u,area,spawn,period))
				assert(t.rng_state==str(i) and u.rng_state==str(i))
				for box in t.expedition.maps[area].containers:
					var left:=contents(t,box)
					var right:=contents(u,box)
					assert(left.size()==right.size())
					for j in left.size():
						assert(left[j].definition_id==right[j].definition_id and left[j].quantity==right[j].quantity)
	print("CASE_ORDER_RNG_PASS")

func tools():
	var t:=baseline.duplicate(true)
	t.base.energy_store.energy=200.
	assert(not inv.spawn(t,"scrap","warehouse",5).is_empty())
	assert(not shop.craft(t,Station,"glue_flask",1))
	assert(not inv.spawn(t,"catalyst","warehouse").is_empty())
	for tool in ["light_stick","glue_flask"]:
		assert(shop.craft(t,Station,tool,1) and service.production.settle(t,tool))
		assert(inv.count(t,tool,"warehouse")==1)
		var limit:int=inv.definitions[tool].backpack_stack
		assert(not inv.spawn(t,tool,"bag",limit+1).is_empty())
		var stacks:=inv.items_in(t,"bag").filter(func(x):return x.definition_id==tool)
		assert(stacks.size()==2 and inv.count(t,tool)==limit+1)
	assert(t.base.energy_store.energy==192. and inv.count(t,"scrap","warehouse")==0 and inv.count(t,"catalyst","warehouse")==0)
	print("TOOL_COST_STACK_PASS")

func run():
	assert(Catalog.validate_references().is_empty())
	baseline=Bundle.fresh(service,131).state
	baseline.world.exploration.unlocked=["suburbs","armory","city"]
	baseline.containers.bag.width=10
	baseline.containers.bag.height=8
	assert(baseline.phase=="morning")
	rolls()
	case_path("armory","entrance","calibration_case","focus_ring","muzzle")
	case_path("city","west","garage_case","quick_sight","scope")
	tools()
	print("SUPPLY_CASES_PASS")
	quit()
