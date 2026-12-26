extends "res://tests/test_relay_shots.gd"
const Quote=preload("res://scripts/relay/work_quote.gd")
const Book=preload("res://scripts/content/catalog.gd")

func sample(expected:float,aimed:bool):
	toggle_aim(aimed)
	actor.bloom=0.
	actor.cooldown=0.
	point(Vector2(212,-60))
	await frames(10)
	assert(is_equal_approx(actor.handling.spread_angle,expected),str([expected,actor.handling.spread_angle]))
	Input.action_press("fire")
	await frames(1)
	Input.action_release("fire")
	assert(is_equal_approx(actor.handling.spread_angle,expected))
	assert(not crew.shots.active.is_empty())
	var shot:Dictionary=crew.shots.active.back()
	var ray:Vector2=shot.end-shot.origin
	assert(absf(ray.angle_to(actor.get_global_mouse_position()-shot.origin))<=expected+.0001)
	await frames(8)

func energy():
	var t:=state.duplicate(true)
	var shop:WorkstationService=c.services.workstation
	var gun:String=t.player.equipment.weapon_1
	var cap:String=inv.spawn(t,"capacitor_basic","warehouse").id
	t.base.technology={"storage":true}
	t.base.energy_store.energy=500.
	assert(not inv.spawn(t,"scrap","warehouse",80).is_empty())
	assert(not inv.spawn(t,"boss_core","warehouse",1).is_empty())
	t.items[gun].energy=60.
	assert(shop.modify(t,Station,gun,"install",cap))
	assert(t.items[gun].capacity==70. and t.items[gun].energy==60.)
	assert(EnergyService.transfer(t.base.energy_store,t.items[gun],30.)==10.)
	assert(shop.modify(t,Station,cap,"upgrade","capacitor_advanced"))
	assert(t.items[gun].capacity==80. and t.items[gun].energy==70.)
	t.items[gun].capacity=60.
	t.items[gun].energy=44.
	assert(Book.migrate(t).ok and t.items[gun].capacity==80. and t.items[gun].energy==44.)
	assert(EnergyService.transfer(t.base.energy_store,t.items[gun],60.)==36.)
	var restored:=WorldState.decode(WorldState.encode(t))
	assert(Book.migrate(restored).ok and restored.items[gun].capacity==80. and restored.items[gun].energy==80.)
	var store:Dictionary=t.base.energy_store
	store.energy=store.capacity-19.99
	var before:=WorldState.encode(t)
	assert(not shop.modify(t,Station,gun,"uninstall","capacitor") and WorldState.encode(t)==before)
	store.energy=store.capacity-20.
	var full:=t.duplicate(true)
	while not inv.spawn(full,"scope_basic","warehouse").is_empty():pass
	before=WorldState.encode(full)
	assert(not shop.modify(full,Station,gun,"uninstall","capacitor") and WorldState.encode(full)==before)
	assert(shop.modify(t,Station,gun,"uninstall","capacitor"))
	assert(t.base.energy_store.energy==store.capacity and t.items[gun].energy==60. and t.items[gun].capacity==60.)
	assert(t.items[cap].container_id=="warehouse" and not t.items[gun].plugins.has("capacitor"))
	assert(shop.modify(restored,Station,gun,"upgrade","rifle_advanced"))
	assert(restored.items[gun].capacity==inv.definitions.rifle_advanced.capacity+20 and restored.items[gun].energy==80.)
	print("PART_CHARGE_UPGRADE_MIGRATE_RETURN_REJECT_FULL_PASS")

func run():
	await setup_world()
	var shop:WorkstationService=c.services.workstation
	var id:String=actor.item().id
	energy()
	for entry in [["scope_basic",1.,.9],["scope_advanced",1.,.8],["muzzle_basic",.9,.9],["muzzle_advanced",.8,.8],["capacitor_basic",1.,1.],["capacitor_advanced",1.,1.]]:
		var definition:Dictionary=inv.definitions[entry[0]]
		var part:String=inv.spawn(state,entry[0],"warehouse").id
		actor.item().energy=50.
		assert(shop.modify(state,Station,id,"install",part))
		assert(actor.item().capacity==60.+definition.get("capacity_bonus",0.))
		await sample(.04*entry[1],false)
		await sample(.02*entry[2],true)
		print("LIVE_PART ",entry[0]," hip=",.04*entry[1]," aim=",.02*entry[2]," ",Quote.performance(actor.item()))
		assert(shop.modify(state,Station,id,"uninstall",definition.slot))
		assert(actor.item().capacity==60.)
		await sample(.02,true)
	for key in ["scope_advanced","muzzle_advanced"]:
		assert(shop.modify(state,Station,id,"install",inv.spawn(state,key,"warehouse").id))
	await sample(.02*.8*.8,true)
	await sample(.04*.8,false)
	actor.item().durability=19.
	assert(Quote.performance(actor.item()).contains("5 发"))
	print("SIX_FITTED_PARTS_LIVE_PASS")
	shell.request_exit()
