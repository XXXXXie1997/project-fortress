extends SceneTree
const Session=preload("res://scripts/game/session/session_coordinator.gd")
const Expected={
	"suburbs":{"cottage_box":[1,10],"supply_vault":[2,20]},
	"armory":{"rack":[1,10],"sealed_rack":[2,20]},
	"city":{"clinic_supplies":[1,10],"garage_stock":[2,10],"radio_vault":[3,20]}
}
var c=Session.new("user://cells-%d"%Time.get_ticks_usec())
var inv:InventoryService=c.services.inventory
var field:ExplorationService=c.services.exploration

func batteries(state:Dictionary,box_id:String)->Array:
	var location:String=field.box(state,box_id).container_id
	return inv.items_in(state,location).filter(func(item):return item.get("is_battery",false))

func _initialize():
	var valid:=true
	for region in Expected:
		assert(c.create_world(11).ok)
		if region=="city":assert(field.unlock_map(c.state,region))
		assert(c.depart(region,field.maps[region].initial_spawn).ok)
		var ids:={}
		for box_id in Expected[region]:
			var cells:=batteries(c.state,box_id)
			var spec:Array=Expected[region][box_id]
			print(region," ",box_id," ",cells.map(func(item):return item.energy))
			assert(cells.size()==spec[0])
			for cell in cells:
				assert(not ids.has(cell.id) and cell.quantity==1 and cell.energy<=cell.capacity)
				ids[cell.id]=true
				if cell.energy!=spec[1]:valid=false
	assert(valid)
	check_trip(false)
	check_trip(true)
	check_limits()
	assert(c.shutdown().ok)
	print("FIELD_CELLS_PASS")
	quit()

func check_trip(died:bool):
	assert(c.create_world(11).ok and c.depart("suburbs","south").ok)
	var s:Dictionary=c.state
	var weapon:String=s.player.equipment.weapon_1
	var cell:String=batteries(s,"cottage_box")[0].id
	assert(field.open_search(s,"cottage_box"))
	assert(not field.pickup(s,"cottage_box",cell))
	field.tick_search(s,20.)
	assert(field.pickup(s,"cottage_box",cell))
	assert(not field.pickup(s,"cottage_box",cell))
	field.close_search(s)
	assert(ChargingService.charge_weapon(s,weapon,4.)==4.)
	assert(s.items[cell].energy==6 and s.items[weapon].energy==4)
	assert(field.exit_map(s,"armory_road") and field.exit_map(s,"road"))
	assert(batteries(s,"cottage_box").is_empty())
	assert(s.items[cell].energy==6 and s.items[cell].container_id=="bag")
	assert(c.shutdown().ok and c.restore().ok)
	s=c.state
	assert(s.items[cell].energy==6 and s.items[weapon].energy==4)
	assert(batteries(s,"cottage_box").is_empty())
	var bag:="death_%s"%s.expedition.id
	assert(c.finish_exploration(died,[300,400],"escape").ok)
	s=c.state
	assert(s.items[cell].energy==6)
	if died:
		assert(s.items[cell].container_id==bag)
		assert(c.begin_night("explore",true,"suburbs","south").ok)
		s=c.state
		var fresh:Dictionary=batteries(s,"cottage_box")[0]
		assert(fresh.id!=cell and fresh.energy==10)
		assert(field.open_search(s,bag) and field.pickup(s,bag,cell))
		assert(s.items[cell].energy==6 and s.items[cell].container_id=="bag")
	else:
		var before:float=s.base.energy_store.energy
		var full:=s.duplicate(true)
		full.base.energy_store.energy=full.base.energy_store.capacity-5.
		assert(not inv.move(full,cell,"warehouse").ok)
		assert(full.items[cell].energy==6 and full.items[cell].container_id=="bag")
		assert(inv.move(s,cell,"warehouse").ok)
		assert(s.base.energy_store.energy==before+6 and s.items[cell].energy==0)
		assert(inv.move(s,cell,"warehouse").ok and s.base.energy_store.energy==before+6)
	print("FIELD_TRIP_PASS died=",died)

func check_limits():
	assert(c.create_world(11).ok and c.depart("suburbs","south").ok)
	var s:Dictionary=c.state
	# 模拟存档中旧版本的未访问地图，以及超出容量的配置。
	for box in field.maps.armory.containers:
		for entry in box.loot:
			if entry.definition_id!="battery_basic":continue
			if box.id=="rack":entry.erase("energy_each")
			else:entry.energy_each=999.
	assert(field.exit_map(s,"armory_road"))
	assert(batteries(s,"rack")[0].energy==0)
	for item in batteries(s,"sealed_rack"):assert(item.energy==item.capacity)
	print("FIELD_LIMITS_PASS")
