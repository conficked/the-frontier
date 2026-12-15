extends CanvasLayer

# Landscape touch controls for phone browsers. Every touch is turned into the input actions that keyboard,
# mouse and pad already drive, so the hunter, the menus and the HUD keep a single input path.
# Held actions are pressed and released as InputEventActions, which both fire the event handlers
# (jump, roll, skill, special, art, flask, interact, pause) and set the polled state (move, attack, Aegis, climb).
# While touch drives, the engine's touch-to-mouse echo is off: that echo is a left click, and a left click attacks.
# Menus receive pointer clicks directly. Cinematics read a separate hold gesture.

const Ctx = preload("res://campaign/onslaught/ctx.gd")
const Hud = preload("res://campaign/onslaught/hud.gd")

const VIEW := Vector2(960, 540)
const PAD_RADIUS := 58.0
const PAD_REST := Vector2(122, 424)
# A thumb that lands here starts the floating movement pad. The HUD panel and party frames sit above it.
const PAD_ZONE := Rect2(0, 150, 440, 390)
const DEAD := 0.26
const FULL := 0.7
const CLIMB := 0.55
const HIT_SCALE := 1.22
const ALPHA := 0.78
# After a touch, mouse events for this long are the browser echoing the finger, not a real mouse.
const MOUSE_GRACE := 1.0

# Right-hand cluster, laid out for a landscape thumb. "edge" says which screen corner the spot follows inside the safe area.
const BUTTONS := {
	"attack": {"at": Vector2(868, 456), "r": 42.0, "action": "attack", "edge": "br"},
	"jump": {"at": Vector2(766, 478), "r": 30.0, "action": "jump", "edge": "br", "label": "JUMP"},
	"roll": {"at": Vector2(920, 372), "r": 26.0, "action": "roll", "edge": "br", "label": "DODGE"},
	"skill": {"at": Vector2(782, 396), "r": 26.0, "action": "hunt_skill", "edge": "br"},
	"special": {"at": Vector2(826, 338), "r": 26.0, "action": "hunt_special", "edge": "br"},
	"art": {"at": Vector2(888, 296), "r": 26.0, "action": "hunt_art", "edge": "br"},
	"flask": {"at": Vector2(700, 418), "r": 22.0, "action": "hunt_potion", "edge": "br"},
	"interact": {"at": Vector2(686, 488), "r": 26.0, "action": "interact", "edge": "br"},
	"pause": {"at": Vector2(936, 22), "r": 16.0, "action": "pause", "edge": "tr", "label": "II"},
	"back": {"at": Vector2(30, 30), "r": 18.0, "action": "ui_cancel", "edge": "tl", "label": "BACK"},
}
# Atlas columns in hud.gd's ability sheet: attack, skill, special, art; the flask sits at (0, 280).
const ATLAS := {"attack": 0, "skill": 1, "special": 2, "art": 3}

var world
var active := false
var safe := Rect2(Vector2.ZERO, VIEW)
var _canvas: Control
var _fingers := {}
var _held := {}
var _dead := {}
var _pad_finger := -1
var _pad_origin := PAD_REST
var _pad_pos := PAD_REST
var _pointer := -1
var _emulated := true
var _last_touch := -100.0
var _time := 0.0
var _was_open := false


class _Canvas extends Control:
	var touch
	func _draw() -> void:
		touch._paint(self)


func setup(w) -> void:
	world = w
	layer = 35
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = _Canvas.new()
	_canvas.touch = self
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)


func _ready() -> void:
	get_tree().root.size_changed.connect(refresh_safe_area)
	refresh_safe_area()
	# Phones and tablets start in touch mode; desktops switch the first time a finger lands.
	if DisplayServer.is_touchscreen_available() and (OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")):
		set_active(true)


# The safe area arrives in screen pixels; the controls live in the 960x540 viewport.
func refresh_safe_area() -> void:
	var screen := Rect2(DisplayServer.get_display_safe_area())
	screen.position -= Vector2(DisplayServer.window_get_position())
	var view := get_tree().root.get_final_transform().affine_inverse() * screen
	var full := Rect2(Vector2.ZERO, VIEW)
	var r := full.intersection(view)
	# A safe area that would leave less than half the view is a bad report, not a real notch.
	safe = r if r.size.x >= VIEW.x * 0.5 and r.size.y >= VIEW.y * 0.5 else full
	if world != null and world.hud != null:
		world.hud.safe = safe
	if _pad_finger < 0:
		_pad_origin = pad_rest()
		_pad_pos = _pad_origin


func set_active(on: bool) -> void:
	if on == active:
		return
	active = on
	release_all()
	if on:
		_emulated = Input.emulate_mouse_from_touch
		Input.emulate_mouse_from_touch = false
		# The finger that switched us over was already echoed as a pressed left click; close it before it sticks.
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			var up := InputEventMouseButton.new()
			up.device = InputEvent.DEVICE_ID_EMULATION
			up.button_index = MOUSE_BUTTON_LEFT
			up.pressed = false
			Input.parse_input_event(up)
	else:
		Input.emulate_mouse_from_touch = _emulated
	if world != null and world.hud != null:
		world.hud.touch = on


func control_scale() -> float:
	return clampf(float(Ctx.save.data.settings.touch_size) / 100.0, 0.85, 1.15)


func lift() -> float:
	return clampf(float(Ctx.save.data.settings.touch_lift), 0.0, 50.0)


func pad_rest() -> Vector2:
	return PAD_REST + Vector2(safe.position.x, safe.end.y - VIEW.y - lift())


func radius(id: String) -> float:
	return float(BUTTONS[id].r) * (control_scale() if BUTTONS[id].edge == "br" else 1.0)


# Where a control sits once the safe area is applied.
func spot(id: String) -> Vector2:
	var b: Dictionary = BUTTONS[id]
	var at: Vector2 = b.at
	var edge: String = b.edge
	if edge == "br":
		return safe.end - (VIEW - at) * control_scale() - Vector2.DOWN * lift()
	at.x += safe.position.x if edge.ends_with("l") else safe.end.x - VIEW.x
	at.y += safe.position.y if edge.begins_with("t") else safe.end.y - VIEW.y
	return at


func pad_zone() -> Rect2:
	return Rect2(PAD_ZONE.position + Vector2(safe.position.x, 0), PAD_ZONE.size).intersection(safe)


func playing() -> bool:
	if world == null or world.hunter == null or world.menus.is_open():
		return false
	return world.mode == "field" or world.mode == "camp"


# Which controls a finger can reach right now.
func visible_buttons() -> Array:
	if not active:
		return []
	if world.menus.is_open():
		return ["back"] if world.menus._back.is_valid() else []
	if not playing():
		return []
	var out := ["attack", "jump", "roll", "skill", "special", "art", "flask", "pause"]
	if world.interact_label() != "":
		out.append("interact")
	return out


func button_at(pos: Vector2) -> String:
	var best := ""
	var best_d := INF
	for id in visible_buttons():
		var d := pos.distance_to(spot(id))
		if d <= radius(id) * HIT_SCALE and d < best_d:
			best = id
			best_d = d
	return best


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_last_touch = _time
		set_active(true)
		if event is InputEventScreenTouch:
			if event.pressed and not event.canceled:
				_finger_down(event.index, event.position)
			else:
				_finger_up(event.index, event.position)
		else:
			_finger_drag(event.index, event.position)
		# Raw touches stop here; the GUI only ever sees the clicks pushed below.
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton or event is InputEventMouseMotion:
		# Echoed and pushed clicks are ours. A real mouse that moves or clicks hands control back to it.
		if event.device != InputEvent.DEVICE_ID_EMULATION and active and _time - _last_touch > MOUSE_GRACE \
				and (event is InputEventMouseButton or event.relative.length() > 2.0):
			set_active(false)
		return
	if not active:
		return
	if (event is InputEventKey and event.pressed) or (event is InputEventJoypadButton and event.pressed) \
			or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.6):
		set_active(false)


func _finger_down(index: int, pos: Vector2) -> void:
	# The browser reuses a finger's index. A press on an index still marked down means its lift was lost: let it go first.
	if _fingers.has(index):
		_finger_up(index, pos)
	_dead.erase(index)
	var id := button_at(pos)
	if id != "":
		var held := _fingers.values().has(id)
		_fingers[index] = id
		if held:
			return
		_press(String(BUTTONS[id].action))
		if id == "back" or id == "pause":
			# Menus and pause act on the press; let go of the action on the same tap.
			_fingers.erase(index)
			_release(String(BUTTONS[id].action))
		return
	if playing():
		if _pad_finger < 0 and pad_zone().has_point(pos):
			_pad_finger = index
			_fingers[index] = "pad"
			var zone := pad_zone().grow(-PAD_RADIUS * 0.6)
			_pad_origin = pos.clamp(zone.position, zone.end)
			_pad_pos = pos
			_steer()
		return
	if world.mode == "cinematic" and not world.menus.is_open():
		_fingers[index] = "skip"
		return
	# Menus, story screens and the title use one finger as the mouse.
	if _pointer < 0:
		_pointer = index
		_fingers[index] = "pointer"
		_click(pos, true)


func _finger_drag(index: int, pos: Vector2) -> void:
	if _dead.has(index):
		return
	if index == _pointer:
		var move := InputEventMouseMotion.new()
		move.device = InputEvent.DEVICE_ID_EMULATION
		move.position = pos
		move.global_position = pos
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		_push.call_deferred(move)
		return
	if index != _pad_finger:
		return
	_pad_pos = pos
	var off := _pad_pos - _pad_origin
	# Past the rim, the pad follows the thumb so reversing direction is immediate.
	if off.length() > PAD_RADIUS:
		_pad_origin = _pad_pos - off.normalized() * PAD_RADIUS
	_steer()


func _finger_up(index: int, pos: Vector2) -> void:
	_dead.erase(index)
	var id: String = _fingers.get(index, "")
	_fingers.erase(index)
	if id == "pointer":
		_pointer = -1
		# Once the menu has closed under the finger, the lift is nobody's click.
		if not playing():
			_click(pos, false)
	elif id == "pad":
		_pad_finger = -1
		_pad_origin = pad_rest()
		_pad_pos = _pad_origin
		for action in ["move_left", "move_right", "climb_up", "climb_down", "drop_through"]:
			_release(action)
	elif id != "" and id != "skip" and not _fingers.values().has(id):
		_release(String(BUTTONS[id].action))


# The pad's tilt becomes move strength left or right, and climb up, or climb down with drop-through.
func pad_vector() -> Vector2:
	if _pad_finger < 0:
		return Vector2.ZERO
	return ((_pad_pos - _pad_origin) / PAD_RADIUS).limit_length(1.0)


func _steer() -> void:
	var v := pad_vector()
	var x := v.x
	# A mostly vertical push climbs; ladders ignore the climb while any sideways move is held.
	if absf(v.y) > CLIMB and absf(x) < 0.5:
		x = 0.0
	var strength := clampf((absf(x) - DEAD) / (FULL - DEAD), 0.35, 1.0)
	_axis("move_right", x > DEAD, strength)
	_axis("move_left", x < -DEAD, strength)
	_axis("climb_up", v.y < -CLIMB, 1.0)
	_axis("climb_down", v.y > CLIMB, 1.0)
	_axis("drop_through", v.y > CLIMB, 1.0)


func _axis(action: String, on: bool, strength: float) -> void:
	if not on:
		_release(action)
	elif not _held.has(action) or absf(float(_held[action]) - strength) > 0.05:
		_press(action, strength)


func _press(action: String, strength := 1.0) -> void:
	_held[action] = strength
	_send.call_deferred(action, true, strength)


func _release(action: String) -> void:
	if not _held.has(action):
		return
	_held.erase(action)
	_send.call_deferred(action, false, 0.0)


# A click pushed into the viewport reaches buttons and _input handlers but sets no action state.
func _click(pos: Vector2, pressed: bool) -> void:
	if pressed:
		var move := InputEventMouseMotion.new()
		move.device = InputEvent.DEVICE_ID_EMULATION
		move.position = pos
		move.global_position = pos
		_push.call_deferred(move)
	var ev := InputEventMouseButton.new()
	ev.device = InputEvent.DEVICE_ID_EMULATION
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	_push.call_deferred(ev)


func _push(ev: InputEvent) -> void:
	get_viewport().push_input(ev, true)


func _send(action: String, pressed: bool, strength: float) -> void:
	if not InputMap.has_action(action):
		return
	var ev := InputEventAction.new()
	# Its own device, so a touch release never lets go of the same action held on a key or pad.
	ev.device = InputEvent.DEVICE_ID_EMULATION
	ev.action = action
	ev.pressed = pressed
	ev.strength = strength
	Input.parse_input_event(ev)


func is_held(action: String) -> bool:
	return _held.has(action)


func holding_skip() -> bool:
	return _fingers.values().has("skip")


# Lets go of everything touch is holding. Fingers still on the glass are ignored until they lift.
func release_all() -> void:
	for action in _held.keys():
		_release(action)
	for index in _fingers:
		# A menu button held down when the screen changed still gets its release, so it doesn't stay pressed.
		if index == _pointer and not playing():
			_click(get_viewport().get_mouse_position(), false)
		_dead[index] = true
	_fingers.clear()
	_pad_finger = -1
	_pointer = -1
	_pad_origin = pad_rest()
	_pad_pos = _pad_origin


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			release_all()


func _process(delta: float) -> void:
	_time += delta
	# Opening any menu, a cinematic or the title takes the hunter's hands off the controls. Fingers still down
	# stay ignored until they lift, so the thumb that opened the screen can't also press what appears under it.
	var open: bool = not playing()
	if active and open and not _was_open:
		release_all()
	_was_open = open
	if _held.has("interact") and world.interact_label() == "":
		_release("interact")
	_canvas.visible = active
	if active:
		if _pad_finger < 0:
			_pad_origin = pad_rest()
			_pad_pos = _pad_origin
		_canvas.modulate.a = clampf(float(Ctx.save.data.settings.touch_opacity) / 100.0, 0.4, 1.0) if playing() else 1.0
		_canvas.queue_redraw()


func _paint(c: Control) -> void:
	var shown := visible_buttons()
	if shown.is_empty():
		return
	var font: Font = Ctx.assets.ui_font if Ctx.assets != null else ThemeDB.fallback_font
	if playing():
		var base := _pad_origin
		var knob := _pad_origin + pad_vector() * PAD_RADIUS
		var on := _pad_finger >= 0
		c.draw_circle(base, PAD_RADIUS, Color(0.05, 0.04, 0.06, (0.42 if on else 0.24) * ALPHA))
		c.draw_arc(base, PAD_RADIUS, 0.0, TAU, 48, Color(0.85, 0.75, 0.55, (0.75 if on else 0.4) * ALPHA), 2.0)
		c.draw_circle(knob, PAD_RADIUS * 0.42, Color(0.95, 0.88, 0.7, (0.7 if on else 0.35) * ALPHA))
	var h = world.hunter
	for id in shown:
		var at := spot(id)
		var r := radius(id)
		var down: bool = _fingers.values().has(id)
		c.draw_circle(at, r, Color(0.05, 0.04, 0.06, (0.75 if down else 0.5) * ALPHA))
		var ring := Color(1.0, 0.85, 0.5) if down else Color(0.78, 0.68, 0.52)
		var fill := _fraction(id, h)
		if id == "art" and fill >= 1.0:
			ring = Color(1.0, 0.81, 0.34)
			c.draw_arc(at, r + 4.0, 0.0, TAU, 40, Color(ring, 0.5 + sin(_time * 5.0) * 0.3), 3.0)
		elif id == "skill" and h.guard_broken:
			ring = Color(1.0, 0.31, 0.22)
		c.draw_arc(at, r, 0.0, TAU, 40, Color(ring, ALPHA + 0.2), 2.0)
		if fill < 1.0:
			c.draw_arc(at, r + 3.0, -PI / 2.0, -PI / 2.0 + TAU * fill, 40, Color(0.74, 0.92, 1.0, 0.9), 3.0)
		if ATLAS.has(id) or id == "flask":
			var row: int = Hud.ABILITY_ROWS[h.class_id][0]
			var source := Rect2(int(ATLAS[id]) * 40, row * 40, 40, 40) if ATLAS.has(id) else Rect2(0, 280, 40, 40)
			var size := r * 1.25
			var tint := Color(1, 1, 1, 1.0) if fill >= 1.0 else Color(0.55, 0.55, 0.6, ALPHA)
			c.draw_texture_rect_region(Hud.ABILITIES, Rect2(at - Vector2(size, size) * 0.5, Vector2(size, size)), source, tint)
		if id == "special" and not h.special_unlocked:
			var lock := at + Vector2(0.45, 0.45) * r
			c.draw_arc(lock, 4.0, PI, TAU, 12, Color.WHITE, 2.0)
			c.draw_rect(Rect2(lock - Vector2(6, 0), Vector2(12, 9)), Color.WHITE)
			c.draw_circle(lock + Vector2(0, 4), 2, Color.BLACK)
		var label: String = String(BUTTONS[id].get("label", ""))
		if id == "interact":
			label = world.interact_label()
		elif id == "flask":
			label = "%d" % h.potions
		if label != "":
			var y := at.y + 3.0 if not (ATLAS.has(id) or id == "flask") else at.y + r + 10.0
			c.draw_string_outline(font, Vector2(at.x - 40, y), label, HORIZONTAL_ALIGNMENT_CENTER, 80, 8, 3, Color(0, 0, 0, 0.8))
			c.draw_string(font, Vector2(at.x - 40, y), label, HORIZONTAL_ALIGNMENT_CENTER, 80, 8, Color(1, 0.95, 0.82, 1.0))


# Cooldowns and charges, read from the same hunter fields the ability bar uses.
func _fraction(id: String, h) -> float:
	if h == null:
		return 1.0
	match id:
		"skill":
			if String(h.cdef.skill.id) == "aegis":
				return h.guard_fraction()
			return clampf(1.0 - h.skill_cd / (float(h.cdef.skill.cd) * h.cd_mult), 0.0, 1.0)
		"special":
			if not h.special_unlocked:
				return 0.0
			return clampf(1.0 - h.special_cd / (float(h.cdef.special.cd) * h.cd_mult), 0.0, 1.0)
		"art":
			return clampf(h.meter / 100.0, 0.0, 1.0)
		"flask":
			return 1.0 if h.potions > 0 else 0.0
	return 1.0
