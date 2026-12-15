extends RefCounted
## Pixel art from tools/art/relay_works.lua. Keep the source pixels at design scale.
const Sheet = preload("res://assets/runtime/relay/works.png")
const Cells = ["expand","service","warehouse","move","repair","upgrade","salvage","bench",
	"plans","plant","trade","return","power","guard","build","collect",
	"install","uninstall","pick","approve","cancel","buy","sell","receipt",
	"depart","dusk","manual","rest","explore","relics","shield","loot",
	"wave","station","resident","damage","latest","morning","new","plus"]
static var cache := {}

static func icon(key:String) -> AtlasTexture:
	if not cache.has(key):
		var slot := Cells.find(key)
		assert(slot >= 0)
		var image := AtlasTexture.new()
		image.atlas = Sheet
		image.region = Rect2(slot % 8 * 32, slot / 8 * 32, 32, 32)
		image.filter_clip = true
		cache[key] = image
	return cache[key]

static func decorate(button: Button, key: String) -> void:
	button.icon = icon(key)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.add_theme_constant_override("icon_max_width",32)
	button.add_theme_constant_override("h_separation",10)
	button.add_theme_color_override("font_disabled_color",Color("99b0b4"))
	button.add_theme_color_override("icon_disabled_color",Color("afbfc9da"))
	if button.disabled: button.mouse_default_cursor_shape = Control.CURSOR_ARROW

static func badge(host:Control, texture:Texture2D, side:int) -> void:
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.custom_minimum_size = Vector2.ONE * side
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(image)
