extends RefCounted

const FRAME = preload("res://assets/ported/interface/iron-frame.png")
const EMBLEMS = preload("res://assets/ported/interface/road-emblems.png")
const DISPLAY = preload("res://assets/ported/interface/MedievalSharp-Regular.ttf")
const BODY = preload("res://assets/ported/interface/PixelOperator.ttf")
const GOLD := Color("#f0ce8d")
const INK := Color("#ede0c7")
const MUTED := Color("#c7ad89")
const PORTRAITS := {
	"Knight": Rect2(43, 37, 16, 16),
	"Swordsman": Rect2(42, 37, 16, 16),
	"Priest": Rect2(44, 36, 16, 16),
	"Archer": Rect2(44, 38, 16, 16),
}

static func frame() -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = FRAME
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_texture_margin(side, 12)
		style.set_content_margin(side, 14)
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	return style

static func panel() -> PanelContainer:
	var node := PanelContainer.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.add_theme_stylebox_override("panel", frame())
	return node

static func label(copy: String, font_size: int, color := INK, heading := false) -> Label:
	var node := Label.new()
	node.text = copy
	node.add_theme_font_override("font", DISPLAY if heading else BODY)
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	return node

static func art(source: Texture2D, region: Rect2, size: Vector2) -> TextureRect:
	var crop := AtlasTexture.new()
	crop.atlas = source
	crop.region = region
	var node := TextureRect.new()
	node.texture = crop
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED if region.size == size else TextureRect.STRETCH_SCALE
	node.custom_minimum_size = size
	node.size = size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node

static func emblem(index: int) -> TextureRect:
	return art(EMBLEMS, Rect2(index * 32, 0, 32, 32), Vector2(32, 32))

static func portrait(actor: String, pixels: int) -> TextureRect:
	return art(portrait_sheet(actor), PORTRAITS[actor], Vector2.ONE * pixels)

static func portrait_sheet(actor: String) -> Texture2D:
	var root := "res://assets/vendor-runtime/"
	root += "zerie/" if actor == "Knight" else "frontier-bundle/zerie/"
	return load(root + actor + "/" + actor + "_Idle.png")

static func rule(width: int) -> ColorRect:
	var node := ColorRect.new()
	node.color = Color("#745541")
	node.custom_minimum_size = Vector2(width, 1)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node
