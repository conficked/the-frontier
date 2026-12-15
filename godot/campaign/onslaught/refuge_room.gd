extends Node2D

const Ctx = preload("res://campaign/onslaught/ctx.gd")

# Last clear course of boards or flagstones, in the native 320 x 180 illustration.
const SILL := {"forge": 154, "watchroom": 156, "infirmary": 147, "lodge": 156,
	"chapel": 153, "cellar": 143, "quarters": 157}
const FLOOR_PATCH := {
	"forge": Rect2i(153, 136, 78, 15), "watchroom": Rect2i(25, 143, 74, 12),
	"lodge": Rect2i(26, 137, 67, 15), "quarters": Rect2i(138, 136, 48, 15),
	"chapel": Rect2i(42, 143, 41, 10), "infirmary": Rect2i(168, 136, 80, 10),
	"cellar": Rect2i(40, 135, 78, 7),
}
const LIGHTS := {
	"forge": [[106, 107, 43], [215, 48, 12]],
	"watchroom": [[107, 49, 15], [237, 60, 16], [130, 121, 9]],
	"infirmary": [[205, 125, 12], [151, 49, 12]],
	"lodge": [[97, 111, 32], [234, 54, 12]],
	"chapel": [[79, 101, 12], [179, 44, 15], [232, 110, 10]],
	"cellar": [[166, 112, 18], [201, 47, 15]],
	"quarters": [[72, 123, 27], [100, 57, 11], [147, 108, 9]],
}
var room := ""
var art: Texture2D
var clock := 0.0


func open(id: String) -> void:
	room = id
	visible = room != ""
	if visible:
		art = load("res://assets/onslaught/rooms/" + id + ".png")
		queue_redraw()


func _process(delta: float) -> void:
	if visible:
		clock += delta
		queue_redraw()


func _draw() -> void:
	if room == "":
		return
	var edge: int = SILL[room]
	# The collision plane is local y=0. Keep furniture behind both feet and the lip in front.
	draw_texture_rect_region(art, Rect2(0, -edge - 10, 320, edge), Rect2(0, 0, 320, edge))
	var patch: Rect2i = FLOOR_PATCH[room]
	var border := 19 if room == "cellar" else 12
	for x in [0, 320 - border]:
		for y in 15:
			draw_texture_rect_region(art, Rect2(x, -10 + y, border, 1), Rect2(x, edge - 1, border, 1))
	var left := border
	while left < 320 - border:
		var width := mini(patch.size.x, 320 - border - left)
		var y := -10
		while y < 5:
			var height := mini(patch.size.y, 5 - y)
			draw_texture_rect_region(art, Rect2(left, y, width, height), Rect2(patch.position, Vector2(width, height)), Color.WHITE.darkened(0.1))
			y += height
		left += width
	draw_rect(Rect2(border, -10, 320 - 2 * border, 1), Color(0.1, 0.05, 0, 0.36))
	for x in 20:
		var shade := Color(0.06, 0.02, 0, 0.5 * (1 - x / 20.0))
		for side in [border + x, 319 - border - x]:
			draw_rect(Rect2(side, -10, 1, 15), shade)
	draw_texture_rect_region(art, Rect2(0, 5, 320, 180 - edge), Rect2(0, edge, 320, 180 - edge))
	for light in LIGHTS[room]:
		var at := Vector2(light[0], light[1] - edge - 10)
		var r: float = light[2]
		var alpha := 0.33 + sin(clock * 8 + at.x) * 0.045 + sin(clock * 13) * 0.025
		draw_texture_rect(Ctx.assets.bullet_tex.glow, Rect2(at - Vector2.ONE * r, Vector2.ONE * r * 2), false, Color(1, 0.55, 0.15, alpha))
		if r > 22:
			for i in 5:
				var age := fmod(clock * 0.74 + i * 0.2, 1.0)
				var spark := at + Vector2(6 * sin(i * 9 + age * 3), -age * 14)
				draw_rect(Rect2(spark.round(), Vector2.ONE), Color(1, 0.73, 0.3, 1 - age))
