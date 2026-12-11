extends "res://runtime/live_monster.gd"
var behavior := "guard"
var patrol_radius := 24.0
var aggro_x := 150.0
var aggro_y := 64.0
var leash_radius := 96.0
var territory := Vector2.ZERO
var ecology := "local"
var patrol_direction := -1.0

func configure(slot: Dictionary) -> void:
	behavior = slot.get("behavior","guard")
	patrol_radius = slot.get("patrol_radius",24.0)
	aggro_x = slot.get("aggro_x",150.0)
	aggro_y = slot.get("aggro_y",64.0)
	leash_radius = slot.get("leash_radius",96.0)
	territory = Vector2(slot.bounds[0],slot.bounds[1])
	facing = slot.get("facing",-1.0)
	patrol_direction = facing

func local_target(target) -> bool:
	return target != null and not target.dead and absf(target.position.x-position.x)<=aggro_x and absf(target.position.y-home.y)<=aggro_y and absf(target.position.x-home.x)<=leash_radius

func disengage() -> void:
	ecology = "returning"
	windup = 0
	recovery = 0
	sources.clear()
	telegraph = Rect2()
	velocity = Vector2.ZERO

func live_tick() -> void:
	if suspended or not is_inside_tree(): return
	age += 1
	state_time += 1.0/60
	if not alive(): return
	var target = get_tree().get_first_node_in_group("warrior")
	attack_timer = maxi(0,attack_timer-1)
	hit_stun = maxi(0,hit_stun-1)
	if ecology == "aggro" and (target == null or target.dead or absf(target.position.x-home.x)>leash_radius or absf(target.position.x-position.x)>aggro_x or absf(target.position.y-home.y)>aggro_y): disengage()
	if ecology == "returning" and absf(position.x-home.x)<=2:
		position.x = home.x
		ecology = "local"
	if ecology == "local" and local_target(target): ecology = "aggro"
	velocity.x = 0
	if ecology == "aggro":
		if windup > 0:
			windup -= 1
			if windup == 0: release_attack()
		elif recovery > 0: recovery -= 1
		elif hit_stun == 0:
			var dx: float = target.position.x-position.x
			if dx != 0: facing = signf(dx)
			velocity.x = facing*120 if absf(dx)>38 else 0
			if absf(dx)<62 and absf(target.position.y-position.y)<70 and attack_timer == 0:
				windup = 32
				attack_timer = 90
				attack_count += 1
				state_time = 0
				telegraph = Rect2(position+Vector2(0 if facing>0 else -65,-64),Vector2(65,64))
	else:
		if ecology == "returning":
			velocity.x = signf(home.x-position.x)*72
		elif behavior == "patrol":
			var left := maxf(territory.x,home.x-patrol_radius)
			var right := minf(territory.y,home.x+patrol_radius)
			if position.x<=left: patrol_direction = 1
			if position.x>=right: patrol_direction = -1
			velocity.x = patrol_direction*24
		if velocity.x != 0: facing = signf(velocity.x)
	state = "attack" if windup else ("hurt" if hit_stun else ("run" if velocity.x else "idle"))
	if windup or recovery or hit_stun: velocity.x = 0
	velocity.y = minf(960,velocity.y+60)
	move_and_slide()
	position.x = clampf(position.x,maxf(territory.x,home.x-leash_radius),minf(territory.y,home.x+leash_radius))
	if ecology == "aggro":
		for source in sources:
			source.ticks -= 1
			if not source.hit and source.rect.intersects(Rect2(target.position-Vector2(16,64),Vector2(32,64))):
				target.take_damage(source.damage,facing)
				source.hit = true
		sources = sources.filter(func(s): return s.ticks>0)

func record() -> Dictionary:
	var data := super.record()
	data.ecology = ecology
	data.patrol_direction = patrol_direction
	data.tick_accumulator = tick_accumulator
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	ecology = data.get("ecology","local")
	patrol_direction = data.get("patrol_direction",facing)
	tick_accumulator = data.get("tick_accumulator",0.0)
