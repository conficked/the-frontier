extends RefCounted
const Descriptor = preload("res://model/open_world_descriptor.gd")
const Generator = preload("res://model/open_world_generator.gd")
static var schema_template: Dictionary = {}
const Catalog = preload("res://model/world_catalog.gd")
# Validation is a pure pre-construction gate. Errors are stable, sorted categories.
static func validate(world: Dictionary) -> Array:
	if not schema(world): return ["malformed"]
	var errors := []
	for key in ["seed","schema_version","generator_version","catalog_version","save_version","world_bounds","chunk_metrics","chunks","surface_profile","cave_graph","structures","markers","encounters","links","seam_contracts","required_routes","validation","canonical_hash","biome_fields","depth_bands","entry"]:
		if not world.has(key): return ["malformed"]
	for key in ["chunks","surface_profile","world_bounds","chunk_metrics","structures","markers","encounters","links","seam_contracts","required_routes","biome_fields","depth_bands"]:
		if not world[key] is Array: return ["malformed"]
	for key in ["cave_graph","validation","entry"]:
		if not world[key] is Dictionary: return ["malformed"]
	for key in ["seed","schema_version","generator_version","catalog_version","save_version","canonical_hash"]:
		if not world[key] is String: return ["malformed"]
	if not world.cave_graph.get("nodes") is Array or not world.cave_graph.get("edges") is Array: return ["malformed"]
	if world.surface_profile.is_empty() or not world.entry.get("position") is Array: return ["malformed"]
	if world.entry.position.size()!=2 or not numeric(world.entry.position[0]) or not numeric(world.entry.position[1]) or not world.entry.get("chunk_id") is String: return ["malformed"]
	if world.schema_version!=Descriptor.SCHEMA_VERSION or world.generator_version!=Descriptor.GENERATOR_VERSION or world.catalog_version!=Catalog.VERSION or world.save_version!=Descriptor.SAVE_VERSION: errors.append("identity")
	if world.seed!=Descriptor.normalize_seed(world.seed) or world.canonical_hash!=Descriptor.hash(world): errors.append("canonical")
	if world.world_bounds.size()!=4 or not numeric(world.world_bounds[2]) or not numeric(world.world_bounds[3]): return ["malformed"]
	var columns:=int(world.world_bounds[2]/Descriptor.CHUNK_WIDTH)
	if world.world_bounds[0]!=0 or world.world_bounds[1]!=0 or world.world_bounds[2]<24576 or world.world_bounds[2]!=int(world.world_bounds[2]) or int(world.world_bounds[2])%Descriptor.CHUNK_WIDTH!=0 or world.world_bounds[3]!=2048 or world.chunk_metrics!=[2048,1024] or world.chunks.size()!=columns*2: errors.append("bounds")
	var ids := {}
	for chunk in world.chunks:
		if not chunk is Dictionary or not chunk.has_all(["id","grid","origin","dimensions","terrain","collision","seam_edges"]): return ["malformed"]
		if not chunk.id is String: return ["malformed"]
		if not chunk.grid is Array or not chunk.origin is Array or not chunk.dimensions is Array or not chunk.terrain is Array or not chunk.collision is Array or not chunk.seam_edges is Dictionary: return ["malformed"]
		if ids.has(chunk.id): errors.append("duplicate")
		ids[chunk.id]=chunk
		if chunk.grid.size()!=2 or chunk.origin.size()!=2 or chunk.dimensions!=[2048,1024]: return ["malformed"]
		if not numeric(chunk.grid[0]) or not numeric(chunk.grid[1]) or not numeric(chunk.origin[0]) or not numeric(chunk.origin[1]): return ["malformed"]
		if chunk.grid[0]<0 or chunk.grid[0]>=columns or chunk.grid[1]<0 or chunk.grid[1]>=2: errors.append("chunk")
		for direction in {"west":[-1,0],"east":[1,0],"up":[0,-1],"down":[0,1]}:
			var delta: Array={"west":[-1,0],"east":[1,0],"up":[0,-1],"down":[0,1]}[direction]
			var c: int=chunk.grid[0]+delta[0]
			var r: int=chunk.grid[1]+delta[1]
			var expected:=Descriptor.chunk_id(c,r) if c>=0 and c<columns and r>=0 and r<2 else "world_edge"
			if chunk.seam_edges.get(direction,"")!=expected: errors.append("seams")
		if chunk.id!=Descriptor.chunk_id(chunk.grid[0],chunk.grid[1]) or chunk.origin!=[chunk.grid[0]*2048,chunk.grid[1]*1024]: errors.append("chunk")
		if Descriptor.canonical({"terrain":chunk.terrain})!=Descriptor.canonical({"terrain":chunk.collision}): errors.append("materialization")
		for primitive in chunk.collision:
			if not primitive is Dictionary or not primitive.has_all(["id","polygon","one_way","role","route","top_edge"]) or not primitive.polygon is Array or primitive.polygon.size()<3: return ["malformed"]
			for point in primitive.polygon:
				if not point is Array or point.size()!=2 or not numeric(point[0]) or not numeric(point[1]): return ["malformed"]
				if point[0]<chunk.origin[0]-0.01 or point[0]>chunk.origin[0]+2048.01 or point[1]<chunk.origin[1]-0.01 or point[1]>chunk.origin[1]+1024.01: errors.append("chunk-clipping")
			if not primitive.top_edge is Array or not primitive.top_edge.size() in [0,2]: return ["malformed"]
			if primitive.top_edge.size()==2:
				for point in primitive.top_edge:
					if not point is Array or point.size()!=2 or not numeric(point[0]) or not numeric(point[1]): return ["malformed"]
				var a:=Vector2(primitive.top_edge[0][0],primitive.top_edge[0][1])
				var b:=Vector2(primitive.top_edge[1][0],primitive.top_edge[1][1])
				for t in [0.0,0.5,1.0]:
					if not on_boundary(primitive.polygon,a.lerp(b,t)): errors.append("support-metadata")
	if not body_contained(world,world.entry.position[0],world.entry.position[1],128): errors.append("entry-containment")
	if not supported(world,world.entry.position[0],world.entry.position[1]) or not headroom(world,world.entry.position[0],world.entry.position[1],128) or world.entry.chunk_id!=Descriptor.chunk_at(world,Vector2(world.entry.position[0],world.entry.position[1])): errors.append("entry")
	if world.surface_profile.size()!=int(world.world_bounds[2]/128)+1: errors.append("surface")
	var previous: Array=[]
	for point in world.surface_profile:
		if not point is Array or point.size()!=2 or not numeric(point[0]) or not numeric(point[1]): return ["malformed"]
		if not previous.is_empty() and (point[0]-previous[0]!=128 or absf(point[1]-previous[1])>48): errors.append("surface")
		if not supported(world,point[0],point[1]): errors.append("surface-support")
		if not headroom(world,point[0],point[1],128): errors.append("headroom")
		if not previous.is_empty():
			for offset in range(16,128,16):
				var x: float=previous[0]+offset
				var y:=lerpf(previous[1],point[1],offset/128.0)
				if not supported(world,x,y) or not headroom(world,x,y,128): errors.append("surface-clearance")
		previous=point
	if world.seam_contracts.size()!=columns-1: errors.append("seams")
	var seam_counts := {}
	for seam in world.seam_contracts:
		seam_counts[seam.x]=seam_counts.get(seam.x,0)+1
		if int(seam.x)%2048!=0: errors.append("seams")
		if not seam is Dictionary or not seam.has_all(["x","surface_y","headroom","collision_ownership","background_phase"]): return ["malformed"]
		if absf(seam.surface_y-Descriptor.surface_height(world,seam.x))>0.01 or seam.headroom<128 or seam.background_phase!="global": errors.append("seams")
		for dx in [-1.0,0.0,1.0]:
			var y:=Descriptor.surface_height(world,seam.x+dx)
			if not supported(world,seam.x+dx,y) or not headroom(world,seam.x+dx,y,128): errors.append("seams")
	for column in range(1,columns):
		if seam_counts.get(column*2048,0)!=1: errors.append("seams")
	# Every clipped primitive must rejoin the same baseline ID/profile on both axes.
	for chunk in world.chunks:
		for direction in ["east","down"]:
			var target: String=chunk.seam_edges.get(direction,"world_edge")
			if target=="world_edge": continue
			if not ids.has(target): errors.append("seams"); continue
			var axis:=0 if direction=="east" else 1
			var edge: float=chunk.origin[axis]+chunk.dimensions[axis]
			var left:=edge_intervals(chunk,axis,edge)
			var right:=edge_intervals(ids[target],axis,edge)
			if left!=right: errors.append("collision-seam")
	var node_ids := {}
	for node in world.cave_graph.get("nodes",[]):
		if not node is Dictionary or not node.has_all(["id","position"]): return ["malformed"]
		if not node.id is String or not node.position is Array or node.position.size()!=2 or not numeric(node.position[0]) or not numeric(node.position[1]): return ["malformed"]
		node_ids[node.id]=node
		if not supported(world,node.position[0],node.position[1]) or not headroom(world,node.position[0],node.position[1],128): errors.append("cave-anchor")
	var adjacency := {}
	for id in node_ids: adjacency[id]=[]
	for edge in world.cave_graph.get("edges",[]):
		if not edge is Dictionary or not edge.has_all(["from","to","kind","bidirectional","headroom","points"]): return ["malformed"]
		if not node_ids.has(edge.from) or not node_ids.has(edge.to) or edge.kind!="physical" or not edge.bidirectional or edge.headroom<128: errors.append("caves"); continue
		if not edge.points is Array or edge.points.size()<2: return ["malformed"]
		for point in edge.points:
			if not point is Array or point.size()!=2 or not numeric(point[0]) or not numeric(point[1]): return ["malformed"]
		if edge.points[0]!=node_ids[edge.from].position or edge.points[-1]!=node_ids[edge.to].position: errors.append("cave-geometry")
		for index in range(1,edge.points.size()):
			if not edge.points[index-1] is Array or not edge.points[index] is Array: return ["malformed"]
			var a: Array=edge.points[index-1]
			var b: Array=edge.points[index]
			if a.size()!=2 or b.size()!=2 or not numeric(a[0]) or not numeric(a[1]) or not numeric(b[0]) or not numeric(b[1]): return ["malformed"]
			var distance:=Vector2(a[0],a[1]).distance_to(Vector2(b[0],b[1]))
			for sample in range(int(ceil(distance/16.0))+1):
				var t:=minf(sample*16.0/maxf(distance,1),1.0)
				var x:=lerpf(a[0],b[0],t)
				var y:=lerpf(a[1],b[1],t)
				if not supported(world,x,y) or not headroom(world,x,y,128): errors.append("cave-geometry")
		adjacency[edge.from].append(edge.to)
		adjacency[edge.to].append(edge.from)
	for pair in [["lower-west","shortcut-foot"],["shortcut-foot","junction-west"]]:
		if not adjacency.has(pair[0]) or not pair[1] in adjacency[pair[0]]: errors.append("shortcut")
	var reached := []
	var queue := ["mouth-west"]
	while not queue.is_empty():
		var id: String=queue.pop_front()
		if reached.has(id) or not adjacency.has(id): continue
		reached.append(id)
		queue.append_array(adjacency[id])
	if reached.size()!=node_ids.size() or not reached.has("mouth-east") or not reached.has("alternate-exit"): errors.append("cave-connectivity")
	var contracts: Array = schema_template.required_routes
	if world.required_routes.size()!=contracts.size(): errors.append("return-route")
	for index in range(contracts.size()):
		if index>=world.required_routes.size(): continue
		var route: Dictionary=world.required_routes[index]
		var expected: Dictionary=contracts[index]
		if route.id!=expected.id or not route["return"]: errors.append("return-route")
		if expected.has("nodes"):
			if route.get("nodes")!=expected.nodes or route.get("return_nodes")!=expected.return_nodes: errors.append("return-route")
			for path in [route.get("nodes",[]),route.get("return_nodes",[])]:
				for i in range(1,path.size()):
					if not adjacency.has(path[i-1]) or not path[i] in adjacency[path[i-1]]: errors.append("route-edge")
		else:
			var reverse_profile: Array=world.surface_profile.duplicate(true)
			reverse_profile.reverse()
			if route.get("points")!=world.surface_profile or route.get("return_points")!=reverse_profile: errors.append("return-route")
	# The lower loop must be an actual closed simple cycle, including both lower anchors.
	var cycle := ["loop-branch","lower-west","lower-east","junction-east","return-junction","loop-branch"]
	for i in range(1,cycle.size()):
		if not adjacency.has(cycle[i-1]) or not cycle[i] in adjacency[cycle[i-1]]: errors.append("lower-loop")
	if world.structures.size()!=2: errors.append("reservations")
	for structure in world.structures:
		if not structure is Dictionary or not structure.has_all(["id","footprint","foundation","access","state"]): return ["malformed"]
		if not structure.footprint is Array or not structure.foundation is Array or not structure.access is Array or structure.footprint.size()!=4 or structure.foundation.size()!=4 or structure.access.size()!=2: return ["malformed"]
		for value in structure.footprint+structure.foundation+structure.access:
			if not numeric(value): return ["malformed"]
		var footprint: Array=structure.footprint
		for x in range(int(footprint[0]+32),int(footprint[0]+footprint[2]-32),32):
			if not supported(world,x,structure.foundation[1]) or not headroom(world,x,structure.foundation[1],128): errors.append("reservations")
		if not supported(world,structure.access[0],structure.access[1]) or not headroom(world,structure.access[0],structure.access[1],128): errors.append("reservations")
	for collection in [world.markers,world.encounters,world.links,world.structures]:
		for record in collection:
			if not record is Dictionary or not record.has("id") or not String(record.id).begins_with("continuous-v1:"): errors.append("stable-id"); continue
			if ids.has(record.id): errors.append("duplicate")
			ids[record.id]=record
	if world.links.size()!=1 or world.links[0].get("kind","")!="opened_shortcut": errors.append("shortcut")
	var unique := []
	for error in errors:
		if not unique.has(error): unique.append(error)
	unique.sort()
	return unique
static func numeric(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))
static func supported(world: Dictionary,x: float,y: float) -> bool:
	for chunk in world.chunks:
		if x<chunk.origin[0]-0.01 or x>chunk.origin[0]+2048.01: continue
		for primitive in chunk.collision:
			var points: Array=primitive.get("top_edge",[])
			if points.size()!=2: continue
			var a: Array=points[0]
			var b: Array=points[1]
			if absf(a[0]-b[0])<0.01 or x<minf(a[0],b[0])-0.01 or x>maxf(a[0],b[0])+0.01: continue
			var edge_y:=lerpf(a[1],b[1],(x-a[0])/float(b[0]-a[0]))
			if absf(edge_y-y)<0.1: return true
	return false
static func headroom(world: Dictionary,x: float,y: float,height: float) -> bool:
	# Sweep the standing 32px body with margin, following the local support slope.
	var envelope := PackedVector2Array()
	for dx in [-16.0,16.0]:
		var floor_y := y
		for chunk in world.chunks:
			if x+dx<chunk.origin[0] or x+dx>chunk.origin[0]+2048: continue
			for solid in chunk.collision:
				if solid.top_edge.size()!=2: continue
				var a: Array=solid.top_edge[0]
				var b: Array=solid.top_edge[1]
				if b[0]<=a[0] or x+dx<a[0] or x+dx>b[0]: continue
				var candidate:=lerpf(a[1],b[1],(x+dx-a[0])/float(b[0]-a[0]))
				if absf(candidate-y)<16: floor_y=minf(floor_y,candidate)
		envelope.append(Vector2(x+dx,floor_y-2))
		envelope.append(Vector2(x+dx,floor_y-height))
	envelope = PackedVector2Array([envelope[0],envelope[1],envelope[3],envelope[2]])
	for chunk in world.chunks:
		if x+16<chunk.origin[0] or x-16>chunk.origin[0]+2048: continue
		for primitive in chunk.collision:
			if primitive.one_way: continue
			var bounds: Array=primitive.source_bounds
			if x+16<bounds[0] or x-16>bounds[2] or y-height>bounds[3] or y-2<bounds[1]: continue
			var polygon:=PackedVector2Array()
			for point in primitive.polygon: polygon.append(Vector2(point[0],point[1]))
			for overlap in Geometry2D.intersect_polygons(envelope,polygon):
				if absf(Generator.polygon_area(overlap))>0.1: return false
	return true
static func edge_intervals(chunk: Dictionary,axis: int,edge: float) -> Array:
	var intervals := []
	for primitive in chunk.collision:
		if primitive.has("source_bounds") and (primitive.source_bounds[axis]>=edge-0.01 or primitive.source_bounds[axis+2]<=edge+0.01): continue
		var coordinates := []
		for point in primitive.polygon:
			if absf(point[axis]-edge)<0.01: coordinates.append(point[1-axis])
		if coordinates.size()<2: continue
		coordinates.sort()
		if coordinates[-1]-coordinates[0]<0.01: continue
		intervals.append([primitive.id,coordinates[0],coordinates[-1],primitive.one_way])
	intervals.sort_custom(func(a,b): return JSON.stringify(a)<JSON.stringify(b))
	return intervals

static func on_boundary(polygon: Array, point: Vector2) -> bool:
	for index in range(polygon.size()):
		var a: Array=polygon[index]
		var b: Array=polygon[(index+1)%polygon.size()]
		if point.distance_to(Geometry2D.get_closest_point_to_segment(point,Vector2(a[0],a[1]),Vector2(b[0],b[1])))<0.02: return true
	return false

static func vector(value: Variant, size: int) -> bool:
	if not value is Array or value.size()!=size: return false
	for item in value:
		if not numeric(item) or absf(item)>1000000: return false
	return true

static func shape(value: Variant, template: Variant) -> bool:
	if template is Dictionary:
		if not value is Dictionary or value.size()!=template.size() or not value.has_all(template.keys()): return false
		for key in template:
			if not shape(value[key],template[key]): return false
		return true
	if template is Array:
		if not value is Array: return false
		if template.is_empty(): return value.is_empty()
		if template[0] is Dictionary:
			for item in value:
				if not shape(item,template[0]): return false
		elif template[0] is Array:
			for item in value:
				if not vector(item,template[0].size()): return false
		else:
			if value.size()!=template.size(): return false
			for i in range(value.size()):
				if not shape(value[i],template[i]): return false
		return true
	if numeric(template): return numeric(value) and absf(value)<=1000000
	return typeof(value)==typeof(template)

static func schema(world: Dictionary) -> bool:
	if schema_template.is_empty(): schema_template=Generator.generate("cruel-world")
	var template := schema_template.duplicate(true)
	# Routes have different schemas; validate them individually before the generic gate.
	if not world.get("required_routes") is Array: return false
	for route in world.required_routes:
		if not route is Dictionary or not route.get("id") is String: return false
		var found := false
		for contract in template.required_routes:
			if route.id==contract.id:
				found=true
				if not shape(route,contract): return false
		if not found: return false
	var copy := world.duplicate(true)
	copy.erase("required_routes")
	template.erase("required_routes")
	# Top edges may be empty after clipping; the rest of each primitive is mandatory.
	for collection in ["chunks"]:
		if not copy.get(collection) is Array: return false
		for chunk in copy[collection]:
			if not chunk is Dictionary: return false
			if not chunk.get("encounter_slots") is Array: return false
			chunk.encounter_slots=[]
			for key in ["terrain","collision"]:
				if not chunk.get(key) is Array: return false
				for solid in chunk[key]:
					if not solid is Dictionary or not solid.get("top_edge") is Array: return false
					if not solid.top_edge.size() in [0,2]: return false
					for point in solid.top_edge:
						if not vector(point,2): return false
					if solid.top_edge.is_empty(): solid.top_edge=[[0,0],[1,0]]
	for chunk in template.chunks:
		chunk.encounter_slots=[]
		for solid in chunk.terrain+chunk.collision:
			if solid.top_edge.is_empty(): solid.top_edge=[[0,0],[1,0]]
	if not shape(copy,template): return false
	if world.biome_fields!=Catalog.biomes() or world.depth_bands!=template.depth_bands or world.validation!=template.validation or world.phases!=template.phases: return false
	if not vector(world.world_bounds,4) or world.world_bounds[2]>65536 or world.entry.kind!="surface": return false
	for chunk in world.chunks:
		if chunk.layer not in ["surface","underground"] or chunk.layer!=("surface" if chunk.grid[1]==0 else "underground"): return false
		for value in chunk.grid:
			if value!=int(value): return false
		for weight in chunk.biome_weights.values():
			if not numeric(weight) or weight<0 or weight>1: return false
		for solid in chunk.collision+chunk.terrain:
			if solid.role=="module":
				var polygon_area := 0.0
				var module_polygon := PackedVector2Array()
				for point in solid.polygon: module_polygon.append(Vector2(point[0],point[1]))
				polygon_area=absf(Generator.polygon_area(module_polygon))
				var rect := Rect2(Vector2(solid.source_bounds[0],solid.source_bounds[1]),Vector2(solid.source_bounds[2]-solid.source_bounds[0],solid.source_bounds[3]-solid.source_bounds[1])).intersection(Rect2(Vector2(chunk.origin[0],chunk.origin[1]),Vector2(2048,1024)))
				if solid.one_way or solid.route!="structure" or absf(polygon_area-rect.get_area())>0.1: return false
			if solid.polygon.size()<3 or not vector(solid.source_bounds,4): return false
			if solid.top_edge.size()==2 and solid.top_edge[1][0]<=solid.top_edge[0][0]: return false
			if solid.source_bounds[2]<=solid.source_bounds[0] or solid.source_bounds[3]<=solid.source_bounds[1]: return false
			if solid.role not in ["earth","rock","roof","module"] or solid.route not in ["surface","underground","structure"]: return false
			var polygon:=PackedVector2Array()
			for point in solid.polygon:
				if point[0]<solid.source_bounds[0]-0.01 or point[0]>solid.source_bounds[2]+0.01 or point[1]<solid.source_bounds[1]-0.01 or point[1]>solid.source_bounds[3]+0.01: return false
				polygon.append(Vector2(point[0],point[1]))
			if Geometry2D.triangulate_polygon(polygon).is_empty(): return false
	var sources := {}
	for chunk in world.chunks:
		for solid in chunk.collision:
			if not sources.has(solid.id):
				sources[solid.id]={"declared":solid.source_bounds,"actual":[INF,INF,-INF,-INF],"role":solid.role,"route":solid.route,"one_way":solid.one_way}
			if sources[solid.id].declared!=solid.source_bounds or sources[solid.id].role!=solid.role or sources[solid.id].route!=solid.route or sources[solid.id].one_way!=solid.one_way: return false
			var bounds: Array=sources[solid.id].actual
			for point in solid.polygon:
				bounds[0]=minf(bounds[0],point[0])
				bounds[1]=minf(bounds[1],point[1])
				bounds[2]=maxf(bounds[2],point[0])
				bounds[3]=maxf(bounds[3],point[1])
	for source in sources.values():
		for axis in range(4):
			if absf(source.declared[axis]-source.actual[axis])>0.02: return false
	for seam in world.seam_contracts:
		if seam.x<=0 or seam.x>=world.world_bounds[2] or seam.headroom<128 or seam.collision_ownership!="clipped-shared-edge" or seam.capability!="walk": return false
	for record in world.structures:
		if record.catalog_id not in ["keep","catacomb"] or record.state!="embedded" or record.footprint[2]<=0 or record.footprint[3]<128 or record.foundation[2]<=0 or record.foundation[3]<=0: return false
		var f: Array=record.footprint
		var b: Array=record.foundation
		if not contained_rect(world,f) or not contained_rect(world,b) or f[2]<128 or f[3]<160 or b[3]<24: return false
		if b[0]!=f[0] or b[2]!=f[2] or b[1]!=f[1]+f[3]: return false
		if record.access[0]<f[0]+16 or record.access[0]>f[0]+f[2]-16 or record.access[1]!=b[1]: return false
		var expected_geometry := [{"id":record.id+":roof","rect":[f[0],f[1],f[2],24]},{"id":record.id+":foundation","rect":b}]
		if record.geometry!=expected_geometry: return false
		for piece in record.geometry:
			if not sources.has(piece.id): return false
			if sources[piece.id].role!="module" or sources[piece.id].route!="structure" or sources[piece.id].one_way: return false
			var r: Array=piece.rect
			var expected := [r[0],r[1],r[0]+r[2],r[1]+r[3]]
			for axis in range(4):
				if absf(sources[piece.id].actual[axis]-expected[axis])>0.02: return false
	for record in world.markers:
		if record.kind!="cave-landmark" or not inside(world,record.position): return false
	if not preload("res://content/open_world/encounter_catalog.gd").validate(world.encounters,world): return false
	for chunk in world.chunks:
		var owned := []
		for slot in world.encounters:
			if slot.owner==chunk.id: owned.append(slot.id)
		if chunk.encounter_slots!=owned: return false
	for record in world.links:
		if record!=schema_template.links[0]: return false
	var node_ids := []
	for node in world.cave_graph.nodes:
		if node.id in node_ids or not inside(world,node.position): return false
		node_ids.append(node.id)
	for link in world.links:
		if not link.from in node_ids or not link.to in node_ids or link.from==link.to: return false
	for edge in world.cave_graph.edges:
		if edge.headroom<128 or edge.capability!="walk-or-drop-through": return false
	return true

static func inside(world: Dictionary, point: Array) -> bool:
	return point[0]>=0 and point[0]<=world.world_bounds[2] and point[1]>=0 and point[1]<=world.world_bounds[3]

static func contained_rect(world: Dictionary,r: Array) -> bool:
	return r[2]>0 and r[3]>0 and inside(world,[r[0],r[1]]) and inside(world,[r[0]+r[2],r[1]+r[3]])
static func body_contained(world: Dictionary,x: float,y: float,height: float) -> bool:
	return x-16>=0 and x+16<=world.world_bounds[2] and y-height>=0 and y<=world.world_bounds[3]
