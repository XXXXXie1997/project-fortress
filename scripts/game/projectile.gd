extends Node2D
signal swept(point:Vector2,contact:bool)
signal pierced(point:Vector2)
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
 if speed==FAST_SPEED:dt=minf(dt,lifetime)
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
  arena.hit(target,damage*float(steps[index])/float(steps[0]),packet,direction)
  attack.segment=index+1
  if attack.segment==steps.size():
   swept.emit(ray.position,true)
   return true
  pierced.emit(ray.position)
 return true

func _draw():
 if speed==FAST_SPEED:return
 draw_line(-direction*8,Vector2.ZERO,Color('ff9673') if hostile else Color('83efff'),3)



