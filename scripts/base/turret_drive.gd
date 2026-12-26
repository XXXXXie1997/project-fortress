extends RefCounted
## A proposal lives only in the dusk view. The paid record lives on one night snapshot.
const Item:="drive"
static var config:Dictionary=preload("res://scripts/content/catalog.gd").read("data/threat.json").drive

static func available(s:Dictionary)->Dictionary:
	if s.phase!="dusk" or s.get("expedition",{}).get("active",false):return {}
	for place in ["bag","warehouse"]:
		for item in s.items.values():
			if item.definition_id==Item and item.container_id==place and item.quantity==1:
				return {"day":int(s.day),"item":item.id,"source":place}
	return {}

static func can_fit(base:Dictionary,id:String)->bool:
	var b:Dictionary=base.buildings.get(id,{})
	return b.get("type","")=="turret" and b.durability>0

## A night trip ends at dawn. It cannot change the defense snapshot already in use.
static func usage(base:Dictionary,night:bool)->String:
	var damaged:=false
	for id:String in base.buildings:
		if can_fit(base,id):
			return "下个黄昏才能装到炮塔。" if night else "黄昏装到炮塔，打得快也更费电。"
		if base.buildings[id].type=="turret":damaged=true
	var need:="先修好炮塔" if damaged else "先建一座炮塔"
	return need+("，下个黄昏再装。" if night else "，黄昏再装。")

static func offer(s:Dictionary,id:String)->Dictionary:
	if not can_fit(s.base,id):return {}
	var part:=available(s)
	if part.is_empty():return {}
	part.tower=id
	part.cell=s.base.buildings[id].cell.duplicate()
	return part

static func debit(s:Dictionary,inv:InventoryService,request:Dictionary)->bool:
	if request.is_empty():return true
	if request!=offer(s,request.get("tower","")):return false
	return inv.destroy(s,request.item)

static func live(s:Dictionary,id:String)->bool:
	return s.phase=="night" and s.cycle.night.get("snapshot",{}).get("drive",{}).get("tower","")==id and can_fit(s.base,id)

static func record_shot(night:Dictionary):
	night.drive_spent=night.get("drive_spent",0.)+float(config.shot_energy)
	night.drive_shots=night.get("drive_shots",0)+1
