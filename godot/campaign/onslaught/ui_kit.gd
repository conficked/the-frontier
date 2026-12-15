extends RefCounted

const Ctx = preload("res://campaign/onslaught/ctx.gd")

const GOLD := Color(1.0, 0.86, 0.5)
const INK := Color(0.04, 0.05, 0.08, 0.86)
const DIM := Color(0.7, 0.72, 0.78)
const PARCH := Color(0.95, 0.88, 0.74)
const INK_DARK := Color(0.2, 0.11, 0.06)
const INK_RED := Color(0.48, 0.1, 0.06)
const INK_DIM := Color(0.36, 0.25, 0.16)
const KIT := "res://assets/onslaught/ui/kit/"

static var _kit_tex := {}
static var _kit_meta: Dictionary = {}


static func has_kit() -> bool:
	return FileAccess.file_exists(KIT + "kit.json")


static func kit_meta(file: String) -> Dictionary:
	if _kit_meta.is_empty() and has_kit():
		_kit_meta = JSON.parse_string(FileAccess.get_file_as_string(KIT + "kit.json"))
	return _kit_meta.get(file, {})


# Kit art is painted at 1x; it is upscaled once with nearest-neighbour so 9-slices keep crisp pixels.
static func kit_tex(file: String, scale := 2) -> Texture2D:
	var key := "%s@%d" % [file, scale]
	if not _kit_tex.has(key):
		var path := KIT + file
		if not FileAccess.file_exists(path):
			_kit_tex[key] = null
		else:
			var img := Image.new()
			img.load_png_from_buffer(FileAccess.get_file_as_bytes(path))
			if scale != 1:
				img.resize(img.get_width() * scale, img.get_height() * scale, Image.INTERPOLATE_NEAREST)
			_kit_tex[key] = ImageTexture.create_from_image(img)
	return _kit_tex[key]


static func kit_box(file: String, extra_pad := Vector4.ZERO) -> StyleBox:
	var tex := kit_tex(file)
	if tex == null:
		return null
	var m: Dictionary = kit_meta(file)
	var sc := 2
	var mg: Array = m.get("margin", [8, 8, 8, 8])
	var ct: Array = m.get("content", mg)
	var b := StyleBoxTexture.new()
	b.texture = tex
	b.texture_margin_left = float(mg[0]) * sc
	b.texture_margin_top = float(mg[1]) * sc
	b.texture_margin_right = float(mg[2]) * sc
	b.texture_margin_bottom = float(mg[3]) * sc
	b.content_margin_left = float(ct[0]) * sc + extra_pad.x
	b.content_margin_top = float(ct[1]) * sc + extra_pad.y
	b.content_margin_right = float(ct[2]) * sc + extra_pad.z
	b.content_margin_bottom = float(ct[3]) * sc + extra_pad.w
	var mode := StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT if m.get("axis_stretch", "tile") == "tile" else StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	b.axis_stretch_horizontal = mode
	b.axis_stretch_vertical = mode
	return b


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = Ctx.assets.ui_font
	t.default_font_size = 16
	if has_kit():
		_kit_theme(t)
		return t
	var normal := _box(Color(0.08, 0.09, 0.13, 0.92), Color(0.35, 0.32, 0.26), 2)
	var hover := _box(Color(0.16, 0.14, 0.1, 0.96), GOLD, 2)
	var pressed := _box(Color(0.24, 0.2, 0.12, 1.0), Color(1, 1, 1), 2)
	var disabled := _box(Color(0.05, 0.05, 0.07, 0.8), Color(0.2, 0.2, 0.22), 2)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var box: StyleBox = {"normal": normal, "hover": hover, "pressed": pressed, "focus": hover, "disabled": disabled}[st]
		t.set_stylebox(st, "Button", box)
	t.set_color("font_color", "Button", Color(0.92, 0.9, 0.85))
	t.set_color("font_hover_color", "Button", GOLD)
	t.set_color("font_focus_color", "Button", GOLD)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.4, 0.4, 0.42))
	t.set_color("font_outline_color", "Button", Color.BLACK)
	t.set_constant("outline_size", "Button", 4)
	t.set_color("font_color", "Label", Color(0.92, 0.9, 0.85))
	t.set_color("font_outline_color", "Label", Color.BLACK)
	t.set_constant("outline_size", "Label", 4)
	t.set_stylebox("panel", "PanelContainer", _box(INK, Color(0.3, 0.28, 0.22), 2))
	t.set_stylebox("slider", "HSlider", _box(Color(0.1, 0.1, 0.12), Color(0.3, 0.3, 0.3), 1))
	return t


static func _kit_theme(t: Theme) -> void:
	var states := {"normal": "button_normal.png", "hover": "button_hover.png", "focus": "button_hover.png", "pressed": "button_pressed.png", "disabled": "button_disabled.png"}
	for st in states:
		t.set_stylebox(st, "Button", kit_box(states[st], Vector4(6, 0, 6, 0)))
	t.set_color("font_color", "Button", PARCH)
	t.set_color("font_hover_color", "Button", GOLD)
	t.set_color("font_focus_color", "Button", GOLD)
	t.set_color("font_hover_pressed_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color(1.0, 0.95, 0.8))
	t.set_color("font_disabled_color", "Button", Color(0.55, 0.5, 0.45))
	t.set_color("font_outline_color", "Button", Color(0.05, 0.03, 0.02))
	t.set_constant("outline_size", "Button", 4)
	t.set_constant("h_separation", "Button", 6)
	t.set_color("font_color", "Label", PARCH)
	t.set_color("font_outline_color", "Label", Color(0.05, 0.03, 0.02))
	t.set_constant("outline_size", "Label", 4)
	var board := "board.png" if FileAccess.file_exists(KIT + "board.png") else "panel_wood.png"
	t.set_stylebox("panel", "PanelContainer", kit_box(board, Vector4(10, 4, 10, 6)))
	var banner := "banner_tacked.png" if FileAccess.file_exists(KIT + "banner_tacked.png") else "header_banner.png"
	t.set_type_variation("Carved", "Button")
	var plain := StyleBoxEmpty.new()
	plain.content_margin_left = 14
	plain.content_margin_right = 14
	plain.content_margin_top = 3
	plain.content_margin_bottom = 3
	var scorch: StyleBox = kit_box("scorch.png") if FileAccess.file_exists(KIT + "scorch.png") else plain
	var faint: StyleBox = kit_box("scorch_dim.png") if FileAccess.file_exists(KIT + "scorch_dim.png") else plain
	# Buttons are sized from the normal style; hover must not pad more or the label gets clipped.
	for s in [scorch, faint]:
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			plain.set_content_margin(side, maxf(plain.get_content_margin(side), s.get_content_margin(side)))
	for s in [scorch, faint]:
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			s.set_content_margin(side, plain.get_content_margin(side))
	for st in ["normal", "disabled"]:
		t.set_stylebox(st, "Carved", plain)
	for st in ["hover", "focus"]:
		t.set_stylebox(st, "Carved", scorch)
	t.set_stylebox("pressed", "Carved", faint)
	t.set_font("font", "Carved", Ctx.assets.title_font)
	t.set_font_size("font_size", "Carved", Ctx.assets.title_size(18))
	t.set_color("font_color", "Carved", Color(0.93, 0.85, 0.68))
	t.set_color("font_hover_color", "Carved", Color(1.0, 0.78, 0.38))
	t.set_color("font_focus_color", "Carved", Color(1.0, 0.78, 0.38))
	t.set_color("font_pressed_color", "Carved", Color(1.0, 0.9, 0.6))
	t.set_color("font_disabled_color", "Carved", Color(0.45, 0.38, 0.3))
	t.set_constant("outline_size", "Carved", 0)
	for v in [["Parchment", "panel_parchment.png"], ["Inset", "panel_inset.png"], ["Banner", banner]]:
		t.set_type_variation(v[0], "PanelContainer")
		t.set_stylebox("panel", v[0], kit_box(v[1]))
	t.set_stylebox("slider", "HSlider", kit_box("panel_inset.png"))
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())


static func panel(variation: String) -> PanelContainer:
	var p := PanelContainer.new()
	if has_kit():
		p.theme_type_variation = variation
	else:
		p.add_theme_stylebox_override("panel", _box(Color(0.12, 0.1, 0.08, 0.9) if variation != "Parchment" else Color(0.85, 0.77, 0.6), Color(0.35, 0.3, 0.22), 2))
	return p


# A word burned into the board rather than a button sitting on it; focus scorches the wood behind it.
static func carved(text: String, cb: Callable, centered := false) -> Button:
	var b := button(text, cb)
	b.theme_type_variation = "Carved"
	b.remove_theme_font_size_override("font_size")
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if centered else Control.SIZE_SHRINK_BEGIN
	return b


static func ink(text: String, size := 8, color := INK_DARK) -> Label:
	var l := label(text, size, color)
	l.add_theme_constant_override("outline_size", 0)
	return l


static func header(text: String) -> Control:
	var p := panel("Banner")
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var l := title(text, 32, Color(1.0, 0.9, 0.62))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


static func divider() -> Control:
	var t := kit_tex("divider.png")
	if t == null:
		var c := ColorRect.new()
		c.color = Color(0.4, 0.33, 0.22)
		c.custom_minimum_size = Vector2(0, 2)
		return c
	var n := NinePatchRect.new()
	n.texture = t
	var m: Array = kit_meta("divider.png").get("margin", [16, 0, 16, 0])
	n.patch_margin_left = int(m[0]) * 2
	n.patch_margin_right = int(m[2]) * 2
	n.custom_minimum_size = Vector2(0, t.get_height())
	var boss := kit_tex("divider_boss.png")
	if boss != null:
		var bt := TextureRect.new()
		bt.texture = boss
		bt.set_anchors_preset(Control.PRESET_CENTER)
		bt.position = -boss.get_size() * 0.5
		bt.size = boss.get_size()
		n.add_child(bt)
	return n


static func _box(bg: Color, border: Color, w: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(w)
	s.set_content_margin_all(10)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 4
	return s


static func panel_box(border: Color) -> StyleBoxFlat:
	return _box(INK, border, 2)


static func label(text: String, size := 16, color := Color(0.92, 0.9, 0.85), font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font:
		l.add_theme_font_override("font", font)
	return l


static func title(text: String, size := 48, color := GOLD) -> Label:
	var l := label(text, Ctx.assets.title_size(size), color, Ctx.assets.title_font)
	if Ctx.assets.title_pixel:
		var k: int = Ctx.assets.title_size(size) / int(Ctx.assets.title_base)
		l.add_theme_constant_override("outline_size", 0)
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
		l.add_theme_constant_override("shadow_offset_x", k)
		l.add_theme_constant_override("shadow_offset_y", k)
	else:
		l.add_theme_constant_override("outline_size", 10)
	return l


static func button(text: String, cb: Callable, size := 16) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(func(): Ctx.audio.sfx("ui_confirm", -6.0, 1.0, 0.0))
	b.pressed.connect(cb)
	b.focus_entered.connect(func(): Ctx.audio.sfx("ui_move", -12.0, 1.0, 0.0))
	b.mouse_entered.connect(func(): _hover_focus(b))
	return b


static func _hover_focus(b: Button) -> void:
	if not b.disabled:
		b.grab_focus()


static func icon_rect(key: String, size := 32) -> TextureRect:
	var r := TextureRect.new()
	r.texture = Ctx.assets.tex(key) if key.begins_with("ui/items/") else Ctx.assets.icon(key)
	r.custom_minimum_size = Vector2(size, size)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return r


static func full_rect(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c
