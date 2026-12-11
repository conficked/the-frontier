extends Node2D
const Catalog = preload("res://content/open_world/presentation_catalog.gd")
static var textures := {}
static var crops := {}
var descriptor: Dictionary
var fields: Array
var seed: String
var layers := {}
var ambient: Array[Sprite2D] = []
var water_frame := -1
var animation_updates := 0
var static_builds := 0
var build_usec := 0
var surface_extents := []
var structure_supports := []
var structural_rects := []
var recipes := []
var native_vocabulary := {}

static func texture(id: String) -> Texture2D:
	if not textures.has(id): textures[id]=load(Catalog.ROOT+Catalog.ASSETS[id])
	return textures[id]
static func crop(id: String, rect: Rect2i) -> Texture2D:
	var key:=id+str(rect)
	if not crops.has(key):
		crops[key]=ImageTexture.create_from_image(texture(id).get_image().get_region(rect))
		crops[key].set_meta("asset",Catalog.ROOT+Catalog.ASSETS[id])
		crops[key].set_meta("source_crop",Rect2(rect))
		crops[key].set_meta("source_size",texture(id).get_size())
	return crops[key]
func setup(data: Dictionary, biomes: Array, world_seed: String) -> void:
	var start:=Time.get_ticks_usec()
	descriptor=data
	fields=biomes
	seed=world_seed
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	for id in Catalog.LAYERS:
		var layer:=Node2D.new()
		layer.name=id
		layer.z_index=Catalog.LAYERS[id]
		add_child(layer)
		layers[id]=layer
	compose()
	static_builds=1
	build_usec=Time.get_ticks_usec()-start
	synchronize_water()
	set_physics_process(not ambient.is_empty())
func local_point(point: Vector2) -> Vector2:
	return point-Vector2(descriptor.origin[0],descriptor.origin[1])
func piece(id: String, source: Rect2, target: Rect2, layer: String, tint:=Color.WHITE, clipped:=false) -> Sprite2D:
	if clipped:
		var intersection:=target.intersection(Rect2(descriptor.origin[0],descriptor.origin[1],descriptor.dimensions[0],descriptor.dimensions[1]))
		if not intersection.has_area(): return null
		source=Rect2(source.position+(intersection.position-target.position)*source.size/target.size,intersection.size*source.size/target.size)
		target=intersection
	var node:=Sprite2D.new()
	node.texture=texture(id)
	node.region_enabled=true
	node.region_filter_clip_enabled=true
	node.region_rect=source
	if id=="water": node.set_meta("water_source_x",source.position.x)
	node.centered=false
	node.position=local_point(target.position)
	node.scale=target.size/source.size
	node.modulate=tint
	node.set_meta("asset",Catalog.ROOT+Catalog.ASSETS[id])
	node.set_meta("global_rect",target)
	layers[layer].add_child(node)
	return node
func polygon(points: Array, layer: String, tex: Texture2D, tint: Color, blend:=false) -> Polygon2D:
	var node:=Polygon2D.new()
	var vertices:=PackedVector2Array()
	var uv:=PackedVector2Array()
	var colors:=PackedColorArray()
	for p in points:
		vertices.append(local_point(Vector2(p[0],p[1])))
		uv.append(Vector2(p[0],p[1])/2.0)
		colors.append(Catalog.palette(p[0],fields) if blend else Color.WHITE)
	node.polygon=vertices
	node.uv=uv
	node.vertex_colors=colors
	node.texture=tex
	if tex!=null and tex.has_meta("asset"): node.set_meta("asset",tex.get_meta("asset"))
	node.texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED
	node.modulate=tint
	layers[layer].add_child(node)
	return node
static func atmosphere_texture(id: String) -> Texture2D:
	var key: String="fragment/"+id
	if not crops.has(key):
		var source:=texture(id).get_image()
		var mask:=Image.create(120,80,false,Image.FORMAT_RGBA8)
		for y in range(80):
			for x in range(120):
				var color:=source.get_pixel(x+46,y+34)
				var px: float=(x-60)/60.0
				var py: float=(y-40)/40.0
				var radius: float=px*px+py*py
				var contour: float=0.75+sin(x*0.19+y*0.12)*0.16+cos(y*0.23)*0.12
				var luminance: float=(color.r+color.g+color.b)/3
				color.a=clampf((contour-radius)*4,0,1)*clampf((0.32-luminance)*5,0,1)
				mask.set_pixel(x,y,color)
		crops[key]=ImageTexture.create_from_image(mask)
		crops[key].set_meta("asset",Catalog.ROOT+Catalog.ASSETS[id])
	return crops[key]
func atmosphere_fragments(left: float, right: float) -> void:
	for index in range(int(floor((left-360)/512)),int(ceil((right+360)/512))):
		var x:=index*512.0
		for id in Catalog.atmosphere_sources(x,fields):
			var weight: float=Catalog.atmosphere_sources(x,fields)[id]
			if weight<0.1: continue
			var target:=Rect2(x-90,160+posmod(index*37,100),360,220)
			var bounds:=Rect2(descriptor.origin[0],descriptor.origin[1],descriptor.dimensions[0],descriptor.dimensions[1])
			var clipped:=target.intersection(bounds)
			if not clipped.has_area(): continue
			var node:=Sprite2D.new()
			node.texture=atmosphere_texture(id)
			node.region_enabled=true
			node.region_filter_clip_enabled=true
			node.region_rect=Rect2((clipped.position-target.position)*Vector2(120,80)/target.size,clipped.size*Vector2(120,80)/target.size)
			node.centered=false
			node.position=local_point(clipped.position)
			node.scale=target.size/Vector2(120,80)
			node.modulate=Color(Catalog.palette(x,fields)*0.65,weight*0.28)
			node.set_meta("asset",Catalog.ROOT+Catalog.ASSETS[id])
			node.set_meta("atmosphere_fragment",true)
			layers.far_background.add_child(node)
func distant_field(left: float, right: float) -> void:
	for index in range(int(floor((left-400)/192)),int(ceil((right+400)/192))):
		var x:=index*192.0
		var recipe:=Catalog.module(seed,index)
		var tint:=Catalog.palette(x,fields)
		var wet: float=clampf((Catalog.weights(x,fields).floodplain-0.38)/0.50,0,1)
		if wet>0.55 and posmod(index*13,7)>1: continue
		for depth in range(2):
			var h: float=(240+recipe.variant*23-depth*65)*(1-wet*0.6)
			var bare: bool=recipe.silhouette==1 or wet>0.38 or Catalog.weights(x,fields).grave_march>0.45
			piece("trees",Rect2(336,0,112,368) if bare else Rect2(0,0,112,192),Rect2(x-70+depth*83,560-h,150-depth*35,h),"far_background",Color(tint*0.45,0.25+depth*0.09),true)
func clipped_shape(points: Array, layer: String, tex: Texture2D, tint: Color) -> void:
	var bounds:=Rect2(descriptor.origin[0],descriptor.origin[1],descriptor.dimensions[0],descriptor.dimensions[1])
	var vertices:=PackedVector2Array()
	for p in points: vertices.append(Vector2(p[0],p[1]))
	for cut in Geometry2D.intersect_polygons(vertices,PackedVector2Array([bounds.position,Vector2(bounds.end.x,bounds.position.y),bounds.end,Vector2(bounds.position.x,bounds.end.y)])):
		var result:=[]
		for v in cut: result.append([v.x,v.y])
		var node:=polygon(result,layer,tex,tint)
		node.set_meta("clipped_shape",true)
func natural_mass(contour: Array, layer: String, tint: Color, max_y:=INF) -> void:
	var points:=[]
	# Rounded fracture contours retain each authored bulge and quiet interval.
	for i in range(contour.size()):
		var a:=Vector2(contour[posmod(i-1,contour.size())][0],contour[posmod(i-1,contour.size())][1])
		var b:=Vector2(contour[i][0],contour[i][1])
		var c:=Vector2(contour[(i+1)%contour.size()][0],contour[(i+1)%contour.size()][1])
		var d:=Vector2(contour[(i+2)%contour.size()][0],contour[(i+2)%contour.size()][1])
		for step in range(5):
			var t:=step/5.0
			var v:=b.lerp(c,t)+((c-a)*t*(1-t)*(1-t)-(d-b)*t*t*(1-t))*0.18
			points.append([v.x,v.y])
	var bounds:=Rect2(descriptor.origin[0],descriptor.origin[1],descriptor.dimensions[0],descriptor.dimensions[1])
	bounds.size.y=minf(bounds.end.y,max_y)-bounds.position.y
	if bounds.size.y<=0: return
	var vertices:=PackedVector2Array()
	var extent:=Rect2(Vector2(points[0][0],points[0][1]),Vector2.ZERO)
	for p in points:
		var v:=Vector2(p[0],p[1])
		vertices.append(v)
		extent=extent.expand(v)
	for cut in Geometry2D.intersect_polygons(vertices,PackedVector2Array([bounds.position,Vector2(bounds.end.x,bounds.position.y),bounds.end,Vector2(bounds.position.x,bounds.end.y)])):
		var result:=[]
		var uv:=PackedVector2Array()
		for v in cut:
			result.append([v.x,v.y])
			uv.append(Vector2(11,178)+(v-extent.position)/extent.size*Vector2(25,62))
		var node:=polygon(result,layer,null,tint)
		node.texture=texture("rocks")
		node.texture_repeat=CanvasItem.TEXTURE_REPEAT_DISABLED
		node.uv=uv
		node.set_meta("asset",Catalog.ROOT+Catalog.ASSETS.rocks)
func floodplain() -> void:
	# A continuous backwater behind the unchanged raised walking bank.
	clipped_shape([[4900,560],[5200,510],[5490,489],[5840,430],[6370,416],[6870,440],[7430,406],[8050,394],[8690,430],[9360,410],[10080,459],[10900,510],[11264,560]],"far_background",null,Color("41656b"))
	for pool in [[5330,470,910,86],[6260,449,1480,102],[7790,430,1870,124],[9770,487,1110,68]]:
		var water:=piece("water",Rect2(0,0,32,32),Rect2(pool[0],pool[1],pool[2],pool[3]),"ambient",Color(0.65,0.85,0.88,0.13),true)
		if water!=null:
			water.z_index=-36
			ambient.append(water)
	clipped_shape([[4900,560],[5390,537],[5700,552],[6040,514],[6260,521],[6660,548],[7010,526],[7510,546],[7800,519],[8220,538],[8730,515],[9100,539],[9520,531],[10070,555],[10800,541],[11264,560],[11264,578],[4900,578]],"midground",null,Color("4c625b"))
	clipped_shape([[5550,483],[5660,471],[5960,479],[6220,464],[6500,472],[6650,487],[6390,482],[6070,492],[5760,489]],"far_background",null,Color("304d50"))
	clipped_shape([[7940,454],[8130,442],[8340,453],[8600,438],[8930,458],[8650,468],[8330,460],[8110,465]],"far_background",null,Color("304d50"))
	piece("trees",Rect2(224,192,112,176),Rect2(5190,315,160,245),"midground",Color("718772"),true)
	piece("trees",Rect2(0,0,112,192),Rect2(5350,377,84,177),"midground",Color("677b6d"),true)
	clipped_shape([[5320,550],[5290,536],[5230,519],[5270,539],[5220,550],[5300,544],[5340,555]],"midground",null,Color("667a62"))
	clipped_shape([[8160,511],[8190,501],[8360,497],[8410,506],[8370,508],[8180,516]],"midground",null,Color("848a76"))
	clipped_shape([[8290,504],[8250,479],[8262,478],[8310,503]],"midground",null,Color("848a76"))
	# Weathered waymarker and washed timber make the causeway a destination.
	piece("statue",Rect2(0,0,32,96),Rect2(8530,454,24,96),"midground",Color("a9aaa0"),true)
	clipped_shape([[8518,540],[8490,545],[8580,552],[8598,547],[8560,536]],"midground",null,Color("7a8275"))
	clipped_shape([[5920,546],[5910,531],[6000,510],[6070,516],[6004,522],[6080,535],[6074,540],[5985,528]],"midground",null,Color("797b68"))
func cave_mouth() -> void:
	natural_mass([[3880,560],[3935,420],[4010,360],[4100,348],[4190,391],[4260,437],[4330,450],[4400,470],[4440,498],[4420,519],[4370,525],[4320,513],[4270,498],[4160,478],[4104,526],[4096,560]],"midground",Color("9caeaa"))
	clipped_shape([[3980,553],[4030,466],[4090,426],[4180,425],[4270,455],[4410,479],[4360,493],[4230,464],[4140,451],[4098,482],[4060,557]],"midground",null,Color("343f40"))
	clipped_shape([[3920,490],[4000,390],[4070,373],[4150,382],[4080,398],[4020,447],[3980,528]],"midground",null,Color(0.52,0.57,0.52,0.42))
	rock(Rect2(8,0,46,80),Rect2(3915,427,80,126),"midground",Color("94a29a"))
	rock(Rect2(64,38,46,42),Rect2(4020,371,85,65),"midground",Color("a1aaa0"))
	for root in [[[4120,360],[4140,416],[4200,455],[4178,451],[4118,411]],[[4005,373],[3980,446],[4000,496],[3990,516],[3965,450]]]:
		clipped_shape(root,"midground",null,Color("474c37"))
func sky_color(color: Color, y: float) -> Color:
	return Color(color*0.32,1).lerp(Color("151d26"),clampf(y/656.0,0,1))
func compose() -> void:
	var left: float=descriptor.origin[0]
	var top: float=descriptor.origin[1]
	var right: float=left+descriptor.dimensions[0]
	var bottom: float=top+descriptor.dimensions[1]
	var earth:=crop("tiles",Rect2i(16,104,32,32))
	var moss:=crop("tiles",Rect2i(16,16,16,16))
	var stone:=crop("buildings",Rect2i(344,64,16,16))
	# The atmosphere is one global field, independent of chunk and scene edges.
	for x in range(int(left),int(right),128):
		var p:=polygon([[x,top],[x+128,top],[x+128,bottom],[x,bottom]],"far_background",null,Color.WHITE)
		var color:=Catalog.palette(x,fields)
		p.vertex_colors=PackedColorArray([sky_color(color,top),sky_color(Catalog.palette(x+128,fields),top),sky_color(Catalog.palette(x+128,fields),bottom),sky_color(color,bottom)])
	if top==0:
		atmosphere_fragments(left,right)
		distant_field(left,right)
		floodplain()
		cave_mouth()

	var strata_top:=maxf(top,656)
	if top>0: polygon([[left,top],[right,top],[right,bottom],[left,bottom]],"far_background",null,Color("252c35"))
	polygon([[left,strata_top],[right,strata_top],[right,bottom],[left,bottom]],"far_background",earth,Color(0.12,0.16,0.22,0.32))
	for solid in descriptor.terrain:
		var route: String=solid.route
		var edge: Array=solid.get("top_edge",[])
		if route=="structure":
			polygon(solid.polygon,"terrain",stone,Color("b6b2a5"))
			continue
		if route=="surface" and solid.one_way:
			if edge.size()==2:
				polygon([edge[0],edge[1],[edge[1][0],edge[1][1]+6],[edge[0][0],edge[0][1]+6]],"terrain",moss,Color.WHITE,true)
				surface_extents.append({"edge":edge,"thickness":6,"one_way":true,"route":route})
			continue
		if solid.id.begins_with("cave-roof"):
			clipped_shape([[7168,656],[9216,656],[9216,1024],[7168,1024]],"terrain",null,Color("30363e"))
			cave_roof_backing()
			rock_ceiling(solid.polygon)
		else:
			polygon(solid.polygon,"terrain",earth,Color.WHITE,route=="surface")
		if edge.size()!=2 or solid.id.begins_with("cave-roof"): continue
		var a: Array=edge[0]
		var b: Array=edge[1]
		if b[0]<=a[0]: continue
		polygon([a,b,[b[0],b[1]+12],[a[0],a[1]+12]],"supports",moss if route=="surface" else stone,Color.WHITE,route=="surface")
		surface_extents.append({"edge":edge,"thickness":12,"one_way":solid.one_way,"route":route})
		for index in range(int(ceil((a[0]-96)/384.0)),int(ceil((b[0]-96)/384.0))):
			var recipe:=Catalog.module(seed,index)
			var x: float=recipe.x
			if x<a[0] or x>=b[0]: continue
			var y:=lerpf(a[1],b[1],(x-a[0])/(b[0]-a[0]))
			if route=="surface" and y<780 and (x<21440 or x>23104): exterior(recipe,y)
			elif route=="underground": cavern(recipe,y,(b[1]-a[1])/float(b[0]-a[0]))
	if top==1024 and left<=7800 and right>7800:
		natural_mass([[7620,1800],[7660,1705],[7698,1630],[7720,1600],[7780,1578],[7810,1570],[7870,1588],[7890,1602],[7930,1640],[7960,1700],[8000,1800]],"midground",Color("a8b6c1"))
		clipped_shape([[7772,1800],[7772,1636],[7790,1610],[7830,1604],[7860,1640],[7860,1800]],"midground",null,Color("232e38"))
		clipped_shape([[7670,1730],[7690,1708],[7760,1698],[7760,1704],[7700,1722],[7680,1760]],"midground",null,Color("65716f"))
		clipped_shape([[7870,1640],[7900,1662],[7930,1730],[7922,1740],[7890,1671],[7865,1653]],"midground",null,Color("68716e"))
		for gx in [7772,7832]:
			polygon([[gx,1622],[gx+28,1622],[gx+28,1800],[gx,1800]],"midground",stone,Color("8a8993"))
		polygon([[7772,1622],[7860,1622],[7860,1640],[7772,1640]],"midground",stone,Color("a8a095"))
	if top==0:
		for x in [4096,5120,11264,12288,18432,19456]:
			if x>=left and x<right:
				piece("rocks",Rect2(0,80,64,80),Rect2(x-32,480,64,80),"supports",Color("9fac9d"))
func exterior(recipe: Dictionary, y: float) -> void:
	recipes.append(recipe.merged({"ground_y":y}))
	native_vocabulary["roots_soil_stones"]=true
	var x: float=recipe.x
	var w:=Catalog.weights(x,fields)
	var tint:=Catalog.palette(x,fields)
	if w.floodplain>0.45:
		native_vocabulary["reeds_banks_water"]=true
		var wet: float=w.floodplain
		for i in range(3):
			var dx: float=[-105,6,95][i]+posmod(recipe.index*47+i*61,57)
			var h: float=8+posmod(recipe.index*19+i*29,22)
			if posmod(recipe.index*7+i*3,5)<2:
				piece("rocks",Rect2(64,34,48,46),Rect2(x+dx,y-h,23+posmod(recipe.index*31+i*13,28),h),"midground",Color("82938b"))
			else:
				piece("tiles",Rect2(272,0,64,32),Rect2(x+dx,y-9-i*2,38+posmod(recipe.index*29,21),9+i*2),"midground",Color("82987d"))
		if posmod(recipe.index,5) in [0,3]:
			piece("trees",Rect2(336,0,112,368),Rect2(x-40,y-130*(1-wet*0.3),48,130*(1-wet*0.3)),"midground",Color(tint,0.8))
		for i in range(2+posmod(recipe.index*7,6)):
			var dx:=posmod(recipe.index*71+i*23,83+recipe.variant*19)-115
			var h:=21+posmod(recipe.index*11+i*17,43)
			polygon([[x+dx,y],[x+dx-9,y-h],[x+dx+1,y-12],[x+dx+5,y-h-8],[x+dx+7,y]],"midground",null,Color("8b9d87") if recipe.variant<3 else Color("697f69"))
		piece("tiles",Rect2(272,0,64,32),Rect2(x-20,y-7,64,18),"foreground",Color("75856c"))
		return
	var forest: float=w.verdant+w.floodplain*0.65+w.keep*0.3
	var height: float=recipe.height
	if forest>0.15:
		var sources:=[Rect2(0,0,112,192),Rect2(336,0,112,368),Rect2(224,192,112,176)]
		var source: Rect2=sources[recipe.silhouette]
		piece("trees",source,Rect2(x-70,y-height,height*source.size.x/source.size.y,height),"midground",Color(tint,forest*0.95))
		if recipe.silhouette==0:
			piece("trees",Rect2(112,0,112,192),Rect2(x+90,y-height*0.7,height*0.4,height*0.7),"midground",Color(tint,forest*0.5))
	if recipe.silhouette==1 and forest>0.15:
		piece("statue",Rect2(0,0,32,96),Rect2(x+48,y-96,32,96),"decoration",Color(tint,0.8))
		piece("rocks",Rect2(0,80,64,80),Rect2(x-64,y-50,44,50),"decoration",tint)
	if w.grave_march>0.08:
		var grave_rect:=Rect2(18,151,36,69) if recipe.silhouette==0 else Rect2(76,162,32,58)
		piece("graves",grave_rect,Rect2(x+40,y-84,48,84),"decoration",Color(tint,w.grave_march))
		if recipe.silhouette==0:
			piece("graves",Rect2(76,162,32,58),Rect2(x-48,y-66,36,66),"decoration",Color(tint,w.grave_march))
		if recipe.silhouette==1:
			piece("trees",Rect2(336,0,112,368),Rect2(x-80,y-280,86,280),"midground",Color(tint,w.grave_march*0.55))
			piece("graves",Rect2(360,152,128,68),Rect2(x-130,y-52,104,52),"midground",Color(tint,w.grave_march*0.8))
		if recipe.cue==2:
			piece("statue",Rect2(0,0,32,96),Rect2(x-42,y-112,38,112),"midground",Color(tint,w.grave_march*0.7))
	if recipe.cue==0 or recipe.silhouette==2:
		piece("rocks",Rect2(recipe.silhouette*64,80,64,80),Rect2(x+64,y-46,42,46),"decoration",tint)
	for i in range(3):
		var dx:=i*92-90
		piece("rocks",Rect2(0,0,56,80) if i%2==0 else Rect2(64,34,48,46),Rect2(x+dx,y-32-i*7,40+i*8,32+i*7),"midground",Color(tint,0.75))
	if w.floodplain>0.12:
		native_vocabulary["reeds_banks_water"]=true
		for i in range(5):
			var dx:=i*37-70
			polygon([[x+dx,y],[x+dx-7,y-38-i*3],[x+dx+2,y-20],[x+dx+8,y-50],[x+dx+6,y]],"midground",null,Color(tint,w.floodplain*0.8))
		var pool:=piece("water",Rect2(0,0,32,32),Rect2(x-72,y+16,170,12),"ambient",Color(tint,w.floodplain*0.5))
		ambient.append(pool)
	if w.grave_march>0.15:
		native_vocabulary["burials_masonry"]=true
		piece("graves",Rect2(360,152,128,68),Rect2(x-94,y-46,100,46),"midground",Color(tint,w.grave_march))
	for dx in [-48,18,62]:
		polygon([[x+dx,y+4],[x+dx-20,y-8],[x+dx-44,y-4],[x+dx-20,y-2]],"decoration",null,Color(tint*0.6,forest*0.65))
	# Small ground foliage hides no more than twelve pixels above the route.
	piece("tiles",Rect2(272,0,64,32),Rect2(x-20,y-10,64,24),"foreground",Color(tint,0.65))
	if w.floodplain>0.55 and recipe.cue==1:
		var water:=piece("water",Rect2(0,0,32,32),Rect2(x+100,y+20,120,14),"ambient",Color(tint,0.55))
		ambient.append(water)
func rock(source: Rect2, target: Rect2, layer: String, tint: Color, hanging:=false) -> void:
	var outline:=[Vector2(0.18,1),Vector2(0,0.7),Vector2(0.15,0.25),Vector2(0.43,0),Vector2(0.72,0.16),Vector2(1,0.65),Vector2(0.86,1)]
	var points:=[]
	var uv:=PackedVector2Array()
	for t in outline:
		var v: Vector2=target.position+Vector2(t.x,1-t.y if hanging else t.y)*target.size
		points.append([v.x,v.y])
		uv.append(source.position+t*source.size)
	var node:=polygon(points,layer,null,tint)
	node.texture=texture("rocks")
	node.texture_repeat=CanvasItem.TEXTURE_REPEAT_DISABLED
	node.uv=uv
	node.set_meta("asset",Catalog.ROOT+Catalog.ASSETS.rocks)
func cave_roof_backing() -> void:
	# Faces join the overburden but retreat between the existing hanging masses.
	var faces:=[
		[[7010,1024],[7560,1024],[7520,1082],[7450,1110],[7380,1172],[7290,1208],[7180,1170],[7090,1095]],
		[[7470,1024],[7990,1024],[7950,1080],[7860,1094],[7820,1140],[7760,1196],[7690,1218],[7570,1142]],
		[[7910,1024],[8450,1024],[8400,1086],[8310,1118],[8240,1202],[8160,1236],[8070,1180],[8000,1080]],
		[[8350,1024],[8970,1024],[8890,1090],[8780,1138],[8700,1210],[8600,1186],[8540,1130],[8440,1104]],
		[[8850,1024],[9360,1024],[9340,1120],[9240,1220],[9140,1200],[9020,1118]]]
	for i in range(faces.size()):
		var first: int=layers.terrain.get_child_count()
		clipped_shape(faces[i],"terrain",null,Color("3c444b") if i%2==0 else Color("343e46"))
		for index in range(first,layers.terrain.get_child_count()):
			layers.terrain.get_child(index).set_meta("cave_roof_backing",true)
	for fracture in [
		[[7410,1030],[7480,1070],[7380,1150],[7420,1090]],
		[[7860,1030],[7940,1060],[7850,1112],[7900,1068]],
		[[8260,1050],[8350,1090],[8270,1140],[8310,1094]],
		[[8730,1030],[8850,1080],[8770,1120],[8800,1082]]]:
		clipped_shape(fracture,"terrain",null,Color("505b61"))
func rock_ceiling(_points: Array) -> void:
	# Interlocked shoulders and fractured lobes leave deep recesses above the route.
	# Retain the surface-facing cap exactly; the revised underside begins below it.
	var cap:=[[7168,656],[9216,656],[9216,1280],[9120,1299],[8960,1283],[8780,1278],[8540,1290],[8430,1307],[8320,1302],[8220,1287],[8070,1276],[7830,1282],[7680,1297],[7560,1301],[7490,1294],[7370,1284],[7240,1280],[7168,1268]]
	natural_mass(cap,"supports",Color("9eafb9"),900)
	var masses:=[
		[[6910,850],[7500,850],[7540,1020],[7460,1090],[7370,1115],[7330,1190],[7250,1250],[7160,1210],[7090,1090],[6990,1040]],
		[[7310,850],[7940,850],[7890,1010],[7810,1060],[7780,1190],[7700,1280],[7620,1250],[7560,1150],[7490,1120],[7420,1030]],
		[[7800,850],[8390,850],[8350,1060],[8260,1130],[8240,1240],[8170,1290],[8090,1230],[8030,1110],[7900,1080]],
		[[8270,850],[8920,850],[8870,990],[8790,1050],[8760,1180],[8670,1260],[8580,1210],[8500,1090],[8390,1040]],
		[[8790,850],[9410,850],[9380,1130],[9270,1240],[9180,1270],[9070,1190],[9010,1070],[8890,1020]]]
	for i in range(masses.size()):
		natural_mass(masses[i],"supports",Color("aebac0") if i%2==0 else Color("8f9fae"))
	for face in [
		[[7070,990],[7170,1060],[7250,1150],[7220,1220],[7160,1180],[7120,1090]],
		[[7460,1010],[7580,1080],[7690,1240],[7650,1250],[7550,1140],[7510,1090]],
		[[7830,920],[7900,1030],[8070,1120],[8130,1240],[8080,1200],[7990,1120],[7870,1070]],
		[[8330,960],[8460,1060],[8580,1160],[8650,1230],[8580,1200],[8490,1120],[8390,1090]],
		[[8930,960],[9020,1050],[9190,1150],[9240,1240],[9170,1210],[9080,1120],[8980,1080]]]:
		clipped_shape(face,"supports",null,Color(0.32,0.39,0.44,0.62))
	for seam in [
		[[7110,1020],[7190,1070],[7215,1100],[7180,1090],[7100,1040]],
		[[7490,960],[7540,993],[7610,1010],[7620,1025],[7530,1010]],
		[[7570,1130],[7610,1170],[7640,1180],[7660,1210],[7620,1195],[7580,1155]],
		[[7900,980],[7980,1020],[8020,1020],[8050,1045],[7970,1040]],
		[[8110,1150],[8140,1180],[8180,1195],[8200,1220],[8150,1210]],
		[[8420,990],[8490,1020],[8520,1040],[8480,1035]],
		[[8540,1120],[8590,1140],[8650,1190],[8600,1165]],
		[[9000,1020],[9080,1050],[9140,1090],[9080,1070]],
		[[9210,1150],[9250,1180],[9270,1210],[9230,1195]]]:
		clipped_shape(seam,"supports",null,Color(0.51,0.55,0.55,0.46))
func cavern(recipe: Dictionary, y: float, slope: float) -> void:
	# Widely separated connected outcrops with quiet stretches between them.
	if posmod(recipe.index*17,11) not in [1,4,8]: return
	var x: float=recipe.x-94+recipe.variant*17
	var width: float=180+recipe.variant*29
	var h: float=90+recipe.variant*19
	var points:=[[x-width*0.5,y-width*0.5*slope],[x-width*0.48,y-h*0.32],[x-width*0.36,y-h*0.77],[x-width*0.27,y-h*0.79],[x-width*0.19,y-h*0.96],[x-width*0.05,y-h],[x+width*0.08,y-h*0.97],[x+width*0.13,y-h*0.92],[x+width*0.19,y-h*0.71],[x+width*0.28,y-h*0.61],[x+width*0.47,y-h*0.35],[x+width*0.5,y+width*0.5*slope]]
	natural_mass(points,"midground",Color("afbfca"))
	rock(Rect2(8,0,46,80),Rect2(x-width*0.35,y-h*0.93,width*0.36,h*0.93),"midground",Color("879996"))
	rock(Rect2(64,38,46,42),Rect2(x-width*0.06,y-h*0.66,width*0.50,h*0.66),"midground",Color("89999c"))
	clipped_shape([[x-width*0.36,y-h*0.77],[x-width*0.12,y-h],[x+width*0.13,y-h*0.92],[x+width*0.02,y-h*0.70],[x-width*0.17,y-h*0.63],[x-width*0.3,y-h*0.2]],"midground",null,Color(0.34,0.42,0.48,0.55))
func structure_rect(rect: Array, layer: String, tex: Texture2D, tint: Color) -> void:
	var bounds:=Rect2(descriptor.origin[0],descriptor.origin[1],descriptor.dimensions[0],descriptor.dimensions[1])
	var r:=Rect2(rect[0],rect[1],rect[2],rect[3]).intersection(bounds)
	if not r.has_area(): return
	structural_rects.append({"rect":r,"layer":layer})
	polygon([[r.position.x,r.position.y],[r.end.x,r.position.y],[r.end.x,r.end.y],[r.position.x,r.end.y]],layer,tex,tint)
func arch(x: float, ceiling: float, floor_y: float, width: float, stone: Texture2D, tint: Color) -> void:
	var spring:=ceiling+84
	for side in [x,x+width-24]:
		structure_rect([side,spring,24,floor_y-spring],"midground",stone,tint)
		structure_rect([side-4,floor_y-18,32,18],"decoration",stone,tint.lightened(0.12))
		structure_rect([side-5,spring-6,34,12],"decoration",stone,tint.lightened(0.18))
	var center:=x+width/2
	var radius:=width/2-24
	for i in range(12):
		var a:=PI+i*PI/12
		var b:=PI+(i+1)*PI/12
		var points:=[]
		for v in [Vector2(center+cos(a)*radius,spring+sin(a)*58),Vector2(center+cos(b)*radius,spring+sin(b)*58),Vector2(center+cos(b)*(radius+24),spring+sin(b)*82),Vector2(center+cos(a)*(radius+24),spring+sin(a)*82)]: points.append([v.x,v.y])
		var bounds:=Rect2(descriptor.origin[0],descriptor.origin[1],descriptor.dimensions[0],descriptor.dimensions[1])
		var global_points:=PackedVector2Array()
		for point in points: global_points.append(Vector2(point[0],point[1]))
		var clips:=Geometry2D.intersect_polygons(global_points,PackedVector2Array([bounds.position,Vector2(bounds.end.x,bounds.position.y),bounds.end,Vector2(bounds.position.x,bounds.end.y)]))
		for clipped in clips:
			var vertices:=[]
			for v in clipped: vertices.append([v.x,v.y])
			polygon(vertices,"midground",stone,tint.lightened(0.08 if i%2==0 else 0.02))
func structures(records: Array) -> void:
	var stone:=crop("buildings",Rect2i(344,64,16,16))
	var backing:=crop("interior",Rect2i(0,144,16,8))
	for record in records:
		var f: Array=record.footprint
		var base: Array=record.foundation
		var roof: Array=record.geometry[0].rect
		var keep: bool=record.catalog_id=="keep"
		structure_supports.append({"id":record.id,"foundation":base,"roof":roof,"bounds":f,"wing":Catalog.wing(seed),"signature":"keep-pointed-shrine" if keep else "ossuary-low-crypt"})
		structure_rect([f[0],f[1]+24,f[2],f[3]-24],"midground",backing,Color("343340") if keep else Color("262e39"))
		var x: float=f[0]
		var y: float=f[1]
		var floor_y: float=base[1]
		if keep:
			# Projecting west tower, recessed portal, battered east return wall.
			clipped_shape([[x,y+68],[x+28,y+68],[x+28,y+24],[x+116,y+24],[x+144,y+53],[x+340,y+53],[x+350,y+32],[x+398,y+32],[x+420,y+70],[x+560,y+70],[x+568,y+39],[x+630,y+39],[x+652,y+24],[x+708,y+24],[x+708,floor_y],[x,floor_y]],"midground",stone,Color("80796d"))
			structure_rect([x+28,y+42,82,floor_y-y-42],"midground",stone,Color("ada18d"))
			structure_rect([x+110,y+65,34,floor_y-y-65],"midground",stone,Color("4e4e50"))
			structure_rect([x+178,y+56,155,floor_y-y-56],"midground",null,Color("17212c"))
			arch(x+152,y+28,floor_y,208,stone,Color("b5a78f"))
			structure_rect([x+170,floor_y-12,178,12],"decoration",stone,Color("c2b399"))
			structure_rect([x+350,y+24,46,floor_y-y-24],"midground",stone,Color("958975"))
			structure_rect([x+396,y+52,22,floor_y-y-52],"midground",stone,Color("45494d"))
			structure_rect([x+435,y+80,105,46],"midground",stone,Color("545458"))
			structure_rect([x+458,y+82,12,42],"decoration",null,Color("17212c"))
			structure_rect([x+503,y+82,9,42],"decoration",null,Color("17212c"))
			structure_rect([x+420,y+135,150,9],"decoration",stone,Color("a39883"))
			structure_rect([x+652,y+24,56,floor_y-y-24],"midground",stone,Color("8c8274"))
			clipped_shape([[x+28,y+42],[x+90,y+42],[x+90,floor_y],[x+8,floor_y],[x+18,y+137]],"decoration",stone,Color("c3b296"))
			clipped_shape([[x+90,y+42],[x+116,y+60],[x+128,floor_y],[x+90,floor_y]],"decoration",null,Color(0.17,0.19,0.23,0.65))
			clipped_shape([[x+350,y+42],[x+382,y+42],[x+404,floor_y],[x+334,floor_y]],"decoration",stone,Color("b1a083"))
			clipped_shape([[x+382,y+42],[x+398,y+54],[x+425,floor_y],[x+404,floor_y]],"decoration",null,Color("363e46"))
			structure_rect([x+580,y+67,64,floor_y-y-67],"midground",null,Color("26323c"))
			structure_rect([x+574,y+57,77,12],"decoration",stone,Color("ab9e87"))
			for dy in [72,118,163]:
				structure_rect([x+27,y+dy,65,3],"decoration",null,Color("8e8271"))
			for cap in [[20,24,96,15],[342,24,62,12],[552,24,58,22]]:
				structure_rect([x+cap[0],y+cap[1],cap[2],cap[3]],"decoration",stone,Color("c0af93"))
			for bay in [[720,154,49],[894,344,24],[1260,190,61]]:
				var bx: float=x+bay[0]
				structure_rect([bx+24,y+bay[2]+58,bay[1]-48,floor_y-y-bay[2]-58],"midground",backing,Color("676775"))
				arch(bx,y+bay[2],floor_y,bay[1],stone,Color("89818a"))
			var focal: float=x+1054
			structure_rect([focal-96,floor_y-14,194,14],"decoration",stone,Color("b0a185"))
			structure_rect([focal-68,y+88,142,8],"decoration",stone,Color("b5a58f"))
			piece("statue",Rect2(0,0,32,96),Rect2(focal-22,floor_y-146,48,132),"decoration",Color("d4c6a3"),true)
			for dx in [-83,78]:
				structure_rect([focal+dx,floor_y-69,13,55],"decoration",stone,Color("a99686"))
				structure_rect([focal+dx-3,floor_y-73,19,4],"decoration",null,Color("c1b18c"))
			# The east terminus closes the arcade instead of exposing a sliced bay.
			structure_rect([x+1460,y+24,76,floor_y-y-24],"midground",stone,Color("69656c"))
		else:
			# Four different burial histories, with a single processional crypt focus.
			structure_rect([x+35,y+58,223,floor_y-y-58],"midground",null,Color("172532"))
			for dx in [16,258]: structure_rect([x+dx,y+42,24,floor_y-y-42],"midground",stone,Color("78818b"))
			structure_rect([x+16,y+42,266,20],"decoration",stone,Color("a1a6a7"))
			structure_rect([x+60,floor_y-42,169,15],"decoration",stone,Color("7e8996"))
			piece("graves",Rect2(360,152,128,68),Rect2(x+60,floor_y-90,160,60),"decoration",Color("b0b8bf"),true)
			structure_rect([x+94,y+91,112,9],"decoration",stone,Color("636e80"))
			# Collapsed bay: skewed lintel and a connected rubble fill.
			structure_rect([x+304,y+81,197,floor_y-y-81],"midground",null,Color("1c2530"))
			structure_rect([x+290,y+70,20,floor_y-y-70],"midground",stone,Color("5f6a78"))
			clipped_shape([[x+303,y+70],[x+500,y+92],[x+494,y+113],[x+301,y+93]],"midground",stone,Color("89919a"))
			clipped_shape([[x+312,floor_y],[x+316,y+167],[x+346,y+132],[x+372,y+153],[x+389,y+115],[x+436,y+139],[x+455,y+186],[x+486,y+165],[x+518,floor_y]],"midground",stone,Color("77818a"))
			# Narrow undivided reliquary between unequal piers.
			structure_rect([x+544,y+32,30,floor_y-y-32],"midground",stone,Color("9197a0"))
			structure_rect([x+578,y+58,63,floor_y-y-58],"midground",null,Color("142532"))
			structure_rect([x+644,y+50,20,floor_y-y-50],"midground",stone,Color("6c7988"))
			structure_rect([x+574,y+50,72,10],"decoration",stone,Color("a6afb0"))
			piece("graves",Rect2(18,151,36,69),Rect2(x+591,floor_y-146,34,88),"decoration",Color("c0c8c6"),true)
			structure_rect([x+581,floor_y-58,52,9],"decoration",stone,Color("a0acb5"))
			# Deep ceremonial opening with receding squared jambs and central sarcophagus.
			structure_rect([x+708,y+35,372,floor_y-y-35],"midground",stone,Color("465767"))
			structure_rect([x+733,y+52,321,floor_y-y-52],"midground",stone,Color("687987"))
			structure_rect([x+758,y+75,268,floor_y-y-75],"midground",null,Color("213444"))
			structure_rect([x+780,y+92,224,floor_y-y-92],"midground",backing,Color("758692"))
			structure_rect([x+807,floor_y-37,173,24],"decoration",stone,Color("a6b6bd"))
			piece("graves",Rect2(360,152,128,68),Rect2(x+815,floor_y-83,160,52),"decoration",Color("c3ccca"),true)
			piece("statue",Rect2(0,0,32,96),Rect2(x+870,y+85,34,102),"decoration",Color("d2d2bd"),true)
			for dx in [782,998]:
				structure_rect([x+dx,floor_y-113,8,96],"decoration",stone,Color("a4b6c0"))
			# Beyond the focal crypt, a low communal ossuary and unbroken terminal wall.
			structure_rect([x+1132,y+99,231,floor_y-y-99],"midground",null,Color("172532"))
			structure_rect([x+1110,y+84,27,floor_y-y-84],"midground",stone,Color("6e7b88"))
			structure_rect([x+1365,y+63,171,floor_y-y-63],"midground",stone,Color("586677"))
			structure_rect([x+1110,y+84,257,16],"decoration",stone,Color("909da4"))
			for dx in [1150,1222,1295]:
				piece("graves",Rect2(76,162,32,58),Rect2(x+dx,floor_y-65,29,53),"decoration",Color("899aa9"),true)
		for r in [base,roof]: structure_rect(r,"supports",stone,Color("a59c91") if keep else Color("727d8b"))
func synchronize_water() -> void:
	var frame:=int(Engine.get_physics_frames()/8)%6
	if frame==water_frame: return
	water_frame=frame
	for node in ambient: node.region_rect.position.x=float(node.get_meta("water_source_x"))+frame*32
	if not ambient.is_empty(): animation_updates+=1
func _physics_process(_delta: float) -> void:
	if is_visible_in_tree(): synchronize_water()
