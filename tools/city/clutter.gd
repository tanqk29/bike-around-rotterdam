extends RefCounted
## Things that people leave in the street, always in little groups: bins with bags and boxes, plants
## against the houses, bikes against a wall, boards in front of shops, traffic signs, tram wires, litter.
## build_city.gd calls build() after the furniture.
const Shape := preload("shape.gd")
const IRON := Color(0.3, 0.31, 0.32)
const GREENS := [Color(0.2, 0.3, 0.12), Color(0.27, 0.36, 0.15), Color(0.16, 0.25, 0.13), Color(0.34, 0.36, 0.16)]
var b # The city builder.
var rng := RandomNumberGenerator.new()
var lists := {} ## Name -> [[place, colour], ...]


func build(builder: Object) -> void:
	b = builder; rng.seed = 5
	_along_the_walls(); _signs(); _tram_wires()
	var made := {Bins2 = _wheelie(), Bags = _bags(), Boxes = _boxes(), Pots = _pots(false), Garden = _pots(true), Boards = _board(), Buckets = _buckets(), Cabinets = _cabinet(), Crates = _crates(), Litter = _litter()}
	for n: String in made: b._scatter(n, made[n], b.mats.paint, lists.get(n, []), func(q) -> Transform3D: return q[0], func(q) -> Color: return q[1], 38.0 if n == "Litter" else 75.0, not n in ["Litter", "Garden", "Buckets"])
	var count := {}; for n: String in lists: count[n] = lists[n].size()
	print("clutter ", count)


func _put(n: String, wall: Transform3D, along: float, out: float, turn := 0.0, color := Color.WHITE, box := Vector3.ZERO) -> bool:
	var t := wall * Transform3D(Basis(Vector3.UP, turn), Vector3(along, 0, out)); var at := Vector2(t.origin.x, t.origin.z)
	if b._surface_at(at) != 0 or not b._is_clear(at, {spot = 2.2, customer = 3.5, car = 2.3, bike = 1.1, tree = 1.2, lamp = 0.8, shop = 9.0, rail = 2.0, thing = 0.0}): return false
	if n: lists.get_or_add(n, []).append([t, color])
	if box: b._hit_box(t * Transform3D(Basis.IDENTITY, Vector3(0, box.y / 2, 0)), box)
	return true


func _along_the_walls() -> void:
	b._is_free(Vector2.ZERO) # Fills the map of where people walk.
	for w: Array in b.bottoms:
		var out: Vector3 = w[2]; out.y = 0; out = out.normalized(); var long: float = w[0].distance_to(w[1])
		if long < 4.0 or w[6] > 60.0: continue
		var wall := Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), w[0].lerp(w[1], 0.5)); wall.origin.y = 0.0; var shops: bool = b._has_shops(w); var x := -long / 2 + rng.randf_range(1.0, 5.0)
		while x < long / 2 - 1.0:
			var path := wall * Vector3(x, 0, 0.9); var spot := wall * Vector3(x, 0, 4.5)
			if b.walks.has(Vector2i(floori(path.x), floori(path.z))): x += 2.0; continue # People walk right here.
			if b._surface_at(Vector2(spot.x, spot.z)) in [1, 4]: x += 4.0; continue # Nobody comes here.
			if shops: _shop_group(wall, x)
			else: _house_group(wall, x)
			for i in rng.randi_range(0, 3): _put("Litter", wall, x + rng.randf_range(-2, 2), rng.randf_range(0.15, 2.0), rng.randf() * TAU, Color.from_hsv(rng.randf(), 0.25, rng.randf_range(0.5, 1.0)))
			x += rng.randf_range(5.0, 12.0)


func _shop_group(wall: Transform3D, x: float) -> void:
	match rng.randi() % 5:
		0, 1: _put("Boards", wall, x, 1.25, rng.randf_range(-0.5, 0.5) + (PI / 2 if rng.randf() < 0.5 else 0.0), [Color(0.3, 0.3, 0.3), Color(0.75, 0.68, 0.5), Color(0.7, 0.3, 0.22)][rng.randi() % 3], Vector3(0.6, 1, 0.5)); _put("Pots", wall, x + 0.9, 0.4)
		2: for i in 3: _put("Buckets", wall, x + i * 0.62, 0.45, 0.0)
		3: for i in rng.randi_range(1, 3): _put("Crates", wall, x + i * 0.55, 0.35, rng.randf_range(-0.2, 0.2), Color(0.7, 0.75, 0.8) if i % 2 else Color.WHITE)
		4: _bikes(wall, x, 2)


func _house_group(wall: Transform3D, x: float) -> void:
	match rng.randi() % 7:
		0, 1:
			var lids := [Color(0.5, 0.5, 0.52), Color(0.42, 0.62, 0.46), Color(0.42, 0.55, 0.85), Color(0.9, 0.62, 0.3)]
			for i in rng.randi_range(2, 4): _put("Bins2", wall, x + i * 0.68, 0.45, rng.randf_range(-0.15, 0.15), lids[rng.randi() % 4], Vector3(0.58, 1.05, 0.7))
			_put("Bags", wall, x - 0.55, 0.45, rng.randf() * TAU); if rng.randf() < 0.6: _put("Boxes", wall, x - 1.3, 0.4, rng.randf_range(-0.3, 0.3))
		2, 3: for i in rng.randi_range(1, 3): _put("Garden", wall, x + i * 1.1, 0.24, 0.0)
		4: _bikes(wall, x, rng.randi_range(2, 4))
		5: _put("Cabinets", wall, x, 0.35, 0.0, [Color(0.75, 0.8, 0.75), Color(0.85, 0.85, 0.8)][rng.randi() % 2], Vector3(1.1, 1.2, 0.4)); _put("Bags", wall, x + 1.0, 0.4, rng.randf() * TAU)
		6: for i in 2: _put("Pots", wall, x + i * 0.8, 0.35, rng.randf() * TAU)


func _bikes(wall: Transform3D, x: float, many: int) -> void: # One behind the other, against the wall.
	for i in many:
		if not _put("", wall, x + i * 0.75, 0.62): continue
		var at := wall * Vector3(x + i * 0.75, 0, 0.62); var yaw := atan2(wall.basis.x.x, wall.basis.x.z) + rng.randf_range(0.3, 0.55) + (PI if i % 2 else 0.0)
		b.data.bikes.append([at.x, at.z, yaw, rng.randi() % 6])


# ------------------------------------------------------------ the shapes
func _leaf(s: Shape, from: Vector3, way: Vector3, long: float, wide: float, c: Color) -> void:
	var side := way.cross(Vector3(0.2, 0.3, 1).normalized()).normalized() * wide; var mid := from + way * long * 0.5 + Vector3.UP * long * 0.06; var end := from + way * long - Vector3.UP * long * 0.12
	for q in [[from, mid - side, mid + side], [mid + side, mid - side, end]]: s.tri(q[0], q[1], q[2], c); s.tri(q[2], q[1], q[0], c * 0.9)
func _bush(s: Shape, at: Vector3, size: float, many: int) -> void:
	for i in many: var way := Vector3(rng.randfn(), absf(rng.randfn()) * 0.9 + 0.2, rng.randfn()).normalized(); _leaf(s, at + way * size * rng.randf_range(0.05, 0.6), (way + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.35).normalized(), size * rng.randf_range(0.3, 0.55), size * 0.07, GREENS[rng.randi() % 4] * rng.randf_range(0.7, 1.2))
func _pots(garden: bool) -> ArrayMesh:
	var s := Shape.new()
	if garden: # A row of tiles is gone: plants grow against the house.
		s.box(Vector3(0, 0.02, 0), Vector3(1.05, 0.05, 0.4), Color(0.17, 0.13, 0.1)); for x: float in [-0.35, 0.02, 0.36]: _bush(s, Vector3(x, 0.05, 0), rng.randf_range(0.35, 0.7), 34)
		for i in 14: var p := Vector3(rng.randf_range(-0.45, 0.45), rng.randf_range(0.3, 0.6), rng.randf_range(-0.1, 0.2)); s.box(p, Vector3.ONE * 0.035, [Color(0.75, 0.3, 0.4), Color(0.85, 0.8, 0.7), Color(0.6, 0.35, 0.7)][i % 3])
	else: s.tube(Vector3.ZERO, Vector3(0, 0.42, 0), 0.17, Color(0.47, 0.27, 0.2), 16, 0.23); s.tube(Vector3(0, 0.38, 0), Vector3(0, 0.44, 0), 0.245, Color(0.5, 0.3, 0.22), 16); _bush(s, Vector3(0, 0.45, 0), 0.8, 70)
	return s.done()
func _wheelie() -> ArrayMesh: # The tint colours the lid; the dark body hardly shows it.
	var s := Shape.new(); var body := Color(0.4, 0.41, 0.415); s.box(Vector3(0, 0.52, 0.02), Vector3(0.48, 0.88, 0.5), body, 1.16); s.box(Vector3(0, 0.95, 0.03), Vector3(0.58, 0.05, 0.62), body * 1.2)
	s.box(Vector3(0, 1.0, 0.0), Vector3(0.58, 0.07, 0.68), Color(0.85, 0.85, 0.85), 0.9); s.tube(Vector3(-0.24, 0.98, -0.36), Vector3(0.24, 0.98, -0.36), 0.018, body, 8); for x: float in [-0.22, 0.22]: s.tube(Vector3(x - 0.03, 0.1, -0.24), Vector3(x + 0.03, 0.1, -0.24), 0.1, Color(0.06, 0.06, 0.06), 14)
	s.box(Vector3(0.0, 0.62, 0.302), Vector3(0.2, 0.13, 0.004), Color(0.8, 0.8, 0.76)); return s.done()
func _bags() -> ArrayMesh:
	var s := Shape.new()
	for q: Array in [[Vector3(0, 0, 0), 0.3, Color(0.25, 0.25, 0.265)], [Vector3(0.42, 0, 0.16), 0.26, Color(0.55, 0.56, 0.58)], [Vector3(-0.1, 0, 0.42), 0.23, Color(0.19, 0.19, 0.2)]]:
		var rings := []
		for k in 7: # Lumpy, and tied at the top.
			var wide: float = [0.75, 1.0, 1.02, 0.85, 0.5, 0.12, 0.22][k] * q[1]; var ring := []
			for i in 11: var an := -TAU * i / 11.0; ring.append(q[0] + Vector3(cos(an) * wide * rng.randf_range(0.86, 1.1), [0.0, 0.12, 0.3, 0.46, 0.58, 0.64, 0.74][k] * q[1] * 2.2, sin(an) * wide * rng.randf_range(0.86, 1.1)))
			rings.append(ring)
		for k in 6: s.hull(rings[k], rings[k + 1], q[2], k == 5, true)
	return s.done()
func _boxes() -> ArrayMesh:
	var s := Shape.new(); var card := Color(0.62, 0.47, 0.32)
	for q: Array in [[Vector3(0, 0.17, 0), Vector3(0.5, 0.34, 0.36), 0.1], [Vector3(0.05, 0.45, -0.02), Vector3(0.36, 0.22, 0.3), -0.25], [Vector3(-0.42, 0.3, -0.12), Vector3(0.05, 0.6, 0.5), 0.35]]: s.base = Transform3D(Basis(Vector3.UP, q[2]), q[0]); s.box(Vector3.ZERO, q[1], card * rng.randf_range(0.85, 1.1)); s.box(Vector3(0, q[1].y / 2 + 0.001, 0), Vector3(q[1].x, 0.003, 0.05), Color(0.75, 0.68, 0.55))
	return s.done()
func _board() -> ArrayMesh:
	var s := Shape.new()
	for side: float in [1.0, -1.0]:
		s.base = Transform3D(Basis(Vector3.UP, 0.0 if side > 0 else PI), Vector3.ZERO) * Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(0, 0, 0.2)); s.box(Vector3(0, 0.5, 0), Vector3(0.58, 0.96, 0.025), Color(0.5, 0.36, 0.24)); s.box(Vector3(0, 0.52, 0.014), Vector3(0.5, 0.8, 0.006), Color(0.35, 0.35, 0.35))
		s.box(Vector3(0, 0.83, 0.019), Vector3(0.34, 0.07, 0.003), Color(0.95, 0.95, 0.9)); for i in 6: var l := rng.randf_range(0.16, 0.4); s.box(Vector3(-0.2 + l / 2, 0.71 - i * 0.08, 0.019), Vector3(l, 0.022, 0.003), Color(0.9, 0.9, 0.85))
	return s.done()
func _buckets() -> ArrayMesh:
	var s := Shape.new(); s.box(Vector3(0, 0.12, 0), Vector3(0.58, 0.24, 0.4), Color(0.45, 0.35, 0.24))
	for i in 4:
		var at := Vector3(-0.15 + (i % 2) * 0.3, 0.24 if i < 2 else 0.0, -0.08 if i < 2 else 0.34); s.tube(at, at + Vector3(0, 0.24, 0), 0.09, Color(0.2, 0.22, 0.21), 12, 0.115); _bush(s, at + Vector3(0, 0.22, 0), 0.3, 12)
		for k in 16: var p := at + Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0.36, 0.5), rng.randf_range(-0.12, 0.12)); var c: Color = [Color(0.8, 0.2, 0.25), Color(0.92, 0.75, 0.25), Color(0.9, 0.86, 0.82), Color(0.75, 0.4, 0.7)][i]; for t in 3: s.box(p, Vector3(0.05, 0.02, 0.05).rotated(Vector3.UP, t), c * rng.randf_range(0.8, 1.1), 0.5)
	return s.done()
func _crates() -> ArrayMesh:
	var s := Shape.new()
	for k in 3:
		var c: Color = [Color(0.1, 0.25, 0.5), Color(0.6, 0.12, 0.1), Color(0.12, 0.35, 0.2)][k]; s.base = Transform3D(Basis(Vector3.UP, rng.randf_range(-0.06, 0.06)), Vector3(0, k * 0.27, 0)); s.box(Vector3(0, 0.02, 0), Vector3(0.4, 0.03, 0.3), c)
		for y in 3: for side: float in [-1.0, 1.0]: s.box(Vector3(0, 0.05 + y * 0.09, side * 0.15), Vector3(0.41, 0.065, 0.015), c); s.box(Vector3(side * 0.2, 0.05 + y * 0.09, 0), Vector3(0.015, 0.065, 0.3), c)
	return s.done()
func _cabinet() -> ArrayMesh: # The grey-green box of the power company, full of stickers.
	var s := Shape.new(); var c := Color(0.5, 0.55, 0.5); s.box(Vector3(0, 0.05, 0), Vector3(1.06, 0.1, 0.36), Color(0.4, 0.4, 0.39)); s.box(Vector3(0, 0.6, 0), Vector3(1.1, 1.05, 0.4), c); s.box(Vector3(0, 1.15, 0), Vector3(1.16, 0.06, 0.46), c * 0.9)
	s.box(Vector3(0, 0.6, 0.201), Vector3(0.012, 1.0, 0.004), Color(0.1, 0.1, 0.1)); s.box(Vector3(0.08, 0.65, 0.21), Vector3(0.03, 0.14, 0.03), Color(0.15, 0.15, 0.15)); s.box(Vector3(-0.32, 0.95, 0.202), Vector3(0.14, 0.12, 0.004), Color(0.95, 0.8, 0.1))
	for i in 9: var p := Vector3(rng.randf_range(-0.45, 0.45), rng.randf_range(0.35, 0.95), 0.203 + i * 0.0004); s.box(p, Vector3(rng.randf_range(0.05, 0.13), rng.randf_range(0.04, 0.1), 0.002), Color.from_hsv(rng.randf(), rng.randf_range(0.2, 0.8), rng.randf_range(0.3, 0.95)))
	return s.done()
func _litter() -> ArrayMesh:
	var s := Shape.new(); s.tube(Vector3(-0.06, 0.033, 0), Vector3(0.05, 0.03, 0.03), 0.031, Color(0.9, 0.9, 0.9), 8); s.box(Vector3(0.35, 0.008, 0.2), Vector3(0.16, 0.008, 0.11), Color(0.85, 0.82, 0.75)); s.box(Vector3(-0.3, 0.02, 0.32), Vector3(0.09, 0.035, 0.07), Color(0.8, 0.78, 0.7), 0.7); return s.done()


# ------------------------------------------------------------ traffic signs and tram wires
func _signs() -> void:
	var made: Array[ArrayMesh] = [_sign(0), _sign(1), _sign(2), _sign(3)]; var spots := [[], [], [], []]; var used := []
	for i in range(1, b.data.lamps.size(), 2):
		var q: Array = b.data.lamps[i]; if q[1] > 0.1: continue
		var turn := Basis(Vector3.UP, q[3]); var at := Vector3(q[0], 0, q[2]) + turn * Vector3(2.6 if i % 4 == 1 else -2.6, 0, 0.0); var here := Vector2(at.x, at.z)
		if b._surface_at(here) != 0 or not b._is_clear(here, {spot = 1.6, customer = 3.0, car = 2.4, bike = 1.2, tree = 1.4, lamp = 1.0, shop = 9.0, wall = 1.0, rail = 1.8, thing = 0.0}) or used.any(func(u: Vector2) -> bool: return u.distance_to(here) < 38.0): continue
		used.append(here); spots[rng.randi() % 4].append([Transform3D(turn * Basis(Vector3.UP, PI / 2 if rng.randf() < 0.7 else -PI / 2), at)]); b._know("thing", here, 1.0); b._hit_box(Transform3D(Basis.IDENTITY, at + Vector3.UP), Vector3(0.09, 2, 0.09))
	for k in 4: b._scatter("RoadSigns", made[k], b.mats.paint, spots[k], func(q) -> Transform3D: return q[0], func(_q) -> Color: return Color.WHITE, 120.0)
	print("road signs ", used.size())
func _disc(s: Shape, y: float, r: float, z: float, c: Color) -> void: s.tube(Vector3(0, y, z), Vector3(0, y, z + 0.004), r, c, 28)
func _sign(kind: int) -> ArrayMesh:
	var s := Shape.new(); var blue := Color(0.05, 0.25, 0.62); var white := Color(0.92, 0.92, 0.9); var red := Color(0.75, 0.05, 0.06); s.tube(Vector3(0, 0, 0), Vector3(0, 2.75, 0), 0.03, IRON * 1.7, 10); s.tube(Vector3(0, 0, 0), Vector3(0, 0.5, 0), 0.032, Color(0.2, 0.2, 0.2), 10)
	var y := 2.45; s.tube(Vector3(0, y, 0.03), Vector3(0, y, 0.038), 0.305, Color(0.55, 0.56, 0.56), 28)
	match kind:
		0: _disc(s, y, 0.3, 0.038, white); _disc(s, y, 0.285, 0.041, red); _disc(s, y, 0.21, 0.044, blue); s.base = Transform3D(Basis(Vector3.BACK, PI / 4), Vector3(0, y, 0.049)); s.box(Vector3.ZERO, Vector3(0.46, 0.055, 0.004), red) # No parking.
		1: # Cycle path: a white bike on blue.
			_disc(s, y, 0.3, 0.038, white); _disc(s, y, 0.285, 0.041, blue); var z := 0.047
			for x: float in [-0.12, 0.12]: for i in 16: var a := TAU * i / 16; var a2 := TAU * (i + 1) / 16; s.tube(Vector3(x + cos(a) * 0.075, y - 0.05 + sin(a) * 0.075, z), Vector3(x + cos(a2) * 0.075, y - 0.05 + sin(a2) * 0.075, z), 0.007, white, 3)
			for l in [[-0.12, -0.05, -0.02, -0.05], [-0.02, -0.05, -0.05, 0.07], [-0.12, -0.05, -0.045, 0.05], [-0.045, 0.05, 0.08, 0.05], [-0.02, -0.05, 0.08, 0.05], [0.12, -0.05, 0.07, 0.1], [0.07, 0.1, 0.11, 0.1], [-0.08, 0.075, -0.02, 0.075]]: s.tube(Vector3(l[0], y + l[1], z), Vector3(l[2], y + l[3], z), 0.008, white, 4)
		2: _disc(s, y, 0.3, 0.038, white); _disc(s, y, 0.285, 0.041, red); s.box(Vector3(0, y, 0.048), Vector3(0.44, 0.1, 0.004), white) # No entry.
		3: # Parking, with a small board below.
			s.box(Vector3(0, y, 0.04), Vector3(0.6, 0.6, 0.008), white); s.box(Vector3(0, y, 0.045), Vector3(0.57, 0.57, 0.006), blue); s.box(Vector3(-0.08, y, 0.05), Vector3(0.07, 0.4, 0.004), white); for q in [[0.01, 0.165, 0.2, 0.07], [0.01, -0.005, 0.2, 0.07], [0.1, 0.08, 0.07, 0.17]]: s.box(Vector3(q[0], y + q[1], 0.05), Vector3(q[2], q[3], 0.004), white)
			s.box(Vector3(0, y - 0.45, 0.04), Vector3(0.6, 0.2, 0.008), white); s.box(Vector3(0, y - 0.42, 0.046), Vector3(0.4, 0.03, 0.003), Color(0.1, 0.1, 0.1)); s.box(Vector3(0, y - 0.48, 0.046), Vector3(0.3, 0.03, 0.003), Color(0.1, 0.1, 0.1))
	for i in 4: s.base = Transform3D(Basis(Vector3.UP, i * 2.2), Vector3(0, 1.1 + i * 0.16, 0)); s.box(Vector3(0, 0, 0.0315), Vector3(0.045, 0.06, 0.003), Color.from_hsv(rng.randf(), 0.6, 0.7)) # Stickers.
	return s.done()
func _tram_wires() -> void:
	var by := {}; var poles := []; var cable := Color(0.06, 0.06, 0.065)
	for w: Array in b.data.tracks:
		var since := 20.0
		for i in range(0, w.size() - 3, 2):
			var p := Vector2(w[i], w[i + 1]); var q := Vector2(w[i + 2], w[i + 3]); var u := p.direction_to(q); var long := p.distance_to(q); since += long
			if b._surface_at(p) in [1, 7] or b._surface_at(q) in [1, 7] or long < 0.05: continue
			var key: Vector2i = b._chunk(p.x, p.y); var o: Vector3 = b._centre(key); var s: Shape = by.get_or_add(key, Shape.new())
			s.tube(Vector3(p.x, 5.6, p.y) - o, Vector3(q.x, 5.6, q.y) - o, 0.012, cable, 3); s.tube(Vector3(p.x, 6.5, p.y) - o, Vector3(q.x, 6.5, q.y) - o, 0.009, cable, 3)
			if since < 30.0: continue
			for side: float in [2.3, -2.3, 2.8, -2.8, 3.6, -3.6, 5.2, -5.2, 6.4, -6.4]:
				var at := p + u.orthogonal() * side
				if b._surface_at(at) != 0 or not b._is_clear(at, {spot = 1.8, customer = 3.0, car = 2.4, bike = 1.2, tree = 1.4, lamp = 1.5, shop = 8.0, wall = 0.9, rail = 1.7, thing = 0.3}) or poles.any(func(z) -> bool: return z.distance_to(at) < 14.0): continue
				poles.append(at); since = 0.0; b._know("thing", at, 1.0); var foot := Vector3(at.x, 0, at.y) - o; var arm := Vector3(p.x, 6.5, p.y) - o; b._hit_box(Transform3D(Basis.IDENTITY, Vector3(at.x, 1, at.y)), Vector3(0.22, 2, 0.22))
				s.tube(foot, foot + Vector3.UP * 7.4, 0.1, IRON, 10, 0.075); s.tube(foot, foot + Vector3.UP * 0.3, 0.17, IRON, 10); s.tube(foot + Vector3.UP * 6.55, arm + Vector3(0, 0.05, 0), 0.028, IRON, 6); s.tube(foot + Vector3.UP * 7.3, arm + Vector3(0, 0.05, 0), 0.01, cable, 3); s.tube(arm, arm - Vector3.UP * 0.9, 0.012, cable, 4); break
	for key: Vector2i in by: b._add(b._chunk_node(key), "TramWires", by[key].done(), b.mats.paint, false, 260.0)
	print("tram poles ", poles.size())
