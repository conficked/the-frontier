extends RefCounted
const Descriptor = preload("res://model/open_world_descriptor.gd")
const Catalog = preload("res://model/world_catalog.gd")
const Stream = preload("res://model/seed_stream.gd")
const PHASES := ["normalize", "macro", "biomes", "surface", "strata", "caves", "reservations", "terrain", "connections", "encounters", "cosmetics", "validation", "repair", "canonical"]
static func generate(seed_text: String, columns: int = 12) -> Dictionary:
	columns=maxi(columns,12)
	var width:=columns*Descriptor.CHUNK_WIDTH
	var seed := Descriptor.normalize_seed(seed_text)
	var variation := int(Stream.integer(seed,"continuous/terrain",0) % 33) - 16
	var profile := []
	for x in range(0,width+1,128):
		var y := 560.0
		if x<4096 or x>19456:
			y += sin(x/1024.0)*variation
		profile.append([x, snappedf(y,0.001)])
	var world := {"seed":seed,"schema_version":Descriptor.SCHEMA_VERSION,"generator_version":Descriptor.GENERATOR_VERSION,"catalog_version":Catalog.VERSION,"save_version":Descriptor.SAVE_VERSION,"world_bounds":[0,0,width,2048],"chunk_metrics":[2048,1024],"phases":PHASES,"biome_fields":Catalog.biomes(),"surface_profile":profile,"depth_bands":[{"id":"surface","bounds":[0,1024]},{"id":"underground","bounds":[1024,2048]}],"chunks":[],"cave_graph":{"nodes":[],"edges":[]},"links":[],"structures":[],"markers":[],"encounters":[],"seam_contracts":[],"required_routes":[],"validation":{"repair_version":"continuous-repair-v1","repairs":[],"policy":"reject-invalid-no-runtime-repair"}}
	world.entry={"kind":"surface","position":[128,Descriptor.surface_height(world,128)],"chunk_id":Descriptor.chunk_id(0,0)}
	world.structures=[{"id":"continuous-v1:keep","catalog_id":"keep","footprint":[21504,360,1536,200],"foundation":[21504,560,1536,96],"access":[21632,560],"state":"embedded"},{"id":"continuous-v1:catacomb","catalog_id":"catacomb","footprint":[14336,1250,1536,250],"foundation":[14336,1500,1536,96],"access":[14464,1500],"state":"embedded"}]
	var primitives := []
	for structure in world.structures:
		var f: Array=structure.footprint
		var base: Array=structure.foundation
		structure["geometry"]=[{"id":structure.id+":roof","rect":[f[0],f[1],f[2],24]},{"id":structure.id+":foundation","rect":base.duplicate()}]
		for piece in structure.geometry:
			var r: Array=piece.rect
			primitives.append({"id":piece.id,"role":"module","route":"structure","polygon":[[r[0],r[1]],[r[0]+r[2],r[1]],[r[0]+r[2],r[1]+r[3]],[r[0],r[1]+r[3]]],"one_way":false,"top_edge":[] if piece.id.ends_with("roof") else [[r[0],r[1]],[r[0]+r[2],r[1]]]})
	for i in range(1,profile.size()):
		var a: Array=profile[i-1]
		var b: Array=profile[i]
		primitives.append({"id":"surface:%03d"%i,"role":"earth","route":"surface","polygon":[a,b,[b[0],b[1]+96],[a[0],a[1]+96]],"one_way":a[0] in range(4096,5120,128) or a[0] in range(11264,12288,128) or a[0] in range(18432,19456,128),"top_edge":[a,b]})
	# Flat structure foundations override the decorative surface variation before materialization.
	for primitive in primitives:
		if primitive.route=="surface" and primitive.polygon[0][0]>=21504 and primitive.polygon[1][0]<=23040:
			primitive.polygon=[[primitive.polygon[0][0],560],[primitive.polygon[1][0],560],[primitive.polygon[1][0],656],[primitive.polygon[0][0],656]]
			primitive.top_edge=[primitive.polygon[0],primitive.polygon[1]]
			profile[int(primitive.polygon[0][0]/128)][1]=560
			profile[int(primitive.polygon[1][0]/128)][1]=560
	add_strip(primitives,"cave-descent",[[4096,560],[7168,1500]],false)
	add_strip(primitives,"cave-return",[[9216,1500],[12288,560]],true)
	add_strip(primitives,"cave-backbone",[[7168,1500],[16384,1500]],true)
	add_strip(primitives,"alternate-exit",[[16384,1500],[19456,560]],false)
	add_strip(primitives,"lower-loop",[[8192,1500],[10240,1800],[12288,1800],[14336,1500]],true)
	add_strip(primitives,"cave-roof",[[7168,656],[9216,656]],false)
	# Overburden joins the exterior underside; its lower contour is the cave ceiling.
	primitives[-1].polygon[2][1]=1280
	primitives[-1].polygon[3][1]=1280
	# Optional alcoves are physically attached to the backbone; no transition nodes exist.
	add_strip(primitives,"shortcut-return",[[7168,1500],[7680,1800]],true)
	add_strip(primitives,"optional-west",[[7424,1800],[10240,1800]],false)
	add_strip(primitives,"optional-east",[[12288,1800],[16128,1800]],false)
	for row in range(2):
		for column in range(columns):
			var chunk := {"id":Descriptor.chunk_id(column,row),"grid":[column,row],"layer":"surface" if row==0 else "underground","origin":[column*2048,row*1024],"dimensions":[2048,1024],"terrain":[],"collision":[],"biome_weights":weights(column*2048+1024),"markers":[],"encounter_slots":[],"seam_edges":{}}
			var clip := PackedVector2Array([Vector2(column*2048,row*1024),Vector2((column+1)*2048,row*1024),Vector2((column+1)*2048,(row+1)*1024),Vector2(column*2048,(row+1)*1024)])
			for primitive in primitives:
				var polygon := PackedVector2Array()
				for point in primitive.polygon: polygon.append(Vector2(point[0],point[1]))
				for intersection in Geometry2D.intersect_polygons(polygon,clip):
					if absf(polygon_area(intersection))<0.1: continue
					var record: Dictionary=primitive.duplicate(true)
					record.source_bounds=[polygon[0].x,polygon[0].y,polygon[0].x,polygon[0].y]
					for vertex in polygon:
						record.source_bounds[0]=minf(record.source_bounds[0],vertex.x)
						record.source_bounds[1]=minf(record.source_bounds[1],vertex.y)
						record.source_bounds[2]=maxf(record.source_bounds[2],vertex.x)
						record.source_bounds[3]=maxf(record.source_bounds[3],vertex.y)
					record.polygon=[]
					var a: Array=primitive.polygon[0]
					var b: Array=primitive.polygon[1]
					var lo:=maxf(a[0],column*2048)
					var hi:=minf(b[0],(column+1)*2048)
					var ya:=lerpf(a[1],b[1],(lo-a[0])/float(b[0]-a[0]))
					var yb:=lerpf(a[1],b[1],(hi-a[0])/float(b[0]-a[0]))
					if absf(yb-ya)>0.001:
						var t0:=clampf((row*1024-ya)/(yb-ya),0.0,1.0)
						var t1:=clampf(((row+1)*1024-ya)/(yb-ya),0.0,1.0)
						var low_t:=minf(t0,t1)
						var high_t:=maxf(t0,t1)
						record.top_edge=[[lerpf(lo,hi,low_t),lerpf(ya,yb,low_t)],[lerpf(lo,hi,high_t),lerpf(ya,yb,high_t)]] if high_t>low_t else []
					else:
						record.top_edge=[[lo,ya],[hi,yb]] if hi>lo and ya>=row*1024 and ya<=(row+1)*1024 else []
					if primitive.top_edge.is_empty():
						record.role=primitive.role
						record.top_edge=[]
					for point in intersection: record.polygon.append([snappedf(point.x,0.001),snappedf(point.y,0.001)])
					chunk.terrain.append(record)
					chunk.collision.append(record.duplicate(true))
			for direction in {"west":[-1,0],"east":[1,0],"up":[0,-1],"down":[0,1]}:
				var delta: Array={"west":[-1,0],"east":[1,0],"up":[0,-1],"down":[0,1]}[direction]
				var c: int=column+delta[0]
				var r: int=row+delta[1]
				chunk.seam_edges[direction]=Descriptor.chunk_id(c,r) if c>=0 and c<columns and r>=0 and r<2 else "world_edge"
			world.chunks.append(chunk)
	for column in range(1,columns):
		world.seam_contracts.append({"x":column*2048,"surface_y":Descriptor.surface_height(world,column*2048),"headroom":192,"collision_ownership":"clipped-shared-edge","background_phase":"global","capability":"walk"})
	var nodes := [{"id":"mouth-west","position":[4096,560]},{"id":"junction-west","position":[7168,1500]},{"id":"return-junction","position":[9216,1500]},{"id":"mouth-east","position":[12288,560]},{"id":"alternate-junction","position":[16384,1500]},{"id":"alternate-exit","position":[19456,560]},{"id":"loop-branch","position":[8192,1500]},{"id":"lower-west","position":[10240,1800]},{"id":"lower-east","position":[12288,1800]},{"id":"junction-east","position":[14336,1500]}]
	nodes.append({"id":"optional-west","position":[7424,1800]})
	nodes.append({"id":"optional-east","position":[16128,1800]})
	nodes.append({"id":"shortcut-foot","position":[7680,1800]})
	world.cave_graph.nodes=nodes
	for pair in [[0,1],[1,6],[6,2],[2,3],[2,9],[9,4],[4,5],[6,7],[7,8],[8,9],[7,10],[8,11],[7,12],[12,1]]:
		world.cave_graph.edges.append({"from":nodes[pair[0]].id,"to":nodes[pair[1]].id,"points":[nodes[pair[0]].position,nodes[pair[1]].position],"kind":"physical","bidirectional":true,"capability":"walk-or-drop-through","headroom":128})
	world.links=[{"id":"continuous-v1:permanent-shortcut","kind":"opened_shortcut","from":"lower-west","to":"junction-west","activation":"interact-E","position":[8000,1800],"state":"closed","gate":[7800,1640,32,160],"payload":{"open":true}}]
	world.required_routes=[{"id":"surface-expedition","points":profile,"capability":"walk","return":true},{"id":"cave-loop","nodes":["junction-west","loop-branch","lower-west","lower-east","junction-east","return-junction","loop-branch","junction-west"],"return":true},{"id":"alternate-return","nodes":["mouth-west","junction-west","loop-branch","return-junction","junction-east","alternate-junction","alternate-exit"],"return":true}]
	world.required_routes.append({"id":"optional-west-route","nodes":["lower-west","optional-west"],"return":true})
	world.required_routes.append({"id":"optional-east-route","nodes":["lower-east","optional-east"],"return":true})
	for route in world.required_routes:
		if route.has("points"):
			route.return_points=route.points.duplicate(true)
			route.return_points.reverse()
		if route.has("nodes"):
			route.return_nodes=route.nodes.duplicate()
			route.return_nodes.reverse()
	for node in nodes:
		world.markers.append({"id":"continuous-v1:landmark:"+node.id,"kind":"cave-landmark","position":node.position})
	world.encounters=preload("res://content/open_world/encounter_catalog.gd").slots(world)
	for slot in world.encounters:
		Descriptor.chunk_by_id(world,slot.owner).encounter_slots.append(slot.id)
	world.canonical_hash=Descriptor.hash(world)
	return world
static func add_strip(primitives: Array, id: String, points: Array, one_way: bool) -> void:
	for index in range(1,points.size()):
		var a: Array=points[index-1]
		var b: Array=points[index]
		primitives.append({"id":id+":%d"%index,"role":"rock","route":"underground","polygon":[a,b,[b[0],b[1]+96],[a[0],a[1]+96]],"one_way":one_way,"top_edge":[a,b]})
static func weights(x: float) -> Dictionary:
	var result := {}
	for biome in Catalog.biomes(): result[biome.id]=maxf(0.0,1.0-absf(x-biome.center)/8192.0)
	return result
static func polygon_area(points: PackedVector2Array) -> float:
	var area:=0.0
	for index in range(points.size()): area+=points[index].cross(points[(index+1)%points.size()])
	return area/2.0
