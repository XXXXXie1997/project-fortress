extends Control
## Display adapter installed only by the new entry. Combat state remains authoritative.
const Layout = preload("res://scripts/ui/pixel_layout.gd")
const Screen = preload("res://scripts/relay/screen.gd")
const IN_SECONDS := .16
const OUT_SECONDS := .135
# Leave room for both HUD columns and the actor's shoulders at full aim.
const EDGE_START := .75
const EDGE_LIMIT := Vector2(.47,.35)
const INK := Color("091018")
const STAMINA := Color("efd16a")
const ALERT := Color("ff7960")

var actor
var session
var amount := 0.0
var sampled_cursor := Vector2.ZERO
var render_cursor := Vector2.ZERO
var charge_attempt := false
var focus_lost := false
var held := false
var pending_release := {}
var feedback := ""
var notice_left := 0.0
var warning := false
var recoil := 0.0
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

func _ready() -> void:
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
	focus_lost = true
	held = true
	actor.sprint_latched = false
	amount = 0.0
	queue_redraw()

func refocus() -> void:
	capture_keys()
	held = pointer_down()
	focus_lost = false

func _input(event: InputEvent) -> void:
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
		held = down
		return true
	if not down: held = false
	return held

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

func frame(dt: float, aiming: bool, target_zoom: float, blocked: bool) -> void:
	if blocked: amount = 0.0
	else: amount = move_toward(amount,1.0 if aiming else 0.0,dt/(IN_SECONDS if aiming else OUT_SECONDS))
	var weight := smoothstep(0.,1.,amount)
	var normal := Layout.world_scale()
	var zoom := lerpf(normal,target_zoom,weight) if aiming else move_toward(float(actor.camera.zoom.x),normal,normal*dt*2.0)
	if blocked or amount == 0.: zoom = normal
	var view := get_viewport()
	actor.camera.zoom = Vector2.ONE * zoom
	sampled_cursor = view.get_mouse_position()
	actor.camera.position = lead(sampled_cursor,view.get_visible_rect().size) * weight / zoom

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

func struck(interrupted:bool, hp_lost:bool) -> void:
	damage_color = ALERT if hp_lost else Screen.ICE
	damage_flash = .2
	if interrupted: hint("治疗中断",true)

func _physics_process(dt: float) -> void:
	if not impacts.events.is_empty():impacts.tick(dt)
	sync_actions(dt,held or focus_lost or session.interface_open())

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
	if actor.cooldown > last_cooldown:
		recoil = 1.0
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
	queue_redraw()

static func notice_position(foot:Vector2,width:float) -> Vector2:
	# Clear the watch banner above, shortcut slots below, and both side panels.
	var x:=clampf(foot.x-width*.5,311.,969.-width)
	return Vector2(x,foot.y-116. if foot.y>=252. else foot.y+27.).round()

func _draw() -> void:
	if not is_instance_valid(actor) or focus_lost or session.interface_open() or session.mounting or actor.arena.hud.opened: return
	var state: Dictionary = actor.arena.state.player.combat
	var factor := Layout.ui_scale(size)
	var cursor := render_cursor
	var foot: Vector2 = actor.get_global_transform_with_canvas().origin
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*factor)
	cursor /= factor
	foot /= factor
	var tint := ALERT if state.exhausted else STAMINA
	if not (actor.tactical.enabled and actor.tactical.mode == 2):
		var gap := 9. - amount * 3. + recoil * 3.
		for axis in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
			var start: Vector2 = cursor + axis * gap
			var end: Vector2 = start + axis * 5.
			draw_line(start,end,INK,4.)
			draw_line(start,end,Screen.ICE if state.aiming else Screen.PAPER,2.)
	var arc_pos := cursor + Vector2.DOWN * 6
	draw_arc(arc_pos,13,0.,PI,28,INK,5.)
	if stamina_ratio > .001: draw_arc(arc_pos,13,0.,PI*stamina_ratio,28,tint,2.5)
	if state.exhausted:
		# Empty stamina has no filled arc. Keep the warning readable at zero.
		draw_line(arc_pos+Vector2(-7,5),arc_pos+Vector2(7,5),INK,6.)
		draw_line(arc_pos+Vector2(-7,5),arc_pos+Vector2(7,5),ALERT,3.)
	if damage_flash > 0:
		draw_arc(foot+Vector2.UP*27,34,0.,TAU,32,Color(damage_color,damage_flash*3.),2.)
	if notice_left <= 0: return
	var font := Screen.headline()
	var text_size := maxi(17,ceili(10./factor))
	var width := ceilf(font.get_string_size(feedback,HORIZONTAL_ALIGNMENT_LEFT,-1,text_size).x)+26.
	var origin := notice_position(foot,width)
	var alpha := minf(1.,notice_left*9.)
	draw_rect(Rect2(origin,Vector2(width,36)),Color(INK,alpha*.92))
	draw_string(font,origin+Vector2(0,24),feedback,HORIZONTAL_ALIGNMENT_CENTER,width,text_size,Color(ALERT if warning else Screen.PAPER,alpha))
