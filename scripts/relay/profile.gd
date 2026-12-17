extends HBoxContainer
## The world keeps running behind this page. Keep the character readings live.
const Screen = preload("res://scripts/relay/screen.gd")
const Layout = preload("res://scripts/relay/blueprints.gd")
const Works = preload("res://scripts/relay/works.gd")
const Badge = preload("res://scripts/relay/insignia.gd")
const Gear = preload("res://scripts/relay/supplies.gd")
const Catalog = preload("res://scripts/content/catalog.gd")
const Dim := Color("aec1bb")
var readings := {}
var layout := Layout.new()
var arena
var actor
var armor_icon:TextureRect
var elapsed := 0.0
var shown_hp := -1

func setup(shell):
	arena = shell.arena
	actor = arena.player
	add_theme_constant_override("separation",14)
	var left := layout.plate(self, Vector2(294,410))
	var right := layout.plate(self, Vector2(576,410))
	if arena.has_node("Compound"):
		layout.stage = arena.management.facility_layout.stage
	else:
		layout.stage = arena.geometry.scenery.stage
	layout.art(left, "hero", false, 202)
	readings.level = layout.line(left, "", Screen.PAPER, 22, true)
	readings.xp = layout.line(left, "", Dim)
	readings.points = layout.line(left, "", Screen.AMBER, 18)
	readings.run = layout.line(left, "", Dim, 16)
	measure(right, "hp", "生命", Badge.icon("vitality"))
	measure(right, "stamina", "体力", Badge.icon("stamina"))
	armor_icon = measure(right, "armor", "防护", Gear.icon("armor_basic"))
	measure(right, "weight", "负重", Gear.icon("backpack_small"))
	measure(right, "accuracy", "精准", Badge.icon("accuracy"))
	measure(right, "stealth", "潜行", Badge.icon("stealth"))
	measure(right, "speed", "应激", Badge.icon("hurt_speed"))
	readings.status = layout.line(right, "", Screen.AMBER, 16)
	update_readings()

func measure(host:Control, key:String, title:String, icon:Texture2D) -> TextureRect:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	host.add_child(row)
	Works.badge(row, icon, 40)
	var caption := layout.line(row, title, Screen.PAPER, 18, true)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.custom_minimum_size.x = 60
	var label := layout.line(row, "", Dim)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	readings[key] = label
	return row.get_child(0)

func _process(dt:float):
	if not is_visible_in_tree() or not is_instance_valid(actor): return
	elapsed += dt
	if elapsed >= 0.1 or ceili(arena.state.player.vitals.hp)!=shown_hp:
		elapsed = 0
		update_readings()

func update_readings():
	var s:Dictionary = arena.state
	var player:Dictionary = s.player
	var stats:Dictionary = player.vitals
	var combat:Dictionary = player.combat
	var growth:PlayerGrowth = actor.growth_bridge.growth
	var g := growth.snapshot(s)
	var effects := growth.effects(s)
	readings.run.text = "第 %d 轮    /    第 %d 天" % [s.run_number, s.day]
	readings.level.text = "幸存者    /    等级 %d" % g.level
	readings.xp.text = "累计经验    %d" % g.xp
	readings.points.text = "可用天赋点    %d" % g.points
	shown_hp = ceili(stats.hp)
	readings.hp.text = "%d / %d    体魄加成 +%d" % [shown_hp, stats.max_hp, effects.max_hp_bonus]
	var maximum:float = player.get("growth_baseline", {}).get("max_stamina", arena.config.max_stamina)
	readings.stamina.text = "%d / %d    耐力加成 +%d" % [ceili(combat.stamina), maximum+effects.max_stamina_bonus, effects.max_stamina_bonus]
	var armor:Dictionary = s.items.get(player.equipment.armor,{})
	if armor.is_empty():
		armor_icon.texture = null
		readings.armor.text = "未穿戴护甲"
	else:
		armor_icon.texture = Gear.icon(armor.definition_id)
		var cap:int = arena.inventory.definitions[armor.definition_id].durability
		readings.armor.text = "%s    耐久 %d / %d" % [Catalog.item_name(armor.definition_id), ceili(armor.durability), cap]
	var load:float = arena.inventory.weight(s, "bag")
	var factor:float = preload("res://scripts/game/encumbrance_rules.gd").current(s,arena.inventory,arena.config).speed_factor
	readings.weight.text = "%.1f / %.1f kg    负重减速 %d%%" % [load, s.containers.bag.maximum_weight, roundi(100*(1-factor))]
	readings.accuracy.text = "基础散布降低 %d%%" % roundi(effects.base_spread_reduction*100)
	readings.stealth.text = "视觉警觉积累减慢 %d%%" % roundi((1-effects.alert_accumulation_multiplier)*100)
	readings.speed.text = "未学习" if not effects.hurt_speed_enabled else "损失生命后移速提高 %d%%，持续 %d 秒" % [roundi((effects.hurt_speed_multiplier-1)*100),effects.hurt_speed_duration]
	var states := PackedStringArray()
	if combat.exhausted: states.append("力竭")
	if not actor.heals.is_empty(): states.append("治疗中")
	if combat.hurt_boost>0: states.append("应激加速中")
	if not armor.is_empty() and armor.durability <= 0: states.append("护甲已损坏")
	readings.status.text = "    /    ".join(states) if not states.is_empty() else "行动状态正常"
