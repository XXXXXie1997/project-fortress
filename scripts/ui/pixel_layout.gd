extends Node
## 960x540 HD canvas tiers; 640x360 remains a compact compatibility window.
## UI keeps the 1280 coordinate grid; fonts rasterize at native window resolution.
var previous_size:=Vector2i.ZERO
var pending:Dictionary={}
var resize_frames:=2
func _ready():
 process_mode=Node.PROCESS_MODE_ALWAYS
 get_window().min_size=Vector2i(640,360)
 get_window().set_meta('pixel_layout',true)
 get_window().canvas_item_default_texture_filter=Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
 process_priority=105
 get_tree().node_added.connect(watch_text)
 get_window().size_changed.connect(resize)
 resize()
func _process(_dt):
 if get_window().size!=previous_size:resize()
 if resize_frames>0:
  resize_frames-=1
  pending.clear()
  fit_readable_text(get_tree().root)
 elif not pending.is_empty():
  var changes:=pending.keys()
  pending.clear()
  for item in changes:
   if is_instance_valid(item) and item.is_visible_in_tree():fit_control(item)

# A window change may scale whole layers. Otherwise only inspect the text
# controls that entered, changed theme, or became visible this frame.
func watch_text(node:Node):
 if not (node is Label or node is Button or node is RichTextLabel):return
 var changed:=invalidate.bind(node)
 if not node.visibility_changed.is_connected(changed):
  node.visibility_changed.connect(changed)
  node.theme_changed.connect(changed)
 invalidate(node)

func invalidate(node:Control):
 pending[node]=true

func resize():
 # Canvas scaling and deferred container layout can settle one frame apart.
 resize_frames=2
 var window:=get_window()
 var requested:=window.size
 var units:=maxi(40,roundi(requested.x/16.0))
 if previous_size!=Vector2i.ZERO:
  var delta:=requested-previous_size
  if absi(delta.y)*16>absi(delta.x)*9:units=maxi(40,roundi(requested.y/9.0))
 var fitted:=Vector2i(units*16,units*9)
 previous_size=fitted
 if window.size!=fitted:window.size=fitted
 var tier:=maxi(1,floori(minf(window.size.x/960.0,window.size.y/540.0)))
 window.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
 window.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
 window.content_scale_stretch=Window.CONTENT_SCALE_STRETCH_INTEGER
 window.content_scale_size=Vector2i(maxi(640,window.size.x/tier),maxi(360,window.size.y/tier))
 window.set_meta('pixel_tier',tier)
static func ui_scale(viewport_size:Vector2)->float:
 var tree:=Engine.get_main_loop() as SceneTree
 if tree!=null and tree.root.get_meta('pixel_layout',false):return maxf(0.5,minf(viewport_size.x/1280.0,viewport_size.y/720.0))
 return maxf(0.5,floorf(minf(viewport_size.x/640.0,viewport_size.y/360.0))*0.5)
static func world_scale()->float:
 var tree:=Engine.get_main_loop() as SceneTree
 return ui_scale(tree.root.get_visible_rect().size) if tree!=null and tree.root.get_meta('pixel_layout',false) else 1.0

# Keep reference-sized typography at normal resolutions; clamp only tiny windows.
static func readable_size(control:CanvasItem,requested:int)->int:
 var physical:Transform2D=control.get_viewport().get_stretch_transform()*control.get_global_transform_with_canvas()
 return maxi(requested,ceili(10.0/maxf(.01,physical.get_scale().y)))
static func fit_readable_text(node:Node):
 if node is CanvasItem and not node.is_visible_in_tree():return
 if node is Control and node.is_visible_in_tree() and (node is Label or node is Button or node is RichTextLabel):
  fit_control(node)
 for child in node.get_children():fit_readable_text(child)

static func fit_control(node:Control):
 var roles:Array=['normal_font_size','bold_font_size','italics_font_size','mono_font_size'] if node is RichTextLabel else ['font_size']
 for role:String in roles:
  var current:int=node.get_theme_font_size(role)
  var key:String='readable_'+role
  var previous:Vector2i=node.get_meta(key,Vector2i(current,current))
  var requested:int=previous.x if current==previous.y else current
  var adjusted:int=readable_size(node,requested)
  if current!=adjusted:node.add_theme_font_size_override(role,adjusted)
  if previous!=Vector2i(requested,adjusted) or not node.has_meta(key):node.set_meta(key,Vector2i(requested,adjusted))
