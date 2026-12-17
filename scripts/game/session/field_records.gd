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
	return "调查已记录，返回基地交付主线" if recorded else "请在基地任务终端核对主线"

static func clinic_note(entry:Dictionary) -> String:
	var route := "应急灯照着两层纸，原来的门号透了出来。" if entry.period=="night" else "轮印停在东墙边，车把磨破了盖在原表上的纸。"
	return "第 %d 天　%s\n%s" % [entry.day,route,Finding]
