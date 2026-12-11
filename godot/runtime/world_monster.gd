extends "res://runtime/seeded_monster.gd"
const Catalog = preload("res://content/open_world/encounter_catalog.gd")
var slot: Dictionary
var pivot := Vector2.ZERO
func _ready() -> void:
	# Production actors use approved Task 5 sheets, preserving every source frame.
	home = position
	max_health = slot.health
	health = max_health
	collision_layer = 4
	collision_mask = 3
	var collider := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(36,56)
	collider.shape = box
	collider.position.y = -28
	add_child(collider)
	sprite = Sprite2D.new()
	sprite.texture_filter = TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(2.5,2.5)
	add_child(sprite)
	for key in Catalog.STATES:
		frames[key] = action_frames(Catalog.STATES[key])
	var image = frames.idle[0].get_image()
	var bounds: Rect2i = image.get_used_rect()
	pivot = Vector2(50-(bounds.position.x+bounds.size.x/2.0),50-bounds.end.y)*2.5
	animate()
func action_frames(action: String) -> Array:
	var sheet := load(Catalog.path(actor,action)) as Texture2D
	var sequence := []
	for x in range(0,sheet.get_width(),100):
		var frame := AtlasTexture.new()
		frame.atlas = sheet
		frame.region = Rect2(x,0,100,100)
		sequence.append(frame)
	return sequence
func animate() -> void:
	if sprite == null or frames.is_empty(): return
	var sequence: Array = frames.get(state,frames.idle)
	if state == "attack":
		# Integer combat clocks preserve six ticks per frame, including after restore.
		var elapsed := 32-windup if windup > 0 else sequence.size()*6-recovery
		sprite.texture = sequence[clampi(elapsed/6,0,sequence.size()-1)]
	else:
		sprite.texture = sequence[mini(sequence.size()-1,int(state_time*10)) if state == "death" else int(state_time*10)%sequence.size()]
	sprite.flip_h = facing<0
	sprite.position = Vector2(-pivot.x if sprite.flip_h else pivot.x,pivot.y)
func release_attack() -> void:
	super.release_attack()
	# Keep the 32-tick impact contract; finish the canonical action at 10 fps.
	recovery = frames.attack.size()*6-32

func live_tick() -> void:
	super.live_tick()
	if alive() and ecology == "aggro" and (windup > 0 or recovery > 0) and hit_stun == 0:
		state = "attack"
	# These placements are on flat banks; prevent a displaced actor leaving its safe platform.
	position.y = clampf(position.y,home.y-48,home.y)
