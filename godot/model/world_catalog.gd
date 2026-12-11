extends RefCounted
const VERSION := "continuous-catalog-ecology-v1"
# Geography vocabulary remains unchanged; ecology has an independent production catalog.
static func biomes() -> Array:
	return [{"id":"verdant", "center":0, "presentation":"ported-forest"}, {"id":"floodplain", "center":8192, "presentation":"ported-forest"}, {"id":"grave_march", "center":16384, "presentation":"ported-cave"}, {"id":"keep", "center":24576, "presentation":"ported-masonry"}]
static func structures() -> Array:
	return [{"id":"keep", "required_clearance":128, "integration":"reserved-phase-2"}, {"id":"catacomb", "required_clearance":128, "integration":"reserved-phase-2"}]
