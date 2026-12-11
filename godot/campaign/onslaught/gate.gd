extends Node2D

const Ctx = preload("res://campaign/onslaught/ctx.gd")
const DIR := "res://assets/onslaught/gate/"
const SCALE := 1.4

var spec: Dictionary
var raise := 0.0
var target := 0.0
var _port_tex: Texture2D
var _port: Sprite2D
var _atlas: AtlasTexture
var _torches: Array[Sprite2D] = []
var _torch_t := 0.0
var _was_open := false


func setup(side: String, ground: Vector2, back_z: int, front_z: int) -> void:
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "gate.json"))
	spec = all[side]
	position = ground - Vector2(0, (float(spec.ground_y) + 1.0) * SCALE)
	scale = Vector2.ONE * SCALE
	_add(spec.back, back_z)
	_port_tex = load(DIR + String(spec.portcullis))
	_atlas = AtlasTexture.new()
	_atlas.atlas = _port_tex
	_port = Sprite2D.new()
	_port.centered = false
	_port.texture = _atlas
	_port.z_index = back_z
	_port.z_as_relative = false
	add_child(_port)
	var flame: Texture2D = load(DIR + "torch_flame.png")
	for a in spec.torch_flame_anchors:
		var t := Sprite2D.new()
		t.texture = flame
		t.hframes = 6
		t.centered = false
		t.position = Vector2(float(a[0]) - 5.0, float(a[1]) - 15.0)
		t.z_index = back_z
		t.z_as_relative = false
		add_child(t)
		_torches.append(t)
	_add(spec.front, front_z)
	_layout_portcullis()


func _add(file: String, z: int) -> void:
	var s := Sprite2D.new()
	s.texture = load(DIR + file)
	s.centered = false
	s.z_index = z
	s.z_as_relative = false
	add_child(s)


func arch_center() -> Vector2:
	var r: Array = spec.arch_opening_rect
	return position + Vector2(float(r[0]) + float(r[2]) * 0.5, float(r[1]) + float(r[3])) * SCALE


func arch_half_width() -> float:
	return float(spec.arch_opening_rect[2]) * 0.5 * SCALE


func open() -> void:
	target = 1.0


func close() -> void:
	target = 0.0


func is_open() -> bool:
	return raise > 0.85


func _process(delta: float) -> void:
	_torch_t += delta
	var fr := int(_torch_t * 10.0) % 6
	for i in _torches.size():
		_torches[i].frame = (fr + i * 3) % 6
	if raise != target:
		var opening := target > raise
		raise = move_toward(raise, target, delta * (1.6 if opening else 3.5))
		_layout_portcullis()
		if not opening and raise <= 0.0 and _was_open:
			_was_open = false
			Ctx.audio.sfx("gate_slam" if Ctx.assets.has_sfx("gate_slam") else "block", -4.0, 1.0, 0.0)
			if Ctx.game and Ctx.game.arena:
				Ctx.game.arena.shake(5.0)
		if opening and not _was_open:
			_was_open = true
			Ctx.audio.sfx("portcullis" if Ctx.assets.has_sfx("portcullis") else "door", -4.0, 1.0, 0.0)


func _layout_portcullis() -> void:
	var off: Array = spec.portcullis_offset
	var h := float(_port_tex.get_height())
	var lift := float(spec.portcullis_raise_px) * raise
	var visible_h := maxf(0.0, h - lift)
	_atlas.region = Rect2(0, lift, _port_tex.get_width(), visible_h)
	_port.position = Vector2(float(off[0]), float(off[1]))
	_port.visible = visible_h > 0.5
