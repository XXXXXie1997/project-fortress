extends RefCounted
## Called on the private successor world after lost property and casualties
## have been removed. The book only holds text, never a grant or a live item.
const Catalog = preload("res://scripts/content/catalog.gd")
const Road = preload("res://scripts/game/session/road_story.gd")
const Sample = preload("res://scripts/game/session/freight_sample.gd")

static func transfer(s:Dictionary) -> void:
	var run := int(s.get("run_number",1))
	var story:Dictionary = s.world.get("story",{})
	var archive := []
	if Sample.entry(s).get("choice")=="rub":
		archive.append(["relics","报站钟拓印",Sample.INSCRIPTION])
	if Road.bus(s).get("outcome")=="letter":
		archive.append(["station","十七路",Road.description(s)])
	for letter in story.get("letters",{}).values():
		archive.append(["station","第 %d 天来信　/　%s" % [letter.day,letter.from],letter.question])
	if not archive.is_empty():
		if not s.world.has("archives"): s.world.archives = {}
		s.world.archives[str(run)] = archive
	var note := handover(s)
	s.world.erase("handover")
	if not note.is_empty(): s.world.handover = note
	Road.reset_for_successor(s)

static func handover(s:Dictionary) -> String:
	var rows := PackedStringArray()
	var candidates:Dictionary = s.world.get("recruitment",{}).get("candidates",{})
	var people := PackedStringArray()
	for person in s.base.get("residents",[]):
		if person.hp<=0: continue
		var id:String = person.get("source_id","")
		var fallback:String = "林秋" if id==Road.DRIVER else person.get("name","幸存者")
		var title:String = candidates.get(id,{}).get("name",fallback)
		people.append("%s（%02d 号）" % [title,int(str(person.id).get_slice(":",1))] if str(person.id).begins_with("resident:") else title)
	if not people.is_empty(): rows.append("留守　"+"、".join(people))
	var stations := PackedStringArray()
	var maps := Catalog.maps()
	var travel:Dictionary = s.world.get("exploration",{}).get("travel",{})
	for key in travel:
		var ids := str(key).split(":")
		if ids.size()!=2 or not travel[key]: continue
		var point:Dictionary = maps.get(ids[0],{}).get("points",{}).get(ids[1],{})
		if point.get("kind")=="travel": stations.append(point.label)
	if not stations.is_empty(): rows.append("已修通　"+"、".join(stations))
	var stock := {}
	for id in s.items:
		var item:Dictionary = s.items[id]
		var box:String = item.container_id
		if not s.containers.has(box): continue
		if box.begins_with("relics_"):
			var key:String = item.definition_id
			stock[key] = stock.get(key,0)+int(item.get("quantity",1))
		elif box=="warehouse" and item.definition_id==Sample.ITEM:
			rows.append("仓库留存　"+Catalog.item_name(Sample.ITEM))
	var relics := PackedStringArray()
	for key in stock:
		relics.append(Catalog.item_name(key)+(" × %d" % stock[key] if stock[key]>1 else ""))
	if not relics.is_empty(): rows.append("遗物箱　"+"、".join(relics))
	return "\n".join(rows)

static func pages(s:Dictionary) -> Array:
	var result := []
	var archives:Dictionary = s.world.get("archives",{})
	for run in archives:
		for page in archives[run]:
			result.append([page[0],"旧档　/　第 %s 任　/　%s" % [run,page[1]],page[2]])
	return result
