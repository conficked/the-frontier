extends Node2D

const Ctx = preload("res://campaign/onslaught/ctx.gd")
const DRILLS := {
	"scout": ["m_archer", 165, 6, "Fenn", "Aim where they'll be. Watch the arrow, then watch the target."],
	"quartermaster": ["m_swordsman", 46, 3, "Kestra", "Keep your feet moving. Hold your attack as you run past them."],
	"woodcutter": ["m_armored_axeman", 50, 5, "Ossa", "Close the gap before the heavy swing. Let the blade do the work."],
}
var town
var lanes := {}
var arrow := Sprite2D.new()


func setup(village) -> void:
	town = village
	arrow.texture = preload("res://assets/onslaught/fx/arrow_soldier.png")
	arrow.scale = Vector2.ONE * 1.4
	arrow.hide()
	add_child(arrow)
	for v in town.world.camp.villagers:
		var id: String = v.identity.anchor
		if not DRILLS.has(id):
			continue
		var d: Array = DRILLS[id]
		v.load_clip("practice", "res://assets/onslaught/actors/%s/attack1.png" % d[0], 12, false)
		v.frame_offsets.practice = v.frame_offsets.default
		var target = town._prop("archery_target" if id == "scout" else "training_dummy", town.YARD[id] + d[1])
		lanes[id] = {"npc":v, "target":target, "wait":0.5 + lanes.size() * 0.85, "flurry":0, "hit":false, "flight":0.0}


func active(on: bool) -> void:
	arrow.hide()
	for lane in lanes.values():
		var v = lane.npc
		v.drilling = on
		v.play_clip("default")
		v.sprite.speed_scale = 1.0
		lane.flurry = 0
		lane.flight = 0.0
		lane.target.rotation = 0.0
		lane.target.visible = on


func train(id: String) -> void:
	var lane: Dictionary = lanes[id]
	lane.flurry = 3
	lane.wait = 0.0
	town.world.hud.clear_talk()
	town.world.hud.say(DRILLS[id][3], DRILLS[id][4], town.GOLD)


func _process(delta: float) -> void:
	if not town.visible or town.room != "" or town.world.mode != "camp":
		return
	for id in lanes:
		var lane: Dictionary = lanes[id]
		var v = lane.npc
		lane.target.rotation = move_toward(lane.target.rotation, 0, delta * 0.95)
		if not v.visible:
			continue
		var near := absf(town.world.hunter.position.x - v.position.x) < 300
		v.sprite.flip_h = false
		lane.wait -= delta
		if lane.wait <= 0 and v.sprite.animation != "practice":
			v.play_clip("practice")
			lane.hit = false
			lane.wait = 0.88 if lane.flurry > 1 else 2.7 + randf()
			lane.flurry = maxi(0, lane.flurry - 1)
		if lane.flight > 0.0:
			lane.flight = maxf(0, lane.flight - delta)
			arrow.position = lane.target.position - Vector2(715 * lane.flight, 25)
			arrow.visible = lane.flight > 0
			if not arrow.visible:
				lane.target.rotation = 0.12
		if v.sprite.animation == "practice" and v.sprite.frame >= DRILLS[id][2] and not lane.hit:
			lane.hit = true
			if id == "scout":
				lane.flight = 0.19
			else:
				lane.target.rotation = 0.19
			if near:
				Ctx.audio.sfx("bow1" if id == "scout" else "iron_clash", -21, 0.85, 0.08)


func hit(area: Rect2, damage: float) -> bool:
	for lane in lanes.values():
		var center: Vector2 = lane.target.position - Vector2(0, 29)
		if area.intersects(Rect2(center - Vector2(16, 25), Vector2(32, 50))):
			lane.target.rotation = 0.24
			town.world.fx.impact(center, town.world.class_color())
			town.world.fx.text_pop(center - Vector2(0, 40), str(roundi(damage)), town.GOLD, 0.8)
			Ctx.audio.sfx("iron_clash", -13.0, 0.83, 0.1)
			return true
	return false
