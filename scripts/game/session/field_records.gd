extends RefCounted
const Road = preload("res://scripts/game/session/road_story.gd")
const Clinic := "survey_clinic"
const Finding := "值班表被改过。末班的人去了地下候车室。"

static func examine(s:Dictionary, quests:QuestService, point:Dictionary) -> String:
	var fresh := false
	if point.id==Clinic:
		if not s.expedition.get("active",false) or s.expedition.map_id!="city": return ""
		var story := Road.record(s)
		if not story.has("clinic"):
			story.clinic = {"day":int(s.day),"period":s.expedition.period}
			fresh = true
	elif point.has("note") and point.id.begins_with("survey_"):
		var story := Road.record(s)
		if not story.has("surveys"): story.surveys = {}
		if not story.surveys.has(point.id):
			story.surveys[point.id] = {"title":point.label,"body":point.note}
	# The optional find and the daily objective have independent lifetimes.
	var recorded := quests.record(s,"reach",point.quest_target,point.id)
	if point.id==Clinic:
		if fresh: return ("委托已核对。" if recorded else "")+"值班表已存入站务簿。末班的人去了地下候车室。"
		return "已核对值班表，回基地交任务。" if recorded else "已抄录。按 J 打开站务簿，查看值班表。"
	if point.has("note"):
		return ("委托已记录 · " if recorded else "")+point.note
	if point.quest_target=="map_2_transmitter" and s.quests.active.get("main_2",{}).get("progress",0)>0:
		var need:int=quests.config.definitions.main_2.materials.scrap-quests.inventory.count(s,"scrap","warehouse")
		var missing:int=need-quests.inventory.count(s,"scrap","bag")
		if missing>0:return "通信站已启动。还缺 %d 份废料，看看站里的保险箱。"%missing
		if need>0:return "通信站已启动。回基地先存入 %d 份废料，再交任务。"%need
		return "通信站已启动。仓库里的废料够了，回基地交任务。"
	if point.quest_target=="map_1_relay" and Road.signal_known(s):
		return "调查完成。十七路有人求救，按 M 选电台或撤离点。"
	return "调查完了，回基地找任务终端交任务。" if recorded else "请在基地任务终端核对主线"

static func clinic_note(entry:Dictionary) -> String:
	var route := "应急灯照着两层纸，原来的门号透了出来。" if entry.period=="night" else "轮印停在东墙边，车把磨破了盖在原表上的纸。"
	return "第 %d 天　%s\n%s" % [entry.day,route,Finding]
