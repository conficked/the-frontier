extends Node2D

const Ctx = preload("res://campaign/onslaught/ctx.gd")
const Db = preload("res://campaign/onslaught/db.gd")
const Dialogue = preload("res://campaign/onslaught/dialogue.gd")
const ActorSprite = preload("res://campaign/onslaught/actor_sprite.gd")
const CINE := "res://assets/onslaught/cinematic/"
var length := 158.0
var music_key := "prologue"
var title_text := "The Frontier"
var title_sub := ""
const GRADE_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float sepia = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float vignette = 0.0;
uniform float grain = 0.0;
uniform float time = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 sep = vec3(l * 1.08 + 0.04, l * 0.9 + 0.02, l * 0.66);
	c = mix(c, sep, sepia) * tint.rgb;
	float d = distance(UV, vec2(0.5));
	c *= 1.0 - vignette * smoothstep(0.3, 0.78, d);
	c += (hash(floor(FRAGCOORD.xy / 2.0) + floor(time * 18.0)) - 0.5) * grain;
	COLOR = vec4(c, 1.0);
}
"""

var world
var on_done: Callable
var t := 0.0
var cues: Array = []
var ci := 0
var finished := false
var cast := {}
var walkers: Array[Dictionary] = []
var strips: Array[Dictionary] = []
var shots: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var loops := {}
var cam_tween: Tween
var shake_amt := 0.0
var cam_base := Vector2.ZERO
var snow := 0.0
var embers := 0.0
var particles: Array[Dictionary] = []

var caption := ""
var caption_t := -1.0
var caption_life := 0.0
var talk := {}
var talk_t := 0.0
var title_a := 0.0
var fade := 1.0
var bars := 1.0
var flash := 0.0
var flash_col := Color.WHITE
var stamp := ""
var stamp_t := -1.0
var skip_hold := 0.0
var wait_attack_release := false

var _grade_layer: CanvasLayer
var _grade: ShaderMaterial
var _overlay_layer: CanvasLayer
var _overlay: Control
var _rng := RandomNumberGenerator.new()
var _hidden: Array = []
var _emblem: Texture2D
var fighters: Array[Dictionary] = []
var pending_hits: Array[Dictionary] = []
var brawl_on := false
var lane_x0 := 0.0
var lane_x1 := -1.0
var lane_y := PackedFloat32Array()
var foe_t := 0.0
var foe_n := 0
const LANE_STEP := 4.0
const NO_LIMIT := -10000000
const FOE_POOL := ["m_orc", "m_lm_goblin", "m_orc", "m_armored_orc", "m_lm_goblin", "m_orc", "m_elite_orc", "m_lm_goblin"]


class Strip:
	extends Sprite2D
	var fps := 10.0
	var count := 1
	var loop := true
	var acc := 0.0

	func _process(delta: float) -> void:
		acc += delta * fps
		var f := int(acc)
		frame = f % count if loop else mini(f, count - 1)


func play(w, done: Callable) -> void:
	world = w
	on_done = done
	_rng.seed = 7
	world.add_child(self)
	z_index = 0
	_grade_layer = CanvasLayer.new()
	_grade_layer.layer = 21
	add_child(_grade_layer)
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = GRADE_SHADER
	_grade = ShaderMaterial.new()
	_grade.shader = sh
	rect.material = _grade
	_grade_layer.add_child(rect)
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.layer = 22
	add_child(_overlay_layer)
	_overlay = Control.new()
	_overlay.size = Vector2(960, 540)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_paint)
	_overlay_layer.add_child(_overlay)
	world.hud.visible = false
	if FileAccess.file_exists(CINE + "silver_flame.png"):
		var crest := "res://assets/onslaught/ui/kit/logo_crest.png"
		var emblem_path: String = crest if FileAccess.file_exists(crest) else CINE + "silver_flame.png"
		var emblem := Image.new()
		emblem.load_png_from_buffer(FileAccess.get_file_as_bytes(emblem_path))
		_emblem = ImageTexture.create_from_image(emblem)
	world.hunter.visible = false
	world.hunter.suspended = true
	for f in world.fires:
		if f.visible:
			f.visible = false
			_hidden.append(f)
	world.camera.position_smoothing_enabled = false
	grade(0.85, Color(1.0, 0.93, 0.84), 0.55, 0.05)
	var music := music_key if Ctx.assets.has_music(music_key) else "title"
	Ctx.audio.play_music(music, 0.2)
	_script()
	cues.sort_custom(func(a, b): return a[0] < b[0])


func at(time: float, f: Callable) -> void:
	cues.append([time, f])


func _process(delta: float) -> void:
	if finished:
		return
	t += delta
	while ci < cues.size() and float(cues[ci][0]) <= t:
		cues[ci][1].call()
		ci += 1
	if caption_t >= 0.0:
		caption_t += delta
	if not talk.is_empty():
		talk_t += delta
		if talk_t > float(talk.dur) + 0.3:
			talk = {}
	if stamp_t >= 0.0:
		stamp_t += delta
	flash = maxf(0.0, flash - delta * 2.5)
	_walk(delta)
	if brawl_on:
		_brawl(delta)
	_tick_fx(delta)
	shake_amt = maxf(0.0, shake_amt - delta * 10.0)
	world.camera.offset = Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * shake_amt
	_grade.set_shader_parameter("time", t)
	if not Input.is_action_pressed("attack"):
		wait_attack_release = false
	var held := Input.is_action_pressed("pause") or Input.is_action_pressed("interact") or Input.is_action_pressed("ui_accept")
	held = held or (not wait_attack_release and Input.is_action_pressed("attack"))
	held = held or world.touch.holding_skip()
	skip_hold = skip_hold + delta if held else maxf(0.0, skip_hold - delta * 2.0)
	if skip_hold > 0.9:
		finish()
		return
	if t >= length:
		finish()
		return
	queue_redraw()
	_overlay.queue_redraw()


func finish() -> void:
	if finished:
		return
	finished = true
	for k in loops:
		loops[k].stop()
	for f in _hidden:
		f.visible = true
	world.camera.offset = Vector2.ZERO
	world.camera.zoom = Vector2.ONE
	world.camera.limit_left = NO_LIMIT
	world.camera.position_smoothing_enabled = true
	world.hud.visible = true
	world.hunter.visible = true
	for c in cast.values():
		if is_instance_valid(c):
			c.queue_free()
	for s in strips:
		if is_instance_valid(s.node):
			s.node.queue_free()
	queue_free()
	on_done.call()


# --- building blocks -------------------------------------------------------

func grade(sepia: float, tint: Color, vignette: float, grain: float, dur := 0.0) -> void:
	if dur <= 0.0:
		_grade.set_shader_parameter("sepia", sepia)
		_grade.set_shader_parameter("tint", tint)
		_grade.set_shader_parameter("vignette", vignette)
		_grade.set_shader_parameter("grain", grain)
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(v): _grade.set_shader_parameter("sepia", v), float(_grade.get_shader_parameter("sepia")), sepia, dur)
	tw.tween_method(func(v): _grade.set_shader_parameter("tint", v), _grade.get_shader_parameter("tint"), tint, dur)
	tw.tween_method(func(v): _grade.set_shader_parameter("vignette", v), float(_grade.get_shader_parameter("vignette")), vignette, dur)
	tw.tween_method(func(v): _grade.set_shader_parameter("grain", v), float(_grade.get_shader_parameter("grain")), grain, dur)


func fade_to(v: float, dur: float) -> void:
	create_tween().tween_property(self, "fade", v, dur)


func cam(pos: Vector2, zoom: float, dur := 0.0, e := Tween.EASE_IN_OUT) -> void:
	if cam_tween:
		cam_tween.kill()
	if dur <= 0.0:
		world.camera.position = pos
		world.camera.zoom = Vector2.ONE * zoom
		return
	cam_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(e)
	cam_tween.tween_property(world.camera, "position", pos, dur)
	cam_tween.tween_property(world.camera, "zoom", Vector2.ONE * zoom, dur)


func focus(key: String, zoom: float, dur := 0.0, dx := 0.0) -> void:
	var a: Node2D = cast.get(key)
	if a == null or not is_instance_valid(a):
		return
	cam(Vector2(a.position.x + dx, a.position.y + feet(a) - 110.0 / zoom), zoom, dur)


func shake(a: float) -> void:
	shake_amt = maxf(shake_amt, a)


func sfx(key: String, vol := 0.0, pitch := 1.0) -> void:
	Ctx.audio.sfx(key, vol, pitch, 0.0, 0.0)


func loop_sfx(key: String, vol: float, on: bool) -> void:
	if not on:
		if loops.has(key):
			var p: AudioStreamPlayer = loops[key]
			create_tween().tween_property(p, "volume_db", -60.0, 1.2)
		return
	if not Ctx.assets.has_sfx(key):
		return
	var s: AudioStream = load(Ctx.assets.sfx_path(key))
	if s is AudioStreamWAV:
		s = s.duplicate()
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
	var pl: AudioStreamPlayer = loops.get(key, null)
	if pl == null:
		pl = AudioStreamPlayer.new()
		add_child(pl)
		loops[key] = pl
	pl.stream = s
	pl.volume_db = -40.0
	pl.play()
	create_tween().tween_property(pl, "volume_db", linear_to_db(maxf(0.001, Ctx.audio.sfx_volume)) + vol, 1.0)


func say(who: String, text: String, col: Color, actor_id := "") -> void:
	talk = {"who": who, "text": text, "col": col, "actor": actor_id, "dur": Dialogue.duration(text)}
	talk_t = 0.0


func narrate(text: String, life := 5.0) -> void:
	caption = text
	caption_t = 0.0
	caption_life = life


func stamp_name(text: String) -> void:
	stamp = text
	stamp_t = 0.0


func aid(want: String, fallback: String) -> String:
	var d: Dictionary = Ctx.assets.actor(want)
	if d.is_empty() or not ResourceLoader.exists(Ctx.assets.ROOT + String(d.anims.idle.path)):
		return fallback
	return want


func actor(key: String, id: String, pos: Vector2, left := false, sc := 2.0) -> Node2D:
	var a := ActorSprite.new()
	add_child(a)
	a.setup(id, sc)
	a.position = pos - Vector2(0, a._shadow_y)
	a.set_facing(left)
	a.z_index = 6
	cast[key] = a
	return a


# Scenes stage their cast on the route a player walks: traced from a known foothold at x0, stepping up
# at most a stair's height and carrying straight across gaps, so nobody climbs scenery or drops under a bridge.
func set_lane(x0: float, x1: float, y: float) -> void:
	lane_x0 = x0
	lane_x1 = x1
	lane_y.clear()
	var gy := y
	var x := x0
	while x <= x1 + LANE_STEP:
		var hit: Dictionary = world._ray(Vector2(x, gy - 22.0), Vector2(x, gy + 60.0))
		if not hit.is_empty():
			gy = hit.position.y
		lane_y.append(gy)
		x += LANE_STEP


func lane_ground(x: float) -> float:
	var f := clampf((x - lane_x0) / LANE_STEP, 0.0, lane_y.size() - 1.0)
	var i := int(f)
	return lerpf(lane_y[i], lane_y[mini(i + 1, lane_y.size() - 1)], f - i)


func on_lane(x: float) -> Vector2:
	var cx := clampf(x, lane_x0, lane_x1)
	return Vector2(cx, lane_ground(cx))


func feet(a: Node2D) -> float:
	return a._shadow_y if a is ActorSprite else 0.0


func ground(x: float, from_y := -200.0) -> float:
	var hit: Dictionary = world._ray(Vector2(x, from_y), Vector2(x, from_y + 1200.0))
	return hit.position.y if not hit.is_empty() else 316.0


func walk(key: String, speed: float, snap := true, until_x := INF) -> void:
	var a: Node2D = cast.get(key)
	if a == null:
		return
	for w in walkers:
		if w.node == a:
			walkers.erase(w)
			break
	if speed == 0.0:
		a.play("idle")
		return
	a.set_facing(speed < 0.0)
	a.play("move")
	walkers.append({"node": a, "v": speed, "snap": snap, "until": until_x})


func _walk(delta: float) -> void:
	for w in walkers.duplicate():
		var a: Node2D = w.node
		if not is_instance_valid(a):
			walkers.erase(w)
			continue
		a.position.x += float(w.v) * delta
		var edge := false
		if lane_x1 > lane_x0:
			var cx := clampf(a.position.x, lane_x0, lane_x1)
			edge = cx != a.position.x
			a.position = Vector2(cx, lane_ground(cx) - feet(a))
		if edge or (float(w.v) > 0.0 and a.position.x >= float(w.until)) or (float(w.v) < 0.0 and float(w.until) != INF and a.position.x <= float(w.until)):
			walkers.erase(w)
			a.play("idle")
		if w.snap and lane_x1 <= lane_x0:
			var gy := ground(a.position.x, a.position.y + feet(a) - 60.0) - feet(a)
			a.position.y = lerpf(a.position.y, gy, minf(1.0, delta * 14.0))


func strip(file: String, pos: Vector2, sc := 2.0, z := 1) -> Node2D:
	var meta: Dictionary = _cine_meta().get(file, {})
	if meta.is_empty() or not ResourceLoader.exists(CINE + file):
		return null
	var s := Strip.new()
	s.texture = load(CINE + file)
	s.hframes = int(meta.frames)
	s.count = int(meta.frames)
	s.fps = float(meta.fps)
	s.loop = bool(meta.get("loop", true))
	s.scale = Vector2.ONE * sc
	s.position = pos
	s.offset = Vector2(0, -float(meta.fh) * 0.5)
	s.z_index = z
	add_child(s)
	strips.append({"node": s})
	return s


var _meta_cache := {}


func _cine_meta() -> Dictionary:
	if _meta_cache.is_empty() and FileAccess.file_exists(CINE + "cinematic.json"):
		_meta_cache = JSON.parse_string(FileAccess.get_file_as_string(CINE + "cinematic.json"))
	return _meta_cache


func fire_at(x: float, from_y := -200.0, sc := 1.5) -> Dictionary:
	var gy := ground(x, from_y)
	var f := {"pos": Vector2(x, gy), "lit": 1.0, "sc": sc, "node": strip("road_fire.png", Vector2(x, gy), sc)}
	shots.append(f)
	return f


func snuff(f: Dictionary) -> void:
	f.lit = 0.0
	if f.node != null:
		f.node.queue_free()
		f.node = strip("road_fire_out.png", f.pos, float(f.sc))
	sfx("fire_snuff" if Ctx.assets.has_sfx("fire_snuff") else "block", -2.0)
	for i in 14:
		sparks.append({"p": f.pos + Vector2(_rng.randf_range(-6, 6), -14), "v": Vector2(_rng.randf_range(-20, 20), _rng.randf_range(-80, -30)), "life": 1.2, "col": Color(0.6, 0.6, 0.6, 0.6)})


func arrow(from: Vector2, to: Vector2) -> void:
	sparks.append({"p": from, "v": (to - from) / 0.45, "life": 0.45, "col": Color(0.95, 0.85, 0.6), "arrow": true})


func hit_sparks(p: Vector2, col := Color(1.0, 0.75, 0.35)) -> void:
	for i in 10:
		sparks.append({"p": p, "v": Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(60, 180), "life": 0.4, "col": col})


func _tick_fx(delta: float) -> void:
	for s in sparks.duplicate():
		s.life -= delta
		s.p += s.v * delta
		if not s.has("arrow"):
			s.v *= 0.94
		if s.life <= 0.0:
			sparks.erase(s)
	var view: Rect2 = world.view_rect
	var half: Vector2 = Vector2(480, 270) / world.camera.zoom
	view = Rect2(world.camera.position - half, half * 2.0)
	if snow > 0.0 and _rng.randf() < snow:
		particles.append({"p": Vector2(_rng.randf_range(view.position.x, view.end.x + 200.0), view.position.y - 10.0), "v": Vector2(-40, _rng.randf_range(50, 110)), "life": 8.0, "kind": "snow"})
	if embers > 0.0 and _rng.randf() < embers:
		particles.append({"p": Vector2(_rng.randf_range(view.position.x, view.end.x), view.end.y + 10.0), "v": Vector2(_rng.randf_range(-20, 20), _rng.randf_range(-90, -40)), "life": 7.0, "kind": "ember"})
	for p in particles.duplicate():
		p.life -= delta
		p.p += p.v * delta
		if p.life <= 0.0:
			particles.erase(p)


func _draw() -> void:
	for f in shots:
		if f.node == null and f.lit > 0.0:
			draw_circle(f.pos + Vector2(0, -10), 7.0, Color(1.0, 0.6, 0.2, 0.9))
		if f.lit > 0.0:
			var g := 0.5 + 0.15 * sin(t * 9.0 + f.pos.x)
			draw_circle(f.pos + Vector2(0, -16), 46.0, Color(1.0, 0.55, 0.2, 0.08 * g))
			draw_circle(f.pos + Vector2(0, -16), 22.0, Color(1.0, 0.65, 0.3, 0.14 * g))
	for s in sparks:
		var a := clampf(float(s.life) * 2.5, 0.0, 1.0)
		var c: Color = s.col
		if s.has("arrow"):
			draw_line(s.p, s.p - s.v.normalized() * 14.0, Color(c.r, c.g, c.b, a), 1.5)
		else:
			draw_rect(Rect2(s.p, Vector2(2, 2)), Color(c.r, c.g, c.b, c.a * a))
	for p in particles:
		if p.kind == "snow":
			draw_rect(Rect2(p.p, Vector2(2, 2)), Color(0.95, 0.97, 1.0, 0.8))
		else:
			var a2 := clampf(float(p.life) / 3.0, 0.0, 1.0)
			draw_rect(Rect2(p.p, Vector2(2, 2)), Color(1.0, 0.55 + 0.3 * sin(p.life * 5.0), 0.2, a2))


func _paint() -> void:
	var c := _overlay
	var font: Font = Ctx.assets.ui_font
	var title_font: Font = Ctx.assets.title_font
	var bh := 56.0 * bars
	if flash > 0.0:
		c.draw_rect(Rect2(0, 0, 960, 540), Color(flash_col.r, flash_col.g, flash_col.b, flash * 0.8))
	c.draw_rect(Rect2(0, 0, 960, 540), Color(0, 0, 0, fade))
	c.draw_rect(Rect2(0, 0, 960, bh), Color.BLACK)
	c.draw_rect(Rect2(0, 540 - bh, 960, bh), Color.BLACK)
	if caption_t >= 0.0 and caption_t < caption_life + 1.0:
		var a := minf(1.0, caption_t * 1.5) * clampf(caption_life + 1.0 - caption_t, 0.0, 1.0)
		var y := 30.0 if bh > 20.0 else 60.0
		c.draw_string_outline(font, Vector2(80, y + 4), caption, HORIZONTAL_ALIGNMENT_CENTER, 800, 11, 5, Color(0, 0, 0, a))
		c.draw_string(font, Vector2(80, y + 4), caption, HORIZONTAL_ALIGNMENT_CENTER, 800, 11, Color(0.96, 0.88, 0.72, a))
	if not talk.is_empty():
		var d := float(talk.dur)
		var al := minf(1.0, talk_t * 6.0) * clampf((d + 0.3 - talk_t) * 4.0, 0.0, 1.0)
		Dialogue.paint(c, Rect2(170, 402, 620, 64), String(talk.who), String(talk.text), talk.col, String(talk.actor), talk_t / maxf(0.4, d * 0.5), al)
	if stamp_t >= 0.0 and stamp_t < 1.6:
		var sa := minf(1.0, stamp_t * 8.0) * clampf((1.6 - stamp_t) * 3.0, 0.0, 1.0)
		var grow := 1.0 + 0.25 * (1.0 - minf(1.0, stamp_t * 6.0))
		var size := int(34 * grow)
		_title_string(c, title_font, Vector2(0, 300), stamp, size, Color(1.0, 0.45, 0.25, sa))
	if title_a > 0.0:
		if _emblem != null:
			var es := _emblem.get_size() * (1.0 if _emblem.get_width() >= 96 else 2.0)
			c.draw_texture_rect(_emblem, Rect2(Vector2(480, 170) - es * 0.5, es), false, Color(1, 1, 1, title_a))
		_title_string(c, title_font, Vector2(0, 318), title_text, 58, Color(0.95, 0.85, 0.6, title_a))
		if title_sub != "":
			c.draw_string(font, Vector2(0, 350), title_sub, HORIZONTAL_ALIGNMENT_CENTER, 960, 12, Color(1.0, 0.55, 0.35, title_a))
	var hint_a := 0.35 + skip_hold
	var hint := "TOUCH AND HOLD TO SKIP" if world.touch.active else "HOLD  ENTER / E / START  TO SKIP"
	c.draw_string(font, Vector2(600, 532), hint, HORIZONTAL_ALIGNMENT_RIGHT, 350, 8, Color(0.8, 0.75, 0.65, minf(1.0, hint_a)))
	if skip_hold > 0.0:
		c.draw_rect(Rect2(830, 520, 120.0 * clampf(skip_hold / 0.9, 0.0, 1.0), 2), Color(1.0, 0.8, 0.5))


func _title_string(c: Control, f: Font, pos: Vector2, text: String, size: int, col: Color) -> void:
	if Ctx.assets.title_pixel:
		size = Ctx.assets.title_size(size)
		var k: int = size / int(Ctx.assets.title_base)
		c.draw_string(f, pos + Vector2(k, k) * 2.0, text, HORIZONTAL_ALIGNMENT_CENTER, 960, size, Color(0, 0, 0, col.a * 0.6))
	else:
		c.draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 960, size, 8, Color(0, 0, 0, col.a))
	c.draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 960, size, col)


# --- staging ---------------------------------------------------------------

func stage_camp(present: bool) -> void:
	world._remove_world()
	if world.camp.get_parent() == null:
		world.add_child(world.camp)
	world.refuge.stage(present)
	for v in world.camp.villagers:
		v.visible = present
	world.inner_gate.raise = 0.0
	world.inner_gate.target = 0.0
	world.inner_gate._layout_portcullis()
	# Nothing is built west of the gate tower; gameplay never frames past it either.
	world.camera.limit_left = 0


func stage_field() -> void:
	world.camera.limit_left = NO_LIMIT
	if world.camp.get_parent() == world:
		world.remove_child(world.camp)
	world._add_world()


func clear_cast() -> void:
	lane_x1 = -1.0
	for c in cast.values():
		if is_instance_valid(c):
			c.queue_free()
	cast.clear()
	walkers.clear()
	for s in strips:
		if is_instance_valid(s.node):
			s.node.queue_free()
	strips.clear()
	shots.clear()
	sparks.clear()
	particles.clear()


func cut(f: Callable) -> void:
	fade = 1.0
	f.call()
	fade_to(0.0, 0.6)


# --- the prologue ----------------------------------------------------------

const GOLD := Color(1.0, 0.82, 0.5)
const HALVARD_C := Color(1.0, 0.45, 0.4)
const HARL_C := Color(0.6, 0.85, 1.0)
const IREN_C := Color(1.0, 0.9, 0.55)
const ALDRIC_C := Color(0.55, 0.95, 0.6)
const CORIN_C := Color(0.85, 0.75, 0.5)
const PYRE_C := Color(1.0, 0.35, 0.15)


func _script() -> void:
	var halvard := aid("w_halvard", "m_knight_templar")
	var harl_y := aid("w_harl_young", "m_soldier")
	var iren_y := aid("w_iren_young", "m_priest")
	var aldric := aid("w_aldric", "m_swordsman")
	var corin := aid("w_corin", "m_archer")
	var ranks := [aid("w_watch_knight", "m_knight"), aid("w_watch_soldier", "m_soldier"), aid("w_watch_archer", "m_archer"), aid("w_watch_swordsman", "m_swordsman"), aid("w_watch_lancer", "m_lancer")]

	at(0.0, func():
		stage_camp(false)
		cam(Vector2(1500, 300), 0.8)
		bars = 1.0
		fade = 1.0
		loop_sfx("crowd_murmur", -18.0, true)
		halvard_scene(halvard, harl_y, iren_y, aldric, corin, ranks))
	at(1.5, func(): narrate("Three winters ago.", 3.5))
	at(5.0, func():
		fade_to(0.0, 3.0)
		cam(Vector2(760, 300), 1.0, 9.0))
	at(7.5, func(): narrate("Castle Refuge. Last hold of the Watch: a hundred hunters who kept the fires lit along the frontier road.", 6.5))
	at(15.0, func(): focus("halvard", 2.4, 3.5, 20.0))
	at(18.0, func(): say("Captain Halvard", "They hit the ridge again last night. More of them, and bigger than before.", HALVARD_C, halvard))
	at(23.8, func():
		say("Captain Halvard", "Something under Deepwood is driving them. At first light, we go and end it.", HALVARD_C, halvard)
		focus("halvard", 1.7, 5.0, 180.0))
	at(29.3, func():
		focus("harl", 2.6, 1.6, 40.0)
		say("Harl, the Road Watch", "Who holds the walls while you're gone, sir?", HARL_C, harl_y))
	at(33.3, func():
		focus("halvard", 2.2, 1.2, -30.0)
		say("Captain Halvard", "You do, Harl. Keep the fires lit. We'll be home by first snow.", HALVARD_C, halvard))
	at(38.2, func():
		focus("aldric", 2.8, 1.4, 32.0)
		say("Iren", "Come home in one piece, Aldric. I'm out of thread.", IREN_C, iren_y))
	at(42.4, func(): say("Aldric", "I'll bring you back a warden's tooth.", ALDRIC_C, aldric))
	at(43.2, func():
		cam(Vector2(250, 340), 1.25, 1.5)
		world.inner_gate.open()
		loop_sfx("crowd_murmur", 0.0, false))
	at(44.0, func():
		sfx("gate_horn" if Ctx.assets.has_sfx("gate_horn") else "boss_warn", -2.0)
		loop_sfx("march_loop", -6.0, true)
		for k in cast.keys():
			if String(k).begins_with("rank") or k == "halvard" or k == "corin" or k == "aldric":
				cast[k].z_index = 3
				walk(k, -62.0, true)
		narrate("They marched out at first light, singing.", 4.0))
	at(46.0, func(): cam(Vector2(330, 340), 1.5, 6.0))
	at(48.5, func():
		walk("corin", 0.0)
		cast.corin.set_facing(true)
		say("Corin, the Watch scout", "Tell Fenn I'll be home to string her first bow.", CORIN_C, corin)
		focus("corin", 2.6, 1.0))
	at(51.2, func(): walk("corin", -62.0, true))
	at(52.6, func():
		focus("harl", 1.9, 2.0, 30.0)
		walk("harl", -30.0, true, 175.0))
	at(54.0, func(): world.inner_gate.close())

	at(56.0, func(): cut(func(): woodland_scene(ranks, halvard)))
	at(57.0, func(): narrate("Watch-fires burned along the road, all the way to Deepwood.", 4.5))
	at(63.0, func(): cam(Vector2(700, 300), 1.15, 5.0))
	at(66.0, func():
		grade(0.6, Color(1.15, 0.62, 0.5), 0.7, 0.07, 3.0)
		shake(4.0)
		sfx("ember_wake" if Ctx.assets.has_sfx("ember_wake") else "boss_warn", -8.0, 0.7)
		for k in cast.keys():
			walk(k, 0.0)
			cast[k].set_facing(false))
	at(68.0, func():
		focus("halvard", 2.2, 1.0, -40.0)
		say("Captain Halvard", "Hold. The ground... it's warm.", HALVARD_C, halvard))
	at(70.0, func():
		shake(7.0)
		loop_sfx("march_loop", 0.0, false))

	at(72.0, func():
		fade = 1.0
		deepwood_scene())
	at(73.5, func():
		fade_to(0.0, 2.0)
		cam(Vector2(9150, 180), 1.5, 6.0))
	at(74.5, func(): narrate("Beneath Deepwood, something old opened its eyes.", 3.0))
	at(76.0, func():
		var w: Node2D = cast.get("pyre")
		if w != null:
			w.queue_free()
		cast["pyre"] = strip("pyreheart_wake.png", Vector2(9150, 300), 2.2, 2)
		sfx("ember_wake" if Ctx.assets.has_sfx("ember_wake") else "boss_warn", 0.0)
		shake(10.0)
		flash_col = PYRE_C
		flash = 0.8
		embers = 0.5)
	at(77.5, func(): narrate("The songs call it Pyreheart, an ember older than the world.", 3.0))
	at(78.0, func():
		var w2: Node2D = cast.get("pyre")
		if w2 != null:
			w2.queue_free()
		cast["pyre"] = strip("pyreheart.png", Vector2(9150, 300), 2.2, 2))
	for i in WARDEN_REVEALS.size():
		at(79.8 + 1.6 * i, func(): reveal_warden(i))
	at(91.0, func():
		var last: Node2D = cast.get("warden%d" % (WARDEN_REVEALS.size() - 1))
		if last != null:
			cam(last.position + Vector2(0, -40), 1.3, 0.9))

	at(92.0, func(): cut(func(): battle_scene(ranks, halvard, aldric, corin)))
	at(93.0, func():
		loop_sfx("battle_din", -4.0, true)
		cam(Vector2(2130, 190), 1.6, 3.0))
	at(94.5, func():
		focus("halvard", 2.0, 1.0, -60.0)
		say("Captain Halvard", "Shields up! Hold the line! HOLD!", HALVARD_C, halvard))
	at(97.5, func(): cam(Vector2(2300, 190), 1.6, 2.0))
	at(100.0, func():
		focus("corin", 2.4, 1.2, 30.0)
		say("Corin, the Watch scout", "Rider on the ford! Gorrak's coming through!", CORIN_C, corin))
	at(101.2, func():
		gorrak_charge()
		cam(Vector2(2040, 190), 1.9, 0.8))
	at(102.4, func():
		var gk: Node2D = cast.get("gorrak")
		if gk != null:
			gk.play("attack1", true)
		fall("corin")
		shake(8.0))
	at(103.3, func():
		var gk2: Node2D = cast.get("gorrak")
		if gk2 != null:
			gk2.set_facing(false)
			walk("gorrak", 220.0, true, lane_x1)
			create_tween().tween_property(gk2, "modulate:a", 0.0, 0.6).set_delay(1.6))
	at(104.0, func():
		focus("rank3", 1.7, 1.0)
		for k in ["rank1", "rank3", "rank5"]:
			fall(k))
	at(105.5, func():
		focus("aldric", 2.7, 1.2)
		say("Aldric", "Tell Iren... tell her I'm sorry about the tooth.", ALDRIC_C, aldric))
	at(106.6, func(): fall("rank2"))
	at(107.3, func(): fall("rank4"))
	at(108.0, func():
		fall("aldric")
		loop_sfx("battle_din", 0.0, false)
		grade(0.9, Color(0.9, 0.82, 0.78), 0.8, 0.06, 1.5)
		focus("aldric", 3.0, 3.5))
	at(108.6, func(): narrate("Only Halvard survived the ford. Alone, he fought on to the winter garrison.", 3.6))

	at(111.6, func():
		brawl_on = false
		cut(func(): frozen_scene(halvard)))
	at(112.2, func(): say("Captain Halvard", "No one else gets past this wall. I swore it.", HALVARD_C, halvard))
	at(115.8, func():
		say("", "THEN HOLD IT. FOREVER.", PYRE_C, "")
		flash_col = Color(0.6, 0.8, 1.0)
		flash = 0.7)
	at(116.2, func():
		sfx("frost_crack" if Ctx.assets.has_sfx("frost_crack") else "block", 0.0)
		freeze_halvard())

	at(118.0, func(): cut(func(): fires_scene()))
	at(118.5, func(): narrate("No one came home. One by one, the fires along the road went dark.", 9.0))
	var toll := [119.0, 120.8, 122.6, 124.4, 126.2, 128.0, 129.8]
	for i in toll.size():
		at(toll[i], func():
			if i < shots.size():
				snuff(shots[shots.size() - 1 - i]))

	at(132.0, func(): cut(func(): present_scene()))
	at(132.5, func(): narrate("Three winters later.", 3.5))
	at(136.0, func():
		focus("harl_now", 2.1, 1.5, -20.0)
		say("Harl", "Three winters, and still they come up the road. Every night, they climb our walls.", HARL_C, "m_soldier"))
	at(141.8, func():
		focus("iren_now", 2.4, 2.0, 30.0)
		say("Iren", "Then someone has to take the road back. One fire at a time.", IREN_C, "m_priest"))
	at(143.0, func():
		cam(Vector2(480, 290), 1.0, 3.0)
		narrate("You're what's left.", 3.0))
	at(146.0, func():
		create_tween().tween_property(self, "title_a", 1.0, 0.4)
		fade_to(0.75, 0.4)
		flash_col = Color(1.0, 0.85, 0.6)
		flash = 0.6
		shake(4.0))
	at(153.0, func(): fade_to(1.0, 4.0))
	at(156.5, func(): create_tween().tween_property(self, "title_a", 0.0, 1.2))


func halvard_scene(halvard: String, harl_y: String, iren_y: String, aldric: String, corin: String, ranks: Array) -> void:
	actor("halvard", halvard, Vector2(380, 480), false, 2.2)
	var x := 470.0
	var k := 0
	for row in 2:
		for i in 7:
			var id: String = ranks[(i + row * 2) % ranks.size()]
			var key := "rank%d" % k
			var a := actor(key, id, Vector2(x + i * 58.0 + row * 26.0, 480), true, 2.0)
			a.z_index = 6 - row
			if row == 1:
				a.modulate = Color(0.82, 0.8, 0.85)
			a.play("idle")
			k += 1
	actor("corin", corin, Vector2(890, 480), true)
	actor("aldric", aldric, Vector2(1150, 480), false)
	actor("iren", iren_y, Vector2(1215, 480), true)
	actor("harl", harl_y, Vector2(250, 480), false)
	for bx in [330.0, 860.0]:
		strip("watch_banner.png", Vector2(bx, 480 - 64), 1.6, 0)


func woodland_scene(ranks: Array, halvard: String) -> void:
	clear_cast()
	stage_field()
	grade(0.75, Color(1.0, 0.92, 0.82), 0.55, 0.05)
	set_lane(-280.0, 1000.0, 316.0)
	cam(Vector2(300, 300), 1.35)
	cam(Vector2(560, 300), 1.25, 7.0)
	actor("halvard", halvard, on_lane(330.0), false, 2.0)
	walk("halvard", 40.0, true, 760.0)
	for i in 8:
		var key := "w%d" % i
		actor(key, ranks[i % ranks.size()], on_lane(296.0 - i * 26.0), false, 2.0)
		walk(key, 40.0, true, 726.0 - i * 26.0)
	for fx in [48.0, 880.0, 1100.0]:
		fire_at(fx)
	loop_sfx("march_loop", -6.0, true)


func deepwood_scene() -> void:
	clear_cast()
	grade(0.3, Color(1.3, 0.72, 0.58), 0.6, 0.07)
	cam(Vector2(9150, 200), 1.0)
	var p := strip("pyreheart.png", Vector2(9150, 300), 2.2, 2)
	if p != null:
		p.modulate = Color(0.35, 0.3, 0.3)
		cast["pyre"] = p
	embers = 0.25


# Each warden wakes on open ground in its own wild, in the order a hunter meets them on the road.
const WARDEN_REVEALS := [
	["wyrd_apex", "THORNHIDE", Vector2(920, 350)],
	["river_apex", "GORRAK", Vector2(2000, 221)],
	["moon_apex", "THE MOON-EATER", Vector2(3170, 285)],
	["drowned_apex", "THE ROOT-EYE", Vector2(4220, 359)],
	["ossuary_apex", "VELMORR", Vector2(5056, 360)],
	["pyro_apex", "ASTERION", Vector2(7740, 319)],
	["underfire_apex", "THE CINDER GOLEM", Vector2(9016, 350)],
]


func reveal_warden(i: int) -> void:
	var id: String = WARDEN_REVEALS[i][0]
	var spot: Vector2 = WARDEN_REVEALS[i][2]
	var def: Dictionary = Db.APEX[id]
	var a := actor("warden%d" % i, String(def.actor), spot, true, 3.2)
	a.z_index = 3
	var rest := a.position.y
	a.position.y += 26.0
	a.modulate = Color(0.1, 0.05, 0.05, 0.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(a, "position:y", rest, 0.5).set_delay(0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(a, "modulate", Color(1.0, 0.7, 0.6, 1.0), 0.6).set_delay(0.3)
	if a.has_anim("attack1"):
		a.play("attack1")
	var zoom := 2.0
	cam(Vector2(spot.x, spot.y - 150.0 / zoom), zoom, 0.35, Tween.EASE_OUT)
	stamp_name(String(WARDEN_REVEALS[i][1]))
	sfx("warden_stinger" if Ctx.assets.has_sfx("warden_stinger") else "boss_warn", -2.0, 1.0 - i * 0.04)
	shake(6.0 + i)
	flash_col = PYRE_C
	flash = 0.35


func battle_scene(ranks: Array, halvard: String, aldric: String, corin: String) -> void:
	clear_cast()
	embers = 0.0
	stage_field()
	grade(0.55, Color(1.1, 0.78, 0.65), 0.65, 0.07)
	set_lane(1885.0, 2520.0, 221.0)
	cam(Vector2(2150, 190), 1.3)
	fighters.clear()
	pending_hits.clear()
	var keys := ["rank1", "rank2", "rank3", "rank4", "rank5"]
	for i in keys.size():
		actor(keys[i], ranks[i % ranks.size()], on_lane(1975.0 + i * 34.0), false)
		enlist(keys[i], 0, 3)
	actor("halvard", halvard, on_lane(2160.0), false, 2.2)
	enlist("halvard", 0, 99)
	actor("aldric", aldric, on_lane(2130.0), false)
	enlist("aldric", 0, 99)
	actor("corin", corin, on_lane(1925.0), false)
	enlist("corin", 0, 99)
	for i in 5:
		spawn_foe(2250.0 + i * 44.0)
	foe_t = 0.8
	brawl_on = true


func enlist(key: String, side: int, hp: int) -> void:
	var a: Node2D = cast[key]
	var id: String = a.actor_id
	fighters.append({"key": key, "side": side, "hp": hp, "next": t + _rng.randf_range(0.0, 0.6), "idle_at": 0.0,
		"ranged": id.contains("archer") or key == "corin", "reach": 34.0 + _rng.randf_range(0.0, 14.0)})


func spawn_foe(x := -1.0, id := "") -> void:
	if id == "":
		id = FOE_POOL[foe_n % FOE_POOL.size()]
	var key := "foe%d" % foe_n
	foe_n += 1
	var sx: float = x if x > 0.0 else lane_x1 - _rng.randf_range(0.0, 40.0)
	var a := actor(key, id, on_lane(sx), true, 2.2)
	a.z_index = 5
	if x <= 0.0:
		a.modulate.a = 0.0
		create_tween().tween_property(a, "modulate:a", 1.0, 0.5)
	enlist(key, 1, 2 + (2 if id.contains("armored") or id.contains("elite") else 0))


func fighter(key: String) -> Dictionary:
	for f in fighters:
		if f.key == key:
			return f
	return {}


func _brawl(delta: float) -> void:
	if t < 107.5:
		foe_t -= delta
		var foes := fighters.filter(func(f): return f.side == 1).size()
		if foe_t <= 0.0 and foes < 9:
			foe_t = _rng.randf_range(0.6, 1.3)
			spawn_foe()
	for h in pending_hits.duplicate():
		if t >= float(h.at):
			pending_hits.erase(h)
			_strike(h)
	for f in fighters.duplicate():
		var a: Node2D = cast.get(f.key)
		if a == null or not is_instance_valid(a):
			fighters.erase(f)
			continue
		if f.idle_at > 0.0 and t >= f.idle_at:
			f.idle_at = 0.0
			a.play("idle")
		if t < f.next or f.get("scripted", false):
			continue
		var opp := _nearest(f)
		if opp.is_empty():
			f.next = t + 0.4
			continue
		var o: Node2D = cast[opp.key]
		var dx := o.position.x - a.position.x
		var dir := signf(dx)
		var reach: float = 260.0 if f.ranged else float(f.reach)
		if absf(dx) > reach + 8.0:
			var spd := 70.0 if f.side == 0 else _rng.randf_range(80.0, 130.0)
			walk(f.key, dir * spd, true, o.position.x - dir * reach * 0.85)
			f.next = t + 0.35
			continue
		walk(f.key, 0.0)
		a.set_facing(dir < 0.0)
		var choices := ["attack1", "attack2", "attack3"].filter(func(n): return a.has_anim(n))
		if choices.is_empty():
			choices = ["idle"]
		var anim: String = choices[_rng.randi() % choices.size()]
		a.play(anim, true, _rng.randf_range(0.95, 1.2))
		var len := maxf(0.35, a.anim_length(anim) / a.speed)
		f.idle_at = t + len
		f.next = f.idle_at + _rng.randf_range(0.05, 0.45)
		pending_hits.append({"at": t + len * 0.45, "from": f.key, "to": opp.key, "ranged": f.ranged})


func _nearest(f: Dictionary) -> Dictionary:
	var a: Node2D = cast[f.key]
	var best := {}
	var bd := INF
	for g in fighters:
		if g.side == f.side or g.hp <= 0:
			continue
		var o: Node2D = cast.get(g.key)
		if o == null or not is_instance_valid(o):
			continue
		var d := absf(o.position.x - a.position.x)
		if d < bd:
			bd = d
			best = g
	return best


func _strike(h: Dictionary) -> void:
	var src: Node2D = cast.get(h.from)
	var dst: Node2D = cast.get(h.to)
	var g := fighter(h.to)
	if src == null or dst == null or not is_instance_valid(src) or not is_instance_valid(dst) or g.is_empty() or g.hp <= 0:
		return
	if h.ranged:
		arrow(src.position + Vector2(signf(dst.position.x - src.position.x) * 10.0, -28.0), dst.position + Vector2(0, -26))
	var p := dst.position + Vector2(-signf(dst.position.x - src.position.x) * 6.0, -26.0)
	hit_sparks(p, Color(1.0, 0.8, 0.45) if g.side == 0 else Color(1.0, 0.45, 0.3))
	if _rng.randf() < 0.35:
		sfx(["hit1", "hit2", "hit3", "slash1", "slash2"][_rng.randi() % 5], -14.0, _rng.randf_range(0.85, 1.15))
	if g.side == 0 and g.get("scripted", false):
		return
	g.hp -= 1
	if g.hp <= 0 and g.side == 1:
		sfx("enemy_die", -10.0)
		_kill(g)
		return
	if g.side == 0 and g.hp <= 0:
		g.hp = 1
	if dst.has_anim("hurt") and t >= g.idle_at - 0.05:
		dst.play("hurt", true)
		g.idle_at = t + dst.anim_length("hurt")
		g.next = maxf(g.next, g.idle_at + 0.1)
	dst.flash(0.6, Color(1, 0.4, 0.3))
	dst.position.x += signf(dst.position.x - src.position.x) * 5.0
	if lane_x1 > lane_x0:
		dst.position = on_lane(dst.position.x) - Vector2(0, feet(dst))
	if _rng.randf() < 0.25:
		shake(2.5)


func _kill(g: Dictionary) -> void:
	var a: Node2D = cast.get(g.key)
	fighters.erase(g)
	if a == null:
		return
	walk(g.key, 0.0)
	a.play("death", true)
	a.flash(1.0, Color(1, 0.3, 0.3))
	hit_sparks(a.position + Vector2(0, -26), Color(0.7, 0.12, 0.12))
	var tw := a.create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(a, "modulate:a", 0.0, 0.8)
	tw.tween_callback(func():
		if is_instance_valid(a):
			a.queue_free()
		cast.erase(g.key))


func gorrak_charge() -> void:
	var a := actor("gorrak", Db.APEX.river_apex.actor, on_lane(lane_x1), true, 3.0)
	a.z_index = 7
	walk("gorrak", -300.0, true, 1950.0)
	sfx("charge" if Ctx.assets.has_sfx("charge") else "boss_warn", -4.0, 0.8)
	for k in ["rank3", "rank4"]:
		var c: Node2D = cast.get(k)
		if c != null:
			hit_sparks(c.position + Vector2(0, -26))


func fall(key: String) -> void:
	var a: Node2D = cast.get(key)
	if a == null or not is_instance_valid(a):
		return
	var g := fighter(key)
	if g.is_empty():
		return
	fighters.erase(g)
	walk(key, 0.0)
	a.flash(1.0, Color(1, 0.3, 0.3))
	a.play("death")
	hit_sparks(a.position + Vector2(0, -30), Color(0.8, 0.15, 0.15))
	shake(5.0)
	sfx("player_hit", -4.0, 0.8)


func frozen_scene(halvard: String) -> void:
	clear_cast()
	grade(0.4, Color(0.75, 0.88, 1.1), 0.75, 0.06)
	var x := 6640.0
	var gy := ground(x, 200.0)
	actor("halvard", halvard, Vector2(x, gy), true, 2.4).play("idle")
	cam(Vector2(x, gy - 100.0 / 1.3), 1.3)
	focus("halvard", 2.8, 4.0)
	snow = 0.9


func freeze_halvard() -> void:
	var h: Node2D = cast.get("halvard")
	if h == null:
		return
	var frozen := actor("halvard_frozen", "m_knight_templar", h.position + Vector2(0, feet(h)), true, 2.4)
	frozen.modulate = Color(0.6, 0.85, 1.4, 0.0)
	create_tween().tween_property(frozen, "modulate:a", 1.0, 1.2)
	create_tween().tween_property(h, "modulate", Color(0.6, 0.85, 1.4, 0.0), 1.2)
	for i in 30:
		sparks.append({"p": h.position + Vector2(_rng.randf_range(-20, 20), _rng.randf_range(-60, 0)), "v": Vector2(_rng.randf_range(-40, 40), _rng.randf_range(-60, 10)), "life": 1.4, "col": Color(0.8, 0.95, 1.0)})
	shake(6.0)


func fires_scene() -> void:
	clear_cast()
	snow = 0.0
	grade(0.8, Color(0.95, 0.88, 0.8), 0.7, 0.06)
	var xs := [1300.0, 2324.0, 3640.0, 4784.0, 5656.0, 7200.0, 8752.0]
	for x in xs:
		fire_at(x, -100.0, 3.2)
	cam(Vector2(9000, 220), 0.6)
	cam(Vector2(800, 220), 0.6, 13.5, Tween.EASE_IN_OUT)


func present_scene() -> void:
	clear_cast()
	stage_camp(false)
	grade(0.0, Color(0.92, 0.95, 1.05), 0.45, 0.02)
	world.inner_gate.raise = 0.0
	actor("harl_now", "m_soldier", Vector2(300, 480), true, 2.0)
	actor("iren_now", "m_priest", Vector2(200, 480), false, 2.0)
	cam(Vector2(330, 480 - 100.0 / 1.4), 1.4)
	cam(Vector2(260, 480 - 100.0 / 1.8), 1.8, 4.0)
	snow = 0.25
