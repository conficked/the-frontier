extends RefCounted

const Ctx = preload("res://campaign/onslaught/ctx.gd")

static var _portraits := {}


static func portrait(actor_id: String) -> Texture2D:
	if actor_id == "":
		return null
	if _portraits.has(actor_id):
		return _portraits[actor_id]
	var data: Dictionary = Ctx.assets.actor(actor_id)
	if data.is_empty():
		_portraits[actor_id] = null
		return null
	var idle: Dictionary = data.anims.idle
	var body: Dictionary = data.body
	var t := AtlasTexture.new()
	t.atlas = Ctx.assets.tex(String(idle.path))
	var foot := float(body.foot)
	t.region = Rect2(float(body.cx) - 11.0, foot - 27.0, 22, 22)
	_portraits[actor_id] = t
	return t


static func duration(text: String) -> float:
	return 1.8 + text.length() * 0.048


static var _para: TextParagraph
static var _para_key := ""


# Unboxed field line growing upward from `bottom_left`; wraps on the full text so revealed words never reflow.
static func paint_field(c: CanvasItem, bottom_left: Vector2, width: float, who: String, text: String, col: Color, reveal: float, alpha: float) -> void:
	if alpha <= 0.0 or text == "":
		return
	var font: Font = Ctx.assets.ui_font
	var a := clampf(alpha, 0.0, 1.0)
	const SIZE := 8
	const LEAD := 11.0
	var key := "%s|%d" % [text, int(width)]
	if _para_key != key:
		_para = TextParagraph.new()
		_para.width = width
		_para.add_string(text, font, SIZE)
		_para_key = key
	var n := _para.get_line_count()
	var y := bottom_left.y - (n - 1) * LEAD
	if who != "":
		var name_y := y - LEAD - 1.0
		c.draw_string_outline(font, Vector2(bottom_left.x, name_y), who.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, width, SIZE, 3, Color(0, 0, 0, 0.75 * a))
		c.draw_string(font, Vector2(bottom_left.x, name_y), who.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, width, SIZE, Color(col.r, col.g, col.b, a))
	var body := col.lerp(Color(0.95, 0.92, 0.86), 0.62)
	var shown := int(ceil(text.length() * clampf(reveal, 0.0, 1.0)))
	for i in n:
		var r := _para.get_line_range(i)
		if shown <= r.x:
			break
		var s := text.substr(r.x, mini(r.y, shown) - r.x).strip_edges(false, true)
		var pos := Vector2(bottom_left.x, y + i * LEAD)
		c.draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, 3, Color(0, 0, 0, 0.75 * a))
		c.draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Color(body.r, body.g, body.b, a))


static func paint(c: CanvasItem, rect: Rect2, who: String, text: String, col: Color, actor_id: String, reveal: float, alpha: float) -> void:
	if alpha <= 0.0:
		return
	var font: Font = Ctx.assets.ui_font
	var a := clampf(alpha, 0.0, 1.0)
	c.draw_rect(rect, Color(0.03, 0.025, 0.04, 0.86 * a))
	c.draw_rect(rect, Color(0.75, 0.6, 0.35, 0.85 * a), false, 1.0)
	c.draw_rect(rect.grow(-3.0), Color(0.75, 0.6, 0.35, 0.25 * a), false, 1.0)
	var tx := rect.position.x + 12.0
	var p := portrait(actor_id)
	if p != null:
		var pr := Rect2(rect.position.x + 8.0, rect.position.y + 8.0, rect.size.y - 16.0, rect.size.y - 16.0)
		c.draw_rect(pr, Color(col.r * 0.25, col.g * 0.25, col.b * 0.25, 0.9 * a))
		c.draw_texture_rect(p, pr, false, Color(1, 1, 1, a))
		c.draw_rect(pr, Color(col.r, col.g, col.b, 0.8 * a), false, 1.0)
		tx = pr.end.x + 12.0
	var width := rect.end.x - tx - 12.0
	if who != "":
		c.draw_string_outline(font, Vector2(tx, rect.position.y + 20.0), who.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, width, 10, 4, Color(0, 0, 0, a))
		c.draw_string(font, Vector2(tx, rect.position.y + 20.0), who.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, width, 10, Color(col.r, col.g, col.b, a))
	var shown := text.substr(0, int(ceil(text.length() * clampf(reveal, 0.0, 1.0))))
	var ty := rect.position.y + (38.0 if who != "" else 24.0)
	c.draw_multiline_string_outline(font, Vector2(tx, ty), shown, HORIZONTAL_ALIGNMENT_LEFT, width, 9, -1, 4, Color(0, 0, 0, a))
	c.draw_multiline_string(font, Vector2(tx, ty), shown, HORIZONTAL_ALIGNMENT_LEFT, width, 9, -1, Color(0.93, 0.9, 0.84, a))
