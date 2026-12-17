extends RefCounted
## 只预测日历。清晨和白天的下一次产出都在黄昏，黄昏和夜间则在次日清晨。
static func delivery(state:Dictionary, steps:int) -> String:
	if steps<=0:return "现在"
	var offset:=steps+(1 if state.phase in ["dusk","night"] else 0)
	if offset==1:return "今天黄昏"
	if offset==2:return "明早"
	if offset==3:return "明天黄昏"
	var day:=int(state.day)+floori(offset*.5)
	return "第%d天%s"%[day,"清晨" if offset%2==0 else "黄昏"]

static func order(state:Dictionary, remaining:int, capacity:int) -> String:
	var batches:=ceili(float(remaining)/capacity)
	return "最快%s做完"%delivery(state,batches)

static func crop(state:Dictionary, batch:Dictionary, stages:int, broken:bool) -> String:
	if broken:return "农田坏了，先修好"
	if not batch.harvest.is_empty():return "已成熟，等仓库腾出空间"
	return "预计%s成熟"%delivery(state,stages-int(batch.age))
