extends RefCounted
## Native HUD glyphs. One 24px cell per Aseprite layer in relay_signals.lua.
const Sheet=preload("res://assets/runtime/relay/signals.png")
const Cells=["pack","identity","chart","base","journal","talent","armor","shield",
	"capacitor","wireless","condition","sun","moon","heal","exhausted","charge",
	"gate","breach","pending","fallen","emplacement"]
const Shortcuts=[["Tab","pack","背包与装备"],["P","identity","角色信息"],["M","chart","地图"],
	["B","base","基地经营"],["J","journal","当前任务"],["T","talent","天赋"]]
static var icons:Dictionary={}

static func icon(key:String)->AtlasTexture:
	if not icons.has(key):
		var index:=Cells.find(key)
		assert(index>=0,key)
		var tile:=AtlasTexture.new()
		tile.atlas=Sheet
		tile.region=Rect2(index%8*24,index/8*24,24,24)
		tile.filter_clip=true
		icons[key]=tile
	return icons[key]
