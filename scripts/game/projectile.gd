extends Node2D
signal swept(point:Vector2,contact:bool)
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
  if hostile and result.collider.has_method('receive_damage'):result.collider.receive_damage(damage,direction)
  else:arena.hit(result.collider,damage,attack,direction)
  queue_free()
 else:global_position=end
 lifetime-=dt
 if lifetime<=0:queue_free()
func _draw():
 if speed==FAST_SPEED:return
 draw_line(-direction*8,Vector2.ZERO,Color('ff9673') if hostile else Color('83efff'),3)



