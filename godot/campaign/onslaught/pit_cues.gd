extends Node2D

# Marks only drops whose far side falls straight to the kill line; ledges with ground below stay bare,
# so the cue itself is the difference between a safe step-down and a lethal one.

const COL := 4.0
const PROBE := 8.0
const REACH := 26
const MAX_SPAN := 480.0
const HEADROOM := 34.0
const STEP := 12.0
const JUMP_Y := 112.0
const JUMP_X := 96.0
const Db = preload("res://campaign/onslaught/db.gd")
const SHADE := Color(0.035, 0.03, 0.07)
const DUST := Color(0.86, 0.80, 0.66)
const BANDS := [0.14, 0.26, 0.40, 0.56]

const STEP_BUDGET_USEC := 1500

var lips: Array = []
var spans: Array = []
var scanned := false
var _game
var _left := 0.0
var _cols: Array = []
var _hits: Array = []
var _remaining := 0
var _lo := -1
var _hi := -1
var _seen = null
var _queue: Array = []
var _ys: Array = []


func scan(game) -> void:
	_begin(game)
	step(game, game.FIELD_LEFT, -1)


# Columns are probed nearest-first around focus_x within a per-frame budget; reachability and lips are
# resolved once every column is in, giving the same result as one synchronous left-to-right pass.
func step(game, focus_x: float, budget_usec := STEP_BUDGET_USEC) -> void:
	if _game != game or _cols.is_empty() or _ys.size() != _cols.size() or _hits.size() != _cols.size():
		_begin(game)
	var n := _cols.size()
	var c := clampi(int((focus_x - _left) / COL), 0, n - 1)
	if c < _lo or c > _hi:
		_lo = c
		_hi = c - 1
	var t0 := Time.get_ticks_usec()
	while _remaining > 0:
		while _lo >= 0 and _cols[_lo] != null:
			_lo -= 1
		while _hi < n - 1 and _cols[_hi + 1] != null:
			_hi += 1
		var next := _lo
		if _lo < 0 or (_hi < n - 1 and _hi + 1 - c < c - _lo):
			next = _hi + 1
		_probe_column(next)
		if budget_usec >= 0 and Time.get_ticks_usec() - t0 >= budget_usec:
			_preview()
			return
	if scanned:
		return
	if _seen == null:
		if budget_usec >= 0 and Time.get_ticks_usec() - t0 >= budget_usec / 2:
			return
		_seed_reach(_cols, _left)
	if _flood(_cols, t0, budget_usec):
		_resolve()


func _begin(game) -> void:
	_game = game
	_left = game.FIELD_LEFT
	var n := maxi(1, int(ceilf((game.extension.world_right() - _left) / COL)))
	_cols.clear()
	_cols.resize(n)
	_hits.clear()
	_hits.resize(n)
	_ys.clear()
	_ys.resize(n)
	_remaining = n
	_lo = -1
	_hi = -1
	_seen = null
	_queue.clear()
	lips.clear()
	spans.clear()
	scanned = false


func _probe_column(c: int) -> void:
	var x := _left + c * COL
	var surf := _surfaces(x)
	var hits: Array = []
	for s in surf:
		for dir in [-1.0, 1.0]:
			if _void_beyond(x, s.y, dir):
				hits.append({"y": s.y, "dir": dir, "edge": _edge(x, s.y, dir)})
	var ys := PackedInt32Array()
	for s in surf:
		ys.append(int(s.y))
	_cols[c] = surf
	_ys[c] = ys
	_hits[c] = hits
	_remaining -= 1


# Until reachability resolves, show every void lip in the probed window around the player so a direct
# start is never left uncued; _resolve then trims the set to reachable lips.
func _preview() -> void:
	lips.clear()
	spans.clear()
	for c in range(_lo + 1, _hi + 1):
		for h in _hits[c]:
			_add_lip(h)
	_merge_spans()
	queue_redraw()


func _resolve() -> void:
	lips.clear()
	spans.clear()
	for c in _cols.size():
		for h in _hits[c]:
			if _seen.has(Vector2i(c, int(h.y))):
				_add_lip(h)
	_merge_spans()
	scanned = true
	queue_redraw()


# Flood fill over standable surfaces from every region fire: walk, step off, jump, drop through one-way.
# Generous on purpose (no line of sight), so a reachable lethal lip is never left unmarked.
func _seed_reach(cols: Array, left: float) -> void:
	_seen = {}
	_queue = []
	for r in Db.REGIONS:
		var c := clampi(int((r.fire.x - left) / COL), 0, cols.size() - 1)
		for s in cols[c]:
			if s.y >= r.fire.y - 40.0:
				_queue.append(Vector2i(c, int(s.y)))
				break


# Resumable: returns false when the budget runs out with nodes still queued.
func _flood(cols: Array, t0: int, budget_usec: int) -> bool:
	var hx := int(JUMP_X / COL)
	var step := int(STEP)
	var jump := int(JUMP_Y)
	var n_cols := cols.size()
	var count := 0
	while not _queue.is_empty():
		count += 1
		if budget_usec >= 0 and count & 15 == 0 and Time.get_ticks_usec() - t0 >= budget_usec:
			return false
		var n: Vector2i = _queue.pop_back()
		if _seen.has(n):
			continue
		_seen[n] = true
		var walk_l := false
		var walk_r := false
		for side in 2:
			var c2: int = n.x + (1 if side == 1 else -1)
			if c2 < 0 or c2 >= n_cols:
				continue
			for y in _ys[c2]:
				if absi(y - n.y) <= step:
					if side == 1:
						walk_r = true
					else:
						walk_l = true
					_push(Vector2i(c2, y))
		for c2 in range(maxi(0, n.x - hx), mini(n_cols, n.x + hx + 1)):
			var off_edge: bool = not (walk_r if c2 > n.x else walk_l) and c2 != n.x
			for y in _ys[c2]:
				if y < n.y and y >= n.y - jump:
					_push(Vector2i(c2, y))
				elif off_edge and y > n.y + step:
					_push(Vector2i(c2, y))
		for y in _ys[n.x]:
			if y > n.y and _one_way_at(cols[n.x], n.y):
				_push(Vector2i(n.x, y))
				break
	return true


func _push(n: Vector2i) -> void:
	if not _seen.has(n):
		_queue.append(n)


func _one_way_at(col: Array, y: float) -> bool:
	for s in col:
		if int(s.y) == int(y):
			return s.ow
	return false


# One ray per surface rather than fixed probe steps: a ray starting inside a shape skips it, so each cast
# reports the next top below. Resuming at the stepped probe's next boundary keeps the same set of tops.
func _surfaces(x: float) -> Array:
	var out: Array = []
	var lim: float = _game._fall_limit(x)
	var y := -80.0
	while y < lim:
		var end := y + ceilf((lim - y) / PROBE) * PROBE
		var h: Dictionary = _game._ray(Vector2(x, y), Vector2(x, end))
		if h.is_empty():
			break
		var seg := y + floorf((h.position.y - y) / PROBE) * PROBE
		if h.normal.y < -0.5 and _headroom(x, h.position.y):
			var body: CollisionObject2D = h.collider
			var ow: bool = body.is_shape_owner_one_way_collision_enabled(body.shape_find_owner(h.shape))
			out.append({"y": roundf(h.position.y), "ow": ow})
		y = seg + PROBE
	return out


func _headroom(x: float, y: float) -> bool:
	for dy in [3.0, 18.0, HEADROOM]:
		if _solid(Vector2(x, y - dy)):
			return false
	return _game._ray(Vector2(x, y - HEADROOM), Vector2(x, y - 3.0)).is_empty()


func _solid(p: Vector2) -> bool:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = p
	q.collision_mask = 3
	return not _game.get_world_2d().direct_space_state.intersect_point(q, 1).is_empty()


# A ray starting inside a wall never reports that wall, so test the start point first.
func _open(x: float, y: float) -> bool:
	if _solid(Vector2(x, y - 10.0)):
		return false
	return _game._ray(Vector2(x, y - 10.0), Vector2(x, _game._fall_limit(x))).is_empty()


func _void_beyond(x: float, y: float, dir: float) -> bool:
	for d in range(4, REACH, 4):
		if not _open(x + dir * d, y):
			return false
	return true


func _edge(x: float, y: float, dir: float) -> float:
	var edge := x
	while absf(edge - x) < COL and not _open(edge + dir, y):
		edge += dir
	return edge


func _add_lip(h: Dictionary) -> void:
	var edge: float = h.edge
	var y: float = h.y
	var dir: float = h.dir
	for l in lips:
		if absf(l.x - edge) < COL * 2.0 and absf(l.y - y) < 12.0 and l.dir == dir:
			return
	if not h.has("far"):
		var f: float = edge + dir * REACH
		while absf(f - edge) < MAX_SPAN and _open(f, y):
			f += dir * COL
		h.far = f
	var far: float = h.far
	lips.append({"x": edge, "y": y, "dir": dir})
	spans.append({"a": minf(edge, far), "b": maxf(edge, far), "top": y, "bottom": _game._fall_limit(edge + dir * 8.0)})


func _merge_spans() -> void:
	spans.sort_custom(func(p, q): return p.a < q.a)
	var merged: Array = []
	for s in spans:
		if not merged.is_empty() and s.a <= merged.back().b and absf(s.top - merged.back().top) < 140.0:
			var m: Dictionary = merged.back()
			m.b = maxf(m.b, s.b)
			m.top = minf(m.top, s.top)
			m.bottom = maxf(m.bottom, s.bottom)
		else:
			merged.append(s.duplicate())
	spans = merged


func lethal_lip_near(p: Vector2, r: float) -> bool:
	for l in lips:
		if absf(l.x - p.x) <= r and absf(l.y - p.y) <= 24.0:
			return true
	return false


func _process(_delta: float) -> void:
	if visible and not lips.is_empty():
		queue_redraw()


func _draw() -> void:
	if lips.is_empty() or _game == null:
		return
	var view: Rect2 = _game.view_rect.grow(32.0)
	var t := Time.get_ticks_msec() / 1000.0
	for s in spans:
		if s.b < view.position.x or s.a > view.end.x:
			continue
		_draw_abyss(s)
	for l in lips:
		if view.has_point(Vector2(l.x, l.y)):
			_draw_lip(l, t)


# Dithered bands deepen toward the kill line so the void reads as bottomless, not as a dark floor.
func _draw_abyss(s: Dictionary) -> void:
	var a := floorf(s.a)
	var w := ceilf(s.b) - a
	var top := floorf(s.top) + 12.0
	var depth: float = s.bottom - top
	if depth <= 8.0:
		return
	var band_h := floorf(depth / BANDS.size())
	for i in BANDS.size():
		var y0 := top + band_h * i
		draw_rect(Rect2(a, y0 + 2.0, w, band_h - 2.0 if i < BANDS.size() - 1 else s.bottom - y0 - 2.0), Color(SHADE, BANDS[i]))
		var prev: float = BANDS[i - 1] if i > 0 else 0.0
		var px := a + float(i % 2) * 2.0
		while px < a + w:
			draw_rect(Rect2(px, y0, 2.0, 2.0), Color(SHADE, BANDS[i]))
			draw_rect(Rect2(px + 2.0, y0, 2.0, 2.0), Color(SHADE, prev))
			px += 4.0


# Worn, paling edge pixels on the lip, plus grit that trickles over it and vanishes into the dark.
func _draw_lip(l: Dictionary, t: float) -> void:
	var x := floorf(l.x)
	var y := floorf(l.y)
	var dir: float = l.dir
	var inner := -1.0 if dir > 0 else 0.0
	for k in 6:
		var px := x + inner - dir * (1.0 + k * 2.0)
		draw_rect(Rect2(px, y - 1.0, 1.0, 1.0), Color(DUST, 0.85 - k * 0.12))
	draw_rect(Rect2(x + inner - dir * 4.0 - (1.0 if dir > 0 else 0.0), y - 3.0, 2.0, 2.0), Color(DUST.darkened(0.25), 0.8))
	draw_rect(Rect2(x + inner, y + 1.0, 1.0, 4.0), Color(SHADE, 0.7))
	draw_rect(Rect2(x + inner - dir, y + 4.0, 1.0, 3.0), Color(SHADE, 0.5))
	var seed_off := fposmod(l.x * 0.0137, 1.0)
	for g in 3:
		var ph := fposmod(t * 0.5 + seed_off + g * 0.33, 1.0)
		if ph > 0.6:
			continue
		var k := ph / 0.6
		var gx := x + dir * (1.0 + 4.0 * k + g)
		var gy := y + 1.0 + 80.0 * k * k
		draw_rect(Rect2(floorf(gx), floorf(gy), 1.0, 1.0 + float(g == 0)), Color(DUST, 0.85 * (1.0 - k)))
