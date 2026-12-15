extends RefCounted
## Native 40-pixel artwork, exported from tools/art/relay_growth.lua.
const Sheet = preload("res://assets/runtime/relay/growth.png")
const Cells = ["vitality", "stamina", "accuracy", "stealth", "hurt_speed", "storage", "agriculture", "reset",
	"main_1", "main_2", "daily_kill", "daily_scrap", "time", "experience", "profile", "map"]
static var icons := {}

static func icon(key:String) -> AtlasTexture:
	if not icons.has(key):
		var slot := Cells.find(key)
		assert(slot >= 0, key)
		var image := AtlasTexture.new()
		image.atlas = Sheet
		image.region = Rect2(slot % 8 * 40, slot / 8 * 40, 40, 40)
		image.filter_clip = true
		icons[key] = image
	return icons[key]
