extends Node2D

const Ctx = preload("res://campaign/onslaught/ctx.gd")
const Db = preload("res://campaign/onslaught/db.gd")

const OUTLINE := Color8(42, 24, 8)
const FILL := Color8(255, 206, 52)
const LIGHT := Color8(255, 244, 168)
const SHADE := Color8(214, 132, 18)
const PX := 2.0
const IRON := Color8(92, 96, 110)
const IRON_LIGHT := Color8(150, 156, 172)
const HOT := Color8(255, 132, 40)
const HOT_LIGHT := Color8(255, 226, 120)

var world
var _t := 0.0


func setup(w) -> void:
	world = w
	z_index = 20
	z_as_relative = false


func needs(anchor: String) -> bool:
	if world == null or world.hunter == null:
		return false
	var prog: int = Ctx.save.story_count()
	var heard: int = int(Ctx.save.data.heard.get(anchor, -1))
	match anchor:
		"watch":
			return heard < 0 or (heard < prog and prog <= 3)
		"scout":
			return heard < prog or heard < 0
		"healer":
			var h = world.hunter
			return heard < 0 or h.hearts < h.max_hearts or h.potions < h.max_potions
		"refuge.blacksmith":
			return heard < 0 or _can_forge()
		"woodcutter":
			return heard < 0
	return false


# The same recipes and tier limits as Brannoc's Forge, so the anvil never promises what the forge refuses.
func _can_forge() -> bool:
	return not world.forge_ready().is_empty()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	if world == null or world.mode != "camp":
		return
	var town = world.refuge
	if needs("refuge.blacksmith"):
		if town.room == "":
			_anvil(Vector2(town.DOORS.forge, 325), _can_forge())
		elif town.room == "forge":
			_anvil(town.folk.blacksmith.position + Vector2(0, -88), _can_forge())
	if town.room != "":
		return
	for v in world.camp.villagers:
		if not v.visible or v.drilling:
			continue
		var anchor: String = v.identity.get("anchor", "")
		if anchor == "" or not needs(anchor):
			continue
		var bob := roundf(sin(_t * 4.0 + v.position.x * 0.01) * 2.0) * PX * 0.5
		_mark(v.station_position() + Vector2(0, -116 + bob))


# Brannoc's mark: a cold anvil on the first visit, lit and throwing sparks while an upgrade is affordable.
func _anvil(at: Vector2, lit: bool) -> void:
	var o := (at / PX).round() * PX
	if lit:
		draw_circle(o + Vector2(0, 2) * PX, 18.0, Color(1.0, 0.55, 0.15, 0.16 + 0.08 * sin(_t * 6.0)))
	var face := Rect2(o + Vector2(-7, -3) * PX, Vector2(12, 3) * PX)
	var horn := Rect2(o + Vector2(-10, -3) * PX, Vector2(3, 2) * PX)
	var waist := Rect2(o + Vector2(-3, 0) * PX, Vector2(5, 3) * PX)
	var foot := Rect2(o + Vector2(-6, 3) * PX, Vector2(11, 2) * PX)
	for r in [face, horn, waist, foot]:
		draw_rect(r.grow(PX), OUTLINE)
	var top: Color = HOT if lit else IRON
	var shine: Color = HOT_LIGHT if lit else IRON_LIGHT
	draw_rect(face, top)
	draw_rect(horn, top)
	draw_rect(waist, IRON)
	draw_rect(foot, IRON)
	draw_rect(Rect2(face.position, Vector2(face.size.x, PX)), shine)
	draw_rect(Rect2(horn.position, Vector2(horn.size.x, PX)), shine)
	draw_rect(Rect2(foot.position + Vector2(0, foot.size.y - PX), Vector2(foot.size.x, PX)), OUTLINE.lerp(IRON, 0.4))
	if not lit:
		return
	for k in 3:
		var life := fmod(_t * 1.6 + k * 0.37, 1.0)
		var spark := o + Vector2((k - 1) * 4.0 + sin(k * 2.1 + _t) * 2.0, -4.0) * PX + Vector2(0, -life * 14.0) * PX
		draw_rect(Rect2((spark / PX).round() * PX, Vector2(PX, PX)), Color(HOT_LIGHT, 1.0 - life))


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
