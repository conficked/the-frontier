extends Node2D

signal anim_finished(anim: String)

const Ctx = preload("res://campaign/onslaught/ctx.gd")

const FLASH_SHADER := """
shader_type canvas_item;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0);
uniform vec4 tint : source_color = vec4(1.0);
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform vec4 outline : source_color = vec4(0.0);
varying vec4 v_color;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() { v_color = COLOR; }
void fragment() {
	vec4 c = texture(TEXTURE, UV) * tint;
	if (outline.a > 0.0 && c.a < 0.5) {
		vec2 px = TEXTURE_PIXEL_SIZE;
		float n = texture(TEXTURE, UV + vec2(px.x, 0.0)).a + texture(TEXTURE, UV - vec2(px.x, 0.0)).a
			+ texture(TEXTURE, UV + vec2(0.0, px.y)).a + texture(TEXTURE, UV - vec2(0.0, px.y)).a;
		if (n > 0.9) { c = outline; }
	}
	c.rgb = mix(c.rgb, flash_color.rgb, flash);
	if (dissolve > 0.0) {
		float n = hash(floor(UV * 64.0));
		if (n < dissolve) { c.a = 0.0; }
		else if (n < dissolve + 0.08) { c.rgb = flash_color.rgb; }
	}
	COLOR = c * v_color;
}
"""

static var _shader: Shader

var data: Dictionary
var actor_id := ""
var anim := ""
var px_scale := 1.0
var facing_left := false
var speed := 1.0
var body_radius := 16.0
var body_height := 40.0
var _pivot: Node2D
var _sprite: Sprite2D
var _mat: ShaderMaterial
var _t := 0.0
var _done := false
var _flash := 0.0
var _flash_decay := 6.0
var shadow := true
var _shadow_y := 0.0
var _shadow_w := 10.0


func setup(id: String, scale_override := 0.0) -> void:
	actor_id = id
	data = Ctx.assets.actor(id)
	px_scale = scale_override if scale_override > 0.0 else float(data.scale)
	if _shader == null:
		_shader = Shader.new()
		_shader.code = FLASH_SHADER
	_pivot = Node2D.new()
	add_child(_pivot)
	_sprite = Sprite2D.new()
	if id in ["m_gorrak", "m_ness", "m_morrow", "m_ysolde"]:
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.centered = false
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	_sprite.material = _mat
	_pivot.add_child(_sprite)
	var body: Dictionary = data.body
	_sprite.position = Vector2(-float(body.cx), -float(body.cy))
	body_radius = maxf(float(body.w), float(body.h)) * 0.5 * px_scale
	body_height = float(body.h) * px_scale
	_shadow_y = (float(body.foot) - float(body.cy)) * px_scale
	_shadow_w = float(body.w) * px_scale * 0.42
	queue_redraw()
	_apply_scale()
	play("idle")


func _apply_scale() -> void:
	_pivot.scale = Vector2(-px_scale if facing_left else px_scale, px_scale)


func _draw() -> void:
	if not shadow:
		return
	draw_set_transform(Vector2(0, _shadow_y), 0.0, Vector2(1.0, 0.32))
	draw_circle(Vector2.ZERO, _shadow_w, Color(0, 0, 0, 0.38))
	draw_circle(Vector2.ZERO, _shadow_w * 0.7, Color(0, 0, 0, 0.25))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func set_facing(left: bool) -> void:
	if left != facing_left:
		facing_left = left
		_apply_scale()


func has_anim(a: String) -> bool:
	return data.anims.has(a)


func anim_length(a: String) -> float:
	if not data.anims.has(a):
		return 0.0
	var d: Dictionary = data.anims[a]
	return float(d.frames) / float(d.fps)


func play(a: String, restart := false, spd := 1.0) -> void:
	if not data.anims.has(a):
		a = "idle"
	speed = spd
	if a == anim and not restart:
		return
	anim = a
	_t = 0.0
	_done = false
	var d: Dictionary = data.anims[a]
	_sprite.texture = Ctx.assets.tex(d.path)
	_sprite.hframes = int(d.frames)
	_sprite.frame = 0


func kneel_at_oath() -> void:
	play("death", true, 0.0)
	_t = 2.0 / float(data.anims.death.fps)
	_sprite.frame = 2
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	modulate = Color(0.46, 0.8, 1.55)


func flash(amount := 1.0, color := Color.WHITE, decay := 6.0) -> void:
	_flash = amount
	_flash_decay = decay
	_mat.set_shader_parameter("flash_color", color)


func set_tint(c: Color) -> void:
	_mat.set_shader_parameter("tint", c)


func set_outline(c: Color) -> void:
	_mat.set_shader_parameter("outline", c)


func set_dissolve(v: float) -> void:
	_mat.set_shader_parameter("dissolve", v)


func is_done() -> bool:
	return _done


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * _flash_decay)
		_mat.set_shader_parameter("flash", _flash)
	if anim == "" or _done:
		return
	var d: Dictionary = data.anims[anim]
	_t += delta * speed
	var frames := int(d.frames)
	var f := int(_t * float(d.fps))
	if f >= frames:
		if bool(d.loop):
			f = f % frames
		else:
			f = frames - 1
			_done = true
			_sprite.frame = f
			anim_finished.emit(anim)
			return
	_sprite.frame = f
