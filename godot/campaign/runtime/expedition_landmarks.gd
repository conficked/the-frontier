extends Node2D

const Flame = preload("res://campaign/runtime/road_signal.gd")
const LADDER_ART = preload("res://assets/vendor-runtime/frontier-bundle/authored-set3/10-ladder.png")
const NOTES := {
	"Split lantern wick": "Nell tucked a split wick in the lookout. Two pale cuts at the lower arch match its shape.",
	"Lower arch trail": "Two pale cuts mark a descent under the ruins. Nell took the lower arch toward the timber braces.",
	"Return ladder released": "Unlashed the ladder below the first timber walk. It reaches the upper road and is ready for Nell.",
	"Burial watch": "The lower beam stays beneath the stone lip. The high ledge is quicker, but the archer sees it. Climb the western lip to reach his perch.",
	"Answer from the highlands": "A light answered the winter relay across the ridge. Nell flashed twice beside the long timber scaffold. Follow it down.",
}
const WICK := Vector2(1070, 61)
const ARCH := Vector2(906, 285)
const RELEASE := Vector2(110, 374)
const LADDER_TOP := Vector2(110, 210)
const BURIAL_VIEW := Vector2(136, 159)
const SIGNAL_VIEW := Vector2(958, 267)
const SIGNAL_FORK := Vector2(1097, 188)

var world: Node2D
var wick: Polygon2D
var marks: Node2D
var lash: Line2D
var ladder: Node2D
var ladder_contact: Marker2D
var answer: Node2D
var scaffold_signal: Node2D
var prompt: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var roots: Node2D = world.extension.areas[0]
	var crystal: Node2D = world.extension.areas[3]
	wick = make_mark(world.DUSK_ORIGIN + WICK - Vector2(0, 6), PackedVector2Array([Vector2(-5, 3), Vector2(-6, 1), Vector2(1, -4), Vector2(0, -1), Vector2(5, -4), Vector2(5, 0)]), Color("#e9d3a5"))
	marks = Node2D.new()
	marks.position = world.DUSK_ORIGIN + ARCH - Vector2(0, 25)
	add_child(marks)
	for x in [-4, 3]:
		var cut := Line2D.new()
		cut.width = 2
		cut.default_color = Color("#dfcc9e")
		cut.points = PackedVector2Array([Vector2(x, 4), Vector2(x + 4, -5)])
		cut.z_index = 4
		marks.add_child(cut)
	lash = Line2D.new()
	lash.position = roots.to_global(RELEASE) - Vector2(0, 7)
	lash.width = 2
	lash.z_index = 3
	lash.default_color = Color("#d7ad70")
	lash.points = PackedVector2Array([Vector2(-6, -3), Vector2(5, 4), Vector2(6, -3), Vector2(-6, 3)])
	add_child(lash)
	ladder = Node2D.new()
	ladder.position = roots.to_global(LADDER_TOP)
	ladder.z_index = -1
	add_child(ladder)
	for section in [[0, 208, 98], [98, 275, 76]]:
		var rungs := Sprite2D.new()
		rungs.texture = LADDER_ART
		rungs.centered = false
		rungs.region_enabled = true
		rungs.region_rect = Rect2(37, section[1], 22, section[2])
		rungs.position = Vector2(-11, section[0] - 7)
		ladder.add_child(rungs)
	ladder_contact = Marker2D.new()
	ladder_contact.set_meta("length", RELEASE.y - LADDER_TOP.y + 4)
	ladder.add_child(ladder_contact)
	answer = Flame.new()
	answer.position = crystal.to_global(Vector2(1039, 186))
	add_child(answer)
	scaffold_signal = Flame.new()
	scaffold_signal.position = crystal.to_global(Vector2(1137, 220))
	add_child(scaffold_signal)
	prompt = Label.new()
	prompt.add_theme_font_size_override("font_size", 12)
	prompt.add_theme_color_override("font_shadow_color", Color("#211c24"))
	prompt.add_theme_constant_override("shadow_offset_y", 2)
	prompt.z_index = 8
	prompt.hide()
	add_child(prompt)
	recue()

func make_mark(at: Vector2, outline: PackedVector2Array, tint: Color) -> Polygon2D:
	var art := Polygon2D.new()
	art.position = at
	art.polygon = outline
	art.color = tint
	art.z_index = 3
	add_child(art)
	return art

func recue() -> void:
	if ladder == null:
		return
	var released: bool = world.road_notes.has("Return ladder released")
	ladder.visible = released and not world.in_camp
	lash.visible = not released and not world.in_camp
	wick.visible = not world.road_notes.has("Split lantern wick") and not world.in_camp
	if released and not ladder_contact.is_in_group("campaign_ladders"):
		ladder_contact.add_to_group("campaign_ladders")
	elif not released and ladder_contact.is_in_group("campaign_ladders"):
		ladder_contact.remove_from_group("campaign_ladders")

func tell(note: String) -> void:
	if world.road_notes.has(note):
		return
	world.road_notes[note] = NOTES[note]
	world.latest_clue = NOTES[note]
	world.message_time = 6

func interact() -> bool:
	var feet: Vector2 = world.player.position
	if wick.visible and feet.distance_to(world.DUSK_ORIGIN + WICK) < 42:
		tell("Split lantern wick")
		recue()
		return true
	var roots: Node2D = world.extension.areas[0]
	if lash.visible and feet.distance_to(roots.to_global(RELEASE)) < 35:
		tell("Return ladder released")
		recue()
		return true
	return false

func _process(_delta: float) -> void:
	visible = not world.in_camp
	if world.in_camp:
		return
	recue()
	var feet: Vector2 = world.player.position
	var roots: Node2D = world.extension.areas[0]
	var catacombs: Node2D = world.extension.areas[1]
	var crystal: Node2D = world.extension.areas[3]
	var release_site := roots.to_global(RELEASE)
	prompt.hide()
	if wick.visible and feet.distance_to(world.DUSK_ORIGIN + WICK) < 42:
		show_prompt("E  Take split wick", world.DUSK_ORIGIN + WICK)
	elif lash.visible and feet.distance_to(release_site) < 35:
		show_prompt("E  Unlash return ladder", release_site)
	if feet.distance_to(world.DUSK_ORIGIN + ARCH) < 42:
		tell("Lower arch trail")
	if feet.distance_to(catacombs.to_global(BURIAL_VIEW)) < 62:
		tell("Burial watch")
	answer.answering = world.relay.lit and feet.distance_to(crystal.to_global(SIGNAL_VIEW)) < 245
	scaffold_signal.answering = world.relay.lit and feet.distance_to(crystal.to_global(SIGNAL_FORK)) < 100
	if scaffold_signal.answering and feet.distance_to(crystal.to_global(SIGNAL_FORK)) < 48:
		tell("Answer from the highlands")

func show_prompt(label: String, site: Vector2) -> void:
	prompt.text = label
	prompt.position = site - Vector2(prompt.get_minimum_size().x / 2, 49)
	prompt.show()
