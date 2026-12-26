extends RefCounted
# Ground collision remains on the actor. These areas are projectile-only silhouettes.
static func install(actor:Node2D,layer:int,center:Vector2,size:Vector2):
 var area:=Area2D.new();area.name='ProjectileBody';area.collision_layer=layer;area.collision_mask=0
 area.monitoring=false;area.set_meta('damage_owner',actor)
 var shape:=CollisionShape2D.new();var capsule:=CapsuleShape2D.new()
 capsule.radius=size.x*0.5;capsule.height=maxf(size.y,size.x);shape.shape=capsule;shape.position=center
 area.add_child(shape);actor.add_child(area)
static func ray(node:Node2D,start:Vector2,end:Vector2,mask:int,passed:Array=[])->Dictionary:
 var query:=PhysicsRayQueryParameters2D.create(start,end,mask);query.collide_with_areas=true;query.hit_from_inside=true
 while true:
  var result:=node.get_world_2d().direct_space_state.intersect_ray(query)
  if result.is_empty():return result
  if not result.collider.has_meta('damage_owner'):return result
  var actor:Node2D=result.collider.get_meta('damage_owner')
  if actor.collision_layer!=0 and (passed.is_empty() or not str(actor.get("enemy_id")) in passed):
   result.collider=actor
   return result
  var excluded:=query.exclude;excluded.append(result.collider.get_rid());query.exclude=excluded
 return {}

static func center(actor:Node2D)->Vector2:
 var body:=actor.get_node_or_null('ProjectileBody')
 return actor.global_position if body==null else body.get_child(0).global_position
# Body capsules already include their elevation in the 2D canvas. Solid map
# polygons are footprints. Offset only the latter by the standard body center,
# otherwise the upper rim of the base entrance appears to block an open lane.
const TO_FLOOR:=Vector2(0,36)
static func player_ray(node:Node2D,start:Vector2,end:Vector2,passed:Array=[])->Dictionary:
 var wall:=ray(node,start+TO_FLOOR,end+TO_FLOOR,1+8)
 if not wall.is_empty():
  wall.position-=TO_FLOOR
  end=wall.position
  if start.is_equal_approx(end):return wall
 var target:=ray(node,start,end,256,passed)
 return wall if target.is_empty() else target

static func safe_muzzle(actor:Node2D,muzzle:Vector2,floor_offset:=Vector2.ZERO)->Vector2:
 var body:=actor.get_node_or_null('ProjectileBody')
 var targets:=256 if body!=null and body.collision_layer in [128,512] else 128+512
 # Ground-to-barrel guards against projecting the muzzle through a wall.
 var floor_tip:Vector2=muzzle+floor_offset
 var query:=PhysicsRayQueryParameters2D.create(actor.global_position,floor_tip,1+8+32)
 query.hit_from_inside=true
 if actor is CollisionObject2D:query.exclude=[actor.get_rid()]
 var hit:=actor.get_world_2d().direct_space_state.intersect_ray(query)
 if not hit.is_empty():
  # 贴门框时，侧肩伸出的枪管可能先撞墙。只有胸前到准星整段畅通才可缩枪。
  if floor_offset==TO_FLOOR and targets==256 and actor.has_method("aim_origin"):
   var cursor:=actor.get_global_mouse_position()+floor_offset
   query.to=cursor
   if actor.global_position.distance_squared_to(cursor)>1. and actor.get_world_2d().direct_space_state.intersect_ray(query).is_empty():
    var chest:=actor.global_position-floor_offset
    var reach:=minf(actor.global_position.distance_to(hit.position),actor.global_position.distance_to(cursor)-1.)
    var retracted:=chest+actor.global_position.direction_to(cursor)*reach
    var close:=ray(actor,chest,retracted,targets)
    if not close.is_empty():return close.position+chest.direction_to(retracted)*.2
    return retracted
  return hit.position-floor_offset+actor.global_position.direction_to(floor_tip)*0.2
 # Shoulder-to-barrel catches a body closer than the end of a long weapon.
 var origin:=center(actor)
 if actor.get('visual')!=null and actor.visual.has_method('muzzle_position'):origin=actor.visual.to_global(Vector2(0,-9))
 if actor.has_method("aim_origin"):origin=actor.aim_origin()
 var body_hit:=ray(actor,origin,muzzle,targets)
 return body_hit.position+origin.direction_to(muzzle)*0.2 if not body_hit.is_empty() else muzzle
