extends "res://tests/test_relay_courier.gd"

func run():
	await setup_world()
	assert(c.depart("suburbs","south").ok)
	# A previous save has the spitter, with neither a pending courier nor a running one.
	assert(c.state.expedition.maps.suburbs.erase("courier"))
	shell.queue_mount()
	await mounted()
	connect_cargo()
	assert(carrier==null and a.targets.size()==9)
	await restore_cargo()
	assert(carrier==null and not region.enemies.has(Id))
	await cross_region("armory_road")
	await cross_region("road")
	connect_cargo()
	assert(carrier==null and not region.enemies.has(Id))
	print("CARGO_OLDER_REGION_NO_BACKFILL_PASS")
	await begin()
	assert(not carrier.see_player())
	a.hit(carrier,1.)
	carrier.set_physics_process(true)
	await frames(37)
	assert(carrier.record().mode=="flee" and carrier.position.distance_to(home)>20.)
	print("CARGO_STRUCK_FLEE_PASS")
	await begin()
	await intercept()
	var payload:Array=inv.items_in(state,"bag").map(func(i):return i.id)
	var loot:String=region.containers["loot_"+Id].container_id
	var trip:String=str(state.expedition.id)
	var fall:Vector2=actor.position
	a.finish(true)
	await mounted()
	state=c.state
	assert(not state.expedition.active and inv.items_in(state,loot).is_empty())
	assert(c.services.exploration.box(state,"loot_"+Id).is_empty())
	var id:="death_"+trip
	var drop:Dictionary=state.world.exploration.death_bags[id]
	assert(Carrier.point(drop.position).distance_to(fall)<.01 and drop.map_id=="suburbs")
	assert(payload.size()>=2 and inv.items_in(state,id).size()==payload.size())
	for uid in payload:assert(state.items[uid].container_id==id)
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	state=c.state
	for uid in payload:assert(state.items[uid].container_id==id)
	assert(inv.count(state,"scrap",id)>=5 and inv.count(state,"rattle",id)>=1)
	# Previous expedition containers are collected at the next departure.
	assert(c.begin_night("explore",true,"suburbs","south").ok)
	shell.queue_mount()
	await mounted()
	connect_cargo()
	assert(not state.containers.has(loot) and not region.containers.has("loot_"+Id))
	assert(carrier!=null and int(state.expedition.id)>int(trip))
	for uid in payload:assert(state.items[uid].container_id==id)
	print("CARGO_PLAYER_LOSS_RESTORE_PASS ",id," items=",payload.size())
	shell.request_exit()
