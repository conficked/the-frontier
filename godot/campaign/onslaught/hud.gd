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
	var slots: int = Db.relic_slots(Ctx.save.data.cleared.size())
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
	_text(c, font, r.position + Vector2(86, 20), "RELIC FOUND" + ("  ·  EQUIPPED" if on else "  ·  STORED AT MARA'S RELIC CASE"), 7, Color(1.0, 0.8, 0.45, a))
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
	callout_t -= delta
	spell_t -= delta
	heart_pulse = maxf(0.0, heart_pulse - delta * 3.0)
	meter_flash = maxf(0.0, meter_flash - delta * 2.0)
	flash_color.a = maxf(0.0, flash_color.a - delta * 2.5)
	if boss:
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
	_text(c, font, Vector2(70, 47), "ART [L]" if full else "ART", 8, mcol)
	_bar(c, Rect2(106, 40, 124, 7), p.meter / 100.0, mcol)
	var fy := 62.0
	for comp in arena.party:
		if not is_instance_valid(comp):
			continue
		var cd: Dictionary = comp.def
		var frame := Rect2(6, fy, 160, 22)
		c.draw_rect(frame, Color(0.05, 0.04, 0.05, 0.72))
		c.draw_rect(frame, Color(cd.color, 0.7), false, 1.0)
		var role_tag: String = {"tank": "TANK", "healer": "HEAL", "dps": "DPS"}[cd.role]
		_text(c, font, Vector2(12, fy + 10), String(cd.short).to_upper(), 8, cd.color if not comp.downed else Color(0.5, 0.5, 0.55))
		_text(c, font, Vector2(126, fy + 10), role_tag, 8, Color(0.75, 0.7, 0.6))
		var cfrac: float = float(comp.hp) / float(comp.max_hp)
		var hcol := Color(0.35, 0.9, 0.45).lerp(Color(1, 0.3, 0.25), 1.0 - cfrac)
		if comp.downed:
			_text(c, font, Vector2(60, fy + 10), "DOWN", 8, Color(1, 0.35, 0.35, 0.6 + 0.4 * sin(_time * 6.0)))
		else:
			_bar(c, Rect2(12, fy + 14, 146, 4), cfrac, hcol)
		fy += 25.0
	_text(c, bold, Vector2(350, 22), arena.region_title(), 8, arena.region_color.lerp(Color.WHITE, 0.4), HORIZONTAL_ALIGNMENT_RIGHT, 400)
	var spoils: int = arena.unbanked_count()
	if spoils > 0:
		_text(c, font, Vector2(550, 36), "UNBANKED SPOILS  %d" % spoils, 8, Color(1, 0.85, 0.45), HORIZONTAL_ALIGNMENT_RIGHT, 400)
	var ly := 52.0
	for ping in loot_pings:
		var a := clampf(float(ping.t), 0.0, 1.0)
		_text(c, font, Vector2(550, ly), "+%d %s" % [ping.n, Db.material_name(ping.id)], 8, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_RIGHT, 400)
		ly += 12.0
	if arena.mode == "field" or arena.mode == "camp":
		_ability_bar(c, p, font)
		_relic_row(c, font)
	_relic_popup(c, font, title_font)
	if bars_t < bars_life:
		var k := clampf(minf(bars_t * 5.0, (bars_life - bars_t) * 3.0), 0.0, 1.0)
		c.draw_rect(Rect2(0, 0, 960, 48 * k), Color.BLACK)
		c.draw_rect(Rect2(0, 540 - 48 * k, 960, 48 * k), Color.BLACK)
	if not talk_queue.is_empty():
		var cur: Dictionary = talk_queue[0]
		var d := float(cur.dur)
		var al := minf(1.0, talk_t * 6.0) * clampf((d + 0.35 - talk_t) * 4.0, 0.0, 1.0)
		Dialogue.paint(c, Rect2(200, 396, 560, 62), String(cur.who), String(cur.text), cur.col, String(cur.actor), talk_t / maxf(0.4, d * 0.55), al)
	if arena.wave_label() != "":
		_text(c, font, Vector2(0, 98), arena.wave_label(), 8, Color(1, 0.9, 0.7), HORIZONTAL_ALIGNMENT_CENTER, 960)
	if boss_shown > 0.0 and is_instance_valid(boss):
		var bw := 560.0
		var by := 516.0 + (1.0 - boss_shown) * 40.0
		var rr := Rect2(370, by, bw, 9)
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
	if prompt != "":
		_text(c, font, Vector2(0, 470), prompt, 8, Color(1, 0.95, 0.75), HORIZONTAL_ALIGNMENT_CENTER, 960)
	if p.hearts == 1 and not p.dead:
		var pulse := 0.25 + 0.15 * sin(_time * 6.0)
		c.draw_rect(Rect2(0, 0, 960, 540), Color(0.6, 0, 0, pulse * 0.35), false, 18.0)
	if flash_color.a > 0.0:
		c.draw_rect(Rect2(0, 0, 960, 540), flash_color)
	if fade > 0.0:
		c.draw_rect(Rect2(0, 0, 960, 540), Color(0, 0, 0, fade))


func _ability_bar(c: Control, p, font: Font) -> void:
	var pad := Input.get_connected_joypads().size() > 0
	var sk: Dictionary = p.cdef.skill
	var sp: Dictionary = p.cdef.special
	var skill_frac := 1.0
	if sk.id == "aegis":
		skill_frac = p.guard / 100.0
	elif sk.has("cd"):
		skill_frac = 1.0 - p.skill_cd / (float(sk.cd) * p.cd_mult)
	var slots := [
		["X" if pad else "J", "ATTACK", 1.0, true, Color(0.95, 0.9, 0.8)],
		["LB" if pad else "K", String(sk.name).get_slice(" ", 0).to_upper(), skill_frac, true, Color(0.55, 0.8, 1.0)],
		["RB" if pad else "I", String(sp.name).get_slice(" ", 0).to_upper(), 1.0 - p.special_cd / (float(sp.cd) * p.cd_mult), p.special_unlocked, Color(1.0, 0.6, 0.35)],
		["Y" if pad else "L", "AWAKENED" if p.awakened else "ART", p.meter / 100.0, true, Color(1.0, 0.85, 0.35)],
		["DN" if pad else "H", "FLASK %d" % p.potions, 1.0 if p.potions > 0 else 0.0, true, Color(1.0, 0.4, 0.45)],
	]
	for i in slots.size():
		var sl: Array = slots[i]
		var r := Rect2(8 + i * 64, 500, 60, 32)
		var unlocked: bool = sl[3]
		var frac: float = clampf(sl[2], 0.0, 1.0)
		var col: Color = sl[4]
		c.draw_rect(r, Color(0.05, 0.04, 0.05, 0.78))
		if unlocked:
			c.draw_rect(Rect2(r.position.x, r.end.y - r.size.y * frac, r.size.x, r.size.y * frac), Color(col, 0.18 if frac < 1.0 else 0.28))
		var ready: bool = unlocked and frac >= 1.0
		c.draw_rect(r, Color(col, 0.9) if ready else Color(0.4, 0.38, 0.36, 0.8), false, 1.0)
		_text(c, font, r.position + Vector2(4, 11), "[%s]" % sl[0], 8, col if unlocked else Color(0.45, 0.45, 0.5))
		var label: String = sl[1] if unlocked else "LOCKED"
		_text(c, font, r.position + Vector2(0, 26), label, 8, Color(1, 1, 1, 0.9) if ready else Color(0.6, 0.6, 0.62), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
