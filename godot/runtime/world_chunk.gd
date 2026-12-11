extends Node2D
const View = preload("res://runtime/world_chunk_view.gd")
const CollisionBuilder = preload("res://runtime/world_collision_builder.gd")
var descriptor: Dictionary
var view: Node2D
var collision: Node2D
var simulation_active := false
var static_builds := 0
var biome_fields: Array = []
var seed := "cruel-world"
var visual_structures: Array = []

func setup(data: Dictionary) -> void:
	descriptor = data
	name = data.id
	position = Vector2(data.origin[0], data.origin[1])

func set_windows(render: bool, collide: bool, simulate: bool) -> void:
	if render and view == null:
		var visual_start:=Time.get_ticks_usec()
		view = View.new()
		view.seed = seed
		add_child(view)
		view.setup(descriptor, biome_fields)
		view.composition.structures(visual_structures)
		view.composition.build_usec=Time.get_ticks_usec()-visual_start
		static_builds += 1
	if view != null:
		view.visible = render
		if render: view.composition.synchronize_water()
		view.composition.set_physics_process(render and not view.composition.ambient.is_empty())
	if collide and collision == null:
		collision = CollisionBuilder.build(descriptor)
		add_child(collision)
	if not collide and collision != null:
		remove_child(collision)
		collision.queue_free()
		collision = null
	simulation_active = simulate
	# Actor ownership is reserved for ecology integration. Distant presentation
	# never enables child processing, audio, projectiles, or damage collision.

var structures: Array = []
var links: Array = []
var presentation: Node2D
var gate: StaticBody2D
var cue: Label

func update_modules(render: bool, collide: bool, overlay: Dictionary) -> void:
	if render and presentation == null:
		presentation=Node2D.new()
		add_child(presentation)
		presentation.position=-position
	if presentation != null: presentation.visible=render
	for link in links:
		var opened: bool=overlay.get("records",{}).has(link.id)
		if gate != null and (not collide or opened):
			remove_child(gate)
			gate.queue_free()
			gate=null
		if collide and not opened and gate == null:
			var r: Array=link.gate
			gate=StaticBody2D.new()
			gate.set_meta("descriptor_id",link.id)
			gate.position=Vector2(r[0]+r[2]/2.0,r[1]+r[3]/2.0)-position
			var shape:=CollisionShape2D.new()
			var box:=RectangleShape2D.new()
			box.size=Vector2(r[2],r[3])
			shape.shape=box
			gate.add_child(shape)
			var visual:=Sprite2D.new()
			visual.texture=preload("res://assets/ported/open-world/foreground/regions/cell.png")
			visual.region_enabled=true
			visual.region_filter_clip_enabled=true
			visual.region_rect=Rect2(0,0,64,96)
			visual.centered=false
			visual.position=Vector2(-16,-80)
			visual.scale=Vector2(0.5,160.0/96)
			visual.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
			visual.set_meta("asset","res://assets/ported/open-world/foreground/regions/cell.png")
			gate.add_child(visual)
			add_child(gate)
		if render and cue == null:
			cue=Label.new()
			cue.position=Vector2(7890,1640)-position
			add_child(cue)
		if cue != null:
			cue.visible=render
			cue.text="WEST ALCOVE · GATE LATCHED OPEN" if opened else "WEST ALCOVE WINCH · E"

var applied_earth := false
func apply_terrain(overlay: Dictionary) -> void:
	var owns := false
	for solid in descriptor.terrain:
		if solid.id=="surface:003": owns=true
	if not owns: return
	var broken: bool = overlay.get("records",{}).has("surface:003")
	if broken==applied_earth: return
	applied_earth=broken
	if view!=null:
		remove_child(view)
		view.queue_free()
		view=null
	if collision!=null:
		remove_child(collision)
		collision.queue_free()
		collision=null
	var filtered: Dictionary=descriptor.duplicate(true)
	if broken:
		for key in ["terrain","collision"]:
			filtered[key]=filtered[key].filter(func(solid): return solid.id!="surface:003")
	descriptor=filtered
