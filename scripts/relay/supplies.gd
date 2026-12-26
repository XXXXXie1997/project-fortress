extends RefCounted
## Hand-authored 40 px sprites from tools/art/relay_supplies.lua.
const Sheet=preload("res://assets/runtime/relay/field_gear.png")
const Cells={
	"battery_basic":0,"medical_needle":1,"scrap":2,"rifle_basic":3,
	"knife_basic":4,"armor_basic":5,"backpack_small":6,"nightvision":7,
	"exoskeleton":8,"aim_assist":9,"seed_catalyst":10,"seed_material":11,
	"catalyst":12,"rifle_advanced":13,"scope_basic":14,"trade_blade":15,
	"scatter_basic":16,"sniper_basic":17,"energy_blade":18,"suburbs_key":19,
	"armory_key":20,"city_key":21,"boss_core":22,"tactical_light":23,
	"tactical_laser":24,"tactical_launcher":25,"bandage":26,"muzzle_basic":27,
	"capacitor_basic":28,"armor_advanced":29,"backpack_large":30,"scope_advanced":31,
	"tactical_light_advanced":32,"tactical_laser_advanced":33,"tactical_launcher_advanced":34,"muzzle_advanced":35,
	"capacitor_advanced":36,"scatter_advanced":37,"sniper_advanced":38,"knife_advanced":39,
	"energy_blade_advanced":40
}
const Guides={"slot_scope":41,"slot_muzzle":42,"slot_capacitor":43,"slot_tactical":44,
	"hud_heart":45,"hud_station":46,"hud_battery":47}
static var images:Dictionary={}

static func icon(id:String)->Texture2D:
	if id.is_empty():return null
	if id in ["drive","rattle","lance_plan","arc_plan","pulse_plan","shutter"]:
		if not images.has(id):images[id]=preload("res://scripts/relay/utility_icons.gd").make(id)
		return images[id]
	if id in ["lance","arc","pulse"]:
		if not images.has(id):images[id]=preload("res://scripts/relay/armory_models.gd").icon(id)
		return images[id]
	if not Cells.has(id) and not Guides.has(id):return preload("res://scripts/art/fortress_art.gd").item_icon(id)
	if not images.has(id):
		var tex:=AtlasTexture.new()
		var slot:int=Cells.get(id,Guides.get(id))
		tex.atlas=Sheet
		tex.region=Rect2((slot%8)*40,(slot/8)*40,40,40)
		if id.begins_with("hud_"):tex.region=tex.region.grow(-8)
		tex.filter_clip=true
		images[id]=tex
	return images[id]
