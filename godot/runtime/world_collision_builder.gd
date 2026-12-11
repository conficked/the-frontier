extends RefCounted

static func build(chunk: Dictionary) -> Node2D:
	var container := Node2D.new()
	container.name = "TerrainCollision"
	for solid in chunk.get("collision", []):
		var body := StaticBody2D.new()
		body.collision_layer = 2 if solid.get("one_way", false) else 1
		container.add_child(body)
		if solid.has("polygon"):
			var shape := CollisionPolygon2D.new()
			var points := PackedVector2Array()
			for point in solid.polygon: points.append(Vector2(point[0] - chunk.origin[0], point[1] - chunk.origin[1]))
			shape.polygon = points
			shape.one_way_collision = solid.get("one_way", false)
			body.add_child(shape)
	return container
