extends CharacterBody2D
signal weapon_contact(result:Dictionary)
signal damage_taken(hp_loss:float,armor_loss:float,source:String,direction:Vector2)
const DODGE_SPEED:=500.
const Guard=preload("res://scripts/combat/front_guard.gd")
const BodyGeometry=preload('res://scripts/combat/body_geometry.gd')
var growth_bridge:=preload('res://scripts/progression/effect_bridge.gd').new()
var progression_panel:CanvasLayer
var progression_ui_blocked:=false
var progression_pointer_guard:=false
var handling # Installed by the alternate presentation only.
var arena:Node2D
var camera:=Camera2D.new()
var visual:Node2D
var slot:=1
var cooldown:=0.0
var bloom:=0.0
# Only the cooldown persists. A loaded game never fires from an old key press.
var burst:Dictionary={}
var shot_serial:=0
var heals:Array=[]
var tactical:Node2D
var sprint_latched:=false
var inventory_movement_locked:=false
var selected_charge_battery:=""
var selected_charge_target:=""
var selected_charge_parent:=""
var footstep_distance:=0.0
func _ready():
 # Apply visibility after the art component has updated its own animation frame.
 process_priority=10
 collision_layer=2;collision_mask=13
 preload("res://scripts/combat/body_geometry.gd").install(self,128,Vector2(0,-33),Vector2(28,58))
 var shape=CollisionShape2D.new();var circle=CircleShape2D.new();circle.radius=12;shape.shape=circle;add_child(shape)
 visual=load('res://scripts/art/survivor_visual.gd').new();visual.scale=Vector2(3,3);add_child(visual);add_child(camera)
 visual.process_priority=0
 tactical=load('res://scripts/game/tactical_preview.gd').new();tactical.actor=self;arena.add_child.call_deferred(tactical)
 progression_panel=load('res://scripts/ui/progression/progression_panel.gd').new();progression_panel.actor=self;add_child.call_deferred(progression_panel)
func item()->Dictionary:
 return arena.state.items.get(arena.state.player.equipment['weapon_%d'%slot],{})

func aim_origin()->Vector2:
 if visual.has_meta("hd_actor"):return visual.get_meta("hd_actor").shoulder_point()
 return global_position+Vector2(0,-27)
func shot_origin(aim:Vector2)->Vector2:
 if handling!=null and is_instance_valid(handling.stage):
  return handling.stage.people.shot_origin(aim)
 return visual.muzzle_position(aim)

func shot_direction(origin:Vector2,aim:Vector2)->Vector2:
 var target:=get_global_mouse_position()
 if (handling!=null or visual.has_meta("hd_actor")) and (target-origin).dot(aim)>0:
  return origin.direction_to(target)
 return aim

func _unhandled_input(event):
 if progression_ui_blocked:return
 var s:Dictionary=arena.state.player.combat
 if arena.hud!=null and arena.hud.opened:return
 if arena.hud!=null and arena.hud.inventory_panel!=null and arena.hud.inventory_panel.visible:
  # The bag fades for 80 ms after close. Only fresh quick-slot presses may pass.
  if handling!=null and arena.hud.inventory_panel.closing and not handling.focus_lost and arena.state.expedition.get("active",false):
   use_quick_slot(event)
  return
 if handling!=null:
  if handling.focus_lost or (event.is_action_pressed('sprint') and not handling.can_sprint()):return
  handling.command(event)
 if event.is_action_pressed('weapon_next') or event.is_action_pressed('weapon_previous'):
  cycle_weapon(1 if event.is_action_pressed('weapon_next') else -1)
 if event.is_action_pressed('sprint') and arena.hud.sprint_toggle:sprint_latched=not sprint_latched
 if event.is_action_pressed('tactical'):
  tactical.toggle()
  if tactical.enabled and tactical.mode==2:burst.clear()
 if event.is_action_pressed('interact') and tactical.fixture_shortcuts_allowed() and global_position.distance_to(arena.station)<80:tactical.install_next_fixture()
 if event.is_action_pressed('charge'):toggle_weapon_charge()
 if event.is_action_pressed('dodge'):
  if ActionRules.dodge(s,movement_input(),get_global_mouse_position()-global_position,effective_config(),action_stamina_factor()):
   burst.clear()
   arena.emit_sfx('dodge',global_position)
 use_quick_slot(event)
func use_quick_slot(event:InputEvent):
 for i in range(6):
  if event.is_action_pressed('quick_%d'%(i+1)):
   var type:String=arena.state.player.quick[i]
   if handling!=null and arena.inventory.definitions.get(type,{}).get("throwable",false):
    handling.prepare_throw(type)
   elif arena.inventory.definitions.get(type,{}).has("heal") and arena.inventory.consume(arena.state,type,1):
    DamageRules.start_heal(heals,arena.inventory.definitions[type].heal)
func movement_input()->Vector2:
 if handling!=null:return handling.movement()
 return Input.get_vector('move_left','move_right','move_up','move_down')

func _physics_process(dt):
 if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):progression_pointer_guard=false
 growth_bridge.observe(arena.state,arena.inventory)
 tactical.sync()
 var s:Dictionary=arena.state.player.combat
 var extras:Array=[]
 for key in arena.state.player.equipment:
  if key.begins_with('extra_') and arena.state.items.has(arena.state.player.equipment[key]):extras.append(arena.state.items[arena.state.player.equipment[key]])
 var effects:Dictionary=WeaponRules.extra_effects(extras,effective_config())
 var burden:Dictionary=encumbrance()
 var stamina_factor:float=effects.stamina_factor*burden.stamina_factor
 var move=movement_input()
 if inventory_movement_locked:move=Vector2.ZERO
 var aim:Vector2=aim_origin().direction_to(get_global_mouse_position())
 var ui_open:bool=progression_ui_blocked or progression_pointer_guard or (arena.hud!=null and (arena.hud.opened or (arena.hud.inventory_panel!=null and arena.hud.inventory_panel.visible)))
 if handling!=null:ui_open=handling.gate(ui_open)
 var sprint:=sprint_latched if arena.hud.sprint_toggle else Input.is_action_pressed('sprint')
 if handling!=null and not handling.can_sprint():sprint=false
 ActionRules.tick(s,dt,effective_config(),Input.is_action_pressed('aim') and not ui_open,sprint,move!=Vector2.ZERO,false,stamina_factor)
 velocity=move*180.0*ActionRules.movement_factor(s,effective_config())*burden.speed_factor
 if s.dodge_left<=0. and velocity!=Vector2.ZERO and arena.state.get("expedition",{}).get("active",false):
  velocity*=preload("res://scripts/world/maps/field_tools.gd").pace(arena,global_position)
 if s.dodge_left>0 and not inventory_movement_locked:velocity=Vector2(s.dodge_direction[0],s.dodge_direction[1])*DODGE_SPEED*burden.speed_factor
 collision_mask=collision_mask_for_action(s.dodge_left>0)
 var before_move:=global_position
 move_and_slide()
 if arena.has_method('emit_player_movement_noise'):
  arena.emit_player_movement_noise(global_position,global_position.distance_to(before_move),s.sprinting)
 if move!=Vector2.ZERO and s.dodge_left<=0:
  footstep_distance+=global_position.distance_to(before_move)
  if footstep_distance>=48.0:
   footstep_distance=fmod(footstep_distance,48.0);arena.emit_sfx('footstep',global_position)
 var camera_rules=preload('res://scripts/game/aim_camera_rules.gd')
 var weapon:Dictionary=item()
 var quick_sight:=WeaponRules.fitted(arena.state.items,weapon,"scope","quick_sight")
 var view_zoom:float=camera_rules.zoom_for(arena.weapons.get(weapon.get('definition_id',''),{}),s.aiming)
 if handling!=null:
  handling.frame(dt,s.aiming,view_zoom,ui_open,quick_sight)
 else:
  camera.zoom=Vector2.ONE*view_zoom
  camera.position=camera_rules.camera_offset(get_viewport().get_mouse_position(),get_viewport_rect().size,view_zoom,s.aiming)
 camera.force_update_scroll()
 aim=aim_origin().direction_to(get_global_mouse_position())
 if s.charging:
  var target_id:String=selected_charge_target if not selected_charge_target.is_empty() else weapon.get('id','')
  var transferred:=0.0
  if not selected_charge_target.is_empty():
   transferred=ChargingService.charge_manual(arena.state,target_id,30*dt,selected_charge_battery,selected_charge_parent,arena.inventory.definitions)
  elif not weapon.is_empty():
   transferred=ChargingService.charge_weapon(arena.state,target_id,30*dt)
  if transferred<=0 or arena.state.items.get(target_id,{}).get('energy',0)>=arena.state.items.get(target_id,{}).get('capacity',0):
   s.charging=false;clear_charge_selection()
 ChargingService.wireless(arena.state,dt,15,global_position.distance_to(arena.station)<80,wireless_station_active(),false)
 ChargingService.drain_passives(arena.state,dt,effective_config().extra_drain,false)
 if not heals.is_empty():
  var before_heal:float=arena.state.player.vitals.hp
  DamageRules.tick_heals(arena.state.player.vitals,heals,dt)
  if handling!=null:handling.impacts.restored(global_position,arena.state.player.vitals.hp-before_heal)
 var allowed:bool=not ui_open and ActionRules.can_attack(s) and not weapon.is_empty() and arena.state.player.vitals.hp>0.
 var attacking:bool=Input.is_action_pressed('fire') and allowed
 var spec:Dictionary=arena.weapons.get(weapon.get('definition_id',''),{})
 cooldown=maxf(0.,cooldown-dt)
 if handling!=null and is_zero_approx(cooldown):cooldown=0.
 var ranged:bool=spec.get('kind','')=='ranged'
 var launcher:bool=tactical.enabled and tactical.mode==2
 var repeat:=false
 if not burst.is_empty():
  if not allowed or not ranged or launcher or weapon.id!=burst.id or burst.map!=burst_context() or weapon.energy<spec.energy_cost or weapon.durability<=0.:
   burst.clear()
  else:
   # Absolute deadlines avoid accumulating a frame of rounding on every beam.
   burst.elapsed+=dt
   repeat=burst.elapsed+.000001>=burst.index*spec.burst_gap
 # A load or equipment change can carry a larger value into the first sample.
 if ranged:bloom=minf(bloom,spec.max_bloom)
 # Keep accumulated spread between shots while a usable attack is held.
 var sustained:bool=(attacking or not burst.is_empty()) and ranged and weapon.durability>0. and weapon.energy>=spec.energy_cost and not launcher
 if handling==null or not sustained:
  var recovery:Dictionary=spec if ranged and handling!=null else effective_config().weapons.rifle
  bloom=WeaponRules.recover_bloom(bloom,recovery,dt)
 # One pre-shot sample for both the HUD and every pellet in this volley.
 var spread:=0.
 var tip:=aim_origin()
 if ranged and (handling!=null or repeat or (attacking and cooldown<=0)):
  var precision:float=growth_bridge.spread_factor(arena.state)*effects.precision_factor
  if tactical.enabled and tactical.mode==1 and tactical.battery().get('energy',0)>0:precision*=.8
  precision*=WeaponRules.fitted_precision(arena.state.items,arena.inventory.definitions,weapon,s.aiming)
  var ring:=WeaponRules.fitted(arena.state.items,weapon,"muzzle","focus_ring")
  spread=WeaponRules.spread(spec,bloom,move!=Vector2.ZERO,s.aiming,precision,ring)
  if handling!=null:tip=shot_origin(aim)
 if handling!=null:
  handling.spread_angle=spread
  handling.spread_origin=tip
 if repeat or (attacking and cooldown<=0):
  sync_visual_state()
  if spec.is_empty():return
  var melee:bool=spec.kind=='melee'
  var params:Dictionary=burst.packet.duplicate() if repeat else WeaponRules.attack_parameters(weapon,spec)
  if launcher:
   if tactical.fire():cooldown=0.5
   return
  if not params.is_empty():
   if handling!=null:params.volley=handling.next_volley()
   if melee:
    if ActionRules.start_melee(s,spec.stamina_cost*stamina_factor,effective_config()):
     weapon.energy-=params.energy_cost
     WeaponRules.wear_after_attack(weapon,spec,effective_config())
     arena.emit_sfx('blade_arc' if handling!=null and params.energy_cost>0 else 'melee_swing',global_position)
     params.sfx_melee=true
     for target in arena.targets:
      var offset:Vector2=target.position-global_position
      var axis:=offset.normalized()
      if offset.length()>=spec.range or aim.dot(axis)<=0.4 or not arena.clear_line(global_position,target.position):continue
      var packet:Dictionary=params
      if params.has("rear_damage") and target.has_method("record"):
       var grid:GridProjection=arena.get("projection") if "projection" in arena else arena.get("grid")
       if grid!=null and Guard.behind(grid,Guard.heading(target,target.record()),axis,spec.rear_arc):
        packet=params.duplicate()
        packet.rear=true
        packet.damage=params.rear_damage
        packet.contact_point=BodyGeometry.center(target)-axis*minf(14.,target.spec.radius)
      arena.hit(target,packet.damage,packet,axis)
     cooldown=spec.interval
   else:
    weapon.energy-=params.energy_cost
    if not repeat:
     params.series=shot_serial+1
     params.beam=0
     WeaponRules.wear_after_attack(weapon,spec,effective_config())
     cooldown=spec.interval
     if spec.get('burst',1)>1:
      burst={"map":burst_context(),"id":weapon.id,"elapsed":0.,"index":1,"packet":params.duplicate()}
    else:
     params.beam=burst.index
     burst.index+=1
     if burst.index>=spec.burst:burst.clear()
    discharge(dt,spec,params,tip,aim,spread)
    bloom=WeaponRules.after_shot(bloom,spec)
 sync_visual_state()
 queue_redraw()

func burst_context()->String:
 return tactical.canonical_context(arena.combat_context()) if arena.has_method("combat_context") else ""

func discharge(dt:float,spec:Dictionary,params:Dictionary,tip:Vector2,aim:Vector2,spread:float):
 shot_serial+=1
 var report:String=spec.get("report","shot_heavy" if spec.get("visual",0) in [1,2] else "shot_rifle")
 params.pattern=spec.get("pattern","auto")
 if params.pattern=="pierce":params.through=spec.through
 if params.pattern=="arc":
  params.jump_radius=spec.jump_radius
  params.jump_hits=spec.jump_hits
  params.initial_damage=spec.damage
 if params.beam>0:report="shot_echo"
 if handling==null:report="shot_heavy" if spec.get("visual",0) in [1,2] else "shot_rifle"
 arena.emit_sfx(report,global_position)
 if arena.has_method('emit_player_noise'):arena.emit_player_noise('gunshot',global_position)
 params.source_position=[global_position.x,global_position.y]
 if visual.has_meta("hd_actor"):visual.get_meta("hd_actor").fired()
 if handling==null:tip=shot_origin(aim)
 var origin:=BodyGeometry.safe_muzzle(self,tip,BodyGeometry.TO_FLOOR if handling!=null else Vector2.ZERO)
 var forward:=shot_direction(origin,aim)
 if handling!=null:handling.spread_origin=origin
 for pellet in range(spec.get('pellets',1)):
  var bullet=preload('res://scripts/game/projectile.gd').new()
  bullet.arena=arena
  bullet.position=origin
  bullet.damage=params.damage
  bullet.attack=params.duplicate()
  bullet.attack.pellet=pellet
  if spec.has("range"):bullet.lifetime=spec.range/bullet.speed
  bullet.direction=forward.rotated(randf_range(-1,1)*spread)
  arena.add_child(bullet)
  if handling!=null:
   if is_instance_valid(handling.stage):
    handling.stage.people.shots.track(bullet,tip,spec.visual,pellet==0)
   bullet.launch_fast(dt)

func _process(_dt):
 sync_visual_state()

# Read actual equipped IDs every time: inventory transactions replace dictionaries.
# The art component owns animation; this adapter supplies equipment state through
# its existing public fields and child sprites without modifying the art script.
func sync_visual_state():
 if not is_instance_valid(visual) or not is_instance_valid(tactical):return
 var weapon:Dictionary=item()
 var s:Dictionary=arena.state.player.combat
 var spec:Dictionary=arena.weapons.get(weapon.get('definition_id',''),{})
 var plugin:Dictionary=tactical.battery()
 var definition:Dictionary=arena.inventory.definitions.get(plugin.get('definition_id',''),{})
 var attachment_type:int=['light','laser','launcher'].find(definition.get('tactical_type',''))
 var ranged:bool=spec.get('kind','')=='ranged'
 var attached:bool=ranged and attachment_type>=0 and plugin.get('container_id','')=='plugin'
 visual.aim=aim_origin().direction_to(handling.visual_target() if handling!=null else get_global_mouse_position())
 visual.moving=velocity.length()>0
 visual.charging=s.charging and ranged
 visual.dodging=s.dodge_left>0
 visual.weapon_index=spec.get('visual',0)
 visual.attachment_index=attachment_type if attached else 0
 visual.attachment.frame=8+visual.attachment_index
 visual.attachment.visible=attached
 var active:bool=weapon.get('tactical_enabled',false) and (attachment_type==2 or plugin.get('energy',0.0)>0.0)
 visual.attachment.self_modulate=Color.WHITE if active else Color(0.65,0.65,0.65)
 visual.weapon.visible=not weapon.is_empty()
 visual.arm.visible=not weapon.is_empty()
 visual.battery.visible=visual.charging
func _draw():
 if arena==null:return
 if handling==null and arena.state.player.combat.melee and cooldown>0 and arena.weapons.get(item().get('definition_id',''),{}).get('kind','')=='melee':
  var angle:float=(get_global_mouse_position()-global_position).angle()
  draw_arc(Vector2.ZERO,90,angle-0.8,angle+0.8,16,Color(0.7,0.95,1,0.4),4)
 if handling==null and not visual.has_meta("hd_actor"):
  var s:Dictionary=arena.state.player.combat
  draw_arc(get_local_mouse_position()+Vector2(0,10),12,0,PI*s.stamina/effective_config().max_stamina,24,Color.RED if s.exhausted else Color.YELLOW,2)




func receive_damage(amount:float,direction:Vector2,source:=""):
 return receive_attack({'damage':amount,'penetration':2.0,'knockback':100.0,'source':source},direction)

func receive_hostile_round(amount:float,direction:Vector2):
 return receive_damage(amount,direction,"round")

# All real hit sources share the same aftermath, including explosion self-damage.
func receive_attack(attack:Dictionary,direction:Vector2=Vector2.ZERO,self_hit:bool=false)->Dictionary:
 var state:Dictionary=arena.state
 var armor:Dictionary=state.items.get(state.player.equipment.armor,{})
 var result:Dictionary=DamageRules.hit(state.player.vitals,state.player.combat,armor,attack,effective_config(),'player',self_hit)
 if result.hp_loss>0. and state.player.vitals.hp<=0. and state.get("expedition",{}).get("active",false):
  var panel=arena.hud.inventory_panel if is_instance_valid(arena.get("hud")) else null
  var box:String=panel.box_id if is_instance_valid(panel) and panel.visible else ""
  preload("res://scripts/world/exploration/last_hit.gd").remember(state,result.hp_loss,attack.get("source",""),direction,box)
 if handling!=null:handling.impacts.hit(self,result,true)
 if arena.has_method('show_blood'):arena.show_blood(result.hp_loss,global_position,direction)
 if result.hp_loss>0:arena.emit_sfx('hit_health',global_position)
 elif result.armor_loss>0:arena.emit_sfx('hit_armor',global_position)
 if result.hp_loss>0 or result.armor_loss>0:
  var prior:=heals.size()
  DamageRules.interrupt_heals(heals)
  if handling!=null:handling.struck(heals.size()<prior,result.hp_loss>0.,direction)
  damage_taken.emit(result.hp_loss,result.armor_loss,attack.get("source",""),direction)
 if result.knockback>0:velocity+=direction*result.knockback;move_and_slide()
 return result








func cycle_weapon(offset:int):
 burst.clear()
 clear_charge_selection()
 var previous_id:String=item().get('id','')
 slot=posmod(slot-1+offset,3)+1
 ActionRules.switch_weapon(arena.state.player.combat)
 tactical.sync()
 if item().get('id','')!=previous_id:arena.emit_sfx('weapon_switch',global_position)

func toggle_weapon_charge():
 var combat:Dictionary=arena.state.player.combat
 if not combat.charging and item().is_empty():return
 clear_charge_selection()
 combat.charging=not combat.charging
 if combat.charging:burst.clear()

func clear_charge_selection():
 selected_charge_target="";selected_charge_battery="";selected_charge_parent=""

func request_inventory_charge(target_id:String,battery_id:String):
 var parent_id:String=ChargingService.installed_charge_parent(arena.state,target_id,arena.inventory.definitions)
 if not ChargingService.manual_target_allowed(arena.state,target_id,parent_id,arena.inventory.definitions):return
 if not ChargingService.manual_battery_allowed(arena.state,battery_id):return
 var target:Dictionary=arena.state.items[target_id]
 if target.energy>=target.capacity:return
 selected_charge_target=target_id
 selected_charge_battery=battery_id
 selected_charge_parent=parent_id
 arena.state.player.combat.charging=true

# 场景适配查询；默认探索/操作行为保持不变。
func collision_mask_for_action(is_dodging:bool)->int:
 return 9 if is_dodging else 13
func wireless_station_active()->bool:
 return true

func effective_config()->Dictionary:
 return growth_bridge.apply(arena.state,arena.config)




func encumbrance()->Dictionary:
 return preload('res://scripts/game/encumbrance_rules.gd').current(arena.state,arena.inventory,effective_config())
func action_stamina_factor()->float:
 var extras:Array=[]
 for key in arena.state.player.equipment:
  if key.begins_with('extra_') and arena.state.items.has(arena.state.player.equipment[key]):extras.append(arena.state.items[arena.state.player.equipment[key]])
 return encumbrance().stamina_factor*WeaponRules.extra_effects(extras,effective_config()).stamina_factor

