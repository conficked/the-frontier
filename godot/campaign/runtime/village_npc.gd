extends Node2D
const Roster = preload("res://content/campaign/zerie_roster.gd")
const Chrome = preload("res://campaign/runtime/expedition_chrome.gd")
const CAMP_SHEETS := "res://assets/vendor-runtime/frontier-bundle/zerie/"
const EXPEDITION_SHEETS := "res://assets/vendor-runtime/zerie/"
var identity: Dictionary
var sprite: AnimatedSprite2D
var nameplate: Label
var home_facing: bool
var presentation := Node2D.new()
var frame_offsets := {}
var scout_stop := 0.0
var scout_wait := 1.3
var drilling := false
var scout_enabled := false
var player_near := false
var work_wait := 2.4
var reunited := false

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	var actor: String = identity.actor
	add_child(presentation)
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = SpriteFrames.new()
	var idle_root := EXPEDITION_SHEETS if identity.has("portrait") else CAMP_SHEETS
	load_clip("default", idle_root + actor + "/" + actor + "_Idle.png", 6, true)
	if identity.anchor == "scout":
		load_clip("walk", EXPEDITION_SHEETS + "Archer/Archer_Walk.png", 9, true)
	elif identity.anchor == "watch":
		load_clip("walk", EXPEDITION_SHEETS + "Soldier/Soldier_Walk.png", 8, true)
	elif identity.anchor == "woodcutter":
		load_clip("split", EXPEDITION_SHEETS + "Armored Axeman/Armored Axeman_Attack02.png", 8, false)
		frame_offsets.split = frame_offsets.default
	elif identity.anchor == "healer":
		load_clip("tend", EXPEDITION_SHEETS + "Priest/Priest_Heal.png", 8, false)
	sprite.scale = Vector2.ONE * Roster.SCALE
	presentation.add_child(sprite)
	play_clip("default")
	sprite.animation_finished.connect(func(): play_clip("default"))
	var work_cycle: float = {"quartermaster": 0.85, "healer": 0.65, "scout": 1.1}.get(identity.anchor, 1.0)
	sprite.speed_scale = work_cycle
	home_facing = identity.anchor not in ["healer", "woodcutter"]
	sprite.flip_h = home_facing
	nameplate = Chrome.label(identity.name, 16)
	nameplate.position = Vector2(-130,-74)
	nameplate.size.x = 260
	nameplate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nameplate.add_theme_color_override("font_shadow_color",Color.BLACK)
	nameplate.add_theme_constant_override("shadow_offset_y",2)
	presentation.add_child(nameplate)

func load_clip(clip: StringName, path: String, fps: float, loops: bool) -> void:
	var sheet := load(path) as Texture2D
	var frames := sprite.sprite_frames
	if not frames.has_animation(clip):
		frames.add_animation(clip)
	frames.set_animation_speed(clip, fps)
	frames.set_animation_loop(clip, loops)
	var bounds := Rect2i()
	for x in range(0, sheet.get_width(), 100):
		var frame := AtlasTexture.new()
		frame.atlas = sheet
		frame.region = Rect2(x, 0, 100, 100)
		frames.add_frame(clip, frame)
		var opaque := frame.get_image().get_used_rect()
		bounds = opaque if bounds.size == Vector2i.ZERO else bounds.merge(opaque)
	frame_offsets[clip] = Vector2(50 - bounds.get_center().x, 50 - bounds.end.y) * Roster.SCALE

func play_clip(clip: StringName) -> void:
	sprite.position = frame_offsets[clip]
	sprite.play(clip)

func station_position() -> Vector2:
	return presentation.global_position

func tend_wounds() -> void:
	play_clip("tend")

func notice(player_position: Vector2, available: bool) -> void:
	var offset := player_position - station_position()
	player_near = offset.length_squared() < 150.0 * 150.0
	scout_enabled = identity.anchor in ["scout", "watch"]
	if drilling:
		scout_enabled = false
	elif sprite.animation == "split":
		sprite.flip_h = false
	elif player_near and absf(offset.x) > 4.0:
		sprite.flip_h = offset.x < 0.0
	elif not scout_enabled:
		sprite.flip_h = home_facing
	nameplate.text = identity.name + ("\n[E] Talk" if available else "")
	nameplate.position.y = -96 if available else -74
	nameplate.modulate = Color("#f0d3a0") if available else Color.WHITE

func _process(delta: float) -> void:
	if drilling:
		return
	if identity.anchor == "woodcutter" and not player_near and sprite.animation != "split":
		work_wait -= delta
		if work_wait <= 0.0:
			sprite.flip_h = false
			play_clip("split")
			work_wait = 1.3 if reunited else 3.0
	if not scout_enabled:
		return
	if player_near:
		if sprite.animation == "walk":
			play_clip("default")
		return
	if scout_wait > 0.0:
		scout_wait -= delta
		if scout_wait <= 0.0:
			var patrol_distance: float = identity.get("patrol", -58.0)
			scout_stop = patrol_distance if is_zero_approx(scout_stop) else 0.0
		return
	sprite.flip_h = scout_stop < presentation.position.x
	if sprite.animation != "walk":
		play_clip("walk")
	presentation.position.x = move_toward(presentation.position.x, scout_stop, 48.0 * delta)
	if is_equal_approx(presentation.position.x, scout_stop):
		play_clip("default")
		scout_wait = 2.0
