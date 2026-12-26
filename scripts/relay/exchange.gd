extends HBoxContainer
## Keep each item stationary when toggling a basket. The centre ticket is the
## only part rebuilt during selection, preserving scroll offsets and focus.
const Screen = preload("res://scripts/relay/screen.gd")
const Works = preload("res://scripts/relay/works.gd")
const Art = preload("res://scripts/relay/supplies.gd")
const Quote = preload("res://scripts/relay/trade_quote.gd")
const Dim := Color("aec1bb")
const Alert := Color("ff9778")
const Ink := Color("0e202a")
var ui:BaseManagementUI
var layout
var station:String
var catalogue:Dictionary
var rows := {}
var lists := {}
var filters := {}
var invoice:VBoxContainer
var quote:Dictionary
var submit:Button
var confirming := false
var ticket := 0

func setup(owner_ui:BaseManagementUI, id:String):
	ui = owner_ui
	layout = ui.facility_layout
	station = id
	add_theme_constant_override("separation", 14)
	catalogue = Quote.offers(ui)
	ui.sell_basket.clear()
	ui.buy_basket.clear()
	var left:VBoxContainer = layout.plate(self, Vector2(374, 518))
	invoice = layout.plate(self, Vector2(344, 518))
	invoice.add_theme_constant_override("separation", 6)
	var right:VBoxContainer = layout.plate(self, Vector2(374, 518))
	side(left, true)
	side(right, false)
	get_window().focus_exited.connect(disarm)
	visibility_changed.connect(disarm)
	refresh()

func heading(host:Control, key:String, title:String) -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 9)
	host.add_child(bar)
	Works.badge(bar, Works.icon(key), 32)
	var label:Label = layout.line(bar, title, Screen.PAPER, 20, true)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return bar

func side(host:VBoxContainer, selling:bool):
	var bar := heading(host, "sell" if selling else "buy", "我方出售" if selling else "商人供货")
	var filter := ui.button("", filter_rows.bind(selling), bar)
	Screen.style_button(filter, false, true)
	filter.autowrap_mode = TextServer.AUTOWRAP_OFF
	filter.toggle_mode = true
	filter.tooltip_text = "只看已选物品，再次点击显示全部"
	filters[selling] = filter
	var list := ScrollContainer.new()
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.follow_focus = true
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host.add_child(list)
	lists[selling] = list
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 5)
	list.add_child(stack)
	for source in (Quote.Owned if selling else Quote.Stock):
		for offer:Dictionary in catalogue.values():
			if offer.item.container_id == source: add_lot(stack, offer)
	var hint := "按整组出售，已装备物品也可选" if selling else "当日可原价买回，次日刷新"
	layout.line(host, hint, Dim, 16)

func add_lot(stack:Control, offer:Dictionary):
	var item:Dictionary = offer.item
	var def:Dictionary = ui.services.inventory.definitions[item.definition_id]
	var label := ui.definition_name(item.definition_id)
	if item.quantity > 1: label += " × %d" % item.quantity
	var source:String = Quote.Location[item.container_id]
	var details := "%s  #%s  品质 %d" % [source, item.id.trim_prefix("item_"), item.quality]
	var stats := PackedStringArray()
	if def.get("durability", 0) > 0: stats.append("耐久 %s/%d" % [Quote.amount(item.durability), def.durability])
	if item.capacity > 0: stats.append("电量 %s/%d" % [Quote.amount(item.energy), item.capacity])
	var button := ui.button("", toggle_lot.bind(item.id), stack)
	Screen.style_button(button, false, true)
	button.custom_minimum_size.y = 68
	button.add_theme_stylebox_override("pressed", Screen.flat(Color("28616b"), Screen.ICE))
	var inset := MarginContainer.new()
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right"]: inset.add_theme_constant_override("margin_" + edge, 10)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 9)
	inset.add_child(line)
	Works.badge(line, Art.icon(item.definition_id), 40)
	if not offer.plugins.is_empty():
		line.get_child(0).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		inset.add_theme_constant_override("margin_top", 8)
	var text := VBoxContainer.new()
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", 1)
	line.add_child(text)
	var first := HBoxContainer.new()
	first.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(first)
	var title:Label = layout.line(first, label, Screen.PAPER, 17, true)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Works.badge(first, Art.icon("hud_station"), 24)
	layout.line(first, str(offer.cost), Screen.AMBER if offer.selling else Screen.ICE, 17, true)
	var second := HBoxContainer.new()
	second.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(second)
	var meta:Label = layout.line(second, details, Screen.AMBER if item.container_id == "buyback" else Dim, 15)
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var marker:Label = layout.line(second, "", Screen.ICE, 15)
	if not stats.is_empty():
		layout.line(text, "  ".join(stats), Dim, 15).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if def.has("passive") and def.has("benefit"):
		layout.line(text, def.benefit, Screen.ICE, 15).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if not offer.plugins.is_empty():
		layout.line(text, "含以下插件", Dim, 15)
	for part in offer.plugins:
		var attachment := HBoxContainer.new()
		attachment.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.add_child(attachment)
		Works.badge(attachment, Art.icon(part.definition_id), 40)
		var name_label:Label = layout.line(attachment, ui.definition_name(part.definition_id), Screen.ICE, 15)
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	inset.minimum_size_changed.connect(fit_row.bind(button, inset))
	button.accessibility_name = "%s  %s  %d 储能" % [label, details, offer.cost]
	if def.has("passive") and def.has("benefit"): button.accessibility_name += "  " + def.benefit
	button.tooltip_text = button.accessibility_name + ("\n含插件价格" if not offer.plugins.is_empty() else "")
	rows[item.id] = {"button":button, "marker":marker}

func fit_row(button:Button, inset:Control):
	# PixelLayout raises the font floor on 640-wide windows and on resize.
	button.custom_minimum_size.y = maxf(68, inset.get_combined_minimum_size().y + 14)

func filter_rows(selling:bool):
	lists[selling].scroll_vertical = 0
	disarm()
	paint()

func paint():
	for selling in [true, false]:
		var basket:Array = ui.sell_basket if selling else ui.buy_basket
		var filter:Button = filters[selling]
		if basket.is_empty(): filter.set_pressed_no_signal(false)
		filter.disabled = basket.is_empty()
		filter.text = "显示全部" if filter.button_pressed else "已选  %d" % basket.size()
		for id in rows:
			if catalogue[id].selling != selling: continue
			var button:Button = rows[id].button
			var picked:bool = id in basket
			button.visible = picked or not filter.button_pressed
			var accent := Screen.AMBER if selling else Screen.ICE
			var fill := Color("4a3928") if selling else Color("16454b")
			button.add_theme_stylebox_override("normal", Screen.flat(fill if picked else Ink, accent if picked else Color("334b55")))
			var marker:Label = rows[id].marker
			marker.text = Quote.Location.get(quote.moves.get(id), "已选" if picked else "")
			marker.add_theme_color_override("font_color", Alert if quote.moves.get(id) == "ground" else accent)

func toggle_lot(id:String):
	if not active(): return
	layout.feedback_left = 0.0
	var basket:Array = ui.sell_basket if catalogue[id].selling else ui.buy_basket
	if id in basket: basket.erase(id)
	else: basket.append(id)
	refresh()

func disarm():
	if confirming and is_inside_tree():
		confirming = false
		draw_ticket()

func clear_baskets():
	ui.sell_basket.clear()
	ui.buy_basket.clear()
	refresh()

func destination():
	ui.target = "warehouse" if ui.target == "bag" else "bag"
	refresh()

func active() -> bool:
	return is_visible_in_tree() and not ui.inventory_panel.visible and not ui.presentation_obscured

func stale():
	ui.report(false, "", "物品或储能有变化，请重新核对交易。")
	ui.show_trade()

func refresh():
	if not Quote.valid(ui, catalogue):
		stale()
		return
	confirming = false
	quote = Quote.describe(ui, station, catalogue)
	paint()
	draw_ticket()

func entry(title:String, value:String, color:Color, strong:=false):
	var bar := HBoxContainer.new()
	invoice.add_child(bar)
	var key:Label = layout.line(bar, title, Screen.PAPER if strong else Dim, 18 if strong else 16)
	key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.line(bar, value, color, 19 if strong else 17, strong)

func operation(host:Control, title:String, action:Callable, key:String, primary:=false, enabled:=true) -> Button:
	var b := ui.button(title, action, host)
	b.disabled = not enabled
	layout.move_button(b, host, primary, key)
	b.custom_minimum_size.y = 42
	b.add_theme_font_size_override("font_size", 17)
	if host != invoice:
		for key_name in ["normal", "hover", "pressed", "disabled"]:
			var style := b.get_theme_stylebox(key_name)
			style.content_margin_left = 8
			style.content_margin_right = 8
	return b

func draw_ticket():
	ticket += 1
	for node in invoice.get_children():
		invoice.remove_child(node)
		node.queue_free()
	heading(invoice, "receipt", "核对风险" if confirming else "结算单")
	entry("出售    %d 组" % ui.sell_basket.size(), Quote.signed(quote.income), Screen.AMBER)
	entry("买入    %d 组" % ui.buy_basket.size(), Quote.signed(-quote.expense), Screen.ICE)
	var rule := ColorRect.new()
	rule.color = Color("486069")
	rule.custom_minimum_size.y = 2
	invoice.add_child(rule)
	var net:float = quote.net
	var caption := "实际到账" if quote.lost > 0 else ("净支出" if net < 0 else "交易差额")
	entry(caption, Quote.signed(net), Screen.PAPER, true)
	entry("成交后储能", "%s / %s" % [Quote.amount(quote.after), Quote.amount(quote.limit)] if quote.ok else "—", Screen.ICE)
	var gauge := ProgressBar.new()
	gauge.show_percentage = false
	gauge.custom_minimum_size.y = 6
	gauge.max_value = quote.limit
	gauge.value = quote.after
	gauge.add_theme_stylebox_override("background", Screen.flat(Ink))
	gauge.add_theme_stylebox_override("fill", Screen.flat(Alert if quote.lost > 0 else Screen.ICE))
	invoice.add_child(gauge)
	var empty := ui.sell_basket.is_empty() and ui.buy_basket.is_empty()
	var warning:bool = quote.risk or quote.fallback or (not quote.ok and not empty)
	var info:Label = layout.line(invoice, quote.notice, Alert if warning else Dim, 16)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var label := "优先送至    " + str(Quote.Location[ui.target])
	var delivery := operation(invoice, label, destination, "warehouse", false, not confirming)
	if ui.target == "bag": delivery.icon = Art.icon("backpack_small")
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	invoice.add_child(buttons)
	operation(buttons, "返回设施", ui.inspect.bind(station), "return")
	operation(buttons, "清空两篮", clear_baskets, "cancel", false, not empty)
	# Move the final approval away from the first click to resist double clicks.
	if confirming:
		submit = operation(invoice, "确认成交", settle.bind(ticket), "approve", true)
		submit.add_theme_stylebox_override("normal", Screen.flat(Alert, Screen.PAPER, 14))
		operation(invoice, "取消确认", disarm, "cancel")
	else:
		submit = operation(invoice, "核对风险" if quote.risk else "统一成交", settle.bind(ticket), "approve", quote.ok, quote.ok)

func settle(request:int):
	if not active() or request != ticket or not quote.ok or get_tree().paused: return
	if not Quote.valid(ui, catalogue) or Quote.describe(ui, station, catalogue) != quote:
		stale()
		return
	if quote.risk and not confirming:
		confirming = true
		draw_ticket()
		return
	var result:Dictionary = ui.services.trade.transact(ui.state, ui.sell_basket, ui.buy_basket, ui.target, confirming)
	if not result.ok:
		ui.report(false, "", "未能成交，物品和储能保持不变。")
		refresh()
		return
	var receipt := "成交    储能 " + Quote.signed(result.storage_delta)
	if quote.lost > 0: receipt += "    损失 " + Quote.amount(quote.lost)
	if not quote.moves.is_empty(): receipt += "    " + Quote.delivery(quote)
	ui.sell_basket.clear()
	ui.buy_basket.clear()
	ui.report(true, receipt)
	ui.show_trade()
