extends "res://scripts/ui/combat_hud.gd"
var menu:=PanelContainer.new()
var choices:=VBoxContainer.new()
var menu_scroll:=ScrollContainer.new()
var map_view:Control
var navigator
var full_map:=false
var hint:Label
var quest_list:RichTextLabel
var map_title:=Label.new()
var map_help:=Label.new()
func _ready():
 super._ready()
 if not custom_hud:
  quest_list=RichTextLabel.new()
  hint=Label.new()
  charge_title.hide()
  quest_list.position=Vector2(1048,224);quest_list.size=Vector2(192,84);quest_list.set_meta("backdrop_rect",Rect2(-16,-14,224,112));quest_list.bbcode_enabled=true;quest_list.add_theme_font_size_override('normal_font_size',preload("res://scripts/ui/keeper_theme.gd").FONT_BODY);add_child(quest_list)
  # 地图拥有自己的任务追踪，明确释放父HUD同类控件。
  if is_instance_valid(task_tracker):task_tracker.queue_free();task_tracker=null
  for child in get_children():
   if child is Label and child.text.begins_with('任务追踪：'):child.queue_free()
   if child.get_script()!=null and child.get_script().resource_path.ends_with('combat_minimap.gd'):child.queue_free()
 preload("res://scripts/ui/keeper_theme.gd").apply(menu)
 menu.position=Vector2(300,100);menu.custom_minimum_size=Vector2(680,450)
 menu_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 menu.add_child(menu_scroll);menu_scroll.add_child(choices)
 choices.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 add_child(menu);menu.hide()
 if arena.has_meta("navigation_view"):
  navigator=arena.get_meta("navigation_view").new()
  map_view=navigator
 else:map_view=load('res://scripts/world/maps/map_view.gd').new()
 map_view.arena=arena;map_view.position=Vector2(1044,36);map_view.size=Vector2(200,126);add_child(map_view)
 if navigator==null:
  map_view.set_meta('backdrop_rect',Rect2(-12,-12,224,174));preload('res://scripts/ui/keeper_backdrop.gd').attach(map_view)
 map_title.position=Vector2(4,136);map_title.add_theme_color_override('font_color',preload("res://scripts/ui/keeper_theme.gd").TEXT);map_view.add_child(map_title)
 map_help.position=Vector2(0,-48);map_help.text='[M] 关闭地图 / 世界仍在运行';map_help.hide();map_view.add_child(map_help)
 if not custom_hud:
  hint.position=Vector2(360,560);add_child(hint)
  preload("res://scripts/ui/keeper_backdrop.gd").attach(hint)
  preload("res://scripts/ui/keeper_backdrop.gd").attach(quest_list)
func clear_choices(title:String):
 for child in choices.get_children():choices.remove_child(child);child.queue_free()
 var heading:=Label.new();heading.text=title;heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;choices.add_child(heading)
 menu_scroll.set_deferred('scroll_vertical',0)
 preload("res://scripts/ui/panel_transition.gd").reveal(menu);opened=true
func option(text_value:String,callback:Callable):
 var b:=Button.new();b.text=text_value;b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;b.custom_minimum_size.y=preload('res://scripts/ui/keeper_theme.gd').BUTTON_HEIGHT;choices.add_child(b);b.pressed.connect(callback)
 if text_value=='关闭':preload('res://scripts/ui/keeper_theme.gd').icon_button(b,'close','关闭 · Esc')
func close_menu():preload("res://scripts/ui/panel_transition.gd").dismiss(menu);opened=false
func show_departure():
 clear_choices('避难所出发终端 · 第 %d 天 · %s'%[arena.state.day,arena.state.phase])
 if arena.state.cycle.failed:
  option('基地失守：本入口等待最终保存恢复界面接入',func():pass);return
 option('背包与仓库',func():close_menu();open_inventory())
 for id in ['main_1','main_2']:
  option('接取主线 '+id,func():arena.message=str(arena.services.quests.accept(arena.state,id,true));show_departure())
  option('交付主线 '+id,func():arena.message=str(arena.services.quests.deliver(arena.state,id,true));show_departure())
 if arena.state.phase=='morning':
  for id in arena.state.world.exploration.unlocked:
   for spawn in arena.state.world.exploration.spawns[id]:option('白天出发：'+arena.catalog[id].title+' / '+spawn,func():arena.depart(id,spawn))
  option('留在基地直到黄昏',func():arena.cycle.to_dusk(arena.state);show_departure())
 elif arena.state.phase=='dusk':
  for id in arena.state.world.exploration.unlocked:
   for spawn in arena.state.world.exploration.spawns[id]:option('夜间探索：'+arena.catalog[id].title+' / '+spawn,func():confirm_night(id,spawn))
  option('自动守夜至次日（需确认风险）',func():confirm_night('',''))
 option(arena.message,func():pass)
func confirm_night(id:String,spawn:String):
 clear_choices('夜间由基地自动防守。防御不足可能失守，仍要继续？')
 option('确认',func():
  if id.is_empty():
   var result:Dictionary=arena.cycle.begin_night(arena.state,'rest',true)
   if result.ok:arena.cycle.finish_night(arena.state)
   arena.sync_unlocks();show_departure()
  else:arena.depart(id,spawn,true,true))
 option('返回',show_departure)
func show_travel(source:String):
 if navigator!=null:
  navigator.show_travel(source)
  return
 clear_choices('传送   ·   \ue001 15')
 var destinations:=0
 for key in arena.state.world.exploration.travel:
  var part:Array=key.split(':')
  if part[0]==arena.state.expedition.map_id and part[1]==source:continue
  destinations+=1
  option(arena.catalog[part[0]].title+' · '+str(arena.catalog[part[0]].points[part[1]].get('label',part[1])),func():
   if arena.exploration.travel(arena.state,source,part[0],part[1],15):await arena.rebuild_map();close_menu()
   else:arena.message='随身能源不足')
 if destinations==0:
  var empty:=Label.new();empty.text='暂无其他已修复的传送点';choices.add_child(empty)
 option('关闭',close_menu)
func _input(event):
 var progression=arena.player.get('progression_panel')
 if event.is_action_pressed('talents') or event.is_action_pressed('quests') or (event.is_action_pressed('cancel') and progression!=null and progression.visible):
  if menu.visible:get_viewport().set_input_as_handled();return
  super._input(event);return
 if progression!=null and progression.visible and event.is_action_pressed('interact'):
  get_viewport().set_input_as_handled();return
 if full_map and event.is_action_pressed('cancel'):
  event=InputEventAction.new();event.action='map';event.pressed=true
 if event.is_action_pressed('map'):
  if menu.visible or (inventory_panel!=null and inventory_panel.visible) or (progression!=null and progression.visible):
   return
  full_map=not full_map;map_view.position=Vector2(80,164) if full_map else Vector2(get_viewport().get_visible_rect().size.x/hud_scale-236,36);map_view.size=Vector2(1120,460) if full_map else Vector2(200,126);map_view.set_meta('backdrop_rect',Rect2(-24,-120,1168,632) if full_map else Rect2(-12,-12,224,174));map_title.position=Vector2(0,-96) if full_map else Vector2(4,136);map_title.add_theme_font_size_override('font_size',preload("res://scripts/ui/keeper_theme.gd").FONT_TITLE if full_map else preload("res://scripts/ui/keeper_theme.gd").FONT_BODY);map_help.visible=full_map;get_viewport().set_input_as_handled();return
 if event.is_action_pressed('interact') and not opened and (inventory_panel==null or not inventory_panel.visible):arena.interact();get_viewport().set_input_as_handled();return
 if menu.visible:
  if event.is_action_pressed('cancel') and arena.state.expedition.get('active',false):close_menu()
  return
 super._input(event)
func _process(dt):
 super._process(dt)
 if custom_hud:
  navigator.arrange()
  return
 if navigator==null:
  menu.position=Vector2((get_viewport().get_visible_rect().size.x/hud_scale-680)*.5,100)
  menu.size=Vector2(680,450)
 hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 hint.size.x=minf(560,get_viewport().get_visible_rect().size.x/hud_scale-80)
 hint.position.x=(get_viewport().get_visible_rect().size.x/hud_scale-hint.size.x)*.5
 hint.position.y=get_viewport().get_visible_rect().size.y/hud_scale-260
 label.text='HP %.0f / %.0f'%[arena.state.player.vitals.hp,arena.state.player.vitals.max_hp]
 var near:Dictionary=arena.nearby() if arena.ready_world else {}
 hint.text=('[F]  '+near.get('label','')+'\n' if not near.is_empty() else '')+arena.message
 hint.visible=not full_map and not hint.text.is_empty()
 hint.set_meta("minimal_hud",true)
 hint.add_theme_color_override("font_shadow_color",Color.BLACK);hint.add_theme_constant_override("shadow_offset_y",2)
 map_title.text=arena.catalog.get(arena.state.expedition.get('map_id',''),{}).get('title','区域地图')
 if not arena.state.expedition.get('active',false) and not menu.visible and not opened and (inventory_panel==null or not inventory_panel.visible):show_departure()
 var tracked:=QuestPresentation.tracker(arena.state,arena.services.quests)
 if quest_list.text!=tracked:quest_list.text=tracked
 if navigator!=null:navigator.arrange()
 elif not full_map:map_view.position=Vector2(get_viewport().get_visible_rect().size.x/hud_scale-236,36)
 map_title.add_theme_font_override('font',preload('res://scripts/ui/keeper_theme.gd').pixel_font(12))
 quest_list.position=Vector2(get_viewport().get_visible_rect().size.x/hud_scale-232,224);quest_list.size.x=208;quest_list.set_meta('backdrop_rect',Rect2(-8,-8,224,112))
 map_view.queue_redraw()
