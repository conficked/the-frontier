extends Node2D
const Descriptor = preload("res://model/open_world_descriptor.gd")
const Chunk = preload("res://runtime/world_chunk.gd")
const RENDER_RADIUS := Vector2(2700, 1100)
const COLLISION_RADIUS := Vector2(2350, 1000)
const PREFETCH_RADIUS := Vector2(4400, 1800)
const SIMULATION_RADIUS := Vector2(1100, 650)
var mutation_overlay: Dictionary = {}
var descriptor: Dictionary
var loaded := {}
var render_ids: Array[String] = []
var collision_ids: Array[String] = []
var prefetch_ids: Array[String] = []
var simulation_ids: Array[String] = []
var support_ids: Array[String] = []
var total_builds := 0
var unload_count := 0
var peak_loaded := 0
var measure_cold_windows := false
var cold_windows := []
var construction_events := []

func setup(data: Dictionary) -> void:
	descriptor = data

func intersects(chunk: Dictionary, point: Vector2, radius: Vector2) -> bool:
	var origin: Array = chunk.origin
	var dimensions: Array = chunk.dimensions
	return Rect2(origin[0], origin[1], dimensions[0], dimensions[1]).intersects(Rect2(point-radius, radius*2), true)

func update_windows(point: Vector2, velocity := Vector2.ZERO, supports: Array[String] = []) -> void:
	var window_start:=Time.get_ticks_usec()
	var event_start:=construction_events.size()
	render_ids.clear()
	collision_ids.clear()
	prefetch_ids.clear()
	simulation_ids.clear()
	support_ids = supports.duplicate()
	var predicted := point + velocity * 0.7
	for data in descriptor.chunks:
		var id: String = data.id
		var render := intersects(data, point, RENDER_RADIUS)
		var collide := intersects(data, point, COLLISION_RADIUS) or intersects(data, predicted, COLLISION_RADIUS) or id in supports
		var prefetch := intersects(data, point, PREFETCH_RADIUS) or id in supports
		var simulate := intersects(data, point, SIMULATION_RADIUS)
		if render: render_ids.append(id)
		if collide: collision_ids.append(id)
		if prefetch: prefetch_ids.append(id)
		if simulate: simulation_ids.append(id)
		if not prefetch and not collide: continue
		if not loaded.has(id):
			var instance := Chunk.new()
			instance.setup(data)
			instance.biome_fields = descriptor.biome_fields
			instance.seed = descriptor.seed
			for record in descriptor.structures:
				var f: Array=record.footprint
				var visual_bounds:=Rect2(f[0],f[1],f[2],f[3]+record.foundation[3])
				if visual_bounds.intersects(Rect2(data.origin[0],data.origin[1],data.dimensions[0],data.dimensions[1])): instance.visual_structures.append(record)
				if Descriptor.chunk_at(descriptor,Vector2(record.footprint[0],record.footprint[1]))==id: instance.structures.append(record)
			for record in descriptor.links:
				if Descriptor.chunk_at(descriptor,Vector2(record.gate[0],record.gate[1]))==id: instance.links.append(record)
			loaded[id] = instance
			add_child(instance)
		var instance: Node2D = loaded[id]
		var before: int = instance.static_builds
		instance.apply_terrain(mutation_overlay)
		instance.set_windows(render, collide, simulate)
		instance.update_modules(render,collide,mutation_overlay)
		total_builds += instance.static_builds - before
		if measure_cold_windows and instance.static_builds>before: construction_events.append({"id":id,"usec":instance.view.composition.build_usec})
	for id in loaded.keys():
		if id in prefetch_ids or id in collision_ids: continue
		var instance: Node2D = loaded[id]
		remove_child(instance)
		instance.queue_free()
		loaded.erase(id)
		unload_count += 1
	peak_loaded = maxi(peak_loaded, loaded.size())
	if construction_events.size()>event_start: cold_windows.append({"point":[point.x,point.y],"usec":Time.get_ticks_usec()-window_start,"construction_count":construction_events.size()-event_start})

func current_supports(player: CharacterBody2D) -> Array[String]:
	var ids: Array[String] = []
	for index in player.get_slide_collision_count():
		var contact := player.get_slide_collision(index)
		if contact.get_normal().y > -0.35: continue
		var collider := contact.get_collider() as Node
		if collider != null and collider.get_parent() != null:
			var chunk := collider.get_parent()
			while chunk != null and chunk.get_script() != Chunk: chunk = chunk.get_parent()
			if chunk != null and chunk.get_script() == Chunk and not chunk.descriptor.id in ids: ids.append(chunk.descriptor.id)
	return ids

func metrics() -> Dictionary:
	var structures := 0
	var gates := 0
	for chunk in loaded.values():
		if chunk.presentation != null: structures += chunk.structures.size()
		if chunk.gate != null: gates += 1
	return {"structures":structures,"gates":gates,"loaded": loaded.size(), "render": render_ids.size(), "collision": collision_ids.size(), "prefetch": prefetch_ids.size(), "simulation": simulation_ids.size(), "static_builds": total_builds, "unloads": unload_count, "peak_loaded": peak_loaded, "support": support_ids.duplicate()}

func shortcut_gate() -> StaticBody2D:
	for chunk in loaded.values():
		if chunk.gate != null: return chunk.gate
	return null
