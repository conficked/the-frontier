extends "res://campaign/onslaught/cinematic.gd"

const DAWN := Color(1.12, 0.97, 0.82)
const GHOST := Color(0.72, 0.86, 1.25)
const RELIGHT := [12.0, 14.0, 16.0, 17.0, 18.0, 19.0, 20.0, 21.0, 22.0, 23.0, 24.0]
const GARRISON_X := Db.HALVARD_FOOT.x
const EAST := preload("res://campaign/onslaught/east_road.gd").INSERT_WIDTH
const POLE_X := 560.0
const POLE_TOP := 300.0

# The western checkpoints sit on map seams. Stage these fires inside their landscapes.
const WEST_SITES := {"woodland": 440.0, "causeway": 1620.0, "dusk": 2744.0, "caverns": 3924.0}

var oath_band: Array = []
var last_order := false
var dawn := 0.0
var ash: Array[Dictionary] = []
var blooms: Array[Dictionary] = []
var pole := false
var cid := "knight"
var band_ids: Array = []
var _fx_node: Node2D
var _dawn_layer: CanvasLayer
var _dawn_rect: Control
var _prev_mode := ""
var _muted: Array = []


class Rewind:
	extends Sprite2D
	var fps := 16.0
	var count := 1
	var acc := 0.0

	func _process(delta: float) -> void:
		acc += delta * fps
		frame = maxi(0, count - 1 - int(acc))


func _init() -> void:
	length = 96.0
	music_key = "epilogue"
	title_text = "The Frontier"
	title_sub = "THE FIRES STAY LIT"


func play(w, done: Callable) -> void:
	if last_order:
		music_key = w.region.music
		length = 21.0
	_prev_mode = w.mode
	w.mode = "cinematic"
	for n in [w.actors, w.enemy_bullets, w.player_shots, w.fx, w._pickup_layer, w._mark_layer, w.art_fx, w.pit_cues]:
		if n != null:
			_muted.append({"node": n, "vis": n.visible, "pm": n.process_mode})
			n.visible = false
			n.process_mode = Node.PROCESS_MODE_DISABLED
	cid = String(Ctx.save.data.get("class", "knight"))
	if not Db.CLASSES.has(cid):
		cid = "knight"
	var order: Array = Db.band_order(cid)
	for id in Ctx.save.data.get("band", []):
		if order.has(id) and not band_ids.has(id):
			band_ids.append(id)
	if band_ids.is_empty():
		band_ids = order.slice(0, 3)
	super(w, done)


func finish() -> void:
	if finished:
		return
	for m in _muted:
		if is_instance_valid(m.node):
			m.node.visible = m.vis
			m.node.process_mode = m.pm
	if world.mode == "cinematic" and _prev_mode != "cinematic":
		world.mode = _prev_mode
	super()


func _process(delta: float) -> void:
	if finished:
		return
	_tick_extra(delta)
	super(delta)


func _draw() -> void:
	if pole:
		draw_rect(Rect2(POLE_X - 2.0, POLE_TOP - 6.0, 4.0, 480.0 - POLE_TOP + 6.0), Color(0.24, 0.17, 0.12))
		draw_rect(Rect2(POLE_X - 1.0, POLE_TOP - 6.0, 1.0, 480.0 - POLE_TOP + 6.0), Color(0.45, 0.34, 0.22))
		draw_circle(Vector2(POLE_X, POLE_TOP - 8.0), 4.0, Color(0.85, 0.72, 0.4))
	super()


# --- extras ----------------------------------------------------------------

func _build_extras() -> void:
	_fx_node = Node2D.new()
	_fx_node.z_index = 9
	_fx_node.draw.connect(_draw_extra)
	add_child(_fx_node)
	_dawn_layer = CanvasLayer.new()
	_dawn_layer.layer = 20
	add_child(_dawn_layer)
	_dawn_rect = Control.new()
	_dawn_rect.size = Vector2(960, 540)
	_dawn_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_dawn_rect.material = mat
	_dawn_rect.draw.connect(_draw_dawn)
	_dawn_layer.add_child(_dawn_rect)


func _tick_extra(delta: float) -> void:
	for p in ash.duplicate():
		p.life -= delta
		p.v += Vector2(18.0 * sin(t * 1.3 + p.seed), -6.0) * delta
		p.p += p.v * delta
		if p.life <= 0.0:
			ash.erase(p)
	for b in blooms.duplicate():
		b.age += delta
		if b.age >= b.life:
			blooms.erase(b)
	for f in shots:
		if f.lit > 0.5 and _rng.randf() < 0.18:
			sparks.append({"p": f.pos + Vector2(_rng.randf_range(-8, 8), -30.0 * f.sc * 0.5), "v": Vector2(_rng.randf_range(-12, 12), _rng.randf_range(-90, -40)), "life": 1.1, "col": Color(1.0, 0.7, 0.3)})
	_fx_node.queue_redraw()
	_dawn_rect.queue_redraw()


func _draw_extra() -> void:
	for f in shots:
		if f.lit > 0.0:
			var g := float(f.lit) * (0.85 + 0.15 * sin(t * 7.0 + f.pos.x))
			_fx_node.draw_circle(f.pos + Vector2(0, -40), 130.0, Color(1.0, 0.6, 0.25, 0.05 * g))
			_fx_node.draw_circle(f.pos + Vector2(0, -40), 70.0, Color(1.0, 0.7, 0.35, 0.08 * g))
	for b in blooms:
		var k: float = b.age / b.life
		var c: Color = b.col
		_fx_node.draw_circle(b.p, lerpf(6.0, float(b.r), k), Color(c.r, c.g, c.b, (1.0 - k) * 0.22))
		_fx_node.draw_arc(b.p, lerpf(4.0, float(b.r) * 1.2, k), 0.0, TAU, 32, Color(c.r, c.g, c.b, (1.0 - k) * 0.3), 2.0)
	for p in ash:
		var a := clampf(float(p.life) / 1.5, 0.0, 1.0)
		var c2: Color = p.col
		_fx_node.draw_rect(Rect2(p.p, Vector2(p.s, p.s)), Color(c2.r, c2.g, c2.b, c2.a * a))


func _draw_dawn() -> void:
	if dawn <= 0.0:
		return
	var r := _dawn_rect
	var warm := Color(1.0, 0.62, 0.28, 0.32 * dawn)
	var none := Color(1.0, 0.62, 0.28, 0.0)
	r.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(960, 0), Vector2(960, 300), Vector2(0, 300)]), PackedColorArray([warm * Color(1, 1, 1, 0.5), warm, none, none]))
	for i in 4:
		var sway := sin(t * 0.25 + i * 1.7) * 18.0
		var x0 := 980.0 - i * 150.0 + sway
		var wid := 40.0 + i * 14.0
		var a := (0.12 - i * 0.015) * dawn
		var top := Color(1.0, 0.85, 0.55, a)
		var bot := Color(1.0, 0.85, 0.55, 0.0)
		r.draw_polygon(PackedVector2Array([Vector2(x0, -10), Vector2(x0 + wid, -10), Vector2(x0 - 330 + wid * 2.0, 560), Vector2(x0 - 420, 560)]), PackedColorArray([top, top, bot, bot]))


func ash_burst(origin: Vector2, n: int, spread: Vector2, col := Color(0.55, 0.52, 0.5, 0.85)) -> void:
	for i in n:
		ash.append({"p": origin + Vector2(_rng.randf_range(-spread.x, spread.x), _rng.randf_range(-spread.y, 0.0)),
			"v": Vector2(_rng.randf_range(-30, 40), _rng.randf_range(-70, -15)), "life": _rng.randf_range(2.5, 5.5),
			"s": _rng.randf_range(1.5, 3.5), "seed": _rng.randf() * TAU, "col": col})


func bloom(p: Vector2, r: float, col: Color, life := 0.9) -> void:
	blooms.append({"p": p, "r": r, "col": col, "age": 0.0, "life": life})


func reset() -> void:
	clear_cast()
	ash.clear()
	blooms.clear()
	pole = false
	embers = 0.0
	snow = 0.0


func ghost(key: String, id: String, pos: Vector2, left: bool, alpha: float, dur := 1.2) -> Node2D:
	var g := actor(key, id, pos, left, 2.0)
	g.shadow = false
	g.queue_redraw()
	g.set_outline(Color(0.8, 0.92, 1.0, 0.45))
	g.flash(0.22, Color(0.78, 0.9, 1.0), 0.0)
	g.z_index = 2
	g.modulate = Color(GHOST.r, GHOST.g, GHOST.b, 0.0)
	create_tween().tween_property(g, "modulate:a", alpha, dur)
	return g


func vanish(key: String, dur: float, rise := 40.0) -> void:
	var g: Node2D = cast.get(key)
	if g == null or not is_instance_valid(g):
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(g, "modulate:a", 0.0, dur)
	tw.tween_property(g, "position:y", g.position.y - rise, dur).set_trans(Tween.TRANS_SINE)


func later(d: float, f: Callable) -> void:
	var tw := create_tween()
	tw.tween_interval(d)
	tw.tween_callback(f)


func tween_self(prop: String, v: float, dur: float) -> void:
	create_tween().tween_property(self, prop, v, dur)


func hero_id() -> String:
	return String(Db.CLASSES[cid].actor)


func mate_id(id: String) -> String:
	return String(Db.COMPANIONS[id].actor)


func line(id: String, text: String) -> void:
	var c: Dictionary = Db.COMPANIONS[id]
	say(String(c.short), text, c.color, String(c.actor))


# --- the epilogue ----------------------------------------------------------

func _script() -> void:
	_build_extras()
	if last_order:
		_last_order()
		return
	var halvard := aid("w_halvard", "m_knight_templar")
	var watch := [aid("w_aldric", "m_swordsman"), aid("w_corin", "m_archer"), aid("w_watch_knight", "m_knight"), aid("w_watch_soldier", "m_soldier"),
		aid("w_watch_archer", "m_archer"), aid("w_watch_swordsman", "m_swordsman"), aid("w_watch_lancer", "m_lancer")]
	grade(0.0, Color(1.0, 0.78, 0.72), 0.65, 0.03)

	at(0.0, func():
		bars = 1.0
		fade = 1.0
		fade_to(0.0, 1.6)
		deepwood_end())
	at(0.3, func(): cam(Vector2(9060 + EAST, 190), 1.05, 9.4))
	at(2.0, func(): narrate("Pyreheart burns out.", 4.5))
	for gt in [2.6, 4.1, 5.4]:
		at(gt, func(): gutter())
	at(4.0, func():
		grade(0.0, DAWN * Color(0.95, 0.95, 1.0), 0.45, 0.02, 5.5)
		tween_self("dawn", 0.7, 6.0))
	at(6.6, func(): crumble())
	at(9.2, func(): fade_to(1.0, 0.8))

	at(10.0, func(): cut(func(): road_scene()))
	at(10.8, func(): narrate("One by one, the fires along the road came back.", 8.5))
	for i in RELIGHT.size():
		if i > 0:
			at(RELIGHT[i] - 0.26, func(): frame_fire(i))
		at(RELIGHT[i], func(): relight(i))
	at(24.6, func(): fade_to(1.0, 0.5))

	at(25.1, func(): cut(func(): garrison_scene()))
	at(25.6, func(): walk("harl", 40.0, true, GARRISON_X - 68.0))
	at(26.2, func(): walk("hero", 30.0, true, GARRISON_X - 140.0))
	at(27.0, func(): focus("halvard", 2.0, 2.6, -40.0))
	at(27.2, func(): thaw())
	for ft in [27.4, 28.8, 30.2, 31.4]:
		at(ft, func(): frost_crack())
	at(29.6, func():
		focus("harl", 2.4, 1.2, 36.0)
		say("Harl", "Oath's done, sir. You can rest.", HARL_C, "m_soldier"))
	at(32.4, func():
		var h: Node2D = cast.get("halvard")
		if h != null:
			h.play("idle", true, 0.6)
		focus("halvard", 2.3, 1.4, -24.0))
	at(34.0, func(): halvard_rises(halvard))
	at(37.6, func():
		focus("harl", 2.5, 0.9, 30.0)
		say("Harl", "Always, sir.", HARL_C, "m_soldier"))
	at(39.6, func():
		vanish("ghost", 3.8, 170.0)
		var gy := ground(GARRISON_X, 200.0)
		cam(Vector2(GARRISON_X - 30.0, gy - 128.0), 1.5, 4.2)
		tween_self("dawn", 0.85, 3.5)
		grade(0.0, DAWN, 0.4, 0.02, 3.5))
	at(43.2, func(): fade_to(1.0, 0.8))

	at(44.0, func(): cut(func(): refuge_scene()))
	at(44.4, func():
		world.inner_gate.open()
		sfx("gate_horn", -6.0, 1.05))
	at(45.0, func():
		march_in()
		cam(Vector2(400, 480 - 100.0 / 1.4), 1.4, 3.4)
		loop_sfx("crowd_murmur", -16.0, true))
	at(48.4, func(): hoist())
	at(50.0, func(): banner_up())
	at(51.6, func(): focus("hero", 1.6, 1.4, -70.0))
	var says := band_lines()
	var st := 52.6
	for s in says:
		var key: String = s[0]
		var id: String = s[1]
		var text: String = s[2]
		at(st, func():
			focus(key, 2.3, 0.9, 20.0)
			line(id, text))
		st += Dialogue.duration(text) + 0.4
	if st < 60.0:
		at(st, func(): cam(Vector2(700, 480 - 100.0 / 1.1), 1.1, 63.4 - st))
	at(63.2, func(): fade_to(1.0, 0.8))

	at(64.0, func(): gatebook_scene(halvard, watch))
	at(65.0, func(): narrate("Captain Halvard. Aldric. Corin. And ninety-seven more.", 5.6))
	for pulse in [[65.2, "g0"], [66.5, "g1"], [67.3, "g2"]]:
		at(pulse[0], func(): ghost_pulse(pulse[1]))
	at(70.6, func():
		focus("hero", 2.0, 2.8, -40.0)
		grade(0.0, DAWN, 0.45, 0.02, 2.5))
	at(71.6, func():
		narrate("And one name added beneath them: %s, of the Watch." % String(Db.CLASSES[cid].name), 6.2)
		var h: Node2D = cast.get("hero")
		if h != null:
			h.set_outline(Color(1.0, 0.82, 0.45, 0.9))
			h.flash(0.5, GOLD, 1.5)
		flash_col = GOLD
		flash = 0.25)
	for i in 12:
		at(76.0 + i * 0.22, func():
			vanish("g%d" % i, 1.8, 36.0)
			var g: Node2D = cast.get("g%d" % i)
			if g != null:
				for k in 6:
					sparks.append({"p": g.position + Vector2(_rng.randf_range(-10, 10), _rng.randf_range(-50, -5)), "v": Vector2(_rng.randf_range(-8, 8), _rng.randf_range(-50, -20)), "life": 1.4, "col": Color(0.75, 0.9, 1.0, 0.8)}))
	at(77.6, func():
		var h2: Node2D = cast.get("hero")
		if h2 != null:
			h2.set_outline(Color(0, 0, 0, 0)))
	at(78.4, func():
		for v in world.camp.villagers:
			var nm := String(v.identity.name).to_lower()
			v.visible = not Db.COMPANIONS.keys().any(func(id): return nm.begins_with(String(id)))
		for k in cast.keys():
			if (String(k).begins_with("b_") or String(k).begins_with("guard")) and is_instance_valid(cast[k]):
				cast[k].visible = true
		cam(Vector2(760, 270), 1.0, 7.0)
		embers = 0.3
		tween_self("dawn", 1.0, 5.0)
		loop_sfx("crowd_murmur", -20.0, true))

	at(84.0, func():
		create_tween().tween_property(self, "title_a", 1.0, 0.5)
		fade_to(0.72, 0.5)
		flash_col = Color(1.0, 0.85, 0.6)
		flash = 0.55
		shake(3.0))
	at(91.0, func():
		fade_to(1.0, 4.0)
		loop_sfx("crowd_murmur", 0.0, false))
	at(93.4, func(): create_tween().tween_property(self, "title_a", 0.0, 1.6))


func deepwood_end() -> void:
	var px := 9150.0 + EAST
	var p := strip("pyreheart.png", Vector2(px, 300), 2.2, 2)
	if p != null:
		p.modulate = Color(1.35, 1.05, 0.9)
		cast["pyre"] = p
	embers = 0.55
	var hx := 8940.0 + EAST
	actor("hero", hero_id(), Vector2(hx, ground(hx, 0.0)), false, 2.0)
	for i in band_ids.size():
		var bx := hx - 40.0 - i * 36.0
		var a := actor("b_" + String(band_ids[i]), mate_id(band_ids[i]), Vector2(bx, ground(bx, 0.0)), false, 2.0)
		a.z_index = 5
	cam(Vector2(9140 + EAST, 170), 1.55)


func gutter() -> void:
	var p: Node2D = cast.get("pyre")
	if p == null:
		return
	p.fps = maxf(2.0, p.fps * 0.6)
	var tw := create_tween()
	tw.tween_property(p, "modulate", Color(1.6, 1.2, 1.0), 0.08)
	tw.tween_property(p, "modulate", p.modulate.darkened(0.28), 0.9)
	ash_burst(p.position + Vector2(0, -120), 22, Vector2(90, 120))
	shake(2.5)
	sfx("fire_snuff", -6.0, 0.6)
	embers = maxf(0.0, embers - 0.15)


func crumble() -> void:
	var p: Node2D = cast.get("pyre")
	if p == null:
		return
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(p, "scale", Vector2(2.9, 0.05), 2.4)
	tw.tween_property(p, "modulate", Color(0.25, 0.22, 0.22, 0.0), 2.4)
	for k in 5:
		var d := k * 0.45
		later(d, func():
			if is_instance_valid(p):
				ash_burst(p.position + Vector2(0, -230.0 + k * 45.0), 34, Vector2(130, 30)))
	ash_burst(p.position + Vector2(0, -40), 40, Vector2(150, 200), Color(1.0, 0.55, 0.25, 0.9))
	bloom(p.position + Vector2(0, -120), 260.0, Color(1.0, 0.75, 0.45), 1.6)
	sfx("warden_roar_low", -6.0, 0.6)
	sfx("boss_die", -8.0, 0.7)
	shake(7.0)
	flash_col = Color(1.0, 0.8, 0.55)
	flash = 0.4
	embers = 0.0


func road_scene() -> void:
	reset()
	stage_field()
	grade(0.0, Color(1.06, 0.95, 0.86), 0.45, 0.02)
	dawn = 0.55
	for i in Db.ROUTE.size():
		var region: Dictionary = Db.REGIONS[Db.ROUTE[-1 - i]]
		var pos: Vector2 = region.fire
		if WEST_SITES.has(region.id):
			pos.x = WEST_SITES[region.id]
			pos.y = ground(pos.x, 200.0)
		var f := {"pos": pos, "lit": 0.0, "sc": 3.0, "node": strip("road_fire_out.png", pos, 3.0)}
		if f.node != null:
			f.node.acc = 99.0
			f.node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			f.node.modulate = Color(0.7, 0.7, 0.75)
		shots.append(f)
	frame_fire(0)


func frame_fire(i: int) -> void:
	var pos: Vector2 = shots[i].pos
	var center := Vector2(clampf(pos.x, 400.0, world.extension.world_right() - 400.0), pos.y - 78.0)
	var duration: float = RELIGHT[i + 1] - RELIGHT[i] if i + 1 < RELIGHT.size() else 1.0
	cam(center + Vector2(28, 0), 1.22)
	cam(center, 1.32, duration)


func relight(i: int) -> void:
	if i >= shots.size():
		return
	var f: Dictionary = shots[i]
	if f.node != null and is_instance_valid(f.node):
		f.node.queue_free()
	var meta: Dictionary = _cine_meta().get("road_fire_out.png", {})
	if not meta.is_empty():
		var r := Rewind.new()
		r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		r.texture = load(CINE + "road_fire_out.png")
		r.hframes = int(meta.frames)
		r.count = int(meta.frames)
		r.frame = r.count - 1
		r.scale = Vector2.ONE * float(f.sc)
		r.position = f.pos
		r.offset = Vector2(0, -float(meta.fh) * 0.5)
		r.z_index = 1
		add_child(r)
		strips.append({"node": r})
		f.node = r
		later(0.45, func():
			if not is_instance_valid(r):
				return
			r.queue_free()
			f.node = strip("road_fire.png", f.pos, float(f.sc))
			if f.node != null:
				f.node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST)
	create_tween().tween_method(func(v): f.lit = v, 0.0, 1.0, 0.4)
	for k in 26:
		sparks.append({"p": f.pos + Vector2(_rng.randf_range(-8, 8), -20), "v": Vector2(_rng.randf_range(-90, 90), _rng.randf_range(-260, -80)), "life": _rng.randf_range(0.8, 1.6), "col": Color(1.0, _rng.randf_range(0.6, 0.9), 0.3)})
	bloom(f.pos + Vector2(0, -40), 150.0, Color(1.0, 0.75, 0.4), 1.1)
	sfx("fireball1", -8.0, 0.8 + i * 0.03)
	sfx("ember_wake", -14.0, 1.4 + i * 0.03)
	flash_col = Color(1.0, 0.8, 0.5)
	flash = 0.16 + (0.14 if i == RELIGHT.size() - 1 else 0.0)
	shake(2.0 + (2.0 if i == RELIGHT.size() - 1 else 0.0))
	dawn = minf(0.8, dawn + 0.03)


func actor(key: String, id: String, pos: Vector2, left := false, sc := 2.0) -> Node2D:
	var a := super(key, id, pos, left, sc)
	a.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return a


func _kneeling_captain() -> void:
	var h := actor("halvard", Db.APEX.winter_apex.actor, Db.HALVARD_FOOT, true, Db.HALVARD_SCALE)
	h.kneel_at_oath()


func _last_order() -> void:
	var x := GARRISON_X
	var gy := ground(x, 200.0)
	var speaker := "harl" if oath_band.has("harl") else (String(oath_band[0]) if not oath_band.is_empty() else "")
	grade(0.0, Color(0.82, 0.92, 1.1), 0.55, 0.03)
	bars = 1.0
	fade = 1.0
	_kneeling_captain()
	var hx := x - 85.0
	actor("hero", hero_id(), Vector2(hx, ground(hx, 200.0)), false, 2.7)
	var row: Array = oath_band.duplicate()
	if speaker != "":
		row.erase(speaker)
		row.push_front(speaker)
	for i in row.size():
		var bx := hx - 58.0 * (i + 1)
		actor(row[i], mate_id(row[i]), Vector2(bx, ground(bx, 200.0)), false, 2.4)
	cam(Vector2(x - 106.0, gy - 51.0), 2.0)
	fade_to(0.0, 0.55)
	var voice := Color("#99dfff")
	var helm: String = Db.APEX.winter_apex.actor
	at(0.65, func():
		focus("halvard", 2.65, 2.6, -45.0)
		say("Sir Halvard", "I know those colours. How many made it home?", voice, helm))
	at(4.8, func():
		focus(speaker if speaker != "" else "hero", 2.55, 1.0, 42.0)
		if speaker == "":
			say("Hunter", "None, sir. We came for you.", GOLD, hero_id())
		else:
			line(speaker, "None, sir. I kept the fires lit." if speaker == "harl" else "None, sir. We came for you."))
	at(8.3, func():
		focus("halvard", 2.7, 1.4, -50.0)
		say("Sir Halvard", "Then fight on. Stop Pyreheart. Be relentless.", voice, helm))
	at(12.5, func():
		say("Sir Halvard", "Move with hatred and violence, avenge those who have fallen.", voice, helm))
	at(17.5, func():
		cam(Vector2(x - 106.0, gy - 51.0), 2.0, 2.4)
		if speaker == "harl":
			line(speaker, "I'll come back for you, sir.")
		else:
			say("Hunter", "We'll be back, Captain.", GOLD, hero_id()))
	at(20.45, func(): fade_to(1.0, 0.55))


func garrison_scene() -> void:
	reset()
	var x := GARRISON_X
	var gy := ground(x, 200.0)
	grade(0.0, Color(0.82, 0.92, 1.1), 0.55, 0.03)
	dawn = 0.15
	_kneeling_captain()
	var hx := x - 150.0
	actor("harl", "m_soldier", Vector2(hx, ground(hx, 200.0)), false, 2.0)
	var px := x - 180.0
	var hero := actor("hero", hero_id(), Vector2(px, ground(px, 200.0)), false, 2.0)
	hero.z_index = 5
	cam(Vector2(x - 120.0, gy - 100.0 / 1.45), 1.45)
	cam(Vector2(x - 90.0, gy - 100.0 / 1.6), 1.6, 2.0)


func thaw() -> void:
	var h: Node2D = cast.get("halvard")
	if h == null:
		return
	create_tween().tween_property(h, "modulate", Color(1, 1, 1), 5.0).set_trans(Tween.TRANS_SINE)
	grade(0.0, Color(1.0, 0.95, 0.92), 0.5, 0.02, 6.0)
	tween_self("dawn", 0.4, 6.0)


func frost_crack() -> void:
	var h: Node2D = cast.get("halvard")
	if h == null:
		return
	h.flash(0.45, Color(0.85, 0.95, 1.0), 3.0)
	sfx("frost_crack", -10.0, _rng.randf_range(1.1, 1.35))
	shake(1.5)


func halvard_rises(ghost_id: String) -> void:
	var h: Node2D = cast.get("halvard")
	if h == null:
		return
	var g := ghost("ghost", ghost_id, h.position + Vector2(0, -4), true, 0.6, 1.0)
	g.z_index = 7
	g.set_outline(Color.TRANSPARENT)
	h.play("death")
	create_tween().tween_property(h, "modulate", Color(0.75, 0.75, 0.8), 2.0)
	bloom(h.position + Vector2(0, -40), 90.0, Color(0.75, 0.9, 1.0), 1.4)
	flash_col = Color(0.8, 0.9, 1.0)
	flash = 0.3
	sfx("heal", -6.0, 0.75)
	say("Captain Halvard", "Keep the fires burning, Harl.", HALVARD_C, ghost_id)
	focus("halvard", 2.1, 1.0, -30.0)


func refuge_scene() -> void:
	reset()
	stage_camp(true)
	grade(0.0, DAWN, 0.42, 0.02)
	dawn = 0.6
	pole = true
	for v in world.camp.villagers:
		var nm := String(v.identity.name).to_lower()
		for id in Db.COMPANIONS:
			if nm.begins_with(String(id)):
				v.visible = false
	var x: float = world.inner_gate.arch_center().x
	var hero := actor("hero", hero_id(), Vector2(x, 480), false, 2.0)
	hero.z_index = 3
	hero.modulate = Color(0.05, 0.05, 0.05, 0.0)
	for i in band_ids.size():
		var a := actor("b_" + String(band_ids[i]), mate_id(band_ids[i]), Vector2(x, 480), false, 2.0)
		a.z_index = 3
		a.modulate = Color(0.05, 0.05, 0.05, 0.0)
	if not band_ids.has("iren"):
		actor("b_iren", "m_priest", Vector2(470, 480), true, 2.0)
	for gd in [["guard0", "m_lancer", 215.0, false], ["guard1", "m_soldier", 660.0, true]]:
		var g := actor(gd[0], gd[1], Vector2(gd[2], 480), gd[3], 2.0)
		g.z_index = 2
	var b := strip("watch_banner.png", Vector2(POLE_X + 17.0, 476.0), 1.6, 0)
	if b != null:
		b.modulate.a = 0.0
		b.scale = Vector2(1.6, 0.25)
		cast["banner"] = b
	cam(Vector2(380, 480 - 100.0 / 1.3), 1.3)


func march_in() -> void:
	var keys := ["hero"]
	for id in band_ids:
		keys.append("b_" + String(id))
	for i in keys.size():
		var stop := 420.0 - i * 40.0
		later(i * 0.6, func():
			var a: Node2D = cast.get(keys[i])
			if a == null:
				return
			create_tween().tween_property(a, "modulate", Color.WHITE, 0.9)
			walk(keys[i], 64.0, false, stop))


func hoist() -> void:
	var b: Node2D = cast.get("banner")
	cam(Vector2(POLE_X - 40.0, 350.0), 1.35, 1.6)
	if b == null:
		return
	var top := POLE_TOP + 64.0 * 1.6
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "position:y", top, 1.6)
	tw.tween_property(b, "scale", Vector2(1.6, 1.6), 1.6)
	tw.tween_property(b, "modulate:a", 1.0, 0.4)
	sfx("chest", -10.0, 0.8)


func banner_up() -> void:
	var tip := Vector2(POLE_X + 17.0, POLE_TOP + 40.0)
	for i in 44:
		sparks.append({"p": tip + Vector2(_rng.randf_range(-20, 20), _rng.randf_range(-40, 40)), "v": Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(60, 200), "life": _rng.randf_range(0.8, 1.8), "col": Color(1.0, _rng.randf_range(0.7, 0.95), 0.45)})
	bloom(tip, 220.0, Color(1.0, 0.85, 0.5), 1.6)
	flash_col = Color(1.0, 0.88, 0.6)
	flash = 0.45
	shake(3.0)
	sfx("gate_horn", 0.0, 1.0)
	sfx("power_up", -8.0, 0.9)
	embers = 0.35
	loop_sfx("crowd_murmur", -8.0, true)
	grade(0.0, Color(1.16, 1.0, 0.84), 0.38, 0.02, 2.0)
	tween_self("dawn", 0.9, 2.0)
	for k in cast.keys():
		if String(k).begins_with("b_") or k == "hero":
			walk(k, 0.0)
			cast[k].set_facing(false)


func band_lines() -> Array:
	var out: Array = []
	if band_ids.has("iren"):
		out.append(["b_iren", "iren", "We came back. All of us."])
	else:
		out.append(["b_iren", "iren", "You came back. All of you."])
	if band_ids.has("fenn"):
		out.append(["b_fenn", "fenn", "Dad never made it home. His bow did."])
	if band_ids.has("ossa"):
		out.append(["b_ossa", "ossa", "Forty years inside those walls. It took leaving to learn they were home."])
	if band_ids.has("corwin"):
		out.append(["b_corwin", "corwin", "Three winters late, I marched out. And I marched home."])
	if band_ids.has("kestra"):
		out.append(["b_kestra", "kestra", "Fine. You kept up."])
	if band_ids.has("maelis"):
		out.append(["b_maelis", "maelis", "Somebody write the last verse down. I was there for it."])
	return out.slice(0, 3)


func ghost_pulse(key: String) -> void:
	var g: Node2D = cast.get(key)
	if g == null:
		return
	var tw := create_tween()
	tw.tween_property(g, "modulate:a", 0.85, 0.3)
	tw.tween_property(g, "modulate:a", 0.6, 1.2)
	for k in 14:
		sparks.append({"p": g.position + Vector2(_rng.randf_range(-12, 12), _rng.randf_range(-56, -6)), "v": Vector2(_rng.randf_range(-14, 14), _rng.randf_range(-60, -20)), "life": 1.3, "col": Color(0.8, 0.92, 1.0, 0.9)})


func gatebook_scene(halvard: String, watch: Array) -> void:
	fade = 1.0
	fade_to(0.0, 1.2)
	loop_sfx("crowd_murmur", -24.0, true)
	for k in cast.keys():
		if k == "banner":
			continue
		var a: Node2D = cast[k]
		if is_instance_valid(a):
			walk(k, 0.0)
			a.visible = false
	for v in world.camp.villagers:
		v.visible = false
	var hero: Node2D = cast.get("hero")
	if hero != null:
		hero.visible = true
		hero.position = Vector2(860, 480 - feet(hero))
		hero.set_facing(true)
		hero.z_index = 6
	grade(0.3, Color(0.92, 0.9, 0.98), 0.65, 0.04)
	embers = 0.0
	dawn = 0.35
	var ids := [halvard, watch[0], watch[1]]
	for i in 9:
		ids.append(watch[2 + i % 5])
	for i in ids.size():
		var gx := 200.0 + i * 50.0
		var a2 := 0.75 if i < 3 else 0.62 - (i % 3) * 0.06
		later(0.3 + i * 0.12, func():
			var g := ghost("g%d" % i, ids[i], Vector2(gx, 480), false, a2, 1.4)
			g.z_index = 2 + (i % 2))
	cam(Vector2(260, 480 - 100.0 / 1.8), 1.8)
	cam(Vector2(470, 480 - 100.0 / 1.7), 1.7, 6.4)
