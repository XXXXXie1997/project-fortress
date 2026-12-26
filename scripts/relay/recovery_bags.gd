extends RefCounted
## 遗物袋没有独立物品副本。出发和野外都从原容器读，不查本次探索的新物资。
const Catalog=preload("res://scripts/content/catalog.gd")
const Important=["freight_clock","lance_plan","pulse_plan","arc_plan","drive","lance","pulse","arc","boss_core"]

const Directions=["右侧","右下方","下方","左下方","左侧","左上方","上方","右上方"]

static func recent(s:Dictionary)->Dictionary:
	if s.phase=="night" or s.cycle.get("failed",false) or s.expedition.get("active",false):return {}
	var trip=s.expedition.get("id","")
	var bags:Dictionary=s.world.exploration.death_bags
	var bag:Dictionary=bags.get("death_%s"%trip,{})
	# JSON 解码后的探索编号可能是浮点数，旧袋键仍保留整数形式。
	if bag.is_empty() and typeof(trip)==TYPE_FLOAT:bag=bags.get("death_%d"%trip,{})
	if bag.is_empty() or bag.expires_day<=s.day:return {}
	return bag

static func recap(bag:Dictionary)->String:
	var hit=bag.get("last_hit")
	if not hit is Dictionary or hit.get("map_id","")!=bag.get("map_id",""):return ""
	var loss:=float(hit.get("loss",0.))
	if not is_finite(loss) or loss<=0.:return ""
	var where:=""
	var i:=int(hit.get("bearing",-1))
	if i>=0 and i<Directions.size():where=Directions[i]
	var why:="倒下了"
	match hit.get("source",""):
		"round":why="被"+("子弹" if where.is_empty() else where+"飞来的子弹")+"击倒"
		"melee":why="被"+("敌人" if where.is_empty() else where+"的敌人")+"近身击倒"
		"self_blast":why="被自己的榴弹炸倒"
	var when:="搜刮时" if hit.get("searching",false) else ""
	# 伤害规则按剩余生命封顶，不能将实际扣血当作武器伤害。
	var before:="受击前生命不足 0.1" if loss<.1 else "受击前还剩 %s 点生命"%String.num(loss,1)
	return "%s%s  /  %s"%[when,why,before]

static func live(s:Dictionary,id:String,area:String)->Dictionary:
	var data:Dictionary=s.world.exploration.death_bags.get(id,{})
	if data.get("map_id","")!=area or data.get("expires_day",0)<=s.day:return {}
	if not s.containers.has(data.get("container_id","")) or data.get("position",[]).size()!=2:return {}
	return data

static func has_cargo(s:Dictionary,id:String,area:String)->bool:
	var bag:=live(s,id,area)
	if bag.is_empty():return false
	# 死亡时所有随身物都已揭示。只检查仍属于原袋的实例，避免每帧遍历基地库存。
	for key in bag.get("revealed",[]):
		if s.items.get(key,{}).get("container_id","")==bag.container_id:return true
	return false

static func priority(kind:String)->int:
	var index:=Important.find(kind)
	return Important.size() if index<0 else index

static func inspect(s:Dictionary,id:String,area:String)->Dictionary:
	var bag:=live(s,id,area)
	if bag.is_empty():return {}
	var contents:={}
	for instance in bag.get("revealed",[]):
		var item:Dictionary=s.items.get(instance,{})
		if item.get("container_id","")!=bag.container_id:continue
		var key:String=item.definition_id
		contents[key]=int(contents.get(key,0))+int(item.quantity)
	if contents.is_empty():return {}
	var types:=contents.keys()
	types.sort_custom(func(a,b):
		var pa:=priority(a)
		var pb:=priority(b)
		return a<b if pa==pb else pa<pb)
	var names:=PackedStringArray()
	for key in types:
		var label:=Catalog.item_name(key)
		if contents[key]>1:label+=" ×%d"%contents[key]
		names.append(label)
	return {"id":id,"area":area,"position":bag.position.duplicate(),"expires":int(bag.expires_day),
		"days":int(bag.expires_day)-int(s.day),"types":types,"names":names}

static func summary(drop:Dictionary)->String:
	var names:PackedStringArray=drop.names
	if names.size()==1:return names[0]
	return Catalog.item_name(drop.types[0])+"等 %d 种"%names.size()

static func collect(s:Dictionary)->Dictionary:
	var grouped:={}
	for key in s.world.exploration.death_bags:
		var area:String=s.world.exploration.death_bags[key].map_id
		if area not in s.world.exploration.unlocked:continue
		var drop:=inspect(s,key,area)
		if drop.is_empty():continue
		if not grouped.has(area):grouped[area]=[]
		grouped[area].append(drop)
	for list in grouped.values():
		list.sort_custom(func(a,b):return a.id<b.id if a.expires==b.expires else a.expires<b.expires)
	return grouped

# 出发前只比较已知起点的直线距离，实际寻路必须等到区域和门加载后。
static func closest(map:Dictionary,known:Array,position:Array)->String:
	var nearest:=""
	var best:=INF
	var target:=Vector2(position[0],position[1])
	for id in known:
		var point:Dictionary=map.points.get(id,{})
		if point.get("kind","")!="spawn":continue
		var delta:=target.distance_squared_to(Vector2(point.position[0],point.position[1]))
		if delta<best:
			best=delta
			nearest=id
	return nearest
