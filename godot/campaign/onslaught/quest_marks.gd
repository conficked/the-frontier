extends Node2D

const Ctx = preload("res://campaign/onslaught/ctx.gd")
const Db = preload("res://campaign/onslaught/db.gd")

const OUTLINE := Color8(42, 24, 8)
const FILL := Color8(255, 206, 52)
const LIGHT := Color8(255, 244, 168)
const SHADE := Color8(214, 132, 18)
const PX := 2.0

var world
var _t := 0.0


func setup(w) -> void:
	world = w
	z_index = 20
	z_as_relative = false


func needs(anchor: String) -> bool:
	if world == null or world.hunter == null:
		return false
	var prog: int = Ctx.save.data.cleared.size()
	var heard: int = int(Ctx.save.data.heard.get(anchor, -1))
	match anchor:
		"watch":
			return heard < 0 or (heard < prog and prog <= 3)
		"scout":
			return heard < prog or heard < 0
		"healer":
			var h = world.hunter
			return heard < 0 or h.hearts < h.max_hearts or h.potions < h.max_potions
		"quartermaster":
			return heard < 0 or _can_forge()
		"woodcutter":
			return heard < 0
	return false


func _can_forge() -> bool:
	for key in Db.FORGE:
		var lv: int = Ctx.save.upgrade(key)
		if lv < int(Db.FORGE[key].max) and Ctx.save.can_afford(Db.forge_cost(key, lv + 1)):
			return true
	for key in Db.CHARMS:
		var lv2: int = Ctx.save.upgrade(key)
		if lv2 < int(Db.CHARMS[key].max) and Ctx.save.can_afford(Db.charm_cost(key, lv2 + 1)):
			return true
	return false


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	if world == null or world.mode != "camp":
		return
	for v in world.camp.villagers:
		if not v.visible:
			continue
		var anchor: String = v.identity.get("anchor", "")
		if anchor == "" or not needs(anchor):
			continue
		var bob := roundf(sin(_t * 4.0 + v.position.x * 0.01) * 2.0) * PX * 0.5
		_mark(v.position + Vector2(0, -116 + bob))


func _mark(at: Vector2) -> void:
	var o := (at / PX).round() * PX
	draw_circle(o + Vector2(3, 8) * PX * 0.5, 13.0, Color(1.0, 0.8, 0.2, 0.10 + 0.05 * sin(_t * 5.0)))
	var stem := Rect2(o + Vector2(-1, -2) * PX, Vector2(3, 8) * PX)
	var dot := Rect2(o + Vector2(-1, 7) * PX, Vector2(3, 2) * PX)
	for r in [stem, dot]:
		draw_rect(r.grow(PX), OUTLINE)
	draw_rect(stem, FILL)
	draw_rect(dot, FILL)
	draw_rect(Rect2(stem.position, Vector2(PX, stem.size.y - PX)), LIGHT)
	draw_rect(Rect2(stem.position + Vector2(stem.size.x - PX, PX), Vector2(PX, stem.size.y - PX)), SHADE)
	draw_rect(Rect2(dot.position, Vector2(PX, PX)), LIGHT)
	draw_rect(Rect2(dot.position + Vector2(dot.size.x - PX, PX), Vector2(PX, PX)), SHADE)
	draw_rect(Rect2(stem.position + Vector2(0, stem.size.y - PX * 2), Vector2(stem.size.x, PX)), SHADE)
