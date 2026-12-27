extends RefCounted
## Small things that make the streets look lived in: tree grates, fallen leaves, café
## lights, street name signs and waste containers. build_city.gd calls build() last.

const Shape := preload("shape.gd")
## Lights hang between the houses in these streets. Names as on the city map.
const CAFE_STREETS := ["Witte de Withstraat", "Pannekoekstraat", "Zwarte Paardenstraat"]
const IRON := Color(0.13, 0.12, 0.115)
const SIGN_BLUE := Color(0.03, 0.1, 0.32)

var b # The city builder.
var rng := RandomNumberGenerator.new()


func build(builder: Object) -> void:
	b = builder; rng.seed = 21
	_trees(); _cafe_lights(); _name_signs(); _containers()


## Around every street tree: earth with an iron grate, a soft shadow and fallen leaves.
func _trees() -> void:
	var street: Array = b.data.trees.filter(func(q) -> bool: return q.size() < 5 and b._surface_at(Vector2(q[0], q[1])) in [0, 6])
	var place := func(q) -> Transform3D: return Transform3D(Basis(Vector3.UP, q[3]), Vector3(q[0], 0, q[1]))
	var white := func(_q) -> Color: return Color.WHITE
	var s := Shape.new(); var earth := Color(0.075, 0.06, 0.045)
	s.box(Vector3(0, 0.02, 0), Vector3(1.4, 0.07, 1.4), earth)
	for side in [-0.7, 0.7]: s.box(Vector3(side, 0.03, 0), Vector3(0.05, 0.065, 1.45), IRON); s.box(Vector3(0, 0.03, side), Vector3(1.45, 0.065, 0.05), IRON)
	for i in 5: # Bars, with a hole in the middle for the trunk.
		for side in [-1.0, 1.0]: s.box(Vector3(0.3 * side + (i - 2) * 0.09 * side + 0.13 * side, 0.052, 0), Vector3(0.045, 0.022, 1.4), IRON)
	b._scatter("TreeGrates", s.done(), b.mats.paint, street, place, white, 55.0, false)
	s = Shape.new(); var colors := [Color(0.55, 0.36, 0.1), Color(0.42, 0.24, 0.07), Color(0.6, 0.46, 0.16), Color(0.3, 0.2, 0.08)]
	for i in 46:
		var at := Vector2.from_angle(rng.randf() * TAU) * (0.5 + 2.6 * sqrt(rng.randf())); var turn := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.25))
		var size := rng.randf_range(0.03, 0.055); var p := []
		for c in [[0, -1.5], [0.8, -0.2], [0, 1.2], [-0.8, -0.2]]: p.append(Vector3(at.x, 0.05, at.y) + turn * Vector3(c[0], 0, c[1]) * size)
		s.quad(p[3], p[2], p[1], p[0], colors[i % 4]); s.quad(p[0], p[1], p[2], p[3], colors[i % 4])
	b._scatter("FallenLeaves", s.done(), b.mats.paint, b.data.trees.filter(func(q) -> bool: return q.size() < 5), place, white, 38.0, false)
	var flat := PlaneMesh.new(); flat.size = Vector2(1.7, 1.7)
	b._scatter("TreeShade", flat, b.mats.shade, b.data.trees.filter(func(q) -> bool: return q.size() < 5), func(q) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(q[0], 0.046, q[1])), white, 70.0, false)
	print("tree grates ", street.size())


## Little lamps on a cable, from house to house.
func _cafe_lights() -> void:
	var s := Shape.new(); var hung: Array[Vector2] = []
	for q in b.data.spots:
		var at := Vector2(q[0], q[2])
		if not b.data.names[q[4]] in CAFE_STREETS or hung.any(func(h) -> bool: return h.distance_to(at) < 13.0): continue
		var across := Vector2(cos(q[3]), -sin(q[3])); var ends := []
		for side in [-1.0, 1.0]:
			for far in range(3, 16):
				if b._surface_at(at + across * side * far) == 4: ends.append(at + across * side * (far - 0.4)); break
		if ends.size() < 2: continue
		hung.append(at); var from := Vector3(ends[0].x, 5.4, ends[0].y); var to := Vector3(ends[1].x, 5.4, ends[1].y); var steps: int = maxi(8, int(from.distance_to(to) / 0.8)); var before := from
		for i in range(1, steps + 1):
			var t := float(i) / steps; var spot := from.lerp(to, t) + Vector3.DOWN * 3.2 * t * (1.0 - t)
			s.tube(before, spot, 0.012, IRON, 3); before = spot
			if i < steps: s.tube(spot + Vector3.DOWN * 0.14, spot, 0.045, Color(1.0, 0.72, 0.38, 0.5), 5, 0.02)
		var middle := from.lerp(to, 0.5) + Vector3.DOWN * 1.0
		b.lights.append([snappedf(middle.x, 0.1), snappedf(middle.y, 0.1), snappedf(middle.z, 0.1), 1.0, 0.86, 0.68, 11.0])
	b._add(b.city, "CafeLights", s.done(), b.mats.paint, false); print("cafe lights ", hung.size())


## Blue signs with the real street names, on lamp posts.
func _name_signs() -> void:
	var root := Node3D.new(); root.name = "NameSigns"; b.city.add_child(root)
	var near := {} # Map square -> road spots in it.
	for q in b.data.spots: near.get_or_add(Vector2i(floori(q[0] / 12.0), floori(q[2] / 12.0)), []).append(q)
	var done := {}; var count := 0; var words := {}
	for l in b.data.lamps:
		if l[1] > 0.1: continue
		var at := Vector2(l[0], l[2]); var best: Array = []; var far := 10.0
		for x in range(-1, 2):
			for y in range(-1, 2):
				for q in near.get(Vector2i((at / 12.0).floor()) + Vector2i(x, y), []):
					if at.distance_to(Vector2(q[0], q[2])) < far: far = at.distance_to(Vector2(q[0], q[2])); best = q
		if best.is_empty(): continue
		var street: String = b.data.names[best[4]]
		if street == "" or done.get(street, []).any(func(p) -> bool: return p.distance_to(at) < 90.0): continue
		done.get_or_add(street, []).append(at); count += 1
		if not words.has(street): words[street] = _name_board(street)
		var turn := Basis(Vector3.UP, best[3] + PI / 2.0); var board: ArrayMesh = words[street]
		var sign: MeshInstance3D = b._add(root, "Sign", board, null, false, 55.0); sign.transform = Transform3D(turn, Vector3(l[0], 2.75, l[2]) + turn.x * (board.get_aabb().size.x / 2.0 + 0.07))
	print("name signs ", count)


## A blue board with white letters on both sides.
func _name_board(street: String) -> ArrayMesh:
	var letters: ArrayMesh = b._letters(street, 0.13); var middle: Vector3 = letters.get_aabb().get_center(); var wide := letters.get_aabb().size.x + 0.12
	var s := Shape.new(); s.box(Vector3.ZERO, Vector3(wide, 0.23, 0.02), SIGN_BLUE); s.box(Vector3.ZERO, Vector3(wide + 0.03, 0.26, 0.012), Color(0.85, 0.85, 0.82))
	var board: ArrayMesh = s.done(); board.surface_set_material(0, b.mats.paint); var st := SurfaceTool.new()
	for side in 2:
		var face := Basis(Vector3.UP, PI * side) * Basis.from_scale(Vector3(1, 1, 0.1))
		st.append_from(letters, 0, Transform3D(face, face.z.normalized() * 0.012 - face * Vector3(middle.x, middle.y, 0)))
	st.commit(board); board.surface_set_material(1, b.mats.sign_white); return board


## The steel columns of underground waste containers, in twos.
func _containers() -> void:
	var s := Shape.new(); var steel := Color(0.36, 0.38, 0.38)
	for x in [-0.65, 0.65]:
		s.box(Vector3(x, 0.015, 0), Vector3(1.2, 0.03, 1.5), Color(0.2, 0.2, 0.2)); s.box(Vector3(x, 0.55, 0), Vector3(0.62, 1.05, 0.62), steel, 0.97); s.tube(Vector3(x - 0.3, 1.08, 0), Vector3(x + 0.3, 1.08, 0), 0.3, steel, 16)
		s.box(Vector3(x, 1.0, 0.27), Vector3(0.44, 0.3, 0.12), Color(0.12, 0.13, 0.13)); s.box(Vector3(x, 0.98, 0.345), Vector3(0.24, 0.03, 0.03), Color(0.6, 0.62, 0.62)); s.box(Vector3(x, 0.62, 0.318), Vector3(0.2, 0.2, 0.01), Color(0.15, 0.42, 0.24) if x < 0.0 else Color(0.2, 0.3, 0.5))
	var list := []
	for i in range(0, b.data.lamps.size(), 3):
		var l: Array = b.data.lamps[i]; var turn := Basis(Vector3.UP, l[3]); var at := Vector3(l[0], 0, l[2]) + turn * Vector3(7.5, 0, -0.6); var here := Vector2(at.x, at.z)
		if l[1] > 0.1 or list.any(func(q) -> bool: return q[0].distance_to(at) < 70.0): continue
		if not b._is_free(here) or not b._is_free(here + Vector2(turn.x.x, turn.x.z)) or not b._is_free(here - Vector2(turn.x.x, turn.x.z)): continue
		list.append([at, turn]); b._know("thing", here, 2.5); b._hit_box(Transform3D(turn, at + Vector3.UP * 0.6), Vector3(1.95, 1.2, 0.65))
	b._scatter("WasteContainers", s.done(), b.mats.paint, list, func(q) -> Transform3D: return Transform3D(q[1], q[0]), func(_q) -> Color: return Color.WHITE, 90.0); print("waste containers ", list.size())
