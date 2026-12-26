extends Control
## Display adapter installed only by the new entry. Combat state remains authoritative.
const Layout = preload("res://scripts/ui/pixel_layout.gd")
const Screen = preload("res://scripts/relay/screen.gd")
const IN_SECONDS := .14
const OUT_SECONDS := .11
# Leave room for both HUD columns and the actor's shoulders at full aim.
const EDGE_START := .75
const EDGE_LIMIT := Vector2(.47,.35)
const INK := Color("091018")
const STAMINA := Color("efd16a")
const ALERT := Color("ff7960")

var actor
var stage
var session
# Pan and field of view share a clock. On reversal, start from the displayed
# pair instead of recomputing zoom from the other end of the transition.
var lens:=Vector2(0.,1.)
var lens_from:=lens
var lens_to:=lens
var elapsed:=0.
var duration:=0.
var pan:=Vector2.ZERO
var amount := 0.0
var sampled_cursor := Vector2.ZERO
var render_cursor := Vector2.ZERO
var charge_attempt := false
var focus_lost := false
var held := false
var pending_release := {}
var feedback := ""
var notice_left := 0.0
var blocked_for := 0.
var dodge_tip_delay := 0.
var dodge_tip := false
var dodge_guide := preload("res://scripts/relay/dodge_guide.gd").new()
var warning := false
var recoil := 0.0
var spread_angle:=0.
var spread_origin:=Vector2.ZERO
var damage_flash := 0.0
var damage_color := ALERT
var impacts=preload("res://scripts/relay/impacts.gd").new()
var last_charge := false
var last_cooldown := 0.0
var was_down := false
var last_slot := 1
var last_mode := -1
var last_enabled := false
var stamina_ratio := 1.0

# 俯视场景的四面都能碰撞。默认地面模式会把贴身的另一名角色当成移动平台。
func configure_body(node:Node) -> void:
	if not node is CharacterBody2D:return
	node.motion_mode=CharacterBody2D.MOTION_MODE_FLOATING
	# 两个角色每帧都解算接触，过大的恢复边距会让站定的目标持续后移。
	node.safe_margin=.01
	if node==actor:
		# 正面顶住，稍偏向一侧就能沿轮廓移动。
		node.wall_min_slide_angle=deg_to_rad(10.)

func _ready() -> void:
	for child in actor.arena.get_children():configure_body(child)
	actor.arena.child_entered_tree.connect(configure_body)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_physics_priority = 80
	get_window().focus_exited.connect(blur)
	get_window().focus_entered.connect(refocus)
	# A new actor can appear while the previous scene still owned a press.
	held = pointer_down()
	capture_keys()
	if DisplayServer.get_name() != "headless" and not get_window().has_focus(): blur()
	last_slot = actor.slot
	last_charge = actor.arena.state.player.combat.charging
	actor.camera.zoom = Vector2.ONE * Layout.world_scale()
	actor.camera.force_update_scroll()

func blur() -> void:
	actor.burst.clear()
	throw_map=""
	focus_lost = true
	held = true
	actor.sprint_latched = false
	reset_lens()
	queue_redraw()

func refocus() -> void:
	capture_keys()
	held = pointer_down()
	focus_lost = false

const FieldTools=preload("res://scripts/world/maps/field_tools.gd")
var throw_map:=""
var throw_kind:="rattle"

func prepare_throw(kind:="rattle"):
	var a=actor.arena
	if not a.state.expedition.get("active",false):
		hint("出门后才能投掷",true)
		return
	if kind not in FieldTools.Types:return
	var title:String=a.inventory.definitions[kind].name
	if a.inventory.count(a.state,kind,"bag")<1:
		throw_map=""
		hint("背包里没有"+title,true)
		return
	actor.burst.clear()
	throw_map=a.loaded_map if throw_map.is_empty() or throw_kind!=kind else ""
	throw_kind=kind
	held=pointer_down()
	if not throw_map.is_empty():hint(title+"  ·  左键投出  ·  右键取消",false,1.8)
	else:notice_left=0.

func _input(event: InputEvent) -> void:
	if not throw_map.is_empty() and event.is_pressed() and not event.is_echo():
		if focus_lost or session.interface_open() or actor.arena.loaded_map!=throw_map:
			throw_map=""
		elif event.is_action_pressed("fire") or event.is_action_pressed("aim"):
			if event.is_action_pressed("fire") and not FieldTools.toss(actor.arena,actor.get_global_mouse_position(),throw_kind):
				hint("落点太远或被挡住了",true)
			else:
				throw_map=""
				notice_left=0.
			held=true
			get_viewport().set_input_as_handled()
			return
		elif event.is_action_pressed("dodge") or event.is_action_pressed("weapon_next") or event.is_action_pressed("weapon_previous"):
			throw_map=""
	# A release and new press may both arrive between two physics ticks.
	if focus_lost or event.is_pressed(): return
	if held and (event.is_action_released("fire") or event.is_action_released("aim")) and not pointer_down():
		held = false
	if pending_release.is_empty(): return
	for action in pending_release.keys():
		if event.is_action_released(action): pending_release.erase(action)

func capture_keys() -> void:
	pending_release.clear()
	for action in [&"move_left",&"move_right",&"move_up",&"move_down",&"sprint"]:
		if Input.is_action_pressed(action): pending_release[action] = true

func movement() -> Vector2:
	if focus_lost: return Vector2.ZERO
	# Keep fresh directions responsive even while a previous key is still down.
	if not pending_release.is_empty():
		for action in pending_release.keys():
			if not Input.is_action_pressed(action): pending_release.erase(action)
		if not pending_release.is_empty():
			return Vector2(strength(&"move_right") - strength(&"move_left"),
					strength(&"move_down") - strength(&"move_up")).limit_length()
	return Input.get_vector(&"move_left",&"move_right",&"move_up",&"move_down")

func strength(action: StringName) -> float:
	return 0. if pending_release.has(action) else Input.get_action_strength(action)

func can_sprint() -> bool:
	return not focus_lost and not pending_release.has(&"sprint")

func pointer_down() -> bool:
	return Input.is_action_pressed("fire") or Input.is_action_pressed("aim")

func capture_pointer() -> void:
	held = true

func gate(ui: bool) -> bool:
	var down := pointer_down()
	if ui or focus_lost or session.interface_open():
		throw_map=""
		held = down
		return true
	if not down: held = false
	if not throw_map.is_empty() and actor.arena.loaded_map!=throw_map:throw_map=""
	return held or not throw_map.is_empty()

static func lead(mouse: Vector2, viewport: Vector2) -> Vector2:
	# Preserve the center-to-cursor ray. Ease out near edges, even outside the window.
	var half := viewport * .5
	var delta := mouse - half
	if not delta.is_finite() or half.x <= 0 or half.y <= 0: return Vector2.ZERO
	var edge := half * EDGE_LIMIT
	var ratio := maxf(absf(delta.x / edge.x),absf(delta.y / edge.y))
	if ratio <= EDGE_START: return delta
	var span := 1. - EDGE_START
	return delta * ((EDGE_START + span * tanh((ratio - EDGE_START) / span)) / ratio)

func reset_lens():
	amount=0.
	lens=Vector2(0.,1.)
	lens_to=lens
	duration=0.
	pan=Vector2.ZERO

func update_lens(dt:float,aiming:bool,ratio:float,quick_sight:=false):
	# Include the sight's reach in the transition, so a swap never jumps the camera.
	var reach:=.75 if quick_sight else 1.
	var target:=Vector2(reach,ratio) if aiming else Vector2(0.,1.)
	if not lens_to.is_equal_approx(target):
		lens_from=lens
		lens_to=target
		elapsed=0.
		var full:=reach if aiming else 1.
		var distance:=maxf(absf(target.x-lens.x)/full,absf(target.y-lens.y)*4.)
		var enter:=IN_SECONDS*(.7 if quick_sight else 1.)
		duration=(enter if aiming else OUT_SECONDS)*clampf(sqrt(distance),.38,1.)
	elapsed+=dt
	if elapsed>=duration:lens=lens_to
	else:lens=lens_from.lerp(lens_to,smoothstep(0.,duration,elapsed))
	amount=lens.x

func frame(dt: float, aiming: bool, target_zoom: float, blocked: bool, quick_sight:=false) -> void:
	var normal:=Layout.world_scale()
	if blocked:reset_lens()
	else:update_lens(dt,aiming,target_zoom/normal,quick_sight)
	var zoom:=normal*lens.y
	var view:=get_viewport()
	actor.camera.zoom=Vector2.ONE*zoom
	sampled_cursor=view.get_mouse_position()
	var target:=lead(sampled_cursor,view.get_visible_rect().size)
	# Keep the cursor immediate. Ease camera travel along its current ray,
	# never carrying a previous direction past the player or the midpoint.
	if amount==0. or elapsed<=dt and lens_from.x==0.:
		pan=target
	else:
		var axis:=target.normalized()
		var length:=clampf(pan.dot(axis),0.,target.length())
		pan=(axis*length).lerp(target,1.-exp(-dt*29.))
		if pan.distance_squared_to(target)<.01:pan=target
	actor.camera.position=pan*amount/zoom

# Physics still owns the camera and decisions. Draw the reticle at the same
# pointer sample as the figure, including render frames between physics ticks.
func visual_target() -> Vector2:
	var cursor := get_viewport().get_mouse_position()
	if cursor != render_cursor:
		render_cursor = cursor
		queue_redraw()
	return actor.get_canvas_transform().affine_inverse() * render_cursor

func hint(message: String, danger := false, duration := .85) -> void:
	feedback = message
	warning = danger
	notice_left = duration

func command(event: InputEvent) -> void:
	var state: Dictionary = actor.arena.state.player.combat
	if event.is_action_pressed("dodge"):
		if state.exhausted or state.stamina <= 0: hint("力竭，等待体力恢复",true)
		elif state.dodge_cooldown > 0: hint("闪避冷却  %.1f 秒" % state.dodge_cooldown,true,.52)
	elif event.is_action_pressed("tactical") and actor.tactical.battery().is_empty():
		hint("未安装装置",true)
	elif event.is_action_pressed("charge"):
		# Multiple presses can arrive before the physics step resolves the last request.
		charge_attempt = false
		if state.charging: hint("充电停止")
		elif actor.item().is_empty(): hint("当前槽位为空",true)
		elif actor.item().capacity <= 0: hint("当前装备无需充电")
		elif actor.item().energy >= actor.item().capacity: hint("电容已满")
		else: charge_attempt = true
	elif event.is_action_pressed("sprint") and state.exhausted:
		hint("力竭，等待体力恢复",true)

var incoming:=Vector2.ZERO
var volley_serial:=0
var last_shot:=0

func next_volley()->int:
	volley_serial+=1
	return volley_serial

func struck(interrupted:bool, hp_lost:bool, direction:=Vector2.ZERO) -> void:
	incoming=-direction.normalized()
	damage_color = ALERT if hp_lost else Screen.ICE
	damage_flash = .2
	if interrupted: hint("治疗中断",true)

func _physics_process(dt: float) -> void:
	if not impacts.events.is_empty():impacts.tick(dt)
	var fx=impacts.fx
	fx.dim=session.preferences.get_value("video","low_flash",false)
	fx.reduced=session.preferences.get_value("video","low_particles",false)
	if not fx.contacts.is_empty():fx.tick(dt,actor.arena)
	sync_actions(dt,held or focus_lost or not throw_map.is_empty() or session.interface_open())

# 在玩家移动结算后看本帧的真实接触。贴墙、沿敌人侧面滑过或视野外都不提示。
func pressed_against_enemy() -> bool:
	if actor.get_slide_collision_count()==0 or actor.get_real_velocity().length_squared()>225.: return false
	var direction:=movement()
	if direction.length_squared()<.25: return false
	for i in actor.get_slide_collision_count():
		var hit:KinematicCollision2D=actor.get_slide_collision(i)
		if hit.get_normal().dot(direction)>-.8: continue
		var body=hit.get_collider()
		if is_instance_valid(body) and body in actor.arena.targets and actor.arena.enemy_visible_to_player(body):
			return true
	return false

func update_dodge_tip(dt:float, blocked:bool, state:Dictionary) -> void:
	dodge_tip_delay=maxf(0.,dodge_tip_delay-dt)
	if blocked or notice_left>0 or actor.arena.hud.opened or actor.progression_ui_blocked \
			or state.dodge_left>0 or state.dodge_cooldown>0 or state.exhausted or state.stamina<=0 \
			or not actor.arena.has_method("enemy_visible_to_player") or not actor.arena.state.expedition.get("active",false) \
			or not pressed_against_enemy():
		dodge_tip=false
		dodge_guide.next_check=0.
		blocked_for=0.
		return
	blocked_for+=dt
	if blocked_for>=1.75:
		dodge_tip=false
	elif blocked_for>=.35 and (dodge_tip or dodge_tip_delay<=0.):
		if blocked_for<dodge_guide.next_check:return
		dodge_guide.direction=dodge_guide.choose(actor,movement(),dt)
		dodge_guide.next_check=blocked_for+.1
		if not dodge_tip and dodge_guide.direction!=Vector2.ZERO:dodge_tip_delay=12.
		dodge_tip=dodge_guide.direction!=Vector2.ZERO

func sync_actions(dt: float, blocked: bool) -> void:
	var state: Dictionary = actor.arena.state.player.combat
	var current: Dictionary = actor.item()
	var spec: Dictionary = actor.arena.weapons.get(current.get("definition_id",""),{})
	notice_left = maxf(0.,notice_left-dt)
	recoil = maxf(0.,recoil-dt*11.)
	damage_flash = maxf(0.,damage_flash-dt)
	stamina_ratio = clampf(float(state.stamina)/actor.effective_config().max_stamina,0.,1.)
	var switched: bool = last_slot != actor.slot
	if switched:
		var name_text := "空槽位" if current.is_empty() else str(preload("res://scripts/content/catalog.gd").item_name(current.definition_id))
		hint("%d  /  %s" % [actor.slot,name_text],current.is_empty(),.62)
		last_slot = actor.slot
	elif actor.tactical.enabled != last_enabled and actor.tactical.mode == last_mode and last_mode >= 0:
		hint(["照明","指示器","范围装置"][last_mode] + ("开启" if actor.tactical.enabled else "关闭"))
	if state.charging and not last_charge: hint("充电中",false,.5)
	if charge_attempt and not state.charging and not switched and not current.is_empty():
		if current.energy >= current.capacity: hint("电容已满")
		else: hint("没有可用的电池",true)
	charge_attempt = false
	if last_charge and not state.charging and not switched and feedback == "充电中":
		hint("充电结束")
	last_mode = actor.tactical.mode
	last_enabled = actor.tactical.enabled
	last_charge = state.charging
	var down := Input.is_action_pressed("fire") and not blocked
	if actor.cooldown > last_cooldown or actor.shot_serial!=last_shot:
		recoil = 1.0
		last_shot=actor.shot_serial
	elif down and not was_down:
		if current.is_empty(): hint("空槽位   Q / E 切换",true)
		elif state.charging: hint("充电中   R 停止",true)
		elif state.dodge_left > 0: hint("闪避中",false,.26)
		elif actor.cooldown > 0: hint("动作冷却中",false,.3)
		elif current.get("durability",0) <= 0: hint("装备损坏",true)
		elif actor.tactical.enabled and actor.tactical.mode == 2:
			if actor.tactical.flight > 0: hint("装置仍在生效",true)
			else: hint("装置电量不足",true)
		elif state.exhausted and spec.get("kind","") == "melee": hint("力竭，等待体力恢复",true)
		elif current.get("energy",0) < spec.get("energy_cost",0) and spec.get("kind","") == "ranged":
			hint("电容不足   R 充电",true)
	was_down = down
	last_cooldown = actor.cooldown
	update_dodge_tip(dt,blocked,state)
	queue_redraw()

static func notice_position(foot:Vector2,width:float) -> Vector2:
	# Clear the watch banner above, shortcut slots below, and both side panels.
	var x:=clampf(foot.x-width*.5,311.,969.-width)
	return Vector2(x,foot.y-116. if foot.y>=252. else foot.y+27.).round()

func notice_rect(foot:Vector2,factor:float)->Rect2:
	var px:=maxi(17,ceili(10./factor))
	var width:=ceilf(Screen.headline().get_string_size(feedback,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)+26.
	return Rect2(notice_position(foot,width),Vector2(width,36))

func tick_mark(center:Vector2,axis:Vector2,gap:float,length:float,color:Color,weight:=2.):
	var start:=center+axis*gap
	var end:=start+axis*length
	draw_line(start-axis,end+axis,INK,weight+2.)
	draw_line(start,end,color,weight)

# Project the two limiting directions onto the perpendicular through the
# cursor. Measure after camera zoom, then convert to the HUD's drawing units.
func spread_radius(cursor:Vector2)->float:
	var source:Vector2=actor.get_canvas_transform()*spread_origin
	return source.distance_to(cursor)*tan(spread_angle)

# The four inner edges mark the projected spread. Leave the pointer visible
# even for a shot with less than four HUD pixels of spread.
static func reticle_gap(radius:float)->float:
	return maxf(4.,radius)

func reticle(center:Vector2,aiming:bool,spec:Dictionary,gap:float):
	var color:=Screen.ICE if aiming else Screen.PAPER
	var kind:int=spec.get("visual",-1) if spec.get("kind","")=="ranged" else -1
	if kind>=0:
		color=color.lerp(Color.WHITE,.4*recoil)
		var weight:=1.5 if kind==2 else 2.
		for axis in [Vector2.UP,Vector2.DOWN]:
			tick_mark(center,axis,gap,12.,color,weight)
		for axis in [Vector2.LEFT,Vector2.RIGHT]:
			if spec.get("pattern","")=="pulse":
				for k in 3:tick_mark(center,axis,gap+6.*k,4.,color,weight)
				continue
			tick_mark(center,axis,gap,18. if kind==2 else 12.,color,weight)
			if spec.get("pattern","")=="arc":
				for sign_y in [-1.,1.]:
					tick_mark(center+axis*(gap+9.),Vector2(axis.x,sign_y).normalized(),0.,7.,color,weight)
				continue
			if spec.has("through"):
				for step in [6.,11.,16.]:
					tick_mark(center+axis*(gap+step),Vector2.DOWN,-4.,2.5,color,1.5)
				continue
			match kind:
				1:
					# Square ends distinguish the wider pattern without side arcs.
					tick_mark(center+axis*(gap+11.),Vector2.UP,-4.,8.,color)
				2:
					for distance in [6.,12.]:
						var mark:Vector2=center+axis*(distance+gap)
						tick_mark(mark,Vector2.UP,-2.,6. if distance==6. else 4.,color,weight)
	elif spec.get("kind","")=="melee":
		for side in [-1.,1.]:
			tick_mark(center+Vector2.UP*6.,Vector2(side,1.).normalized(),0.,7.,color)
	draw_rect(Rect2(center-Vector2(2,2),Vector2(4,4)),INK)
	draw_rect(Rect2(center-Vector2.ONE,Vector2(2,2)),Screen.AMBER if kind==2 else color)

func stamina_segment(pos:Vector2,start:float,span:float,fill:float,tint:Color):
	draw_arc(pos,22.,start,start+span,24,INK,4.5,true)
	if fill>.001:draw_arc(pos,22.,start,start+span*fill,24,tint,2.,true)

func draw_stamina(cursor:Vector2,exhausted:bool,split:bool):
	var pos:=cursor+Vector2.DOWN*5.
	var tint:=ALERT if exhausted else STAMINA
	if split:
		# A fixed center channel keeps the lower arm intact as the gap changes.
		stamina_segment(pos,PI*.5-.90,.68,minf(stamina_ratio*2.,1.),tint)
		stamina_segment(pos,PI*.5+.22,.68,maxf(stamina_ratio*2.-1.,0.),tint)
		if exhausted:
			for side in [-1.,1.]:
				tick_mark(pos+Vector2.DOWN*16.,Vector2.RIGHT*side,5.,7.,ALERT,3.)
	else:
		stamina_segment(pos,PI*.5-.69,1.38,stamina_ratio,tint)
		if exhausted:
			draw_line(pos+Vector2(-7,16),pos+Vector2(7,16),INK,6.)
			draw_line(pos+Vector2(-7,16),pos+Vector2(7,16),ALERT,3.)

func _draw() -> void:
	if not is_instance_valid(actor) or focus_lost or session.interface_open() or session.mounting or actor.arena.hud.opened: return
	var state: Dictionary = actor.arena.state.player.combat
	var factor := Layout.ui_scale(size)
	var cursor := render_cursor
	var foot: Vector2 = actor.get_global_transform_with_canvas().origin
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*factor)
	cursor /= factor
	foot /= factor
	var split:=false
	if not throw_map.is_empty():
		var valid:=FieldTools.valid(actor.arena,actor.get_global_mouse_position())
		var mark:=Screen.ICE if valid else ALERT
		draw_texture_rect(preload("res://scripts/relay/supplies.gd").icon(throw_kind),Rect2(cursor+Vector2(13,-31),Vector2(24,24)),false)
		for side in [-1,1]:
			if valid:tick_mark(cursor,Vector2(side,0),5.,9.,mark,2.)
			else:tick_mark(cursor,Vector2(1,side).normalized(),-8.,16.,mark,2.)
		if valid:draw_rect(Rect2(cursor-Vector2(3,3),Vector2(6,6)),mark)
	elif not (actor.tactical.enabled and actor.tactical.mode == 2):
		var spec:Dictionary=actor.arena.weapons.get(actor.item().get("definition_id",""),{})
		split=spec.get("kind","")=="ranged"
		reticle(cursor,state.aiming,spec,reticle_gap(spread_radius(render_cursor)/factor))
	draw_stamina(cursor,state.exhausted,split)
	if damage_flash > 0:
		var arc:=PI if incoming.is_zero_approx() else .68
		draw_arc(foot+Vector2.UP*27,34,incoming.angle()-arc,incoming.angle()+arc,32,Color(damage_color,damage_flash*(2. if impacts.fx.dim else 4.)),3.)
	if notice_left <= 0: return
	var font := Screen.headline()
	var text_size := maxi(17,ceili(10./factor))
	var notice:=notice_rect(foot,factor)
	var origin:=notice.position
	var width:=notice.size.x
	var alpha := minf(1.,notice_left*9.)
	draw_rect(notice,Color(INK,alpha*.92))
	draw_string(font,origin+Vector2(0,24),feedback,HORIZONTAL_ALIGNMENT_CENTER,width,text_size,Color(ALERT if warning else Screen.PAPER,alpha))
