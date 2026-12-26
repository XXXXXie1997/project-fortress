class_name WeaponRules
extends RefCounted

# Only a part attached to this gun affects it. Loose copies in the bag do not.
static func fitted(items: Dictionary, gun: Dictionary, slot: String, definition: String) -> bool:
	var part: Dictionary = items.get(gun.get("plugins",{}).get(slot,""),{})
	return part.get("container_id","") == "plugin" and part.definition_id == definition

static func part(items: Dictionary, definitions: Dictionary, gun: Dictionary, slot: String) -> Dictionary:
	var piece:Dictionary=items.get(gun.get("plugins",{}).get(slot,""),{})
	if piece.get("container_id","")!="plugin":return {}
	var definition:Dictionary=definitions.get(piece.definition_id,{})
	return definition if definition.get("slot","")==slot else {}

static func fitted_precision(items:Dictionary,definitions:Dictionary,gun:Dictionary,aiming:bool)->float:
	var factor:=1.-float(part(items,definitions,gun,"muzzle").get("spread_reduction",0.))
	if aiming:factor*=1.-float(part(items,definitions,gun,"scope").get("aim_reduction",0.))
	return factor

static func spread(weapon: Dictionary, bloom: float, moving: bool, aiming: bool, precision_factor: float = 1.0, ring: bool = false) -> float:
	var base: float = weapon.base_spread * maxf(0.0, precision_factor)
	var extra: float = weapon.move_spread if moving else 0.0
	if ring:
		if moving: extra *= 1.35
		else: base *= 0.75
	return base * (weapon.aim_factor if aiming else 1.0) + extra + bloom

static func recover_bloom(bloom: float, weapon: Dictionary, dt: float, paused: bool = false) -> float:
	return bloom if paused else maxf(0.0, bloom - weapon.bloom_recovery * maxf(0.0, dt))

static func after_shot(bloom: float, weapon: Dictionary) -> float:
	return minf(weapon.max_bloom, bloom + weapon.bloom_per_shot)

static func durability_factor(item: Dictionary, weapon: Dictionary) -> float:
	if item.get("durability", 0.0) <= 0.0:
		return 0.0
	return clampf(weapon.get("degraded_factor", 1.0), 0.0, 1.0) if item.durability < weapon.get("degrade_threshold", 0.0) else 1.0

# Call once after an attack is accepted, never per projectile or victim.
static func wear_after_attack(item: Dictionary, weapon: Dictionary, cfg: Dictionary) -> void:
	var wear: float = weapon.get("durability_wear", cfg.get("melee_durability_wear" if weapon.get("kind", "") == "melee" else "ranged_durability_wear", 0.0))
	item.durability = maxf(0.0, item.get("durability", 0.0) - maxf(0.0, wear))

static func attack_parameters(item: Dictionary, weapon: Dictionary) -> Dictionary:
	if item.get("durability", 0.0) <= 0.0:
		return {}
	var cost: float = weapon.get("energy_cost", 0.0)
	var powered: bool = item.get("energy", 0.0) >= cost
	if weapon.kind == "ranged" and not powered:
		return {}
	var damage: float = weapon.damage
	if weapon.kind == "melee" and powered:
		damage += weapon.get("energy_bonus", 0.0)
	var factor:=durability_factor(item, weapon)
	var params:={"damage": damage * factor, "energy_cost": cost if powered else 0.0, "penetration": weapon.penetration, "knockback": weapon.knockback}
	if powered and cost>0. and weapon.has("rear_energy_bonus"):
		params.rear_damage=(weapon.damage+weapon.rear_energy_bonus)*factor
	return params

# Read-only projection. ChargingService owns passive energy drain.
static func extra_effects(items: Array, cfg: Dictionary) -> Dictionary:
	var effects := {"brightness": 0.0, "stamina_factor": 1.0, "precision_factor": 1.0}
	for item: Dictionary in items:
		if item.get("energy", 0.0) <= 0.0:
			continue
		if item.energy <= 0.0:
			continue
		match item.definition_id:
			"nightvision": effects.brightness = cfg.night_brightness
			"exoskeleton": effects.stamina_factor = cfg.exoskeleton_factor
			"aim_assist": effects.precision_factor = cfg.aim_assist_factor
	return effects


