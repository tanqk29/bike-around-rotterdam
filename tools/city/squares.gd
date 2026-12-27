extends RefCounted
## Fills the big squares and quays: markets, tram stops, bike racks and small lamps.
## build_city.gd calls build() before it draws the trees, lamps and bikes, so this can add more of them.
## Everything first asks if a spot is free, and then marks it as taken.

const Shape := preload("shape.gd")
## Name, middle (x, z), direction of the lanes, half the length, lanes, most stalls.
const MARKETS := [
	["Binnenrotte", Vector2(176, -988), Vector2(0.66, 0.75), 80.0, 3, 54],
	["Schouwburgplein", Vector2(-738, -962), Vector2(0.3, 0.95), 45.0, 2, 16],
	["Leuvehaven", Vector2(-101, -565), Vector2(0.96, -0.27), 28.0, 2, 12],
	["Erasmusbrug", Vector2(-118, 262), Vector2(0.45, 0.89), 40.0, 2, 14],
	["Wilhelminapier", Vector2(60, 884), Vector2(0.8, -0.6), 40.0, 2, 14],
	["Rijnhaven", Vector2(606, 812), Vector2(0.85, 0.53), 45.0, 2, 16],
]
const GOODS := ["FRUIT", "BLOEMEN", "KAAS", "VIS", "BROOD", "KLEDING"]
const CANVAS := [Color(0.62, 0.13, 0.1), Color(0.14, 0.36, 0.24), Color(0.13, 0.25, 0.45), Color(0.72, 0.47, 0.1), Color(0.42, 0.15, 0.25)]
const LANE := 5.2 ## Room between two rows of stalls, in metres.
const IRON := Color(0.1, 0.11, 0.11)
const STEEL := Color(0.5, 0.53, 0.54)
const WHITE := Color(0.82, 0.79, 0.7)
const WOOD := Color(0.36, 0.24, 0.15)

var b # The city builder.
var rng := RandomNumberGenerator.new()
var walked := {} # Map square of 10 m -> people walk or ride here.


func build(builder: Object) -> void:
	b = builder; rng.seed = 77; b._is_clear(Vector2.ZERO, {}) # Looks at the whole city once.
	_block_landmarks()
	for w in b.data.sidewalks:
		for i in range(0, w.size() - 1, 2): walked[_square(Vector2(w[i], w[i + 1]))] = true
	for q in b.data.spots: walked[_square(Vector2(q[0], q[2]))] = true
	_markets(); _stops(); _islands(); _quays(); _hoops_and_sheds()
	b.walks.clear() # The markets added walks, so the builder has to look at them again.


func _square(at: Vector2) -> Vector2i: return Vector2i((at / 10.0).floor())
func _is_busy(at: Vector2, reach: int) -> bool:
	for x in range(-reach, reach + 1):
		for y in range(-reach, reach + 1):
			if walked.has(_square(at) + Vector2i(x, y)): return true
	return false
func _take(at: Vector2, room: float) -> void: b._know("thing", at, room)
func _place(at: Vector2, out: Vector2) -> Transform3D: # Stands at "at" and looks towards "out".
	var z := Vector3(out.x, 0, out.y); return Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), Vector3(at.x, 0, at.y))
func _post(at: Vector2, look: Vector2) -> void: b.posts.append([snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(atan2(-look.x, -look.y), 0.01)])
func _light(at: Vector3, reach: float) -> void: b.lights.append([snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(at.z, 0.1), 1.0, 0.64, 0.32, reach])
func _spread(n: String, mesh: Mesh, mat: Material, list: Array, hide: float, shadow := false) -> void:
	b._scatter(n, mesh, mat, list, func(q) -> Transform3D: return q[0], func(q) -> Color: return q[1] if q.size() > 1 else Color.WHITE, hide, shadow)


## The market hall, the cube houses and the feet of the big bridges are not on the ground map.
func _block_landmarks() -> void:
	if b.data.marks.has("markthal"):
		var hall: PackedVector2Array = PackedVector2Array(b.data.marks.markthal.map(func(q) -> Vector2: return Vector2(q[0], q[1]))); var box: Rect2 = b._box_of(hall)
		for x in range(int(box.position.x), int(box.end.x), 6):
			for y in range(int(box.position.y), int(box.end.y), 6):
				if Geometry2D.is_point_in_polygon(Vector2(x, y), hall): _take(Vector2(x, y), 10.0)
	for q in b.data.marks.cubes: _take(Vector2(q[0], q[1]), 6.0)
	for q in [Vector2(167, 413), Vector2(222, 451), Vector2(862, -368), Vector2(702, -590)]: _take(q, 30.0)


# ------------------------------------------------------------------ markets
func _markets() -> void:
	var stalls := []; for i in GOODS.size(): stalls.append([])
	var strings := []; var counts := {}
	for m in MARKETS:
		var u: Vector2 = m[2].normalized(); var v := u.orthogonal(); var here := []; var count := 0
		# Starts in the middle and grows outwards, until there are enough stalls.
		for step in int(m[3] / 4.7) * 2 + 1:
			var i := ceili(step / 2.0) * (1 if step % 2 else -1)
			for lane in m[4]: # A lane, a row of stalls, room for the sellers, the next row, the next lane.
				var both := 0; var at_lane: Vector2 = m[1] + v * (lane - (m[4] - 1) / 2.0) * (LANE + 7.0) + u * i * 4.7
				for side: float in [-1.0, 1.0]:
					var at := at_lane + v * side * (LANE / 2.0 + 1.2)
					if count >= m[5] or rng.randf() < 0.08 or b._surface_at(at) != 0 or not _fits(at, u, 1.7): continue
					var t := _place(at, -v * side); var kind := rng.randi() % GOODS.size()
					stalls[kind].append([t, CANVAS[rng.randi() % CANVAS.size()]]); here.append(at); count += 1; both += 1
					b._hit_box(t * Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0.6)), Vector3(3.8, 0.9, 1.1))
					for x in [-1.95, 1.95]: b._hit_box(t * Transform3D(Basis.IDENTITY, Vector3(x, 1.2, -1.1)), Vector3(0.1, 2.4, 0.1))
					_post(at + v * side * 0.55 + u * rng.randf_range(-1.0, 1.0), -v * side)
					if rng.randf() < 0.55: _post(at - v * side * 1.6 + u * rng.randf_range(-1.2, 1.2), v * side)
				if both == 2:
					strings.append([_place(at_lane, u)])
					if i % 2 == 0: _light(Vector3(at_lane.x, 2.7, at_lane.y), 10.0)
		if count > 0:
			var long := 0.0
			for at in here: long = maxf(long, absf((at - m[1]).dot(u)) + 16.0)
			for lane in m[4]: var middle: Vector2 = m[1] + v * (lane - (m[4] - 1) / 2.0) * (LANE + 7.0); _lane(middle - u * long, middle + u * long)
		for at in here: _take(at, 3.6)
		b.walks.clear() # So no bike rack ends up in a lane.
		for i in 3: _rack(_near(m[1], m[3] + 12.0, u), u, 12)
		counts[m[0]] = count
	for i in GOODS.size():
		var plain: Array = stalls[i].map(func(q) -> Array: return [q[0]]) # Only the canvas gets a colour.
		_spread("Stalls", _stall(), b.mats.paint, plain, 230.0, true)
		_spread("Canvas", _canvas(), b.mats.paint, stalls[i], 230.0, true)
		_spread("Goods", _goods(i), b.mats.paint, plain, 75.0)
		_spread("StallSigns", b._letters(GOODS[i], 0.24), b.mats.glow, stalls[i].map(func(q) -> Array: return [q[0] * Transform3D(Basis.IDENTITY, Vector3(0, 2.26, 1.6))]), 70.0)
	_spread("Strings", _string(), b.mats.paint, strings, 130.0)
	print("market stalls ", counts)
## Is there room for something 2 x "half" long and about 3 metres deep?
func _fits(at: Vector2, u: Vector2, half: float) -> bool: return b._is_free(at - u * half) and b._is_free(at + u * half) and b._is_clear(at, {lamp = 1.6})
## A walk for the crowd, cut in pieces where something stands in the way.
func _lane(from: Vector2, to: Vector2) -> void:
	var part := []; var steps := int(from.distance_to(to) / 3.0)
	for i in steps + 1:
		var p := from.lerp(to, float(i) / steps); var good: bool = b._surface_at(p) in [0, 5, 6]
		for x in [-1.2, 1.2]: good = good and b._surface_at(p + Vector2(x, 0)) in [0, 5, 6] and b._surface_at(p + Vector2(0, x)) in [0, 5, 6]
		good = good and b._is_clear(p, {tree = 1.3, thing = 0.0, lamp = 1.1, car = 3.0, bike = 1.5, wall = 1.1, shop = 5.0})
		if good: part.append_array([snappedf(p.x, 0.01), snappedf(p.y, 0.01)])
		if not good or i == steps:
			if part.size() >= 16: b.data.sidewalks.append(part); b._know_walk(part)
			part = []
func _stall() -> ArrayMesh:
	var s := Shape.new()
	for x in [-1.95, 1.95]:
		s.tube(Vector3(x, 0, -1.1), Vector3(x, 2.75, -1.1), 0.03, STEEL); s.tube(Vector3(x, 0, 1.1), Vector3(x, 2.45, 1.1), 0.03, STEEL); s.tube(Vector3(x, 2.75, -1.1), Vector3(x, 2.45, 1.1), 0.025, STEEL)
	s.box(Vector3(0, 0.83, 0.6), Vector3(3.8, 0.05, 1.1), WOOD); s.box(Vector3(0, 0.5, 1.13), Vector3(3.8, 0.66, 0.02), Color(0.13, 0.2, 0.16)) # Table and its cloth.
	for x in [-1.8, 1.8]: s.box(Vector3(x, 0.41, 0.15), Vector3(0.06, 0.82, 0.06), WOOD)
	for i in 4: s.box(Vector3(-1.35 + i * 0.75, 0.18 + (i % 2) * 0.02, 0.45), Vector3(0.6, 0.34, 0.45), WOOD * 1.3)
	for i in 4: _stripe(s, i * 2 + 1, Color(WHITE, 0.8)) # 0.8 = glows a little at night, from the lamps under it.
	for x in [-1.1, 1.1]: s.box(Vector3(x, 2.36, 0.5), Vector3(0.09, 0.1, 0.09), Color(1.0, 0.76, 0.45, 0.5))
	return s.done()
func _canvas() -> ArrayMesh:
	var s := Shape.new()
	for i in 5: _stripe(s, i * 2, Color(1, 1, 1, 0.8))
	return s.done()
func _stripe(s, i: int, c: Color) -> void: # One of the nine stripes of the roof, with a flap at the front.
	var x := -2.0 + i * 0.5; s.base = Transform3D(Basis(Vector3.RIGHT, 0.135), Vector3(x, 2.6, 0.1)); s.box(Vector3.ZERO, Vector3(0.5, 0.025, 2.9), c); s.base = Transform3D.IDENTITY
	s.box(Vector3(x, 2.27, 1.54), Vector3(0.5, 0.27, 0.02), c)
func _goods(kind: int) -> ArrayMesh:
	var s := Shape.new(); var top := 0.86
	match kind:
		0: # Fruit in tilted crates.
			var hues := [Color(0.72, 0.12, 0.08), Color(0.85, 0.45, 0.06), Color(0.4, 0.55, 0.12), Color(0.85, 0.7, 0.12), Color(0.35, 0.1, 0.22), Color(0.7, 0.2, 0.12)]
			for i in 12:
				s.base = Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(-1.55 + (i % 6) * 0.62, top + 0.1 + (0.12 if i < 6 else 0.0), 0.32 if i < 6 else 0.82)); s.box(Vector3.ZERO, Vector3(0.56, 0.14, 0.44), WOOD * 1.5)
				for j in 12: var p := Vector3(-0.2 + (j % 4) * 0.13, 0.05, -0.13 + floorf(j / 4.0) * 0.13); s.tube(p, p + Vector3.UP * 0.09, 0.066, hues[(i * 5) % 6] * rng.randf_range(0.85, 1.1), 5, 0.035)
		1: # Flowers in buckets.
			for i in 14:
				var p := Vector3(-1.65 + (i % 7) * 0.55, top if i < 7 else 0.0, 0.5 if i < 7 else 1.42); var hue := Color.from_hsv([0.95, 0.12, 0.0, 0.78, 0.08, 0.9, 0.15][i * 3 % 7], 0.65 if i % 4 else 0.08, 0.85); s.tube(p, p + Vector3.UP * 0.26, 0.11, Color(0.16, 0.17, 0.17), 8, 0.14)
				for j in 9: var top_at := p + Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.42, 0.62), rng.randf_range(-0.18, 0.18)); s.tube(p + Vector3.UP * 0.2, top_at, 0.02, Color(0.14, 0.26, 0.1), 3); s.tube(top_at - Vector3.UP * 0.03, top_at + Vector3.UP * 0.05, 0.035, hue, 5, 0.07)
		2: # Wheels of cheese.
			for i in 7:
				for j in 1 + (i * 2) % 3: var p := Vector3(-1.6 + i * 0.53, top + j * 0.13, 0.4); s.tube(p, p + Vector3.UP * 0.12, 0.22, [Color(0.85, 0.6, 0.16), Color(0.72, 0.42, 0.1), Color(0.6, 0.12, 0.08)][(i + j) % 3], 14, 0.21)
				s.box(Vector3(-1.6 + i * 0.53, top + 0.06, 0.88), Vector3(0.3, 0.11, 0.2), Color(0.9, 0.72, 0.3), 0.9)
		3: # Fish on ice, and a pan for kibbeling.
			s.box(Vector3(-0.5, top + 0.06, 0.62), Vector3(2.6, 0.12, 0.95), Color(0.75, 0.82, 0.85))
			for i in 30:
				var p := Vector3(-1.68 + (i % 15) * 0.165, top + 0.14, 0.38 if i < 15 else 0.84); var c: Color = [Color(0.42, 0.48, 0.52), Color(0.72, 0.36, 0.25), Color(0.6, 0.62, 0.6)][int((i % 15) / 5.0)]
				s.tube(p + Vector3(0, 0, -0.17), p + Vector3(0, 0, -0.04), 0.012, c, 6, 0.042); s.tube(p + Vector3(0, 0, -0.04), p + Vector3(0, 0, 0.12), 0.042, c, 6, 0.02); s.box(p + Vector3(0, 0, -0.2), Vector3(0.09, 0.012, 0.06), c * 0.8, 0.8)
			s.tube(Vector3(1.35, top, 0.6), Vector3(1.35, top + 0.2, 0.6), 0.3, STEEL, 14, 0.36); s.tube(Vector3(1.35, top + 0.17, 0.6), Vector3(1.35, top + 0.21, 0.6), 0.31, Color(0.7, 0.42, 0.12), 14)
		4: # Bread and stroopwafels.
			for i in 18: var p := Vector3(-1.6 + (i % 9) * 0.4, top + 0.08 + (0.1 if i < 9 else 0.0), 0.35 if i < 9 else 0.8); s.tube(p + Vector3(-0.13, 0, 0), p, 0.05, Color(0.5, 0.28, 0.1) * rng.randf_range(0.8, 1.25), 6, 0.09); s.tube(p, p + Vector3(0.13, 0, 0), 0.09, Color(0.5, 0.28, 0.1) * rng.randf_range(0.8, 1.25), 6, 0.05)
			s.box(Vector3(0, top + 0.07, 0.35), Vector3(3.6, 0.12, 0.4), WOOD * 1.3)
		5: # Clothes on a rail, and folded.
			s.tube(Vector3(-1.9, 2.0, 0.3), Vector3(1.9, 2.0, 0.3), 0.015, STEEL)
			for i in 17: s.box(Vector3(-1.7 + i * 0.21, 1.62, 0.3), Vector3(0.07, 0.72, 0.42), CANVAS[(i * 3) % 5].lerp(Color(0.5, 0.5, 0.5), rng.randf_range(0.1, 0.7)), 0.8)
			for i in 6: s.box(Vector3(-1.5 + i * 0.6, top + 0.08, 0.8), Vector3(0.42, 0.16, 0.36), CANVAS[(i * 2 + 1) % 5].lerp(Color(0.7, 0.68, 0.62), 0.35), 0.95)
	return s.done()
func _string() -> ArrayMesh: # Little lamps across the lane, from roof to roof.
	var s := Shape.new(); var wide := LANE - 0.5; var last := Vector3.ZERO
	for i in 11:
		var x := -0.5 + i / 10.0; var p := Vector3(x * wide, 2.95 - 0.38 * (1.0 - 4.0 * x * x), 0)
		if i > 0: s.tube(last, p, 0.008, IRON, 3)
		if i > 0 and i < 10: s.box(p + Vector3.DOWN * 0.07, Vector3(0.07, 0.1, 0.07), Color(1.0, 0.74, 0.42, 0.5), 0.6)
		last = p
	for x in [-0.5, 0.5]: s.tube(Vector3(x * wide, 2.4, 0), Vector3(x * wide, 2.95, 0), 0.02, STEEL)
	return s.done()


# ------------------------------------------------------------------ tram stops
func _stops() -> void:
	var shelters := []; var poles := []; var edges := []; var names := {}
	for q in b.data.stops:
		var at := Vector2(q.x, q.z); var away := Vector2(q.nx, q.nz); var u := away.orthogonal(); var found := Vector2.INF
		for off: float in [0.0, 3.0, -3.0, 6.0, -6.0, 9.0, -9.0, 12.0, -12.0, 15.0, -15.0, 18.0, -18.0]: # The first place along the platform where a shelter fits.
			for back: float in [0.7, 1.3, 2.0, 2.8]:
				var p := at + u * off + away * back
				if found == Vector2.INF and absf(off) < q.long / 2 - 2.5 and _room(p, u, 2.4, 0.9): found = p
		for i in int(q.long / 2.0): # The white edge along the rails.
			var p: Vector2 = at + u * (i * 2.0 - q.long / 2 + 1.0) - away * 0.3
			if b._surface_at(p) == 0: edges.append([_place(p, -away)])
		if found == Vector2.INF: # No room for a shelter: then only the sign.
			for off: float in [0.0, 4.0, -4.0, 8.0, -8.0, 12.0, -12.0]:
				if found == Vector2.INF and _room(at + u * off + away * 0.6, u, 0.2, 0.2): found = at + u * off + away * 0.6; _sign(found, u, poles)
			continue
		var t := _place(found, -away); shelters.append([t]); _take(found, 4.2); var sign_at := found + u * 4.0 - away * 0.4
		if _room(sign_at, u, 0.2, 0.2): _sign(sign_at, u, poles)
		names.get_or_add(q.name, []).append([t * Transform3D(Basis.IDENTITY, Vector3(-0.3, 2.42, 0.9))])
		b._hit_box(t * Transform3D(Basis.IDENTITY, Vector3(0, 1.1, -0.72)), Vector3(4.8, 2.2, 0.1)); b._hit_box(t * Transform3D(Basis.IDENTITY, Vector3(2.35, 1.1, -0.1)), Vector3(0.16, 2.2, 1.3))
		_light(Vector3(found.x, 2.2, found.y), 7.0)
		for i in 2 + rng.randi() % 3: _post(found + u * (-1.8 + i * 1.15 + rng.randf_range(-0.2, 0.2)) - away * rng.randf_range(0.1, 1.0), (-away + u * rng.randf_range(-0.7, 0.7)).normalized())
		_rack(_near(found + away * 5.0, 22.0, u), u, 8)
	_spread("Shelters", _shelter(), b.mats.paint, shelters, 230.0, true)
	var glass := StandardMaterial3D.new(); glass.albedo_color = Color(0.55, 0.66, 0.68, 0.16); glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; glass.cull_mode = BaseMaterial3D.CULL_DISABLED; glass.roughness = 0.1; b._keep("glass", glass)
	var panes := Shape.new(); panes.quad(Vector3(-2.35, 2.2, -0.72), Vector3(2.35, 2.2, -0.72), Vector3(2.35, 0.2, -0.72), Vector3(-2.35, 0.2, -0.72), Color.WHITE)
	_spread("ShelterGlass", panes.done(), glass, shelters, 90.0)
	for n in names: _spread("StopName", b._letters(n, 0.2), b.mats.glow, names[n], 80.0)
	_spread("StopSigns", _stop_sign(), b.mats.paint, poles, 160.0)
	var line := Shape.new(); line.box(Vector3(0, 0.005, 0), Vector3(2.0, 0.03, 0.14), WHITE); line.box(Vector3(0, 0.005, -0.4), Vector3(1.94, 0.025, 0.3), Color(0.6, 0.58, 0.52)); _spread("PlatformEdges", line.done(), b.mats.paint, edges, 90.0)
	print("tram stops ", b.data.stops.size(), ", shelters ", shelters.size(), ", signs ", poles.size())
func _sign(at: Vector2, u: Vector2, poles: Array) -> void:
	poles.append([_place(at, u)]); _take(at, 1.5); b._hit_box(_place(at, u) * Transform3D(Basis.IDENTITY, Vector3.UP), Vector3(0.12, 2, 0.12))
## Like _is_free, but a tram stop may stand closer to the road and to the walks.
func _room(at: Vector2, u: Vector2, half: float, deep: float) -> bool:
	for i in [-1.0, 0.0, 1.0]:
		for j in [-1.0, 1.0]:
			var p: Vector2 = at + u * half * i + u.orthogonal() * deep * j
			if not b._surface_at(p) in [0, 5]: return false
			if not b._is_clear(p, {spot = 2.4, tree = 0.8, lamp = 0.7, car = 3.0, bike = 1.2, wall = 0.8, shop = 9.0, customer = 3.5, rail = 1.5, walk = 0.9, thing = 0.0}): return false
	return true
func _shelter() -> ArrayMesh:
	var s := Shape.new(); var dark := Color(0.16, 0.18, 0.19)
	s.box(Vector3(0, 2.42, 0), Vector3(5.0, 0.1, 1.7), dark); s.box(Vector3(0, 2.42, 0.84), Vector3(5.0, 0.3, 0.03), dark); s.box(Vector3(0, 2.355, 0), Vector3(4.2, 0.03, 0.12), Color(0.95, 0.9, 0.78, 0.5))
	for x in [-2.38, 0.0, 2.38]: s.box(Vector3(x, 1.2, -0.72), Vector3(0.07, 2.4, 0.07), dark)
	s.box(Vector3(-2.38, 1.2, 0.5), Vector3(0.07, 2.4, 0.07), dark); s.box(Vector3(0, 0.2, -0.72), Vector3(4.7, 0.05, 0.05), dark)
	s.box(Vector3(-0.6, 0.46, -0.42), Vector3(2.6, 0.05, 0.36), WOOD)
	for x in [-1.7, 0.5]: s.box(Vector3(x, 0.22, -0.42), Vector3(0.06, 0.44, 0.3), dark)
	s.box(Vector3(2.38, 1.15, -0.1), Vector3(0.14, 2.1, 1.3), dark) # The poster, lit from inside.
	for side: float in [-1.0, 1.0]:
		s.box(Vector3(2.38 + side * 0.075, 1.2, -0.1), Vector3(0.01, 1.8, 1.1), Color(0.42, 0.5, 0.52, 0.5)); s.box(Vector3(2.38 + side * 0.083, 0.75, -0.1), Vector3(0.01, 0.6, 1.1), Color(0.55, 0.16, 0.1, 0.5)); s.box(Vector3(2.38 + side * 0.083, 1.5, -0.1), Vector3(0.01, 0.42, 0.42), Color(0.75, 0.6, 0.25, 0.5))
	return s.done()
func _stop_sign() -> ArrayMesh:
	var s := Shape.new(); s.tube(Vector3.ZERO, Vector3(0, 3.0, 0), 0.04, STEEL, 8); s.box(Vector3(0, 2.75, 0), Vector3(0.62, 0.5, 0.08), Color(0.8, 0.62, 0.08)); s.box(Vector3(0, 1.45, 0), Vector3(0.42, 0.62, 0.06), WHITE)
	for side: float in [-1.0, 1.0]: # A small tram.
		var z := side * 0.05; var ink := Color(0.05, 0.05, 0.05); s.box(Vector3(0, 2.75, z), Vector3(0.34, 0.2, 0.02), ink); s.box(Vector3(0, 2.92, z), Vector3(0.14, 0.03, 0.02), ink)
		for x in [-0.1, 0.0, 0.1]: s.box(Vector3(x, 2.78, z * 1.2), Vector3(0.07, 0.07, 0.02), Color(0.8, 0.62, 0.08))
		for x in [-0.1, 0.1]: s.box(Vector3(x, 2.63, z), Vector3(0.06, 0.05, 0.02), ink)
		for i in 6: s.box(Vector3(0, 1.65 - i * 0.08, side * 0.035), Vector3(0.32, 0.02, 0.01), ink)
	return s.done()


# ------------------------------------------------------------------ bikes
## The free spot closest to "at" where a bike rack fits.
func _near(at: Vector2, far: float, u: Vector2) -> Vector2:
	for ring in range(0, int(far / 3.0)):
		for i in maxi(1, ring * 4):
			var p := at + Vector2.from_angle(TAU * i / maxi(1, ring * 4)) * ring * 3.0
			if b._surface_at(p) == 0 and _fits(p, u, 2.6): return p
	return Vector2.INF
func _rack(at: Vector2, u: Vector2, many: int) -> void: # Almost every place in the rack is taken.
	if at == Vector2.INF: return
	for i in many:
		var p := at + u * (i - (many - 1) / 2.0) * 0.58; var yaw := atan2(u.orthogonal().x, u.orthogonal().y) + (PI if i % 3 == 0 else 0.0)
		b.data.hoops.append([p.x, p.y, yaw])
		if rng.randf() < 0.88: b.data.bikes.append([p.x, p.y, yaw + rng.randf_range(-0.09, 0.09), rng.randi() % 6])
	_take(at, many * 0.29 + 1.8)
func _hoops_and_sheds() -> void:
	var s := Shape.new(); var x := 0.27
	s.tube(Vector3(x, 0, -0.35), Vector3(x, 0.72, -0.35), 0.024, STEEL, 6); s.tube(Vector3(x, 0, 0.35), Vector3(x, 0.72, 0.35), 0.024, STEEL, 6); s.tube(Vector3(x, 0.72, -0.37), Vector3(x, 0.72, 0.37), 0.024, STEEL, 6)
	_spread("Hoops", s.done(), b.mats.paint, b.data.hoops.map(func(q) -> Array: return [Transform3D(Basis(Vector3.UP, q[2]), Vector3(q[0], 0, q[1]))]), 85.0)
	# A "fietstrommel": the round green box where neighbours keep their bikes.
	s = Shape.new(); var green := Color(0.1, 0.2, 0.15); var ring := []
	for i in 9: var an := PI * i / 8.0; ring.append(Vector2(-cos(an) * 1.0, 0.12 + sin(an) ** 0.8 * 1.25))
	for i in 8:
		var p: Vector2 = ring[i]; var q: Vector2 = ring[i + 1]; s.quad(Vector3(-1.25, p.y, p.x), Vector3(-1.25, q.y, q.x), Vector3(1.25, q.y, q.x), Vector3(1.25, p.y, p.x), green * (1.15 if i % 2 else 1.0))
		s.tri(Vector3(1.25, 0.12, 0), Vector3(1.25, p.y, p.x), Vector3(1.25, q.y, q.x), green * 0.8); s.tri(Vector3(-1.25, 0.12, 0), Vector3(-1.25, q.y, q.x), Vector3(-1.25, p.y, p.x), green * 0.8)
	s.box(Vector3(0, 0.07, 0), Vector3(2.6, 0.14, 2.1), IRON); s.box(Vector3(0, 0.75, 0.93), Vector3(0.3, 0.05, 0.06), STEEL)
	var sheds := []
	for q in b.data.sheds:
		var at := Vector2(q[0], q[1]); var u := Vector2(sin(q[2]), cos(q[2])); var spot := Vector2.INF
		for off: float in [0.0, 3.0, -3.0, 6.0, -6.0, 9.0, -9.0, 12.0, -12.0]:
			for side: float in [0.0, 1.5, -1.5, 3.0, -3.0, 4.5, -4.5]:
				var p: Vector2 = at + u * off + u.orthogonal() * side
				if spot == Vector2.INF and _room(p, u, 1.5, 1.2): spot = p
		if spot == Vector2.INF: continue
		var t := _place(spot, u.orthogonal()); sheds.append([t]); _take(spot, 2.5); b._hit_box(t * Transform3D(Basis.IDENTITY, Vector3(0, 0.6, 0)), Vector3(2.5, 1.2, 1.7))
	_spread("BikeSheds", s.done(), b.mats.paint, sheds, 160.0, true)
	print("bikes ", b.data.bikes.size(), ", hoops ", b.data.hoops.size(), ", sheds ", sheds.size())


# ------------------------------------------------------------------ empty squares and quays
## Every 24 metres of empty square gets a tree with a round bench, or a lamp with a bench.
func _islands() -> void:
	var trees := []; var seats := []; var lamps := 0; var done: Array[Vector2] = []; var bounds: Array = b.data.bounds
	for x in range(int(bounds[0]) + 12, int(bounds[1]) - 12, 6):
		for y in range(int(bounds[2]) + 12, int(bounds[3]) - 12, 6):
			var at := Vector2(x, y) + Vector2(rng.randf_range(-2, 2), rng.randf_range(-2, 2))
			if b._surface_at(at) != 0 or not _is_busy(at, 1): continue
			var open := true
			for i in 8: open = open and b._surface_at(at + Vector2.from_angle(TAU * i / 8.0) * 7.0) == 0
			if not open or done.any(func(q) -> bool: return q.distance_to(at) < 24.0) or not b._is_free(at): continue
			_take(at, 6.0); done.append(at)
			var u := Vector2.from_angle(rng.randf() * TAU)
			if rng.randf() < 0.6:
				trees.append([_place(at, u)]); b.data.trees.append([at.x, at.y, rng.randf_range(0.95, 1.2), rng.randf() * TAU, "bench"]); b._hit_box(_place(at, u) * Transform3D(Basis.IDENTITY, Vector3.UP * 0.25), Vector3(1.9, 0.5, 1.9))
			else:
				lamps += 1; b.data.lamps.append([at.x, 0.0, at.y, atan2(u.x, u.y)])
				for side: float in [-1.0, 1.0]: var p := at + u.orthogonal() * side * 2.2; seats.append([_place(p, u)]); b._hit_box(_place(p, u) * Transform3D(Basis.IDENTITY, Vector3.UP * 0.25), Vector3(2.0, 0.5, 0.5))
	var s := Shape.new(); s.tube(Vector3.ZERO, Vector3(0, 0.4, 0), 1.0, Color(0.42, 0.41, 0.38), 16); s.tube(Vector3(0, 0.4, 0), Vector3(0, 0.46, 0), 1.12, WOOD, 16); s.tube(Vector3(0, 0.44, 0), Vector3(0, 0.6, 0), 0.62, Color(0.36, 0.36, 0.34), 16); s.tube(Vector3(0, 0.55, 0), Vector3(0, 0.62, 0), 0.55, Color(0.1, 0.07, 0.05), 12)
	for i in 30: var p := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(0.2, 0.5) + Vector3.UP * 0.6; s.tube(p, p + Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0.15, 0.4), rng.randf_range(-0.12, 0.12)), 0.05, Color(0.13, 0.2, 0.08) * rng.randf_range(0.8, 1.7), 4, 0.01)
	_spread("RoundBenches", s.done(), b.mats.paint, trees, 130.0, true)
	_spread("LongBenches", _bench(), b.mats.paint, seats, 100.0, true)
	print("islands ", trees.size(), " trees, ", lamps, " lamps")
func _bench() -> ArrayMesh:
	var s := Shape.new()
	for i in 5: s.box(Vector3(0, 0.46, -0.2 + i * 0.1), Vector3(2.0, 0.05, 0.08), WOOD)
	for x in [-0.7, 0.7]: s.box(Vector3(x, 0.22, 0), Vector3(0.35, 0.44, 0.4), Color(0.42, 0.41, 0.38))
	return s.done()
## Along the water: low lamps, iron bollards for ships, and benches with a view.
func _quays() -> void:
	var lamps := []; var bollards := []; var seats := []
	for ring in b.data.water + b.data.islands:
		var p: PackedVector2Array = b._poly(ring); var gone := 0.0; var count := 0
		for i in p.size():
			var from := p[i]; var to := p[(i + 1) % p.size()]; var along := (to - from).normalized(); var far := from.distance_to(to); var on := 7.0 - gone
			while on < far:
				var edge := from + along * on; on += 7.0; count += 1; var land := along.orthogonal()
				if b._surface_at(edge + land * 2.0) == 1: land = -land
				if not b._surface_at(edge + land * 1.6) in [0, 5, 6] or b._surface_at(edge + land * 4.5) in [1, 4, 7] or b._surface_at(edge - land * 3.0) != 1 or not _is_busy(edge, 1): continue
				match count % 4:
					0, 2:
						var at := edge + land * 1.0
						if _quay_free(at): lamps.append([_place(at, -land)]); _take(at, 2.0); b._hit_box(_place(at, land) * Transform3D(Basis.IDENTITY, Vector3.UP * 0.45), Vector3(0.18, 0.9, 0.18))
					1:
						var at := edge + land * 0.8
						if _quay_free(at): bollards.append([_place(at, -land)]); _take(at, 2.0); b._hit_box(_place(at, land) * Transform3D(Basis.IDENTITY, Vector3.UP * 0.25), Vector3(0.4, 0.5, 0.4))
					3:
						var at := edge + land * 2.2
						if _quay_free(at) and b._surface_at(at) == 0 and b._surface_at(at + along * 1.5) == 0 and b._surface_at(at - along * 1.5) == 0: seats.append([_place(at, -land)]); _take(at, 2.5); b._hit_box(_place(at, land) * Transform3D(Basis.IDENTITY, Vector3.UP * 0.25), Vector3(2.0, 0.5, 0.5))
			gone = far - (on - 7.0)
	var s := Shape.new(); s.tube(Vector3.ZERO, Vector3(0, 0.72, 0), 0.075, IRON, 10); s.tube(Vector3(0, 0.72, 0), Vector3(0, 0.86, 0), 0.07, Color(1.0, 0.74, 0.42, 0.5), 10); s.tube(Vector3(0, 0.86, 0), Vector3(0, 0.92, 0), 0.095, IRON, 10, 0.06)
	_spread("LowLamps", s.done(), b.mats.paint, lamps, 200.0)
	s = Shape.new(); s.tube(Vector3.ZERO, Vector3(0, 0.38, 0), 0.17, IRON, 10, 0.14); s.tube(Vector3(0, 0.38, 0), Vector3(0, 0.5, 0), 0.24, IRON, 10, 0.2); s.tube(Vector3.ZERO, Vector3(0, 0.05, 0), 0.28, IRON, 10); _spread("ShipBollards", s.done(), b.mats.paint, bollards, 100.0)
	_spread("QuayBenches", _bench(), b.mats.paint, seats, 100.0, true)
	var disc := PlaneMesh.new(); disc.size = Vector2(4.5, 4.5); _spread("LowLampPools", disc, b.mats.low_pool, lamps.map(func(q) -> Array: return [q[0].translated(Vector3.UP * 0.05)]), 180.0)
	print("quay: ", lamps.size(), " lamps, ", bollards.size(), " bollards, ", seats.size(), " benches")
func _quay_free(at: Vector2) -> bool:
	return b._is_clear(at, {tree = 1.6, car = 3.0, bike = 1.5, spot = 2.8, lamp = 1.5, customer = 3.0, wall = 1.0, rail = 2.4, walk = 1.4, thing = 0.0})
