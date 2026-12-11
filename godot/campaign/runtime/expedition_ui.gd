extends CanvasLayer

signal menu_action(action: StringName)

const Chrome = preload("res://campaign/runtime/expedition_chrome.gd")
const GUIDE := [
	["A / D", "Move"], ["Space", "Jump"], ["W / S", "Climb"], ["S + Space", "Drop through"],
	["F", "Chain 3 hits · recover after the third"], ["Q", "Roll · dodge to riposte"],
	["X", "Signal bolt · earn on a relief run"], ["E", "Talk or interact"], ["H", "Use field dressing"], ["F5 / F9", "Record / load"],
]

var hud: Control
var health: ProgressBar
var health_label: Label
var dressing: Label
var location: Label
var goal: Label
var cue: Label
var boss: PanelContainer
var boss_name: Label
var boss_health: ProgressBar
var veil: ColorRect
var journal: PanelContainer
var journal_title: Label
var track_button: Button
var journal_goal: Label
var watch_log: VBoxContainer
var watch_stage_labels: Array[Label] = []
var fieldcraft: VBoxContainer
var fieldcraft_tab: Button
var journal_notes: VBoxContainer
var journal_scroll: ScrollContainer
var pause_panel: PanelContainer
var journal_cache := {}

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	hud = Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	build_vitals()
	build_tracker()
	build_modal()

func build_vitals() -> void:
	var frame := Chrome.panel()
	frame.position = Vector2(14, 12)
	hud.add_child(frame)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	frame.add_child(row)
	row.add_child(Chrome.portrait("Knight", 48))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	row.add_child(column)
	var line := HBoxContainer.new()
	column.add_child(line)
	line.add_child(Chrome.label("VITALITY", 14, Chrome.GOLD))
	health_label = Chrome.label("", 14)
	health_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	health_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(health_label)
	health = meter(136, Color("#ab4d50"))
	column.add_child(health)
	dressing = Chrome.label("", 14, Chrome.MUTED)
	column.add_child(dressing)

func meter(width: int, fill: Color) -> ProgressBar:
	var track := ProgressBar.new()
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.show_percentage = false
	track.custom_minimum_size = Vector2(width, 7)
	var rim := StyleBoxFlat.new()
	rim.bg_color = Color("#141019")
	rim.border_color = Color("#654039")
	rim.set_border_width_all(1)
	track.add_theme_stylebox_override("background", rim)
	var value := StyleBoxFlat.new()
	value.bg_color = fill
	value.border_color = fill.lightened(0.29)
	value.border_width_top = 1
	track.add_theme_stylebox_override("fill", value)
	return track

func build_tracker() -> void:
	var frame := Chrome.panel()
	frame.position = Vector2(586, 12)
	frame.custom_minimum_size.x = 360
	hud.add_child(frame)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	frame.add_child(row)
	row.add_child(Chrome.emblem(2))
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 3)
	row.add_child(column)
	location = Chrome.label("", 20, Chrome.GOLD, true)
	column.add_child(location)
	goal = Chrome.label("", 17)
	goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(goal)
	var hints := Chrome.label("[J] Journal    [Esc] Pause", 14, Chrome.MUTED)
	column.add_child(hints)
	var notice := Chrome.panel()
	notice.position = Vector2(290, 461)
	notice.custom_minimum_size.x = 380
	hud.add_child(notice)
	cue = Chrome.label("", 16, Chrome.GOLD)
	cue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.add_child(cue)
	boss = Chrome.panel()
	boss.position = Vector2(320, 16)
	boss.custom_minimum_size.x = 244
	hud.add_child(boss)
	var enemy := VBoxContainer.new()
	boss.add_child(enemy)
	boss_name = Chrome.label("The Toll-Keeper", 20, Chrome.GOLD, true)
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	enemy.add_child(boss_name)
	boss_health = meter(200, Color("#be6c46"))
	enemy.add_child(boss_health)

func build_modal() -> void:
	veil = ColorRect.new()
	veil.color = Color("#100e13ba")
	veil.size = Vector2(960, 540)
	add_child(veil)
	journal = Chrome.panel()
	journal.position = Vector2(88, 47)
	journal.custom_minimum_size = Vector2(784, 446)
	veil.add_child(journal)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	journal.add_child(content)
	var journal_header := heading(1, "Waykeeper’s Journal", "")
	fieldcraft_tab = action_button("Fieldcraft", "Tab", &"fieldcraft")
	fieldcraft_tab.custom_minimum_size = Vector2(138, 34)
	track_button = action_button("Track next", "T", &"track")
	track_button.custom_minimum_size = Vector2(144, 34)
	journal_header.add_child(track_button)
	journal_header.add_child(fieldcraft_tab)
	var close := action_button("Close", "J", &"resume")
	close.custom_minimum_size = Vector2(96, 34)
	journal_header.add_child(close)
	content.add_child(journal_header)
	content.add_child(Chrome.rule(1))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 24)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(columns)
	var pages := VBoxContainer.new()
	pages.custom_minimum_size.x = 286
	columns.add_child(pages)
	watch_log = VBoxContainer.new()
	watch_log.add_theme_constant_override("separation", 5)
	pages.add_child(watch_log)
	journal_title = Chrome.label("The Last Watch", 22, Chrome.GOLD, true)
	watch_log.add_child(journal_title)
	journal_goal = Chrome.label("", 17)
	journal_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	watch_log.add_child(journal_goal)
	watch_log.add_child(Chrome.rule(1))
	for entry in [
		"Iren asked you to find her sister Nell, the lampwright. Nell stayed behind to guide the last families home.",
		"You recovered Nell’s brass shutter from the woodland ridge guard.",
		"You fitted the shutter and lit the winter relay. Deepwood answered.",
		"You found Nell at the last lantern and set out for Refuge together.",
		"Fenn met you at the gate. Nell is home with Iren.",
	]:
		var record := Chrome.label(entry, 16)
		record.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		watch_stage_labels.append(record)
		watch_log.add_child(record)
	fieldcraft = VBoxContainer.new()
	fieldcraft.add_theme_constant_override("separation", 8)
	pages.add_child(fieldcraft)
	fieldcraft.add_child(Chrome.label("Fieldcraft", 22, Chrome.GOLD, true))
	for entry in GUIDE:
		var line := HBoxContainer.new()
		var key := Chrome.label(entry[0], 15, Chrome.GOLD)
		key.custom_minimum_size.x = 75
		line.add_child(key)
		line.add_child(Chrome.label(entry[1], 15))
		fieldcraft.add_child(line)
	show_fieldcraft(false)
	set_watch_progress(false, false, false, false)
	var records := VBoxContainer.new()
	records.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(records)
	records.add_child(heading(3, "Road Notes", ""))
	journal_scroll = ScrollContainer.new()
	journal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	journal_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	records.add_child(journal_scroll)
	var scrollbar := journal_scroll.get_v_scroll_bar()
	for state: String in ["scroll", "grabber", "grabber_highlight", "grabber_pressed"]:
		var rail := StyleBoxFlat.new()
		rail.bg_color = Color("#171219") if state == "scroll" else Color("#997653")
		rail.border_color = Color("#574033")
		rail.set_border_width_all(1)
		rail.content_margin_left = 4
		rail.content_margin_right = 4
		scrollbar.add_theme_stylebox_override(state, rail)
	journal_notes = VBoxContainer.new()
	journal_notes.add_theme_constant_override("separation", 5)
	journal_notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	journal_scroll.add_child(journal_notes)
	pause_panel = Chrome.panel()
	pause_panel.position = Vector2(293, 80)
	pause_panel.custom_minimum_size = Vector2(374, 380)
	veil.add_child(pause_panel)
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 7)
	pause_panel.add_child(actions)
	actions.add_child(heading(4, "Roadside Rest", "Paused"))
	actions.add_child(Chrome.rule(1))
	for entry in [
		["Resume expedition", "Esc", &"resume"],
		["Record checkpoint", "F5", &"save"],
		["Load recorded expedition", "F9", &"load"],
		["Restart from Refuge", "R", &"restart"],
		["Return to title", "Enter", &"title"],
	]:
		actions.add_child(action_button(entry[0], entry[1], entry[2]))

func heading(icon: int, title: String, aside: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(Chrome.emblem(icon))
	var name_text := Chrome.label(title, 25, Chrome.GOLD, true)
	name_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_text)
	row.add_child(Chrome.label(aside, 17, Chrome.MUTED))
	return row

func action_button(copy: String, key: String, action: StringName) -> Button:
	var button := Button.new()
	button.custom_minimum_size.y = 48
	for state: String in ["normal", "hover", "pressed"]:
		var skin := StyleBoxFlat.new()
		skin.bg_color = Color("#2b2228") if state == "normal" else Color("#493232")
		skin.border_color = Color("#684633") if state == "normal" else Chrome.GOLD
		skin.set_border_width_all(1)
		button.add_theme_stylebox_override(state, skin)
	button.focus_mode = Control.FOCUS_NONE
	var caption := Chrome.label(copy, 18)
	button.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption.offset_left = 13
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var binding := Chrome.label(key, 16, Chrome.GOLD)
	button.add_child(binding)
	binding.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	binding.offset_right = -13
	binding.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	binding.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	binding.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if action == &"fieldcraft":
		button.pressed.connect(func(): show_fieldcraft(not fieldcraft.visible))
	else:
		button.pressed.connect(func(): menu_action.emit(action))
	return button

func show_fieldcraft(active: bool) -> void:
	fieldcraft.visible = active
	watch_log.visible = not active
	var tab_caption := fieldcraft_tab.get_child(0) as Label
	tab_caption.text = "Quest log" if active else "Fieldcraft"

func set_tracking(title: String, can_cycle: bool) -> void:
	journal_title.text = title
	track_button.visible = can_cycle

func set_watch_progress(shutter: bool, winter_lit: bool, found: bool, home: bool, show_watch := true) -> void:
	var progress := [true, shutter, winter_lit, found, home]
	for index in progress.size():
		watch_stage_labels[index].visible = show_watch and progress[index]

func _unhandled_key_input(event: InputEvent) -> void:
	if not journal.is_visible_in_tree() or not event is InputEventKey or not event.pressed:
		return
	match event.keycode:
		KEY_T:
			if track_button.visible and not event.echo:
				menu_action.emit(&"track")
		KEY_TAB:
			if not event.echo:
				show_fieldcraft(not fieldcraft.visible)
		KEY_PAGEUP, KEY_UP:
			journal_scroll.scroll_vertical -= 100 if event.keycode == KEY_PAGEUP else 28
		KEY_PAGEDOWN, KEY_DOWN:
			journal_scroll.scroll_vertical += 100 if event.keycode == KEY_PAGEDOWN else 28
		_:
			return
	get_viewport().set_input_as_handled()

func refresh(place: String, objective: String, hp: int, maximum: int, has_dressing: bool, clue: String, guardian_hp: Vector2i, paused: bool, journal_open: bool, notes: Dictionary) -> void:
	location.text = place
	goal.text = objective
	health.max_value = maximum
	health.value = hp
	health_label.text = "%d / %d" % [hp, maximum]
	dressing.text = "[H] Dressing ×1" if has_dressing else "Dressing  —"
	cue.get_parent().visible = not clue.is_empty()
	cue.text = clue
	boss.visible = guardian_hp.y > 0
	if boss.visible:
		boss_health.max_value = guardian_hp.y
		boss_health.value = guardian_hp.x
	veil.visible = paused
	if journal_open and not journal.visible:
		show_fieldcraft(false)
	journal.visible = journal_open
	pause_panel.visible = not journal_open
	if journal_open:
		journal_goal.text = objective
		if journal_cache != notes or journal_notes.get_child_count() == 0:
			refresh_notes(notes)

func refresh_notes(notes: Dictionary) -> void:
	journal_cache = notes.duplicate()
	for item in journal_notes.get_children():
		journal_notes.remove_child(item)
		item.queue_free()
	if notes.is_empty():
		var blank := Chrome.label("You have yet to find traces of the old watch.", 17, Chrome.MUTED)
		blank.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		journal_notes.add_child(blank)
		return
	for title in notes:
		journal_notes.add_child(Chrome.rule(1))
		journal_notes.add_child(Chrome.label(title, 19, Chrome.GOLD, true))
		var details := Chrome.label(notes[title], 17)
		details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		journal_notes.add_child(details)
