extends "res://runtime/faction_enemy.gd"
var max_health := 44
var base_damage := 8
var chase_speed := 120.0
var attack_reach := 62.0
var windup_ticks := 32
var attack_interval := 90
var movement_bounds := Vector2(18, 3822)
signal attack_warned
var reward_key := ""
var boss := false
var windup := 0
var recovery := 0
var hit_stun := 0
var attack_timer := 60
var attack_count := 0
var age := 0
var tick_accumulator := 0.0
var telegraph := Rect2()
var sources: Array = []
var anchor := Rect2i()
var debug_combat_geometry := false

func _ready() -> void:
	set_collision_mask_value(2,true)
	if not boss:
		super._ready()
		var collider := get_child(0) as CollisionShape2D
		collider.shape.size = Vector2(36,56)
		collider.position.y = -28
		health = max_health
	else:
		home = position
		max_health = 240
		base_damage = 18
		health = 240
		var collider := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(64,84)
		collider.shape = shape
		collider.position.y = -42
		add_child(collider)
		sprite = Sprite2D.new()
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.scale = Vector2(4,4)
		add_child(sprite)
		for action in {"idle":"Idle","run":"Run","attack":"Attack","hurt":"Take Hit","death":"Death"}:
			var name_map := {"idle":"Idle","run":"Run","attack":"Attack","hurt":"Take Hit","death":"Death"}
			var texture := load("res://assets/vendor-runtime/live-forest/" + name_map[action] + ".png") as Texture2D
			var sequence: Array = []
			for x in range(0,texture.get_width(),150):
				var frame := AtlasTexture.new()
				frame.atlas = texture
				frame.region = Rect2(x,0,150,150)
				sequence.append(frame)
			frames[action] = sequence
		anchor = frames.idle[0].get_image().get_used_rect()
	animate()

func take_damage(amount: int, _knockback: float) -> bool:
	if suspended or not alive(): return false
	health = maxi(0,health-amount)
	if health == 0:
		collision_layer = 0
		state = "death"
		state_time = 0
		windup = 0
		sources.clear()
		died.emit(self)
	elif not boss:
		hit_stun = 10
		state = "hurt"
		state_time = 0
	animate()
	return true

func reset_enemy() -> void:
	collision_layer = 1
	health = 240 if boss else max_health
	position = home
	windup = 0
	recovery = 0
	attack_timer = 60
	attack_count = 0
	hit_stun = 0
	state = "idle"
	state_time = 0
	sources.clear()
	animate()

func _physics_process(delta: float) -> void:
	if suspended: return
	tick_accumulator += delta * 60
	while tick_accumulator >= 1:
		tick_accumulator -= 1
		live_tick()
	visible = alive() or state_time < 0.4
	animate()
	queue_redraw()

func live_tick() -> void:
	age += 1
	state_time += 1.0/60
	if not alive(): return
	var target = get_tree().get_first_node_in_group("warrior")
	if target == null: return
	attack_timer = maxi(0,attack_timer-1)
	hit_stun = maxi(0,hit_stun-1)
	if windup > 0:
		windup -= 1
		if boss and windup == 24: state = "attack"
		if windup == 0: release_attack()
	elif recovery > 0: recovery -= 1
	elif hit_stun == 0 and not target.dead:
		var dx: float = target.position.x-position.x
		facing = 1 if dx > 0 else -1
		if is_on_floor() and target.position.y < position.y-48: velocity.y = -900
		velocity.x = facing*chase_speed if absf(dx) > 38 else 0
		state = "run" if velocity.x else "idle"
		if absf(dx) < (120 if boss else attack_reach) and absf((target.position.y-32)-(position.y-(42 if boss else 28))) < 70 and attack_timer == 0:
			windup = 60 if boss else windup_ticks
			attack_timer = 150 if boss else attack_interval
			attack_count += 1
			attack_warned.emit()
			state = "idle" if boss else "attack"
			state_time = 0
			telegraph = Rect2(position+Vector2(-172,-148),Vector2(344,148)) if boss else Rect2(position+Vector2(0 if facing > 0 else -65,-64),Vector2(65,64))
	else: velocity.x = 0
	if windup or recovery or hit_stun: velocity.x = 0
	velocity.y = minf(960,velocity.y+60)
	move_and_slide()
	position.x = clampf(position.x,32 if boss else movement_bounds.x,3808 if boss else movement_bounds.y)
	for source in sources:
		source.rect.position += source.velocity
		source.ticks -= 1
		if not source.hit and source.rect.intersects(Rect2(target.position-Vector2(16,64),Vector2(32,64))):
			target.take_damage(source.damage,facing)
			source.hit = true
			if source.velocity != Vector2.ZERO: source.ticks = 0
	sources = sources.filter(func(s): return s.ticks > 0)

func release_attack() -> void:
	sources.append({"rect":telegraph,"damage":20 if boss else base_damage,"ticks":12 if boss else 10,"velocity":Vector2.ZERO,"hit":false})
	if boss and attack_count%2 == 0:
		for sign_value in [-1,1]: sources.append({"rect":Rect2(position+Vector2(0,-26),Vector2(26,24)),"damage":14,"ticks":100,"velocity":Vector2(sign_value*5,0),"hit":false})
	telegraph = Rect2()
	recovery = 42 if boss else 20

func animate() -> void:
	if not boss:
		if sprite == null or frames.is_empty(): return
		var normal_sequence: Array = frames.get(state,frames.idle)
		sprite.texture = normal_sequence[mini(normal_sequence.size()-1,int(state_time*10)) if state == "death" else int(state_time*10)%normal_sequence.size()]
		sprite.flip_h = facing < 0
		sprite.position = ActorSheets.sprite_offset(actor,sprite.flip_h)
		return
	if sprite == null or frames.is_empty(): return
	var sequence: Array = frames.get(state,frames.idle)
	sprite.texture = sequence[mini(sequence.size()-1,int(state_time*10)) if state == "death" else int(state_time*10)%sequence.size()]
	sprite.flip_h = facing < 0
	var center: float = anchor.position.x+anchor.size.x/2.0
	if sprite.flip_h: center = 150-center
	sprite.position = Vector2((75-center)*4,(75-anchor.end.y)*4)

func _draw() -> void:
	if windup > 0:
		# Broken amber chevrons float above the weapon side, never forming a surface.
		var origin := Vector2(facing*24,-72)
		var color := Color("ffe6a0") if windup%12<6 else Color("ffad54")
		for step in range(3):
			var tip := origin+Vector2(facing*step*8,step*3)
			draw_line(tip-Vector2(facing*4,4),tip,Color("211727"),5)
			draw_line(tip,tip+Vector2(-facing*4,-4),Color("211727"),5)
			draw_line(tip-Vector2(facing*4,4),tip,color,2)
			draw_line(tip,tip+Vector2(-facing*4,-4),color,2)
	if debug_combat_geometry:
		if windup: draw_rect(Rect2(telegraph.position-position,telegraph.size),Color(0.94,0.27,0.28,0.35),true)
		for source in sources:
			draw_rect(Rect2(source.rect.position-position,source.rect.size),Color(0.68,0.8,0.4,0.4),true)

func record() -> Dictionary:
	var data := {"reward_key":reward_key,"actor":actor,"boss":boss,"health":health,"position":[position.x,position.y],"home":[home.x,home.y],"state":state,"state_time":state_time,"dead_time":dead_time,"attack_cooldown":attack_cooldown,"facing":facing,"velocity":[velocity.x,velocity.y],"windup":windup,"recovery":recovery,"hit_stun":hit_stun,"attack_timer":attack_timer,"attack_count":attack_count,"age":age,"telegraph":[telegraph.position.x,telegraph.position.y,telegraph.size.x,telegraph.size.y],"sources":[]}
	for s in sources: data.sources.append({"rect":[s.rect.position.x,s.rect.position.y,s.rect.size.x,s.rect.size.y],"velocity":[s.velocity.x,s.velocity.y],"damage":s.damage,"ticks":s.ticks,"hit":s.hit})
	return data

func restore(data: Dictionary) -> void:
	reward_key = data.reward_key
	for key in ["health","state","state_time","dead_time","attack_cooldown","facing","windup","recovery","hit_stun","attack_timer","attack_count","age"]: set(key,data[key])
	collision_layer = 1 if alive() else 0
	position = Vector2(data.position[0],data.position[1])
	home = Vector2(data.home[0],data.home[1])
	velocity = Vector2(data.velocity[0],data.velocity[1])
	telegraph = Rect2(data.telegraph[0],data.telegraph[1],data.telegraph[2],data.telegraph[3])
	sources.clear()
	for s in data.sources: sources.append({"rect":Rect2(s.rect[0],s.rect[1],s.rect[2],s.rect[3]),"velocity":Vector2(s.velocity[0],s.velocity[1]),"damage":s.damage,"ticks":s.ticks,"hit":s.hit})
	animate()
