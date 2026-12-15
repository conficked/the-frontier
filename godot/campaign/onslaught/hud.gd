extends CanvasLayer

const Ctx = preload("res://campaign/onslaught/ctx.gd")
const Db = preload("res://campaign/onslaught/db.gd")
const Dialogue = preload("res://campaign/onslaught/dialogue.gd")

var arena
var canvas: Control
var progress := 0.0
var boss: Node2D
var boss_shown := 0.0
var elites: Array = []
var banner_title := ""
var banner_sub := ""
var banner_t := 0.0
var banner_life := 0.0
var callout_text := ""
var callout_color := Color.WHITE
var callout_t := 0.0
var spell_name := ""
var spell_t := 0.0
var spell_index := 0
var spell_total := 1
var flash_color := Color(0, 0, 0, 0)
var heart_pulse := 0.0
var meter_flash := 0.0
var loot_pings: Array[Dictionary] = []
var _time := 0.0
var fade := 0.0
var talk_queue: Array[Dictionary] = []
var relic_pop := ""
var bars_t := 0.0
var bars_life := 0.0
var relic_pop_t := 0.0
var _tex_cache := {}
var talk_t := 0.0
var area_name := ""
var area_t := 0.0
var area_life := 0.0
var _serif: Font
var notice_text := ""
var notice_color := Color.WHITE
var notice_t := 0.0
# Seconds since each companion ran in, so their frame can slide into the party column once.
var arrived_t := {}
const NOTICE_LIFE := 3.6
# Set by the touch controls. Touch hides the key-labelled ability bar (the buttons carry the cooldowns),
# lifts the boss bar and the dialogue clear of the thumbs, and keeps corner text inside the safe area.
var touch := false
var safe := Rect2(0, 0, 960, 540)
const ARRIVE_LIFE := 1.4


class _Canvas extends Control:
	var hud
	func _draw() -> void:
		hud._paint(self)


func setup(a) -> void:
	arena = a
	layer = 10
	canvas = _Canvas.new()
	canvas.hud = self
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)


func say(who: String, text: String, col: Color, actor_id := "") -> void:
	talk_queue.append({"who": who, "text": text, "col": col, "actor": actor_id, "dur": Dialogue.duration(text)})
	if talk_queue.size() == 1:
		talk_t = 0.0


func letterbox(life: float) -> void:
	bars_t = 0.0
	bars_life = life


func relic_found(id: String) -> void:
	relic_pop = id
	relic_pop_t = 0.0


func relic_tex(id: String, big := false) -> Texture2D:
	var key := id + ("_big" if big else "")
	if not _tex_cache.has(key):
		var path := "res://assets/onslaught/relics/%s.png" % key
		if not ResourceLoader.exists(path) and big:
			path = "res://assets/onslaught/relics/%s.png" % id
		_tex_cache[key] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[key]


func _relic_row(c: Control, font: Font) -> void:
	var on: Array = Ctx.save.data.relics_on
	var slots: int = Db.relic_slots(Ctx.save.story_count())
	var frame := relic_tex("relic_frame")
	var empty := relic_tex("relic_slot_empty")
	for i in slots:
		var r := Rect2(340 + i * 32, 502, 28, 28)
		if i < on.size():
			c.draw_rect(r.grow(-2), Color(0.05, 0.04, 0.05, 0.7))
			var t := relic_tex(String(on[i]))
			if t != null:
				c.draw_texture_rect(t, Rect2(r.position + Vector2(2, 2), Vector2(24, 24)), false)
			else:
				_text(c, font, r.position + Vector2(0, 18), String(Db.RELICS[on[i]].name).left(2), 8, Color(1, 0.85, 0.5), HORIZONTAL_ALIGNMENT_CENTER, 28)
			if frame != null:
				c.draw_texture_rect(frame, r, false)
			else:
				c.draw_rect(r, Color(0.75, 0.6, 0.35, 0.9), false, 1.0)
		elif empty != null:
			c.draw_texture_rect(empty, r, false, Color(1, 1, 1, 0.6))
		else:
			c.draw_rect(r, Color(0.5, 0.45, 0.4, 0.4), false, 1.0)


func _relic_popup(c: Control, font: Font, title_font: Font) -> void:
	if relic_pop == "" or relic_pop_t > 4.5:
		return
	var a := clampf(minf(relic_pop_t * 4.0, (4.5 - relic_pop_t) * 2.0), 0.0, 1.0)
	var def: Dictionary = Db.RELICS[relic_pop]
	var r := Rect2(300, 100, 360, 92)
	c.draw_rect(r, Color(0.04, 0.03, 0.04, 0.88 * a))
	c.draw_rect(r, Color(1.0, 0.8, 0.4, 0.9 * a), false, 1.0)
	c.draw_rect(r.grow(-3), Color(1.0, 0.8, 0.4, 0.3 * a), false, 1.0)
	var glow := 0.5 + 0.5 * sin(_time * 5.0)
	c.draw_circle(Vector2(r.position.x + 46, r.position.y + 46), 34.0, Color(1.0, 0.75, 0.3, 0.12 * a * glow))
	var big := relic_tex(relic_pop, true)
	if big != null:
		c.draw_texture_rect(big, Rect2(r.position + Vector2(22, 22), Vector2(48, 48)), false, Color(1, 1, 1, a))
	var on: bool = Ctx.save.data.relics_on.has(relic_pop)
	_text(c, font, r.position + Vector2(86, 20), "RELIC FOUND" + ("  ·  EQUIPPED" if on else "  ·  STORED AT THE SMITHY"), 7, Color(1.0, 0.8, 0.45, a))
	_text(c, title_font, r.position + Vector2(86, 44), String(def.name), 18, Color(1.0, 0.92, 0.75, a), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 5)
	c.draw_multiline_string(font, r.position + Vector2(86, 62), String(def.desc), HORIZONTAL_ALIGNMENT_LEFT, 262, 8, -1, Color(0.85, 0.82, 0.76, a))


func talking() -> bool:
	return not talk_queue.is_empty()


func clear_talk() -> void:
	talk_queue.clear()


func banner(title: String, sub: String, life := 3.0) -> void:
	banner_title = title
	banner_sub = sub
	banner_t = 0.0
	banner_life = life


func area_title(title: String, life := 4.6) -> void:
	area_name = title
	area_t = 0.0
	area_life = life


func clear_area_title() -> void:
	area_t = area_life


func _area_title(c: Control) -> void:
	if area_t >= area_life or area_name == "":
		return
	if _serif == null:
		_serif = load("res://assets/onslaught/ui/MedievalSharp-Regular.ttf")
	var a := clampf(minf(area_t / 1.1, (area_life - area_t) / 1.6), 0.0, 1.0)
	a = a * a * (3.0 - 2.0 * a)
	const SIZE := 30
	var y := 128.0
	var tint: Color = arena.region_color.lerp(Color(0.96, 0.93, 0.86), 0.78)
	c.draw_string_outline(_serif, Vector2(0, y), area_name, HORIZONTAL_ALIGNMENT_CENTER, 960, SIZE, 5, Color(0, 0, 0, 0.45 * a))
	c.draw_string(_serif, Vector2(0, y), area_name, HORIZONTAL_ALIGNMENT_CENTER, 960, SIZE, Color(tint, 0.94 * a))


# A quiet line under the party frames: who joined, or who waits in reserve.
func band_notice(text: String, color: Color) -> void:
	notice_text = text
	notice_color = color
	notice_t = NOTICE_LIFE


func companion_arrived(id: String) -> void:
	arrived_t[id] = 0.0


func callout(text: String, color: Color) -> void:
	callout_text = text
	callout_color = color
	callout_t = 2.0


func spell_card(name: String, index: int, total: int) -> void:
	spell_name = name
	spell_index = index
	spell_total = total
	spell_t = 3.0


func flash(color: Color) -> void:
	flash_color = color


func pulse_hearts() -> void:
	heart_pulse = 1.0


func flash_meter() -> void:
	meter_flash = 1.0


func set_progress(v: float) -> void:
	progress = v


func show_boss(b: Node2D) -> void:
	boss = b


func hide_boss() -> void:
	boss = null


func track_elite(m: Node2D) -> void:
	elites.append(m)


func loot_ping(id: String) -> void:
	for p in loot_pings:
		if p.id == id:
			p.n += 1
			p.t = 2.5
			return
	loot_pings.append({"id": id, "n": 1, "t": 2.5})


func _process(delta: float) -> void:
	_time += delta
	relic_pop_t += delta
	bars_t += delta
	if not talk_queue.is_empty():
		talk_t += delta
		if talk_t >= float(talk_queue[0].dur) + 0.35:
			talk_queue.pop_front()
			talk_t = 0.0
	banner_t += delta
	area_t += delta
	callout_t -= delta
	notice_t = maxf(0.0, notice_t - delta)
	for id in arrived_t.keys():
		arrived_t[id] += delta
		if arrived_t[id] > ARRIVE_LIFE:
			arrived_t.erase(id)
	spell_t -= delta
	heart_pulse = maxf(0.0, heart_pulse - delta * 3.0)
	meter_flash = maxf(0.0, meter_flash - delta * 2.0)
	flash_color.a = maxf(0.0, flash_color.a - delta * 2.5)
	if is_instance_valid(boss):
		boss_shown = minf(1.0, boss_shown + delta * 2.0)
	else:
		boss_shown = maxf(0.0, boss_shown - delta * 2.0)
	var i := loot_pings.size() - 1
	while i >= 0:
		loot_pings[i].t -= delta
		if loot_pings[i].t <= 0.0:
			loot_pings.remove_at(i)
		i -= 1
	elites = elites.filter(func(m): return is_instance_valid(m) and m.alive)
	canvas.queue_redraw()


func _text(c: Control, font: Font, pos: Vector2, text: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outline := 4) -> void:
	if font == Ctx.assets.title_font and Ctx.assets.title_pixel:
		size = Ctx.assets.title_size(size)
		var k: int = size / int(Ctx.assets.title_base)
		c.draw_string(font, pos + Vector2(k, k), text, align, width, size, Color(0, 0, 0, color.a * 0.6))
		c.draw_string(font, pos, text, align, width, size, color)
		return
	c.draw_string_outline(font, pos, text, align, width, size, outline, Color(0, 0, 0, color.a * 0.9))
	c.draw_string(font, pos, text, align, width, size, color)


func _bar(c: Control, rect: Rect2, frac: float, col: Color, back := Color(0, 0, 0, 0.6)) -> void:
	c.draw_rect(rect.grow(2), Color(0, 0, 0, 0.75))
	c.draw_rect(rect, back)
	c.draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(frac, 0.0, 1.0), rect.size.y)), col)
	c.draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(frac, 0.0, 1.0), 2)), Color(1, 1, 1, 0.35))


func _paint(c: Control) -> void:
	var A = Ctx.assets
	var font: Font = A.ui_font
	var bold: Font = A.ui_bold
	var title_font: Font = A.title_font
	var p = arena.hunter
	if p == null or arena.mode == "title" or arena.mode == "cinematic":
		return
	var left := inset_left()
	var right := inset_right()
	c.draw_set_transform(left)
	c.draw_rect(Rect2(6, 6, 232, 52), Color(0.05, 0.04, 0.05, 0.72))
	c.draw_rect(Rect2(6, 6, 232, 52), Color(0.75, 0.6, 0.35, 0.8), false, 1.0)
	c.draw_texture_rect(A.icon(p.cdef.icon), Rect2(12, 12, 22, 22), false)
	var heart: Texture2D = A.icon("heart")
	for i in mini(p.max_hearts, 10):
		var r := Rect2(40 + i * 19, 13, 18, 18)
		if i == p.hearts - 1 and heart_pulse > 0.0:
			r = r.grow(heart_pulse * 3.0)
		c.draw_texture_rect(heart, r, false, Color.WHITE if i < p.hearts else Color(0.2, 0.2, 0.25, 0.8))
	var rush: float = float(p.bloodrush) / float(arena.BLOODRUSH)
	c.draw_rect(Rect2(40, 33, 190, 2), Color(0.15, 0.05, 0.06, 0.9))
	c.draw_rect(Rect2(40, 33, 190 * rush, 2), Color(1.0, 0.25 + 0.2 * rush, 0.3, 0.6 + 0.4 * rush))
	var potion: Texture2D = A.icon("potion")
	for i in p.max_potions:
		c.draw_texture_rect(potion, Rect2(12 + i * 15, 38, 14, 14), false, Color.WHITE if i < p.potions else Color(0.25, 0.25, 0.3, 0.7))
	var full: bool = p.meter >= 100.0
	var mcol := Color(1.0, 0.85, 0.35) if not full else Color(1, 1, 1).lerp(arena.class_color(), 0.5 + 0.5 * sin(_time * 10.0))
	_text(c, font, Vector2(70, 47), "ART [L]" if full and not touch else "ART", 8, mcol)
	_bar(c, Rect2(106, 40, 124, 7), p.meter / 100.0, mcol)
	var fy := 62.0
	for comp in arena.party:
		if not is_instance_valid(comp):
			continue
		var cd: Dictionary = comp.def
		# A newcomer's frame slides in from the left edge and glows once; everyone else stays put.
		var arrive := 1.0
		if arrived_t.has(comp.id):
			arrive = clampf(float(arrived_t[comp.id]) / 0.45, 0.0, 1.0)
			arrive = 1.0 - pow(1.0 - arrive, 3.0)
		var fx0 := 6.0 - (1.0 - arrive) * 170.0
		var frame := Rect2(fx0, fy, 160, 22)
		c.draw_rect(frame, Color(0.05, 0.04, 0.05, 0.72))
		var glow := 0.0
		if arrived_t.has(comp.id):
			glow = clampf(1.0 - float(arrived_t[comp.id]) / ARRIVE_LIFE, 0.0, 1.0)
		c.draw_rect(frame, Color(cd.color, 0.7).lerp(Color.WHITE, glow * (0.5 + 0.5 * sin(_time * 14.0))), false, 1.0 + glow)
		var portrait := Rect2(fx0 + 2, fy + 1, 20, 20)
		c.draw_rect(portrait, Color(cd.color, 0.18 + glow * 0.25))
		var face := Dialogue.portrait(cd.actor)
		c.draw_texture_rect(face if face != null else A.icon(Db.companion_icon(comp.id)), portrait, false, Color.WHITE if not comp.downed else Color(0.4, 0.4, 0.45, 0.8))
		var role_tag: String = {"tank": "TANK", "healer": "HEAL", "dps": "DPS"}[cd.role]
		_text(c, font, Vector2(fx0 + 24, fy + 10), String(cd.short).to_upper(), 8, cd.color if not comp.downed else Color(0.5, 0.5, 0.55))
		_text(c, font, Vector2(fx0 + 120, fy + 10), role_tag, 8, Color(0.75, 0.7, 0.6))
		var cfrac: float = float(comp.hp) / float(comp.max_hp)
		var hcol := Color(0.35, 0.9, 0.45).lerp(Color(1, 0.3, 0.25), 1.0 - cfrac)
		if comp.downed:
			_text(c, font, Vector2(fx0 + 66, fy + 10), "DOWN", 8, Color(1, 0.35, 0.35, 0.6 + 0.4 * sin(_time * 6.0)))
		else:
			_bar(c, Rect2(fx0 + 24, fy + 14, 130 * arrive, 4), cfrac, hcol)
		fy += 25.0
	if notice_t > 0.0 and notice_text != "" and arena.mode == "field":
		var na := clampf(minf((NOTICE_LIFE - notice_t) * 4.0, notice_t * 1.5), 0.0, 1.0)
		_text(c, font, Vector2(8, fy + 10), notice_text.to_upper(), 8, Color(notice_color.lerp(Color.WHITE, 0.35), na))
	# The top-right text steps left of the touch pause button.
	c.draw_set_transform(right)
	_text(c, bold, Vector2(350, 22), arena.region_title(), 8, arena.region_color.lerp(Color.WHITE, 0.4), HORIZONTAL_ALIGNMENT_RIGHT, 400)
	var spoils: int = arena.unbanked_count()
	if spoils > 0:
		_text(c, font, Vector2(550, 36), "UNBANKED SPOILS  %d" % spoils, 8, Color(1, 0.85, 0.45), HORIZONTAL_ALIGNMENT_RIGHT, 400)
	var ly := 52.0
	for ping in loot_pings:
		var a := clampf(float(ping.t), 0.0, 1.0)
		_text(c, font, Vector2(528, ly), "+%d %s" % [ping.n, Db.material_name(ping.id)], 8, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_RIGHT, 400)
		c.draw_texture_rect(Ctx.assets.tex(Db.material_icon(ping.id)), Rect2(934, ly - 12, 16, 16), false, Color(1, 1, 1, a))
		ly += 18.0
	c.draw_set_transform(Vector2.ZERO)
	if arena.mode == "field" or arena.mode == "camp":
		if not touch:
			_ability_bar(c, p, font)
		c.draw_set_transform(Vector2(left.x, safe.end.y - 540.0))
		_relic_row(c, font)
		c.draw_set_transform(Vector2.ZERO)
	_relic_popup(c, font, title_font)
	if bars_t < bars_life:
		var k := clampf(minf(bars_t * 5.0, (bars_life - bars_t) * 3.0), 0.0, 1.0)
		c.draw_rect(Rect2(0, 0, 960, 48 * k), Color.BLACK)
		c.draw_rect(Rect2(0, 540 - 48 * k, 960, 48 * k), Color.BLACK)
	if not talk_queue.is_empty():
		var cur: Dictionary = talk_queue[0]
		var d := float(cur.dur)
		var al := minf(1.0, talk_t * 6.0) * clampf((d + 0.35 - talk_t) * 4.0, 0.0, 1.0)
		# Bottom-left, clear of the hotbar reserve (x8..330, y474..535) and the centred watch-fire prompt.
		Dialogue.paint_field(c, talk_anchor(), 356, String(cur.who), String(cur.text), cur.col, talk_t / maxf(0.4, d * 0.55), al)
	if arena.wave_label() != "":
		_text(c, font, Vector2(0, 98), arena.wave_label(), 8, Color(1, 0.9, 0.7), HORIZONTAL_ALIGNMENT_CENTER, 960)
	if boss_shown > 0.0 and is_instance_valid(boss):
		var rr := boss_bar_rect()
		var bw := rr.size.x
		var by := rr.position.y
		_bar(c, rr, boss.hp / boss.max_hp, Color(0.85, 0.15, 0.2).lerp(arena.region_color, 0.25), Color(0.15, 0.03, 0.05, 0.85))
		var nph: int = boss.phases.size()
		for k in range(1, nph):
			var x := rr.position.x + rr.size.x * (1.0 - float(k) / nph)
			c.draw_rect(Rect2(x - 1, by - 2, 2, 13), Color(1, 1, 1, 0.7))
		_text(c, title_font, Vector2(rr.position.x, by - 6), boss.title, 18, Color(1, 0.92, 0.8, boss_shown))
		if boss.invuln > 0.0:
			_text(c, font, Vector2(rr.position.x, by - 6), "UNBROKEN", 8, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_RIGHT, bw)
	for m in elites:
		if is_instance_valid(m) and m.alive and m != boss:
			var top: Vector2 = arena.world_to_screen(m.global_position + Vector2(0, -m.radius - 14.0))
			_bar(c, Rect2(top.x - 26, top.y, 52, 4), m.hp / m.max_hp, Color(1, 0.75, 0.3))
			if m.shield > 0.0:
				_bar(c, Rect2(top.x - 26, top.y + 5, 52, 2), m.shield / maxf(1.0, m.shield_max), Color(0.65, 0.85, 1.0))
			if not m.affixes.is_empty():
				_text(c, font, Vector2(top.x - 120, top.y - 4), m.affix_names(), 7, Color(1.0, 0.85, 0.55), HORIZONTAL_ALIGNMENT_CENTER, 240, 3)
	_area_title(c)
	if banner_t < banner_life:
		var a2 := clampf(minf(banner_t * 3.0, (banner_life - banner_t) * 2.0), 0.0, 1.0)
		c.draw_rect(Rect2(0, 200, 960, 96), Color(0, 0, 0, 0.55 * a2))
		_text(c, title_font, Vector2(0, 252), banner_title, 40, Color(arena.region_color.lerp(Color.WHITE, 0.4), a2), HORIZONTAL_ALIGNMENT_CENTER, 960, 6)
		_text(c, font, Vector2(0, 278), banner_sub, 8, Color(1, 1, 1, 0.85 * a2), HORIZONTAL_ALIGNMENT_CENTER, 960)
	if callout_t > 0.0:
		var a3 := clampf(callout_t, 0.0, 1.0)
		_text(c, bold, Vector2(0, 150), callout_text, 16, Color(callout_color, a3), HORIZONTAL_ALIGNMENT_CENTER, 960, 5)
	if spell_t > 0.0:
		var a4 := clampf(minf((3.0 - spell_t) * 4.0, spell_t), 0.0, 1.0)
		c.draw_rect(Rect2(940 - 4, 92, 4, 40), Color(arena.region_color, a4))
		_text(c, title_font, Vector2(520, 124), spell_name, 20, Color(arena.region_color.lerp(Color.WHITE, 0.5), a4), HORIZONTAL_ALIGNMENT_RIGHT, 412)
	var prompt: String = arena.prompt_text()
	if touch:
		# The touch button names the action; there is no key to press.
		prompt = prompt.trim_prefix("[E] ")
	if prompt != "":
		_text(c, font, Vector2(0, 470), prompt, 8, Color(1, 0.95, 0.75), HORIZONTAL_ALIGNMENT_CENTER, 960)
	if p.hearts == 1 and not p.dead:
		var pulse := 0.25 + 0.15 * sin(_time * 6.0)
		c.draw_rect(Rect2(0, 0, 960, 540), Color(0.6, 0, 0, pulse * 0.35), false, 18.0)
	if flash_color.a > 0.0:
		c.draw_rect(Rect2(0, 0, 960, 540), flash_color)
	if fade > 0.0:
		c.draw_rect(Rect2(0, 0, 960, 540), Color(0, 0, 0, fade))


# Left-anchored HUD blocks follow the safe area's left and top edges.
func inset_left() -> Vector2:
	return Vector2(safe.position.x, safe.position.y)


# Top-right text follows the safe area, and in touch mode leaves room for the pause button.
func inset_right() -> Vector2:
	return Vector2(safe.end.x - 960.0 - (44.0 if touch else 0.0), safe.position.y)


# Bottom-left of the dialogue lines. With touch, they sit above the movement pad's resting spot.
func talk_anchor() -> Vector2:
	if touch:
		return Vector2(12 + safe.position.x, safe.end.y - 200 - arena.touch.lift())
	return Vector2(12, 464)


# Boss health bar. With touch it hangs under the top edge, clear of the right-thumb buttons, and slides down into place.
func boss_bar_rect() -> Rect2:
	if touch:
		return Rect2(250, safe.position.y + 84.0 - (1.0 - boss_shown) * 40.0, 460, 9)
	return Rect2(370, 516.0 + (1.0 - boss_shown) * 40.0, 560, 9)


const ABILITIES = preload("res://assets/onslaught/ui/abilities.svg")
# Atlas rows in J, K, I, L order. Keep captions within the 60px key spacing.
const ABILITY_ROWS := {
	"knight": [0, "CLEAVE", "AEGIS", "BASH", "BASTION"],
	"soldier": [1, "SWORD", "JAVELIN", "WAR CRY", "PIKES"],
	"swordsman": [2, "SLASH", "FLASH", "WHIRL", "CUTS"],
	"armored_axeman": [3, "HEW", "SLAM", "BLOOD", "OAK"],
	"archer": [4, "SHOOT", "RAIN", "PIERCE", "STARFALL"],
	"wizard": [5, "FIRE", "NOVA", "BLINK", "REVERSAL"],
	"priest": [6, "ORB", "DOME", "SMITE", "FLAME"],
}


func _ability_bar(c: Control, p, font: Font) -> void:
	var keys := ["X", "LB", "RB", "Y", "DN"] if Input.get_connected_joypads().size() > 0 else ["J", "K", "I", "L", "H"]
	var row: Array = ABILITY_ROWS[p.class_id]
	var sk: Dictionary = p.cdef.skill
	var sp: Dictionary = p.cdef.special
	var guard: bool = sk.id == "aegis"
	var amounts := [
		1.0, p.guard_fraction() if guard else 1.0 - p.skill_cd / (float(sk.cd) * p.cd_mult),
		1.0 - p.special_cd / (float(sp.cd) * p.cd_mult), p.meter / 100.0,
		1.0 if p.potions > 0 else 0.0,
	]
	for i in keys.size():
		var r := Rect2(18 + i * 62, 477, 40, 40)
		var source := Rect2(i * 40, row[0] * 40, 40, 40) if i < 4 else Rect2(0, 280, 40, 40)
		var label: String = row[i + 1] if i < 4 else "FLASK %d" % p.potions
		var locked: bool = i == 2 and not p.special_unlocked
		var aegis := guard and i == 1
		var fraction := 0.0 if locked else clampf(amounts[i], 0.0, 1.0)
		var accent := Color("ffd368") if i == 3 else Color("bceaff")
		var border := Color("b19977") if fraction >= 1.0 else Color("68606a")
		if locked:
			label = "LOCKED"
		elif aegis and p.guard_broken:
			label = "BROKEN"
			accent = Color("ff7757")
			border = accent
		elif aegis and p.guarding:
			label = "RAISED"
			border = accent
		elif i == 3:
			if p.awakened:
				label = "AWAKENED"
			if fraction >= 1.0:
				border = accent.lerp(Color.WHITE, 0.35 + 0.3 * sin(_time * 5.0))
		c.draw_rect(r.grow(3), Color("130f16"))
		c.draw_rect(r.grow(2), border, false, 1.0)
		c.draw_texture_rect_region(ABILITIES, r, source)
		if fraction < 1.0 and not aegis:
			c.draw_rect(Rect2(r.position, Vector2(40, ceilf(40 * (1.0 - fraction)))), Color(0.02, 0.01, 0.05, 0.74 if locked else 0.62))
		if aegis or i == 3:
			var meter := Rect2(r.position.x, r.end.y + 2, 40, 3)
			_bar(c, meter, fraction, accent, Color("211d26"))
			if aegis:
				for j in range(1, 10):
					c.draw_rect(Rect2(meter.position + Vector2(j * 4, 0), Vector2(1, 3)), Color.BLACK)
		var badge := Rect2(r.position - Vector2(5, 2), Vector2(19 if keys[i].length() > 1 else 13, 12))
		c.draw_rect(badge, Color("150f19"))
		c.draw_rect(badge, border, false, 1)
		_text(c, font, badge.position + Vector2(0, 10), keys[i], 8, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 1)
		var tint := accent if aegis or i == 3 else Color("fff1d9")
		_text(c, font, r.position + Vector2(-10, 56), label, 8, Color("acabb7") if locked else tint, HORIZONTAL_ALIGNMENT_CENTER, 60)
