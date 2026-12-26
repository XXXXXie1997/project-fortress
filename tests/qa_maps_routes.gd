extends SceneTree
var arena
var failures:=0
func _initialize():call_deferred('run')
func frames(n:=3):
 for i in range(n):await physics_frame
func check(ok:bool,label:String):
 print(('PASS ' if ok else 'FAIL ')+label)
 if not ok:failures+=1
func stop_moving():
 for action in ["move_left","move_right","move_up","move_down"]:Input.action_release(action)

func try_dodge()->bool:
 var combat:Dictionary=arena.state.player.combat
 if combat.dodge_cooldown>0. or combat.exhausted:return false
 for index in arena.player.get_slide_collision_count():
  var body=arena.player.get_slide_collision(index).get_collider()
  if not is_instance_valid(body) or body not in arena.targets:continue
  for down in [true,false]:
   var action:=InputEventAction.new()
   action.action="dodge"
   action.pressed=down
   root.push_input(action,true)
  if combat.dodge_left>0.:
   print("DODGE ",body.enemy_id," at ",arena.player.position)
   return true
 return false

func walk(goal:Vector2)->bool:
 # The grid contains static geometry. Dodge on real enemy contact, then
 # reacquire the path from the new position instead of reversing into the crowd.
 var path:PackedVector2Array=arena.find_path(arena.player.position,goal)
 if path.is_empty():return false
 var anchor:Vector2=arena.player.position
 var stalled:=0
 for frame in 3600:
  if not arena.state.expedition.get("active",false) or arena.state.player.vitals.hp<=0:break
  var pos:Vector2=arena.player.position
  while not path.is_empty() and pos.distance_to(path[0])<6.:path.remove_at(0)
  if path.is_empty():break
  if pos.distance_to(anchor)>8.:
   anchor=pos
   stalled=0
  else:
   stalled+=1
   if stalled>=180:break
  var dir:=pos.direction_to(path[0])
  stop_moving()
  if absf(dir.x)>.25:Input.action_press("move_right" if dir.x>0 else "move_left",absf(dir.x))
  if absf(dir.y)>.25:Input.action_press("move_down" if dir.y>0 else "move_up",absf(dir.y))
  if try_dodge():
   for step in range(60):
    if arena.state.player.combat.dodge_left<=0. or not arena.state.expedition.get("active",false):break
    await physics_frame
   if arena.state.player.combat.dodge_left>0. or not arena.state.expedition.get("active",false):break
   path=arena.find_path(arena.player.position,goal)
   if path.is_empty():
    stop_moving()
    return false
  else:await physics_frame
 stop_moving()
 var reached:bool=path.is_empty() and arena.state.expedition.get("active",false) and arena.state.player.vitals.hp>0 and arena.player.position.distance_to(goal)<70
 if not reached:print("STUCK ",arena.player.position," target ",goal," hp=",arena.state.player.vitals.hp)
 return reached
func run():
 root.size=Vector2i(1280,720)
 arena=load('res://scenes/maps/exploration.tscn').instantiate();root.add_child(arena);await frames(6)
 await arena.depart('suburbs','south');await frames(5)
 var initial:Vector2=arena.player.position
 Input.action_press('move_right');await frames(12);Input.action_release('move_right')
 check(arena.player.position.x>initial.x+10 and absf(arena.player.position.y-initial.y)<2,'screen right input')
 for map_id in ['suburbs','armory','city']:
  if map_id!='suburbs':
   arena.queue_free();await frames(3)
   arena=load('res://scenes/maps/exploration.tscn').instantiate();root.add_child(arena);await frames(6)
   arena.exploration.unlock_map(arena.state,map_id)
   await arena.depart(map_id,arena.catalog[map_id].initial_spawn);await frames(5)
  var data:Dictionary=arena.catalog[map_id]
  for id in data.points:
   var p:Vector2=Vector2(data.points[id].position[0],data.points[id].position[1])
   check(await walk(p),map_id+' physical walk to '+id)
  for box in data.containers:
   var p:=Vector2(box.position[0],box.position[1])
   var path=arena.find_path(arena.player.position,p)
   print('PATH ',map_id,' ',box.id,' ',path.size())
 print('QA MAP ROUTE failures=',failures)
 quit(1 if failures else 0)
