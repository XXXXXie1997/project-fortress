extends RefCounted
## Read the current offer or accepted instance. Never expire, reserve or turn
## in a task just because its summary is being displayed.
const Catalog = preload("res://scripts/content/catalog.gd")
const Guide = preload("res://scripts/relay/objective_guide.gd")
const Main = ["main_1", "main_2"]
const EnergyLimit = "储能空间不足，不能交付。"
const Limits = {"limit":"每日委托已达 5 项上限","duplicate_target":"已有同目标委托","unavailable":"目标暂不可达"}
var service:QuestService
var inv:InventoryService
var s:Dictionary

func _init(world:Dictionary, inventory:InventoryService):
	s = world
	inv = inventory
	service = QuestService.new(inv)

func daily_count() -> int:
	var daily := 0
	for task in s.quests.active.values():
		if task.deadline > 0 and s.day >= task.deadline: continue
		if service.config.definitions[task.definition].kind == "daily": daily += 1
	return daily

func order(terminal:bool) -> Array:
	var ids := []
	for key in Main:
		if s.quests.active.has(key) or terminal: ids.append(key)
	for id in s.quests.active:
		if id not in ids: ids.append(id)
	if terminal and s.quests.refresh_day == s.day:
		for id in s.quests.offers:
			if id not in ids: ids.append(id)
	return ids

func describe(id:String, terminal:bool, home:bool) -> Dictionary:
	var active:bool = s.quests.active.has(id)
	var status:Dictionary = service.status(s,id) if active else {}
	var key:String = status.definition if active else s.quests.offers.get(id,id)
	var d:Dictionary = service.config.definitions[key]
	var main:bool = d.kind == "main"
	var done:bool = main and s.quests.completed.has(key)
	var amount:int = d.count
	var progress:int = status.get("progress",0)
	if done: progress = amount
	var stock:=Guide.delivery_stock(s,d,progress) if active else {}
	if active and d.objective == "deliver":
		progress=mini(stock.stored,amount) if home else stock.found
	var q := {"stock":stock,"id":id, "key":key, "main":main, "done":done, "active":active,
		"instance":status.get("instance",0), "days":int(status.get("days_remaining",d.get("duration",-1))),
		"expired":status.get("expired",false), "near":status.get("near_deadline",false),
		"progress":progress, "total":amount,
		"region":d.region, "area":"任意地图" if d.objective=="kill" else Guide.Areas[d.region],
		"goal":d.goal, "target":d.target, "objective":d.objective,
		"cost":d.materials, "reward":d.reward, "ready":false, "reason":"", "tag":"",
		"action":"", "stage":d.get("threat_stage",0)}
	if key=="main_1": q.goal="在城郊按 F 调查中继记录。"
	if key=="main_2": q.goal="通信站的钥匙在城区公寓。开门后按 F 恢复通信。"
	if not main:
		# Daily IDs are persistent issue and slot pairs. Never renumber after accepting.
		var parts := id.split(":")
		q.number = int(parts[2])+1 if parts.size()==3 else int(q.instance)
		q.issued = int(parts[1]) if parts.size()==3 else int(s.day)
	if done:
		q.tag = "已完成"
		q.reason = "已领取奖励"
	elif not active:
		q.tag = "可接取"
		for need in d.get("requires",[]):
			if not s.quests.completed.has(need):
				q.reason = "需先完成上一条主线"
				q.tag = "未解锁"
		if not main:
			var reason:String = service.board.restriction(s,d,service.config.definitions)
			if not reason.is_empty():
				q.reason = Limits[reason]
				q.tag = "名额已满" if reason == "limit" else q.reason
		if terminal and q.reason.is_empty(): q.action = "accept"
	elif q.expired:
		q.tag = "已过期"
		q.reason = "期限已过，不能交付或领取奖励"
	else:
		q.tag = "进行中"
		q.reason = delivery_limit(d, progress, home)
		q.power_blocked = q.reason == EnergyLimit
		if q.reason.is_empty():
			q.ready = true
			q.tag = "待交付"
			if terminal: q.action = "deliver"
			else: q.reason = "请到任务终端交付"
		elif not home and (progress >= amount or d.objective == "deliver"):
			q.tag="回基地交"
			if stock.get("deposit",0)>0:q.tag="回去入库"
			elif stock.get("missing",0)>0:q.tag="还缺物资"
		elif progress >= amount or d.objective == "deliver":
			q.tag = "电量过高" if q.power_blocked else "暂时交不了"
			if stock.get("deposit",0)>0:q.tag="存进仓库"
			elif stock.get("missing",0)>0:q.tag="还缺物资"
	return q

# Use the same targets as automatic charging, including installed weapon modules.
func wireless_room() -> float:
	var store:Dictionary=s.base.energy_store.duplicate()
	for id in ChargingService.wireless_targets(s):
		EnergyService.transfer(store,s.items[id].duplicate(),store.energy)
	return s.base.energy_store.energy-store.energy

# Preview one action on a private copy. Buying or taking an item can change
# both warehouse space and available energy before the reward is granted.
func take_battery(q:Dictionary) -> Dictionary:
	var checked:={}
	for item:Dictionary in inv.items_in(s,"warehouse"):
		if not item.is_battery or checked.has(item.definition_id): continue
		checked[item.definition_id]=true
		var trial:=s.duplicate(true)
		if not inv.move(trial,item.id,"bag").ok: continue
		var spent:float=s.base.energy_store.energy-trial.base.energy_store.energy
		if service.deliver(trial,q.id,true).ok:
			return {"title":Catalog.item_name(item.definition_id),"spent":spent}
	return {}

func purchase(q:Dictionary,trade:TradeService,target:String) -> Dictionary:
	var options:=[]
	var store:Dictionary=s.base.energy_store
	for item:Dictionary in inv.items_in(s,"shop"):
		var cost:=trade.price(s,item.id)
		if cost<=store.energy and store.energy-cost+q.reward.energy<=store.capacity:
			options.append({"item":item,"cost":cost})
	options.sort_custom(func(a,b):return a.cost<b.cost)
	for offer in options:
		var trial:=s.duplicate(true)
		var id:String=offer.item.id
		var result:=trade.transact(trial,[],[id],target)
		if not result.ok or result.destinations[id].destination=="ground": continue
		if service.deliver(trial,q.id,true).ok:
			var title:=Catalog.item_name(offer.item.definition_id)
			if offer.item.quantity>1: title+=" × %d"%offer.item.quantity
			return {"title":title,"cost":offer.cost}
	return {}

func delivery_limit(d:Dictionary, progress:int, home:bool) -> String:
	if d.objective != "deliver" and progress < d.count: return "目标尚未完成"
	if not home: return "回基地，到任务终端交任务。"
	for key in d.materials:
		var need:int = d.materials[key]-inv.count(s,key,"warehouse")
		if need <= 0: continue
		var bag := inv.count(s,key,"bag")
		var title := Catalog.item_name(key)
		if bag >= need: return "请先从背包转入仓库 %s × %d" % [title,need]
		return "仓库还差 %s × %d，背包有 %d" % [title,need,bag]
	var excess:float = s.base.energy_store.energy + d.reward.energy - s.base.energy_store.capacity
	if excess > 0:return EnergyLimit
	# The shared exchange calculates reward space after consuming the materials.
	if not inv.exchange(s, d.materials, d.reward.materials, false).ok:
		return "仓库放不下奖励，请先腾出空间"
	return ""
