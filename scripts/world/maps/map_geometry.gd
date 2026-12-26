extends Node2D
const StructureArt=preload('res://scripts/art/structure_visual.gd')
var arena:Node2D
var content:Dictionary
var projection:GridProjection
var roofs:Array=[]
var doors:Dictionary={}
var tiles:Dictionary={}
var box_visuals:Dictionary={}
var shutter:StaticBody2D
var shutter_rect:=Rect2()

func open_shutter():
 if not is_instance_valid(shutter):return
 shutter.collision_layer=0
 shutter.queue_free()
 shutter=null
 arena.rebuild_navigation()
 for enemy in arena.targets:
  if is_instance_valid(enemy):
   enemy.path.clear()
   enemy.path_timer=0.

func side_wall(room:Dictionary,r:Rect2):
 var side:=Rect2(r.end.x-24,r.position.y,24,r.size.y)
 if not room.has("shutter"):
  solid(side,false,Color("68736f"),"steel" if content.id=="armory" else "concrete")
  return
 shutter_rect=rect(room.shutter)
 solid(Rect2(side.position,Vector2(24,shutter_rect.position.y-side.position.y)),false,Color("68736f"),"steel")
 solid(Rect2(side.position.x,shutter_rect.end.y,24,side.end.y-shutter_rect.end.y),false,Color("68736f"),"steel")
 if arena.state.expedition.maps[content.id].get("shutter","")!="raised":
  shutter=solid(shutter_rect,false,Color("695d4e"),"steel")
var scenery:Node2D
var presentation:Script
var ground_layer:Node2D
func rect(a:Array)->Rect2:return Rect2(a[0],a[1],a[2],a[3])
func _ready():
 y_sort_enabled=true
 presentation=arena.get_meta("expedition_view",null) if arena.has_meta("expedition_view") else null
 ground_layer=preload("res://scripts/world/maps/static_map_ground.gd").new()
 ground_layer.content=content;ground_layer.projection=projection
 ground_layer.show_behind_parent=true;ground_layer.z_index=-1
 add_child(ground_layer)
 for pair in [['paving','dungeon',Rect2(0,0,16,16)],['grass','town',Rect2(0,0,16,16)],['flowers','town',Rect2(16,0,16,16)],['roof','town',Rect2(16,64,16,16)],['wall','dungeon',Rect2(32,48,16,16)],['road','town',Rect2(16,32,16,16)],['floor','dungeon',Rect2(0,64,16,16)],['crate','dungeon',Rect2(80,112,16,16)],['tree','town',Rect2(48,0,16,32)]]:
  var tex:=AtlasTexture.new();tex.atlas=load('res://assets/runtime/environment/'+pair[1]+'.png');tex.region=pair[2];tiles[pair[0]]=tex
 var w:float=content.size[0];var h:float=content.size[1]
 for r in [Rect2(0,0,w,24),Rect2(0,h-24,w,24),Rect2(0,0,24,h),Rect2(w-24,0,24,h)]:solid(r)
 for room in content.rooms:
  var r:=rect(room.rect);var d:=rect(room.door)
  side_wall(room,r)
  for edge in [Rect2(r.position,Vector2(r.size.x,24)),Rect2(r.position,Vector2(24,r.size.y)),Rect2(r.position.x,r.end.y-24,d.position.x-r.position.x,24),Rect2(d.end.x,r.end.y-24,r.end.x-d.end.x,24)]:solid(edge,false,Color('68736f'),"steel" if content.id=="armory" else "concrete")
  if room.locked and not arena.state.world.exploration.doors.has(content.id+':'+room.id):doors[room.id]=solid(d,false,Color('c7a865'),"steel")
  if presentation!=null or content.id=='suburbs':continue
  var roof:=StructureArt.roof(projection,r,content.id);add_child(roof)
  roofs.append({'rect':r,'node':roof})
 for r in content.barriers:solid(rect(r),true,Color('535f5b'))
 for p in content.trees:
  var pos:=Vector2(p[0],p[1]);var body:=solid(Rect2(pos-Vector2(8,8),Vector2(16,16)),false,Color('685343'),"wood")
  if presentation!=null or content.id=='suburbs':continue
  var tree:=Sprite2D.new();tree.texture=preload('res://scripts/art/art104_nature.gd').texture('tree',content.id,int(pos.x/48+pos.y/48)%4);tree.position=projection.logical_to_world(pos)-body.position;tree.offset=Vector2(0,-24);tree.scale=Vector2(3,3);tree.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST;body.add_child(tree)
 if presentation!=null:
  ground_layer.hide()
  scenery=presentation.new()
  add_child(scenery)
  scenery.setup(self)
  scenery.add_landmarks()
  return
 scenery=preload('res://scripts/world/maps/suburbs_world.gd').new() if content.id=='suburbs' else preload('res://scripts/world/maps/suburbs_hd.gd').new()
 add_child(scenery);scenery.geometry=self
 if content.id=='suburbs':scenery.setup(self)
 scenery.add_landmarks()
func texture_uv_pixels(tex:AtlasTexture)->PackedVector2Array:
 var r:=tex.region
 return PackedVector2Array([r.position,r.position+Vector2(r.size.x,0),r.end,r.position+Vector2(0,r.size.y)])
func solid(r:Rect2,low:=false,color:=Color('68736f'),surface_kind:="concrete")->StaticBody2D:
 var points:=projection.rect_polygon(r)
 var body:=StaticBody2D.new();body.position=projection.logical_to_world(r.end);body.collision_layer=8 if low else 1;body.collision_mask=0
 body.set_meta("impact_surface",surface_kind)
 var local:=PackedVector2Array()
 for point in points:local.append(point-body.position)
 var collision:=CollisionPolygon2D.new();collision.polygon=local;body.add_child(collision)
 var height:=Vector2(0,14 if low else 44)
 for i in [1,2]:
  var next: int=(i+1)%4
  var face:=StructureArt.polygon(PackedVector2Array([local[i]-height,local[next]-height,local[next],local[i]]),content.id,true,color*(Color(.75,.75,.8) if i==2 else Color.WHITE));body.add_child(face)
 var top:=Polygon2D.new();var raised:=PackedVector2Array()
 for point in local:raised.append(point-height)
 top.polygon=raised;top.color=color;body.add_child(top)
 if not low:
  var occ:=LightOccluder2D.new();var outline:=OccluderPolygon2D.new();outline.polygon=local;occ.occluder=outline;body.add_child(occ)
 if presentation!=null or content.id=='suburbs':
  for surface in body.get_children():
   if surface is Polygon2D:surface.hide()
 add_child(body);return body
func _process(_dt):
 if arena.state.expedition.get('active',false) and arena.state.expedition.map_id==content.id:
  for enemy in arena.targets:enemy.visible=arena.enemy_visible_to_player(enemy)
  var boxes:Dictionary=arena.state.expedition.maps[content.id].containers.duplicate()
  for id in arena.state.world.exploration.death_bags:
   var box:Dictionary=arena.state.world.exploration.death_bags[id]
   if box.map_id==content.id:boxes[id]=box
  for id in boxes:
   if not box_visuals.has(id):
    var point:=Vector2(boxes[id].position[0],boxes[id].position[1])
    var model:="satchel" if id.begins_with("death_") else ("cache" if id in ["key_cache","supply_vault","station_parts"] or (presentation!=null and id in ["locker_key","sealed_rack","apartment_key","radio_vault","clinic_supplies"]) else "crate")
    if presentation!=null and id.begins_with("loot_"):
     var corpse:Dictionary=arena.state.expedition.maps[content.id].enemies.get(id.trim_prefix("loot_"),{})
     model="courier_pack" if corpse.get("type","")=="courier" else "loot"
    if presentation!=null and id in ["prototype_rack","calibration_case","garage_case","clinic_locker"]:model=id
    box_visuals[id]=scenery.add_prop(model,point)
   box_visuals[id].visible=scenery.visible_at(box_visuals[id].position)
  for id in box_visuals.keys():
   if not boxes.has(id):box_visuals[id].queue_free();box_visuals.erase(id)
 var logical_player:=projection.world_to_logical(arena.player.position)
 for roof in roofs:
  roof.node.modulate.a=0.06 if roof.rect.grow(8).has_point(logical_player) else 1.0
