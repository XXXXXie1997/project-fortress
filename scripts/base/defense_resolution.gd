class_name DefenseResolution
extends RefCounted
const MIN_ATTACK_ROLL:=0.85
const MIN_DEFEAT_DAMAGE:=0.5
var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/threat.json"))
func capture(s: Dictionary, enemy_power: float, id: String) -> Dictionary:
	var weights := {}
	for key in s.base.buildings:
		var b: Dictionary = s.base.buildings[key]
		weights[key] = config.core_weight if b.type in ["warehouse", "generator"] else config.normal_weight
	return {"id":id,"base":s.base.duplicate(true),"enemy_power":enemy_power,"weights":weights,"rng_state":s.rng_state}
func evaluate(snapshot: Dictionary) -> Dictionary:
	var base: Dictionary = snapshot.base
	var raw := 0.0
	var station := false
	for b in base.buildings.values():
		if b.durability <= 0: continue
		if b.type == "warehouse": station = true
		if b.type == "turret": raw += float(config.turret_power)
	for r in base.get("residents", []):
		if r.get("hp", 0) > 0: raw += float(r.get("power", config.resident_power))
	var usable := float(base.energy_store.energy) if station else 0.0
	var unit_cost:=float(config.energy_per_power)
	var tower:String=snapshot.get("drive",{}).get("tower","")
	if not tower.is_empty() and preload("res://scripts/base/turret_drive.gd").can_fit(base,tower):
		var boosted:float=config.turret_power*config.drive.power_ratio
		raw+=boosted-float(config.turret_power)
		unit_cost*=1.+(float(config.drive.cost_ratio)-1.)*boosted/raw
	var power := minf(raw, usable / unit_cost)
	var ratio := power / maxf(0.01, float(snapshot.enemy_power))
	var score:={"power":power,"raw_power":raw,"energy":usable,"rating":"advantage" if ratio >= 1.2 else ("critical" if ratio >= 0.8 else "weak")}
	if not tower.is_empty():score.unit_cost=unit_cost
	return score
# Independent of the win roll. Previewing this figure never resolves a battle.
func automatic_cost(snapshot: Dictionary, assessment: Dictionary) -> float:
	return minf(float(snapshot.base.energy_store.energy), minf(assessment.power, snapshot.enemy_power) * float(assessment.get("unit_cost",config.energy_per_power)))

func resolve(snapshot: Dictionary) -> Dictionary:
	var out := snapshot.duplicate(true)
	var assessment := evaluate(snapshot)
	var rng := RandomNumberGenerator.new()
	rng.state = int(snapshot.rng_state)
	var winning: bool = assessment.rating == "advantage" or assessment.power >= snapshot.enemy_power * rng.randf_range(MIN_ATTACK_ROLL, 1.15)
	var spent := automatic_cost(snapshot,assessment)
	out.base.energy_store.energy -= spent
	var destroyed: Array = []
	# 护盾是独立耐久；仅消耗已有护盾，不从能源站自动补充。
	if out.base.has("shield"):
		out.base.shield.energy = maxf(0.0, float(out.base.shield.get("energy", 0)) - float(snapshot.enemy_power))
	for id in out.weights:
		# 异常恢复缺失实例仍在固定分母中算完全损毁，不创造替代实例。
		if not out.base.buildings.has(id):
			destroyed.append(id)
			continue
		var b: Dictionary = out.base.buildings[id]
		if b.durability <= 0: continue
		var damage := float(b.maximum) * (rng.randf_range(0.0, 0.03) if winning else rng.randf_range(MIN_DEFEAT_DAMAGE, 1.0))
		b.durability = maxf(minf(float(b.durability), 1.0) if winning else 0.0, float(b.durability) - damage)
		if b.durability == 0: destroyed.append(id)
	var dead: Array = []
	for r in out.base.get("residents", []):
		if r.get("hp", 0) <= 0: continue
		if not winning and rng.randf() < 0.5:
			r.hp = 0
			dead.append(r.id)
		else: r.hp = r.get("max_hp", r.hp)
	out.rng_state = str(rng.state)
	out.result = {"energy_spent":spent,"destroyed":destroyed,"dead":dead,"held":not lost(out),"loot":config.loot.duplicate(true)}
	return out
func lost(snapshot: Dictionary) -> bool:
	return _loss_threshold(snapshot,0.)

# 仅在自动防守连最低强度都打不过、且最小战损也足以失守时预警。
# 不读取随机序列，不把本次预计战损计入当前基地损毁。
func automatic_collapse(snapshot:Dictionary, assessment:Dictionary)->bool:
	if assessment.rating=="advantage" or assessment.power>=snapshot.enemy_power*MIN_ATTACK_ROLL:return false
	return _loss_threshold(snapshot,MIN_DEFEAT_DAMAGE)

func _loss_threshold(snapshot:Dictionary, damage_floor:float)->bool:
	var total := 0.0
	var damage := 0.0
	for id in snapshot.weights:
		var weight := float(snapshot.weights[id])
		total += weight
		var building:Dictionary=snapshot.base.buildings.get(id,{})
		if building.is_empty() or building.durability<=0 or (damage_floor>0 and building.durability<=building.maximum*damage_floor):
			damage += weight
	return total > 0 and damage / total >= float(config.loss_threshold)

# Presentation only. Frozen night weights are paired with CURRENT buildings.
func warning_state(s: Dictionary) -> Dictionary:
	var weights:Dictionary={}
	var frozen:Dictionary=s.get("cycle",{}).get("night",{}).get("snapshot",{})
	if s.get("phase","")=="night" and frozen.has("weights"):
		weights=frozen.weights.duplicate()
	else:
		for id in s.base.buildings:
			weights[id]=config.core_weight if s.base.buildings[id].type in ["warehouse","generator"] else config.normal_weight
	var total:=0.0
	var destroyed:=0.0
	for id in weights:
		total+=float(weights[id])
		if not s.base.buildings.has(id) or s.base.buildings[id].durability<=0:destroyed+=float(weights[id])
	var fraction:=destroyed/total if total>0 else 0.0
	var threshold:float=float(config.loss_threshold)
	return {"visible":total>0 and fraction>=threshold*float(config.get("warning_threshold_fraction",0.75)),"destroyed_weight":destroyed,"total_weight":total,"fraction":fraction,"threshold_reached":total>0 and fraction>=threshold}
