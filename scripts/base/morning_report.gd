extends RefCounted
## Compare the locked defense roster with the settled world, before production.
## Never reconstruct individual combat events from an automatic result.
static func capture(s:Dictionary, night:Dictionary, outcome:Dictionary, complete:bool) -> Dictionary:
	var snapshot:Dictionary = night.snapshot
	var start:Dictionary = snapshot.base
	var end:Dictionary = s.base
	var report := {
		"id":snapshot.id,"day":int(s.day),"mode":night.mode,"held":outcome.held,
		"converted":night.mode=="manual" and not complete,
		"downed":s.get("player",{}).get("vitals",{}).get("hp",1)<=0,
		"before":float(start.energy_store.energy),"after":float(end.energy_store.energy),
		"automatic":float(outcome.get("energy_spent",0)),
		"damage":[],"guards":[],"fallen":0
	}
	if snapshot.has("drive"):
		report.drive=snapshot.drive.duplicate(true)
		report.drive.shots=int(night.get("drive_shots",0))
		report.drive.spent=float(night.get("drive_spent",0.))
		report.drive.destroyed=not preload("res://scripts/base/turret_drive.gd").can_fit(end,report.drive.tower)
	if night.has("signals"): report.signals = night.signals.duplicate(true)
	if start.has("shield") and end.has("shield"):
		report.shield = {"before":start.shield.energy,"after":end.shield.energy}
	for id in start.buildings:
		var building:Dictionary = start.buildings[id]
		var finished:Dictionary = end.buildings.get(id,{})
		if building.durability<=0 or finished.get("durability",0)>=building.durability: continue
		report.damage.append({"id":id,"type":building.type,"before":building.durability,
			"after":finished.get("durability",0),"cell":building.get("cell",[]).duplicate()})
	report.damage.sort_custom(func(a,b):return a.before-a.after>b.before-b.after)
	for guard in start.get("residents",[]):
		if guard.get("hp",0)<=0: continue
		var state := "unknown"
		for person in end.get("residents",[]):
			if person.id!=guard.id: continue
			state = "dead" if person.hp<=0 else "alive"
			if state=="dead": report.fallen+=1
			break
		report.guards.append({"id":guard.id,"state":state})
	return report

static func current(s:Dictionary) -> Dictionary:
	var report:Dictionary = s.get("cycle",{}).get("last_report",{})
	if report.is_empty() or not report.held or s.day!=report.day+1: return {}
	if not s.cycle.results.has(report.id): return {}
	return report

static func locate(s:Dictionary,hit:Dictionary) -> Dictionary:
	var b:Dictionary = s.base.buildings.get(hit.id,{})
	return b if b.get("type")==hit.type else {}
