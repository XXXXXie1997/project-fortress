extends RefCounted
## Incoming questions are saved once. Never re-evaluate a reply already sent.
const Road = preload("res://scripts/game/session/road_story.gd")
const People = preload("res://scripts/game/session/resident_memories.gd")
const Sample = preload("res://scripts/game/session/freight_sample.gd")
const Questions := {
	"bus":["调度室　/　末班车","十七路到站后没再签到。有人听过司机的消息吗？"],
	"clinic":["转运队　/　夜班","我们只找到了白班的表。夜班最后把人往哪儿送了？"],
	"freight":["货运站　/　试响","有人还记得那座钟吗？我们想把等人的信号教给下一班。"]
}
const UNKNOWN := "我还不知道。如果有消息，我会记在站务簿里。"

static func receive(s:Dictionary) -> void:
	if s.quests.get("ending")!="contact_restored": return
	var story := Road.record(s)
	if story.has("letters"): return
	story.letters = {}
	for topic in Questions:
		story.letters[topic] = {"from":Questions[topic][0],"question":Questions[topic][1],"day":int(s.day)}

static func inbox(s:Dictionary) -> Dictionary:
	return s.world.get("story",{}).get("letters",{})

static func answer(s:Dictionary, topic:String) -> String:
	var story:Dictionary = s.world.get("story",{})
	match topic:
		"bus":
			var driver:Dictionary = People.records(s).get("ticket",{})
			if not driver.is_empty():
				match People.state_of(s,driver):
					"alive": return "司机叫林秋。她到了，现在和我们一起守着基地。"
					"dead": return "林秋曾经到了这里。她已经阵亡，请在名册上留下她的名字。"
					"left": return "林秋平安到过这里，后来离开了。再往后的路我不清楚。"
			# A successor can verify a living driver without inheriting her old conversations.
			for person in s.base.get("residents",[]):
				if person.get("source_id")==Road.DRIVER and person.hp>0:
					return "林秋还在基地。她和我们一起守着这里。"
			match Road.bus(s).get("outcome"):
				"depot": return "收到过求救，最后约定的地点在东侧维修坪。"
				"pending": return "听过她的声音，已经为她指了路，还没等到人。"
				"arrived": return "她叫林秋，已经到达基地门口。"
				"letter": return "她给我们留了回信，说自己已经平安到站。"
		"clinic":
			if story.has("clinic"): return "我核过诊所的值班表，末班的人去了地下候车室。"
		"freight":
			if story.has("freight"):
				var source := "拓印" if story.freight.choice=="rub" else "旧铭文"
				var reply := "%s上写着，响一声上车，两声等人。" % source
				if story.freight.choice=="take" and Sample.specimen(s).is_empty(): reply+=" 原件已经遗失。"
				return reply
	return ""

static func send(s:Dictionary, topic:String, reply:String) -> Dictionary:
	if s.phase not in ["morning","dusk"] or s.expedition.get("active",false) or s.base.get("combat",false):
		return {"ok":false}
	if s.quests.get("ending")!="contact_restored" or reply.is_empty(): return {"ok":false}
	var letter:Dictionary = inbox(s).get(topic,{})
	if letter.is_empty() or letter.has("answer"): return {"ok":false}
	if reply!=UNKNOWN and reply!=answer(s,topic): return {"ok":false}
	letter.answer = reply
	letter.sent_day = int(s.day)
	return {"ok":true}
