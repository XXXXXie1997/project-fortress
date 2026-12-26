extends Node2D
signal swept(point:Vector2,contact:bool)
signal pierced(point:Vector2)
signal linked(point:Vector2,from_foot:Vector2,to_foot:Vector2)
const FAST_SPEED:=36000.0
const Body=preload("res://scripts/combat/body_geometry.gd")
var direction:=Vector2.RIGHT
var speed:=700.0
var damage:=15.0
var arena:Node2D
var lifetime:=2.0
var hostile:=false
var attack:Dictionary={}
var map_context:=''
func _ready():
 add_to_group('combat_map_transients')
 if arena.has_method('combat_context'):map_context=arena.combat_context()
# The new player view starts travel on the input tick. Keep the old range,
# including the partial last tick. Speed and remaining time already persist.
func launch_fast(dt:float):
 lifetime*=speed/FAST_SPEED
 speed=FAST_SPEED
 advance(dt)

func _physics_process(dt):
 advance(dt)

func advance(dt:float):
 if arena.has_method('combat_context') and map_context!=arena.combat_context():
  set_physics_process(false);queue_free();return
 if speed==FAST_SPEED or attack.has('jump_hits'):dt=minf(dt,lifetime)
 var end:Vector2=global_position+direction*speed*dt
 if not hostile and attack.has("through"):
  if trace_row(end):queue_free()
  else:global_position=end
  lifetime-=dt
  if lifetime<=0.:queue_free()
  return
 var result:Dictionary
 if speed==FAST_SPEED:
  result=Body.player_ray(self,global_position,end)
  swept.emit(result.get("position",end),not result.is_empty())
 else:
  result=Body.ray(self,global_position,end,1+8+128 if hostile else 1+8+256)
 if not result.is_empty():
  if speed==FAST_SPEED and not hostile and is_instance_valid(arena.player) and arena.player.handling!=null:
   if result.collider.has_method("record"):attack.contact_point=result.position
   else:arena.player.handling.impacts.fx.wall(arena,result,direction,attack)
  if hostile and result.collider.has_method('receive_hostile_round'):result.collider.receive_hostile_round(damage,direction)
  elif hostile and result.collider.has_method('receive_damage'):result.collider.receive_damage(damage,direction)
  elif not hostile and result.collider.has_method("record"):
   var source=result.collider
   var point:Vector2=result.position
   if resolve_body(source,damage,attack,direction,point,result.normal) and attack.has("jump_hits"):
    chain(source,point)
  else:arena.hit(result.collider,damage,attack,direction)
  queue_free()
 else:global_position=end
 lifetime-=dt
 if lifetime<=0:queue_free()
# 每段都用同一条枪口射线。只跳过已检过的身体，墙永远参与，已死亡者不再访问。
# 保存敌人稳定 ID 和段号，读档时不保存节点或物理 RID。
func trace_row(end:Vector2)->bool:
 if not attack.has("passed"):
  attack.passed=[]
  attack.segment=0
 var steps:Array=attack.through
 var start:=global_position
 while int(attack.segment)<steps.size():
  var ray:=Body.player_ray(self,start,end,attack.passed)
  if ray.is_empty():
   swept.emit(end,false)
   return false
  var target=ray.collider
  if not target.has_method("record"):
   swept.emit(ray.position,true)
   if arena.player.handling!=null:arena.player.handling.impacts.fx.wall(arena,ray,direction,attack)
   return true
  var victim:String=target.enemy_id
  attack.passed.append(victim)
  var record:Dictionary=target.record()
  if record.vitals.hp<=0. or record.action.dodge_left>0.:continue
  var index:=int(attack.segment)
  var packet:=attack.duplicate()
  packet.contact_point=ray.position
  resolve_body(target,damage*float(steps[index])/float(steps[0]),packet,direction,ray.position,ray.normal)
  attack.segment=index+1
  if attack.segment==steps.size():
   swept.emit(ray.position,true)
   return true
  pierced.emit(ray.position)
 return true

# Use current geometry and perception. Render-frame visibility may lag the simulation.
func revealed(target:Node2D)->bool:
 if not target.is_visible_in_tree() or (target.has_method("visible_to_player") and not target.visible_to_player()):return false
 if not target.get_viewport_rect().has_point(target.get_global_transform_with_canvas().origin):return false
 if not arena.clear_line(arena.player.global_position,target.global_position,9):return false
 if arena.get("geometry")!=null and not arena.geometry.scenery.visible_at(target.global_position):return false
 return true

func resolve_body(target:Node2D,amount:float,packet:Dictionary,axis:Vector2,point:Vector2,normal:Vector2)->bool:
 var observed:bool=arena.player.has_signal("weapon_contact") and arena.player.weapon_contact.has_connections()
 packet.contact_point=point
 if not observed and not packet.has("jump_hits"):
  arena.hit(target,amount,packet,axis)
  return false
 var before:Dictionary=target.record()
 var hp:float=before.vitals.hp
 var armor:float=before.armor.durability
 var visible_hit:=revealed(target)
 arena.hit(target,amount,packet,axis)
 var after:Dictionary=target.record()
 var changed:bool=hp>after.vitals.hp or armor>after.armor.durability
 if observed:
  arena.player.weapon_contact.emit({"series":int(packet.get("series",0)),"volley":int(packet.get("volley",0)),
   "beam":int(packet.get("beam",0)),"pellet":int(packet.get("pellet",0)),"segment":int(packet.get("segment",0)),
   "pattern":packet.get("pattern",""),"target":target.enemy_id,"visible":visible_hit,"point":point,"normal":normal,
   "before_hp":hp,"before_armor":armor,"hp":after.vitals.hp,"armor":after.armor.durability})
 return visible_hit and changed

# A lethal contact can conduct, but a miss, dodge or hidden target cannot.
# Choose by ground distance and persistent ID, never by scene-tree insertion order.
func chain(first:Node2D,start:Vector2):
 var used:Array=[first.enemy_id]
 var previous:Vector2=first.global_position
 var limit:float=attack.jump_radius*attack.jump_radius
 for index in attack.jump_hits.size():
  var best:Node2D=null
  var best_ray:Dictionary={}
  var nearest:=limit
  for target in arena.targets:
   if not is_instance_valid(target) or target.is_queued_for_deletion() or target.enemy_id in used:continue
   var distance:=previous.distance_squared_to(target.global_position)
   if distance<.0001 or distance>nearest:continue
   if distance==nearest and best!=null and target.enemy_id>=best.enemy_id:continue
   var r:Dictionary=target.record()
   if r.vitals.hp<=0. or r.action.dodge_left>0. or not revealed(target):continue
   if not arena.clear_line(previous,target.global_position,9):continue
   var ray:=Body.player_ray(self,start,Body.center(target),used)
   if ray.get("collider")!=target or start.distance_squared_to(ray.position)<.0001:continue
   best=target
   nearest=distance
   best_ray=ray
  if best==null:return
  var axis:=previous.direction_to(best.global_position)
  var packet:=attack.duplicate()
  packet.segment=index+1
  var hit:Vector2=best_ray.position
  var amount:float=damage*attack.jump_hits[index]/attack.initial_damage
  if not resolve_body(best,amount,packet,axis,hit,best_ray.normal):return
  linked.emit(hit,previous,best.global_position)
  used.append(best.enemy_id)
  previous=best.global_position
  start=hit

func _draw():
 if speed==FAST_SPEED:return
 draw_line(-direction*8,Vector2.ZERO,Color('ff9673') if hostile else Color('83efff'),3)



