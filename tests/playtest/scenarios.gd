extends RefCounted
## 单人观察用的可复现起点。只供独立试玩进程调用。
const Session = preload("res://scripts/game/session/session_coordinator.gd")
const Records = preload("res://scripts/game/session/field_records.gd")
const Receiver = preload("res://scripts/base/night_receiver.gd")
const Seed := 514
const Cases := ["P01","P02","P03","P04","P05"]

static func schedule(person:int, task:String, turn:int) -> String:
	if person < 1 or person > 6 or task not in Cases or turn not in [1,2]: return ""
	var code := task + ("A" if person%2 == turn%2 else "B")
	if task == "P02":
		code += "-day" if (person in [1,2,5]) == (turn==1) else "-night"
	return code

static func folder() -> String:
	return "user://playtest/"+Crypto.new().generate_random_bytes(16).hex_encode()

static func prepare(c:Session, code:String) -> bool:
	# 绝不覆盖已有目录。先固化清晨起点，再通过常规事务推进时段。
	if c.saver.root.get_base_dir() != ProjectSettings.globalize_path("user://playtest") or DirAccess.dir_exists_absolute(c.saver.root): return false
	var sv := c.services
	var fresh := Session.Bundle.fresh(sv,Seed)
	if not fresh.ok: return false
	var s:Dictionary = fresh.state
	var inv:InventoryService = sv.inventory
	var group := code.left(3)
	var b := code.substr(3,1) == "B"
	if group not in Cases or code.left(4) not in [group+"A",group+"B"]: return false
	if code.substr(4) not in (["-day","-night"] if group=="P02" else [""]): return false
	# 所有组给武器预充电，避免初次接手时被空枪打断。
	var weapon:Dictionary = s.items[s.player.equipment.weapon_1]
	weapon.energy = weapon.capacity
	if group == "P02" or (group == "P04" and b):
		if not sv.exploration.unlock_map(s,"city"): return false
	if group in ["P01","P02","P04","P05"]:
		if inv.spawn(s,"scrap","warehouse",60).is_empty(): return false
		if group in ["P02","P04"] or (group=="P01" and b):
			if sv.building.build(s,"turret",[13,7],Rect2i(0,0,24,18)).is_empty(): return false
	if group=="P01" or group=="P02":
		var offers := ["daily_meter","daily_repair","daily_camp","daily_water","daily_kill"]
		if group=="P02": offers[0]="daily_clinic"
		s.quests.offers.clear()
		s.quests.posted.clear()
		for i in offers.size():
			s.quests.offers["daily:1:%d"%i] = offers[i]
			s.quests.posted.append(sv.quests.board.key(sv.quests.config.definitions[offers[i]]))
		var count := 2 if group=="P01" else (0 if b else 1)
		for i in count:
			if not sv.quests.accept(s,"daily:1:%d"%i,true).ok: return false
	if group=="P03" or (group=="P01" and b):
		# 使用实际堆叠与负重。两次报站钟只有一支医疗针的差别。
		if inv.spawn(s,"scrap","bag",114).is_empty(): return false
		if inv.spawn(s,"medical_needle","bag",8 if b else 7).is_empty(): return false
		if group=="P01":
			for i in 3:
				if inv.spawn(s,"battery_basic","bag").is_empty(): return false
	if group=="P04" and b:
		if inv.spawn(s,"medical_needle","warehouse",30).is_empty(): return false
		if inv.spawn(s,"scrap","warehouse",80).is_empty(): return false
		s.base.energy_store.energy = s.base.energy_store.capacity
	if not c.install_choice(s).ok: return false
	match group:
		"P01": return c.to_dusk().ok
		"P02":
			var entrance:String = sv.exploration.maps.city.initial_spawn
			if code.ends_with("-night"):
				return c.to_dusk().ok and c.begin_night("explore",true,"city",entrance).ok
			return c.depart("city",entrance).ok
		"P03":
			# 装卸区视野内两只敌人已清掉。其他巡逻、搜索和撤离仍正常运行。
			if not c.depart("armory",sv.exploration.maps.armory.initial_spawn).ok: return false
			return sv.exploration.kill(c.state,"a_fast") and sv.exploration.kill(c.state,"a_guard2")
		"P04","P05":
			if not c.depart("suburbs","south").ok: return false
			if group=="P04":
				if not sv.recruitment.accept(c.state,"field:suburbs:survivor_1",inv).ok: return false
			for point in sv.exploration.maps.suburbs.objectives:
				if point.id=="survey_meter": Records.examine(c.state,sv.quests,point)
			if not c.finish_exploration(false,[0,0],"escape").ok: return false
			if group=="P05" and b:
				# 自动战斗即使占优也会磨损建筑。走手动清场结算生成无损战报。
				var bid := Receiver.offer(c.state)
				if not bid.get("enabled",false) or not c.begin_night("manual",true,"","",bid).ok: return false
				return c.finish_night({"enemy_power":0},true).get("held",false)
			return c.begin_night("rest",true).ok and c.finish_night().get("held",false)
	return false
