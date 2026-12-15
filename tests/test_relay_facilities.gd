extends "res://tests/test_relay_farm.gd"
## Compare scene instances with authoritative facilities through a power loss and a reload.
var stage
var tags
var turret:String

func attach():
	var scene=shell.arena.get_node("Compound")
	stage=scene.stage
	tags=scene.get_child(-2)

func model(kind:String)->MeshInstance3D:
	for f in shell.arena.fixtures:
		if f.kind==kind and not f.retired:
			var piece:MeshInstance3D=stage.models[f.get_instance_id()].mesh
			assert(piece.position.is_equal_approx(stage.flat(f.position)))
			return piece
	assert(false,kind)
	return null

func move_view(where:Vector2,key:String):
	shell.arena.player.position=shell.arena.grid.logical_to_world(where)
	await frames(14)
	assert(stage.models.size()==shell.arena.fixtures.size())
	await snapshot(key)

func light(on:bool):
	assert((stage.power_level>0)==on)
	for point in stage.lights:
		if point!=stage.energy_lamp:assert((point.light_energy>0)==on)
	for kind in ["warehouse","technology","quest","trade","generator","workstation"]:
		for child in model(kind).get_children():
			if child is OmniLight3D:assert((child.light_energy>0)==on)
	var active:bool=state.base.shield.energy>0
	assert(stage.gate.visible==active and stage.screen.visible==active and (stage.energy_lamp.light_energy>0)==active)

func inspect_power():
	await move_view(Vector2(100,190),"powered")
	assert(stage.phase==0)
	for kind in stage.Models:
		if kind not in ["turret","farm","shield"]:assert(model(kind).mesh==stage.parts[stage.Models[kind]])
	light(true)
	var base:Dictionary=state.base
	assert(EnergyService.transfer(base.energy_store,base.shield,15)>0)
	var amount:float=base.energy_store.energy
	damage("warehouse",1000)
	await frames(7)
	assert(not shell.arena.station_active() and model("warehouse").mesh==stage.parts.Ruin)
	assert(base.energy_store.energy==amount and amount>0)
	light(false)
	await snapshot("offline")
	assert(c.services.building.repair(state,"building_1"))
	await frames(7)
	assert(shell.arena.station_active() and model("warehouse").mesh==stage.parts.Depot)
	light(true)
	await snapshot("rebuilt")
	state.base.energy_store.energy=0
	await frames(4)
	light(false)
	await snapshot("empty-power")
	state.base.energy_store.energy=amount
	await frames(4)
	light(true)
	await move_view(Vector2(280,187),"terminal")
	await move_view(Vector2(695,185),"plant")
	damage("generator",1000)
	await frames(7)
	assert(model("generator").mesh==stage.parts.Ruin and model("generator").get_child_count()==0)
	light(true)
	await snapshot("plant-ruin")
	assert(c.services.building.repair(state,"building_6"))
	await frames(7)
	assert(model("generator").get_child_count()>1)

func crops(height:float):
	var m:=model("farm")
	assert(m.mesh==stage.parts.Beds and m.get_child_count()==2)
	for i in 2:
		var crop:MeshInstance3D=m.get_child(i)
		assert(crop.mesh==(stage.parts.Grain if i==0 else stage.parts.Leaf))
		assert(is_equal_approx(crop.scale.y,height))
		assert(is_equal_approx(crop.position.y+crop.scale.y*1.86/8.,1.86/8.))

func inspect_plots():
	var service:BuildingService=c.services.building
	var rect:=Rect2i(0,0,24,18)
	farm=service.build(state,"farm",[13,7],rect)
	turret=service.build(state,"turret",[16,7],rect)
	assert(not farm.is_empty() and not turret.is_empty())
	await move_view(Vector2(740,500),"bare")
	assert(model("farm").get_child_count()==0 and model("turret").get_child_count()==1)
	damage("turret",1000)
	damage("farm",1000)
	await frames(7)
	for key in ["turret","farm"]:assert(model(key).mesh==stage.parts.Ruin and model(key).get_child_count()==0)
	await snapshot("ruins")
	assert(service.repair(state,farm) and service.repair(state,turret))
	assert(service.expand(state))
	supply_seeds()
	for crop in ["material","catalyst"]: assert(c.services.farming.plant(state,farm,crop))
	assert(c.services.production.order(state,Station,"medical",4))
	await frames(8)
	crops(.23)
	assert(stage.bounds==state.base.bounds and stage.power_level==2)
	await snapshot("seedling")
	await move_view(Vector2(470,180),"working")
	assert(tags.order_ready(state.base.buildings[Station]))
	assert(c.to_dusk().ok)
	await move_view(Vector2(740,500),"growing")
	crops(.58)
	assert(stage.phase==1 and state.base.buildings[Station].order.remaining<4)
	assert(c.services.technology.unlock(state,"storage",true).ok)
	assert(c.services.technology.unlock(state,"agriculture",true).ok)
	assert(inv.consume(state,"medical_needle",1,"warehouse"))
	fill()
	assert(c.services.farming.settle(state,"inspect:full",true))
	await frames(10)
	crops(1.)
	await snapshot("mature")
	await move_view(Vector2(470,180),"blocked")
	assert(not tags.order_ready(state.base.buildings[Station]))
	var wall_count:int=stage.fades.size()
	var lamps:int=stage.wall_lamps.size()
	assert(c.shutdown().ok and c.restore().ok)
	await mounted()
	bind()
	attach()
	assert(stage.fades.size()==wall_count and stage.wall_lamps.size()==lamps)
	assert(stage.bounds==state.base.bounds and stage.power_level==2 and stage.phase==1)
	assert(not tags.order_ready(state.base.buildings[Station]))
	await move_view(Vector2(-85,-88),"corner")
	await move_view(Vector2(1250,210),"wing")
	await move_view(Vector2(740,500),"restored")
	crops(1.)
	assert(inv.consume(state,"muzzle_basic",5,"warehouse"))
	await frames(12)
	assert(tags.order_ready(state.base.buildings[Station]))
	assert(state.base.buildings[farm].batches.is_empty() and model("farm").get_child_count()==0)
	await snapshot("collected")
	assert(c.begin_night("manual").ok)
	shell.queue_mount()
	await mounted()
	bind()
	attach()
	assert(stage.phase==2 and state.base.buildings[turret].capacitor.charging)
	light(true)
	await snapshot("night")
	await frames(124)
	assert(not state.base.buildings[turret].capacitor.charging)
	await snapshot("guard")
	print("FACILITY_COUNTS lamps=",lamps," fades=",wall_count)

func run():
	await start()
	assert(not inv.spawn(state,"scrap","warehouse",23).is_empty())
	attach()
	await inspect_power()
	await inspect_plots()
	print("RELAY_FACILITIES_PASS storage=true expanded=true raised=true ",root.size)
	shell.request_exit()
