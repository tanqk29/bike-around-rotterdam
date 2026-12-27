extends SceneTree
## Step 3 of building the city: makes the Godot scene from the shapes and textures.
## godot --headless --path <project> --script build_city.gd -- <data>/out <textures> <this folder>

const HIDE_AT := {mark = 260.0, kerb = 260.0, path = 500.0, rail = 260.0} # metres
var data: Dictionary
var src: String
var tex: String
var here: String
var city: Node3D
var chunks := {}
var mats := {}
var waters: Array[PackedVector2Array] = []
var water_boxes: Array[Rect2] = []
var solid := {} # chunk -> PackedVector3Array of collision triangles

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	src = a[0]; tex = a[1]; here = a[2]
	data = JSON.parse_string(FileAccess.get_file_as_string(src + "/city.json"))
	DirAccess.make_dir_recursive_absolute("res://city/textures")
	city = Node3D.new(); city.name = "City"
	var t := Time.get_ticks_msec()
	_make_materials(); print("materials ", Time.get_ticks_msec() - t)
	_streets_and_houses(); print("houses ", Time.get_ticks_msec() - t)
	_ground(); print("ground ", Time.get_ticks_msec() - t)
	_things(); print("things ", Time.get_ticks_msec() - t)
	_landmarks(); _shops(); print("landmarks ", Time.get_ticks_msec() - t)
	_collisions()
	var p := PackedScene.new(); _own(city); p.pack(city)
	print("save ", ResourceSaver.save(p, "res://city/city.scn", ResourceSaver.FLAG_COMPRESS))
	var info := {}
	for k in ["bounds", "shops", "customers", "sidewalks", "names", "spots", "chunk"]: info[k] = data[k]
	var f := FileAccess.open("res://city/info.json", FileAccess.WRITE); f.store_string(JSON.stringify(info)); f.close()
	for n in ["surface", "map"]: DirAccess.copy_absolute(src + "/" + n + ".png", "res://city/" + n + ".png")
	print("done ", Time.get_ticks_msec() - t); quit()

func _own(n: Node) -> void:
	for c in n.get_children(): c.owner = city; _own(c)

# ------------------------------------------------------------------ materials
func _picture(n: String, scissor := false) -> Texture2D:
	var im := Image.load_from_file(tex + "/" + n + ".png")
	im.generate_mipmaps()
	im.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_SRGB)
	var path := "res://city/textures/" + n + ".res"
	ResourceSaver.save(ImageTexture.create_from_image(im), path, ResourceSaver.FLAG_COMPRESS); return load(path)
func _shader_mat(n: String, sh: String, p: Dictionary) -> ShaderMaterial:
	DirAccess.copy_absolute(here + "/" + sh + ".gdshader", "res://city/" + sh + ".gdshader")
	var m := ShaderMaterial.new(); m.shader = load("res://city/" + sh + ".gdshader")
	for k in p: m.set_shader_parameter(k, p[k])
	return _keep(n, m)
func _keep(n: String, m: Material) -> Material:
	var path := "res://city/textures/mat_" + n + ".res"; ResourceSaver.save(m, path); mats[n] = load(path); return mats[n]
func _plain(n: String, c: Color, rough := 0.85, metal := 0.0, vertex_color := false) -> void:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; m.metallic = metal; m.vertex_color_use_as_albedo = vertex_color; m.vertex_color_is_srgb = true; m.metallic_specular = 0.3; _keep(n, m)
func _make_materials() -> void:
	var layers: Array[Image] = []
	for i in 24:
		var im := Image.load_from_file(tex + "/facade_%02d.png" % i); im.generate_mipmaps(); im.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_SRGB); layers.append(im)
	var arr := Texture2DArray.new(); arr.create_from_images(layers); ResourceSaver.save(arr, "res://city/textures/fronts.res", ResourceSaver.FLAG_COMPRESS)
	_shader_mat("wall", "wall", {fronts = load("res://city/textures/fronts.res")})
	for k in {asphalt = 5.0, cycle = 5.0, tiles = 2.4, brick = 2.4, clinker = 2.6, grass = 6.0, path = 4.0, kerb = 3.0, deck = 5.0}:
		_shader_mat(k, "ground", {picture = _picture(k), metres = {asphalt = 5.0, cycle = 5.0, tiles = 2.4, brick = 2.4, clinker = 2.6, grass = 6.0, path = 4.0, kerb = 3.0, deck = 5.0}[k]})
	_shader_mat("mark", "ground", {picture = load("res://city/textures/kerb.res"), metres = 3.0, tint = Color(1.25, 1.24, 1.18)})
	_shader_mat("roof", "roof", {flat_roof = _picture("roof_flat"), tiles = _picture("roof_tiles")})
	_shader_mat("water", "water", {picture = _picture("water")})
	_shader_mat("leaves", "leaves", {picture = _picture("leaves")})
	_shader_mat("sky", "sky", {picture = _picture("sky")})
	for k in ["concrete", "quay"]:
		var m := StandardMaterial3D.new(); m.albedo_texture = _picture(k); m.vertex_color_use_as_albedo = true; m.roughness = 0.9; m.metallic_specular = 0.2; _keep(k, m)
	_plain("rail", Color(0.42, 0.42, 0.41), 0.35, 0.6); _plain("paint", Color.WHITE, 0.55, 0.0, true); _plain("steel", Color(0.72, 0.77, 0.79), 0.6)
	var g := StandardMaterial3D.new(); g.albedo_color = Color(1, 0.86, 0.55); g.emission_enabled = true; g.emission = Color(1, 0.75, 0.38); g.emission_energy_multiplier = 0.75; _keep("glow", g)
	var c := StandardMaterial3D.new(); c.vertex_color_use_as_albedo = true; c.vertex_color_is_srgb = true; c.roughness = 0.45; c.metallic_specular = 0.4; _keep("car", c)

# ------------------------------------------------------------------ helpers
func _chunk(x: float, z: float) -> Vector2i: return Vector2i(floori(x / data.chunk), floori(z / data.chunk))
func _centre(k: Vector2i) -> Vector3: return Vector3((k.x + 0.5) * data.chunk, 0, (k.y + 0.5) * data.chunk)
func _chunk_node(k: Vector2i) -> Node3D:
	if not chunks.has(k):
		var n := Node3D.new(); n.name = "Chunk_%d_%d" % [k.x, k.y]; n.position = _centre(k); city.add_child(n); chunks[k] = n
	return chunks[k]
func _add(parent: Node, n: String, m: Mesh, mat: Material, shadow := true, hide := 0.0, pos := Vector3.ZERO) -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.name = n; i.mesh = m; i.material_override = mat; i.position = pos
	if not shadow: i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if hide > 0.0: i.visibility_range_end = hide
	parent.add_child(i, true); return i
func _mesh(v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, c: PackedColorArray, idx := PackedInt32Array()) -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n
	if uv.size() > 0: a[Mesh.ARRAY_TEX_UV] = uv
	if c.size() > 0: a[Mesh.ARRAY_COLOR] = c
	if idx.size() > 0: a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m
func _hit(p: Vector3, faces: PackedVector3Array) -> void:
	var k := _chunk(p.x, p.z)
	if not solid.has(k): solid[k] = PackedVector3Array()
	solid[k].append_array(faces)
func _hit_box(at: Transform3D, size: Vector3) -> void:
	var h := size / 2; var f := PackedVector3Array(); var c: Array[Vector3] = []
	for i in 8: c.append(at * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	for q in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		for i in [0, 1, 2, 0, 2, 3]: f.append(c[q[i]])
	_hit(at.origin, f)

# ------------------------------------------------------------------ everything prepare.py already shaped
func _streets_and_houses() -> void:
	var f := FileAccess.open(src + "/meshes.bin", FileAccess.READ)
	for h in data.meshes:
		var nv: int = h.nv; f.seek(h.at)
		var v := f.get_buffer(nv * 12).to_vector3_array(); var n := f.get_buffer(nv * 12).to_vector3_array()
		var uv := f.get_buffer(nv * 8).to_vector2_array(); var c := f.get_buffer(nv * 16).to_color_array(); var idx := f.get_buffer(int(h.ni) * 4).to_int32_array()
		var kind: String = h.kind; var k := _chunk(h.x, h.z); var flat := kind not in ["wall", "roof", "concrete", "deck"]
		_add(_chunk_node(k), kind.capitalize(), _mesh(v, n, PackedVector2Array() if flat else uv, PackedColorArray() if flat else c, idx), mats[kind], not flat, HIDE_AT.get(kind, 0.0))
		if kind in ["wall", "deck", "concrete"]:
			var o := Vector3(h.x, 0, h.z); var s := PackedVector3Array()
			for i in range(0, idx.size(), 3):
				var a := v[idx[i]]; var b := v[idx[i + 1]]; var d := v[idx[i + 2]]
				if kind == "wall" and minf(a.y, minf(b.y, d.y)) > 3.0: continue
				s.append(a + o); s.append(b + o); s.append(d + o)
			_hit(o, s)

# ------------------------------------------------------------------ land, grass, quays and water
func _poly(a: Array) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in range(0, a.size(), 2): p.append(Vector2(a[i], a[i + 1]))
	return p
func _box_of(p: PackedVector2Array) -> Rect2:
	var r := Rect2(p[0], Vector2.ZERO)
	for q in p: r = r.expand(q)
	return r
func _square(r: Rect2) -> PackedVector2Array: return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
func _dry(pieces: Array, r: Rect2, depth := 0) -> Array:
	## Cuts the water out of some shapes. If a hole appears, tries again in quarters.
	for i in waters.size():
		if not water_boxes[i].intersects(r): continue
		var next := []
		for p in pieces:
			for c in Geometry2D.clip_polygons(p, waters[i]):
				if Geometry2D.is_polygon_clockwise(c):
					if depth > 5: continue
					var out := []; var h := r.size / 2
					for q in [Vector2.ZERO, Vector2(h.x, 0), Vector2(0, h.y), h]:
						var part := Rect2(r.position + q, h); var bits := []
						for p2 in pieces: bits.append_array(Geometry2D.intersect_polygons(p2, _square(part)))
						out.append_array(_dry(bits, part, depth + 1))
					return out
				next.append(c)
		pieces = next
	return pieces
var _v := PackedVector3Array(); var _n := PackedVector3Array()
func _flat(p: PackedVector2Array, y: float, o: Vector3) -> void:
	var t := Geometry2D.triangulate_polygon(p)
	for i in range(0, t.size(), 3):
		var a := p[t[i]]; var b := p[t[i + 1]]; var c := p[t[i + 2]]
		if (b - a).cross(c - a) < 0.0: var s := b; b = c; c = s
		for q: Vector2 in [a, b, c]: _v.append(Vector3(q.x, y, q.y) - o); _n.append(Vector3.UP)
func _flush(k: Vector2i, n: String, mat: String, collide: bool) -> void:
	if _v.size() > 0:
		_add(_chunk_node(k), n, _mesh(_v, _n, PackedVector2Array(), PackedColorArray()), mats[mat], false)
		if collide:
			var w := PackedVector3Array()
			for q in _v: w.append(q + _centre(k))
			_hit(_centre(k), w)
	_v = PackedVector3Array(); _n = PackedVector3Array()
func _ground() -> void:
	for w in data.water: waters.append(_poly(w)); water_boxes.append(_box_of(waters[-1]))
	var islands := []; for i in data.islands: islands.append(_poly(i))
	var grass := []; var grass_boxes := []; for g in data.grass: grass.append(_poly(g)); grass_boxes.append(_box_of(grass[-1]))
	var b: Array = data.bounds; var size: float = data.chunk; var pad := 200.0
	for cx in range(floori((b[0] - pad) / size), floori((b[1] + pad) / size) + 1):
		for cz in range(floori((b[2] - pad) / size), floori((b[3] + pad) / size) + 1):
			var k := Vector2i(cx, cz); var o := _centre(k)
			for q in 4:
				var r := Rect2(Vector2(cx + 0.5 * (q % 2), cz + 0.5 * (q / 2)) * size, Vector2.ONE * size / 2)
				for p in _dry([_square(r)], r): _flat(p, 0.0, o)
				for i in islands:
					for p in Geometry2D.intersect_polygons(i, _square(r)): _flat(p, 0.0, o)
			_flush(k, "Land", "tiles", true)
			var whole := Rect2(Vector2(cx, cz) * size, Vector2.ONE * size)
			for i in grass.size():
				if grass_boxes[i].intersects(whole):
					for p in _dry(Geometry2D.intersect_polygons(grass[i], _square(whole)), whole): _flat(p, 0.004, o)
			_flush(k, "Grass", "grass", false)
	# Small bridges: a slab over the water.
	var by := {}
	for s in data.slabs:
		var p := _poly(s); var k := _chunk(p[0].x, p[0].y)
		if not by.has(k): by[k] = []
		by[k].append(p)
	for k in by:
		for p in by[k]: _flat(p, -0.003, _centre(k))
		_flush(k, "SmallBridges", "tiles", true)
	for k in by:
		for p in by[k]: _sides(p, 0.0, -0.7, k, "concrete", true)
	for i in waters.size(): _sides(waters[i], 0.0, -3.0, Vector2i.ZERO, "quay", false)
	for p in islands: _sides(p, 0.0, -3.0, Vector2i.ZERO, "quay", true)
	for k in _strips:
		var s: Array = _strips[k]; _add(_chunk_node(k[0]), k[1].capitalize() + "Sides", _mesh(s[0], s[1], s[2], s[3]), mats[k[1]], false)
	for p in data.piers: var q := _poly(p); _flat(q, -1.2, Vector3.ZERO)
	var piers := _mesh(_v, _n, PackedVector2Array(), PackedColorArray()); _v = PackedVector3Array(); _n = PackedVector3Array(); _add(city, "Piers", piers, mats.path, false)
	var w := PlaneMesh.new(); w.size = Vector2(6000, 6000); _add(city, "Water", w, mats.water, false, 0.0, Vector3(75, -1.9, 0))
var _strips := {}
func _sides(p: PackedVector2Array, top: float, low: float, _k: Vector2i, mat: String, outward: bool) -> void:
	var clockwise := Geometry2D.is_polygon_clockwise(p); var b: Array = data.bounds
	for i in p.size():
		var a := p[i]; var c := p[(i + 1) % p.size()]; var l := a.distance_to(c)
		if l < 0.02 or maxf(a.x, c.x) < b[0] - 200 or minf(a.x, c.x) > b[1] + 200 or maxf(a.y, c.y) < b[2] - 200 or minf(a.y, c.y) > b[3] + 200: continue
		var d := (c - a) / l; var n := Vector3(d.y, 0, -d.x) if not clockwise else Vector3(-d.y, 0, d.x)
		if not outward: n = -n
		var steps := maxi(1, ceili(l / 80.0))
		for j in steps:
			var s := a.lerp(c, float(j) / steps); var e := a.lerp(c, float(j + 1) / steps); var k := _chunk(s.x, s.y); var key := [k, mat]; var o := _centre(k)
			if not _strips.has(key): _strips[key] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedColorArray()]
			var q := [Vector3(s.x, top, s.y) - o, Vector3(e.x, top, e.y) - o, Vector3(e.x, low, e.y) - o, Vector3(s.x, low, s.y) - o]; var u := l / steps / 4.0
			var uv := [Vector2(0, 0), Vector2(u, 0), Vector2(u, 1), Vector2(0, 1)]; var order := [0, 1, 2, 0, 2, 3]
			if (q[1] - q[0]).cross(q[2] - q[0]).dot(n) > 0.0: order = [0, 2, 1, 0, 3, 2]
			for m in order: _strips[key][0].append(q[m]); _strips[key][1].append(n); _strips[key][2].append(uv[m]); _strips[key][3].append(Color.WHITE)

# ------------------------------------------------------------------ trees, lamps, cars, bikes, ships
class Shape:
	## Collects simple coloured blocks into one mesh.
	var st := SurfaceTool.new()
	var base := Transform3D.IDENTITY
	func _init() -> void: st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	func tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
		for q: Vector3 in [a, b, c]: st.set_color(col); st.set_uv(Vector2(q.x + q.z, -q.y) / 4.0); st.add_vertex(base * q)
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void: tri(a, b, c, col); tri(a, c, d, col)
	func hull(low: Array, high: Array, col: Color, caps := true) -> void:
		## Joins two rings of points, given clockwise seen from above.
		var n := low.size()
		for i in n: var j := (i + 1) % n; quad(high[i], high[j], low[j], low[i], col)
		if caps:
			for i in range(1, n - 1): tri(high[0], high[i + 1], high[i], col); tri(low[0], low[i], low[i + 1], col)
	func box(at: Vector3, s: Vector3, col: Color, top := 1.0) -> void:
		var h := s / 2; var l := []; var t := []
		for q in [[-1, -1], [-1, 1], [1, 1], [1, -1]]: l.append(at + Vector3(q[0] * h.x, -h.y, q[1] * h.z)); t.append(at + Vector3(q[0] * h.x * top, h.y, q[1] * h.z * top))
		hull(l, t, col)
	func tube(a: Vector3, b: Vector3, r: float, col: Color, sides := 4, r2 := -1.0) -> void:
		var y := (b - a).normalized(); var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.UP).normalized(); var z := x.cross(y); var l := []; var t := []
		for i in sides: var an := -TAU * i / sides; var d := x * cos(an) + z * sin(an); l.append(a + d * r); t.append(b + d * (r2 if r2 >= 0.0 else r))
		hull(l, t, col, sides > 3)
	func wheel(at: Vector3, r: float, thick: float, col: Color, sides := 10) -> void:
		for i in sides:
			var p := at + Vector3(0, cos(TAU * i / sides), sin(TAU * i / sides)) * r; var q := at + Vector3(0, cos(TAU * (i + 1) / sides), sin(TAU * (i + 1) / sides)) * r
			tube(p, q, thick, col, 3)
	func done() -> ArrayMesh: st.generate_normals(); return st.commit()
func _scatter(n: String, mesh: Mesh, mat: Material, list: Array, place: Callable, tint: Callable, hide: float, shadow := true) -> void:
	var by := {}
	for q in list:
		var t: Transform3D = place.call(q); var k := _chunk(t.origin.x, t.origin.z)
		if not by.has(k): by[k] = []
		by[k].append([t, q])
	for k in by:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = mesh; mm.instance_count = by[k].size()
		for i in by[k].size(): var t: Transform3D = by[k][i][0]; t.origin -= _centre(k); mm.set_instance_transform(i, t); mm.set_instance_color(i, tint.call(by[k][i][1]))
		var i := MultiMeshInstance3D.new(); i.name = n; i.multimesh = mm; i.material_override = mat; i.visibility_range_end = hide
		if not shadow: i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_chunk_node(k).add_child(i, true)
func _things() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 3
	# Trees: a trunk, and pictures of leaves standing through each other.
	var s := Shape.new(); s.tube(Vector3(0, -0.1, 0), Vector3(0, 3.4, 0), 0.17, Color(0.3, 0.25, 0.2), 5, 0.1); s.tube(Vector3(0, 2.7, 0), Vector3(0.9, 4.4, 0.3), 0.08, Color(0.28, 0.23, 0.19), 3, 0.04); s.tube(Vector3(0, 2.9, 0), Vector3(-0.7, 4.6, -0.5), 0.08, Color(0.28, 0.23, 0.19), 3, 0.04)
	var trunk := s.done(); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in [[0.0, 0.0, 4.6], [1.05, 0.0, 4.6], [2.1, 0.0, 4.6], [0.4, 1.15, 4.4], [1.9, -1.1, 4.2]]:
		var bs := Basis(Vector3.UP, q[0]) * Basis(Vector3.RIGHT, q[1]); var h: float = q[2] / 2
		for c in [[-1, 1], [1, 1], [1, -1], [-1, 1], [1, -1], [-1, -1]]:
			var p: Vector3 = bs * Vector3(c[0] * h, c[1] * h * 0.92, 0); st.set_uv(Vector2(c[0] + 1, 1 - c[1]) / 2); st.set_normal((p + Vector3.UP).normalized()); st.set_color(Color.WHITE); st.add_vertex(p + Vector3(0, 5.2, 0))
	var crown := st.commit()
	var tp := func(q) -> Transform3D: return Transform3D(Basis(Vector3.UP, q[3]).scaled(Vector3.ONE * q[2]), Vector3(q[0], 0, q[1]))
	_scatter("Trunks", trunk, mats.paint, data.trees, tp, func(_q) -> Color: return Color.WHITE, 220.0)
	_scatter("Leaves", crown, mats.leaves, data.trees, tp, func(q) -> Color: var f := fposmod(q[0] * 7.3 + q[1] * 3.1, 1.0); return Color(0.85 + f * 0.4, 0.85 + f * 0.15, 0.8), 520.0)
	for q in data.trees: _hit_box(Transform3D(Basis.IDENTITY, Vector3(q[0], 1, q[1])), Vector3(0.24, 2, 0.24))
	# Street lamps.
	s = Shape.new(); var g := Color(0.27, 0.3, 0.29); s.tube(Vector3.ZERO, Vector3(0, 5.2, 0), 0.07, g, 6, 0.045); s.tube(Vector3(0, 0, 0), Vector3(0, 0.9, 0), 0.1, g, 6); s.tube(Vector3(0, 5.15, 0), Vector3(0, 5.35, 1.0), 0.035, g); s.box(Vector3(0, 5.33, 1.2), Vector3(0.24, 0.1, 0.62), Color(0.62, 0.62, 0.56), 0.7)
	_scatter("Lamps", s.done(), mats.paint, data.lamps, func(q) -> Transform3D: return Transform3D(Basis(Vector3.UP, q[3]), Vector3(q[0], q[1], q[2])), func(_q) -> Color: return Color.WHITE, 260.0)
	for q in data.lamps: _hit_box(Transform3D(Basis.IDENTITY, Vector3(q[0], q[1] + 1, q[2])), Vector3(0.14, 2, 0.14))
	# Parked cars, boxy like the ones in old games.
	s = Shape.new(); var w := Color(1, 1, 1); var glass := Color(0.12, 0.14, 0.15); var dark := Color(0.07, 0.07, 0.07)
	var ring := func(y: float, x: float, z0: float, z1: float) -> Array: return [Vector3(-x, y, z0), Vector3(-x, y, z1), Vector3(x, y, z1), Vector3(x, y, z0)]
	s.hull(ring.call(0.26, 0.8, -2.05, 2.08), ring.call(0.62, 0.86, -2.15, 2.15), w, true); s.hull(ring.call(0.62, 0.86, -2.15, 2.15), ring.call(0.88, 0.8, -2.05, 2.08), w, true)
	s.hull(ring.call(0.88, 0.77, -0.95, 1.5), ring.call(1.36, 0.62, -0.3, 1.05), glass, false); s.box(Vector3(0, 1.38, 0.375), Vector3(1.26, 0.05, 1.38), w)
	for x: float in [-1.0, 1.0]:
		s.tube(Vector3(x * 0.79, 0.88, -0.93), Vector3(x * 0.63, 1.37, -0.29), 0.035, w); s.tube(Vector3(x * 0.79, 0.88, 1.48), Vector3(x * 0.63, 1.37, 1.04), 0.045, w); s.tube(Vector3(x * 0.79, 0.88, 0.25), Vector3(x * 0.635, 1.37, 0.32), 0.035, w)
		for z in [-1.32, 1.32]:
			s.tube(Vector3(x * 0.68, 0.31, z), Vector3(x * 0.88, 0.31, z), 0.31, dark, 9); s.tube(Vector3(x * 0.87, 0.31, z), Vector3(x * 0.89, 0.31, z), 0.17, Color(0.55, 0.56, 0.56), 7)
		s.box(Vector3(x * 0.6, 0.68, -2.12), Vector3(0.34, 0.15, 0.1), Color(0.95, 0.93, 0.8)); s.box(Vector3(x * 0.62, 0.68, 2.12), Vector3(0.3, 0.17, 0.1), Color(0.62, 0.08, 0.06)); s.box(Vector3(x * 0.92, 0.95, -0.72), Vector3(0.16, 0.12, 0.08), dark)
	s.box(Vector3(0, 0.42, -2.14), Vector3(1.62, 0.16, 0.12), Color(0.2, 0.2, 0.2)); s.box(Vector3(0, 0.42, 2.14), Vector3(1.62, 0.16, 0.12), Color(0.2, 0.2, 0.2)); s.box(Vector3(0, 0.68, -2.15), Vector3(0.7, 0.1, 0.05), dark)
	s.box(Vector3(0, 0.5, -2.21), Vector3(0.5, 0.11, 0.02), Color(0.95, 0.75, 0.12)); s.box(Vector3(0, 0.62, 2.16), Vector3(0.5, 0.11, 0.05), Color(0.95, 0.75, 0.12))
	var paint := [Color(0.5, 0.12, 0.1), Color(0.75, 0.75, 0.72), Color(0.2, 0.24, 0.33), Color(0.16, 0.17, 0.17), Color(0.48, 0.5, 0.5), Color(0.27, 0.34, 0.28), Color(0.6, 0.55, 0.43), Color(0.33, 0.42, 0.5)]
	_scatter("Cars", s.done(), mats.car, data.cars, func(q) -> Transform3D: return Transform3D(Basis(Vector3.UP, q[2]), Vector3(q[0], 0.02, q[1])), func(q) -> Color: return paint[int(q[3])], 240.0)
	for q in data.cars: _hit_box(Transform3D(Basis(Vector3.UP, q[2]), Vector3(q[0], 0.7, q[1])), Vector3(1.7, 1.4, 4.2))
	# Parked bikes.
	s = Shape.new(); var k := Color(0.09, 0.09, 0.09)
	for z in [-0.55, 0.55]: s.wheel(Vector3(0, 0.34, z), 0.33, 0.022, k); s.tube(Vector3(0, 0.05, z), Vector3(0, 0.63, z), 0.006, Color(0.5, 0.5, 0.5), 3); s.tube(Vector3(0, 0.34, z - 0.29), Vector3(0, 0.34, z + 0.29), 0.006, Color(0.5, 0.5, 0.5), 3)
	for q in [[Vector3(0, 0.34, 0.55), Vector3(0, 0.3, 0.1)], [Vector3(0, 0.3, 0.1), Vector3(0, 0.88, 0.27)], [Vector3(0, 0.34, 0.55), Vector3(0, 0.76, 0.24)], [Vector3(0, 0.3, 0.1), Vector3(0, 0.72, -0.33)], [Vector3(0, 0.76, 0.24), Vector3(0, 0.84, -0.3)], [Vector3(0, 0.34, -0.55), Vector3(0, 1.0, -0.25)]]: s.tube(q[0], q[1], 0.018, w, 4)
	s.tube(Vector3(-0.27, 1.05, -0.1), Vector3(0, 1.02, -0.25), 0.014, k, 3); s.tube(Vector3(0.27, 1.05, -0.1), Vector3(0, 1.02, -0.25), 0.014, k, 3); s.box(Vector3(0, 0.92, 0.3), Vector3(0.17, 0.06, 0.26), k, 0.8); s.box(Vector3(0, 0.72, 0.6), Vector3(0.13, 0.03, 0.4), k); s.box(Vector3(0, 0.3, 0.1), Vector3(0.3, 0.03, 0.06), k); s.box(Vector3(0, 0.98, -0.62), Vector3(0.36, 0.22, 0.26), Color(0.4, 0.3, 0.2), 1.1)
	var frame := [Color(0.12, 0.12, 0.13), Color(0.2, 0.28, 0.22), Color(0.45, 0.12, 0.1), Color(0.15, 0.15, 0.16), Color(0.25, 0.32, 0.42), Color(0.55, 0.55, 0.52)]
	_scatter("ParkedBikes", s.done(), mats.paint, data.bikes, func(q) -> Transform3D: return Transform3D(Basis(Vector3.UP, q[2]) * Basis(Vector3.BACK, 0.1), Vector3(q[0], 0, q[1])), func(q) -> Color: return frame[int(q[3])], 85.0, false)
	for q in data.bikes: _hit_box(Transform3D(Basis(Vector3.UP, q[2]), Vector3(q[0], 0.5, q[1])), Vector3(0.12, 1, 1.5))
	# Old ships in the harbours, made from their real outline.
	var ships := {}
	for sh in data.ships:
		var p := _poly(sh); var key := _chunk(p[0].x, p[0].y); var mid := Vector2.ZERO
		if not ships.has(key): ships[key] = Shape.new()
		var z: Shape = ships[key]; z.base = Transform3D(Basis.IDENTITY, -_centre(key)); if not Geometry2D.is_polygon_clockwise(p): p.reverse()
		for q in p: mid += q / p.size()
		var hull: Color = [Color(0.12, 0.16, 0.2), Color(0.24, 0.12, 0.1), Color(0.13, 0.2, 0.16), Color(0.3, 0.3, 0.28)][rng.randi() % 4]; var a := []; var b := []; var c := []; var d := []; var e := []
		for q in p:
			var i := mid.lerp(q, 0.86); a.append(Vector3(i.x, -2.2, i.y)); b.append(Vector3(q.x, -0.7, q.y)); c.append(Vector3(q.x, 0.15, q.y)); var j := mid.lerp(q, 0.52); d.append(Vector3(j.x, 0.1, j.y)); e.append(Vector3(j.x, 1.9, j.y))
		z.hull(a, b, Color(0.35, 0.13, 0.1), false); z.hull(b, c, hull, true); z.hull(d, e, Color(0.7, 0.67, 0.58), true)
		z.tube(Vector3(mid.x, 0, mid.y), Vector3(mid.x, 9.5, mid.y), 0.09, Color(0.45, 0.33, 0.2), 5, 0.05)
	for key in ships: _add(_chunk_node(key), "Ships", ships[key].done(), mats.paint)

# ------------------------------------------------------------------ landmarks
func _landmarks() -> void:
	var root := Node3D.new(); root.name = "Landmarks"; city.add_child(root)
	# Erasmusbrug: legs lean back to a bend, then go almost straight up.
	var s := Shape.new(); var pale := Color(0.74, 0.8, 0.83); var al := Vector3(0.821, 0, 0.571); var ac := Vector3(-0.571, 0, 0.821); var foot := Vector3(167, 0, 413)
	var deck_y := func(d: float) -> float: var e: Dictionary = data.decks.Erasmusbrug; var A := Vector2(e.a[0], e.a[1]); var B := Vector2(e.b[0], e.b[1]); var p := foot + al * d; var u := (Vector2(p.x, p.z) - A).dot(B - A) / (B - A).length_squared(); return 9.0 * sin(PI * clampf(u, 0, 1)) ** 2
	var slab := func(p: Vector3, hx: float, hz: float) -> Array: return [p - al * hx - ac * hz, p - al * hx + ac * hz, p + al * hx + ac * hz, p + al * hx - ac * hz]
	for side: float in [-1.0, 1.0]:
		var a := foot + ac * side * 18.2 + Vector3.DOWN * 2.5; var bend := foot + al * 33 + ac * side * 2.2 + Vector3.UP * 76
		var low: Array = slab.call(a, 5.5, 1.7); var high: Array = slab.call(bend, 3.6, 1.9); s.hull(low, high, pale); _hit_box(Transform3D(Basis(al, Vector3.UP, ac), foot + ac * side * 18.2 + al * 4 + Vector3.UP * 9), Vector3(12, 14, 3.4))
		s.hull(slab.call(foot + ac * side * 18.4 + al * 45 + Vector3.UP * 1.0, 52.0, 1.1), slab.call(foot + ac * side * 18.4 + al * 45 + Vector3.UP * 5.5, 52.0, 1.1), pale)
	s.hull(slab.call(foot + al * 33 + Vector3.UP * 75, 3.6, 4.1), slab.call(foot + al * 36.5 + Vector3.UP * 139, 1.6, 1.6), pale)
	s.hull(slab.call(foot + al * 97 + Vector3.DOWN * 3, 9, 21), slab.call(foot + al * 97 + Vector3.UP * 3.5, 9, 21), Color(0.5, 0.5, 0.47))
	for side: float in [-1.0, 1.0]:
		for i in 16:
			var t := foot + al * (33.4 + i * 0.14) + ac * side * 1.4 + Vector3.UP * (82 + i * 3.1); var d := -28.0 - i * 15.4; s.tube(foot + al * d + ac * side * 16.6 + Vector3.UP * (deck_y.call(d) + 0.2), t, 0.13, Color(0.82, 0.85, 0.86), 4)
		for i in 4: s.tube(foot + al * (97 + i * 1.2) + ac * side * 15 + Vector3.UP * 3, foot + al * 36.6 + ac * side * 1.2 + Vector3.UP * (126 + i * 2), 0.32, pale, 5)
	# Willemsbrug: two red gates.
	var red := Color(0.68, 0.12, 0.1); var d2 := Vector3(-0.598, 0, -0.801); var c2 := Vector3(0.801, 0, -0.598)
	for q: Vector3 in [Vector3(862, 0, -368), Vector3(702, 0, -590)]:
		for side: float in [-1.0, 1.0]:
			s.tube(q + c2 * side * 19 + Vector3.DOWN * 3, q + c2 * side * 15 + Vector3.UP * 64, 1.7, red, 6, 1.2)
			for i in 6:
				for e: float in [-1.0, 1.0]: s.tube(q + c2 * side * 15 + Vector3.UP * (60 - i * 2), q + c2 * side * 15.5 + d2 * e * (24 + i * 13) + Vector3.UP * 4, 0.12, Color(0.6, 0.14, 0.12), 3)
			_hit_box(Transform3D(Basis(d2, Vector3.UP, d2.cross(Vector3.UP)), q + c2 * side * 18.6 + Vector3.UP * 5), Vector3(3, 14, 3))
		s.tube(q - c2 * 16 + Vector3.UP * 45, q + c2 * 16 + Vector3.UP * 45, 1.1, red, 5)
	_add(root, "Bridges", s.done(), mats.paint)
	# Railings on both big bridges.
	s = Shape.new()
	for n in data.decks:
		for r in data.decks[n].rails:
			var a := Vector3(r[0], r[1], r[2]); var b := Vector3(r[3], r[4], r[5]); var up := Vector3.UP
			s.tube(a + up * 1.1, b + up * 1.1, 0.04, Color(0.6, 0.64, 0.65), 4); s.tube(a + up * 0.6, b + up * 0.6, 0.02, Color(0.6, 0.64, 0.65), 3); s.tube(a, a + up * 1.1, 0.035, Color(0.6, 0.64, 0.65), 4)
			_hit(a, PackedVector3Array([a, b, b + up * 1.3, a, b + up * 1.3, a + up * 1.3]))
	_add(root, "Railings", s.done(), mats.paint, true, 400.0)
	if data.marks.has("markthal"): _markthal(root)
	_cube_houses(root)
func _cube_houses(root: Node3D) -> void:
	## Cubes of 7.5 metres that balance on one corner, each on its own pole.
	var s := Shape.new(); var yellow := Color(0.78, 0.6, 0.17); var grey := Color(0.4, 0.41, 0.4); var glass := Color(0.13, 0.16, 0.18); var frame := Color(0.85, 0.84, 0.78)
	for c in data.marks.cubes:
		var mid := Vector3(c[0], 12.6, c[1]); var legs := []
		for i in 3: var an: float = -c[2] + TAU * i / 3.0; legs.append(Vector3(cos(an) * sqrt(2.0 / 3.0), sqrt(1.0 / 3.0), sin(an) * sqrt(2.0 / 3.0)) * 7.5)
		var low: Vector3 = mid - Vector3.UP * 7.5 * sqrt(3.0) / 2.0
		for i in 3:
			var a: Vector3 = legs[i]; var b: Vector3 = legs[(i + 1) % 3]; var o: Vector3 = legs[(i + 2) % 3]
			var out := -o.normalized(); var face := [low, low + a, low + a + b, low + b]; var top := [low + o, low + o + a, low + o + a + b, low + o + b]
			var flip: bool = (face[1] - face[0]).cross(face[2] - face[0]).dot(out) > 0.0 # Godot draws clockwise faces.
			if flip: face = [face[0], face[3], face[2], face[1]]
			else: top = [top[0], top[3], top[2], top[1]]
			s.quad(face[0], face[1], face[2], face[3], yellow); s.quad(top[0], top[1], top[2], top[3], grey)
			for w in [[0.3, 0.68, 0.17], [0.68, 0.3, 0.17], [0.72, 0.72, 0.13]]:
				for layer in 2:
					var h: float = w[2] + (0.025 if layer == 0 else 0.0); var pane := []
					for e in [[-1, -1], [1, -1], [1, 1], [-1, 1]]: pane.append(low + a * (w[0] + e[0] * h) + b * (w[1] + e[1] * h) + out * (0.03 + layer * 0.03))
					if flip: pane.reverse()
					s.quad(pane[0], pane[1], pane[2], pane[3], frame if layer == 0 else glass)
		s.tube(Vector3(c[0], -0.1, c[1]), Vector3(c[0], 8.2, c[1]), 1.55, Color(0.52, 0.5, 0.46), 6); _hit_box(Transform3D(Basis.IDENTITY, Vector3(c[0], 1.5, c[1])), Vector3(2.6, 3, 2.6))
	_add(root, "CubeHouses", s.done(), mats.paint)
func _markthal(root: Node3D) -> void:
	## The horseshoe-shaped market hall. You can ride straight through it.
	var p: Array = data.marks.markthal; var best := 0.0; var u := Vector2.RIGHT
	for i in p.size():
		var e := Vector2(p[i][0], p[i][1]) - Vector2(p[i - 1][0], p[i - 1][1])
		if e.length() > best: best = e.length(); u = e.normalized()
	var v := Vector2(u.y, -u.x); var lo := Vector2.INF; var hi := -Vector2.INF
	for q in p: var c := Vector2(Vector2(q[0], q[1]).dot(u), Vector2(q[0], q[1]).dot(v)); lo = lo.min(c); hi = hi.max(c)
	var m := (lo + hi) / 2; var c0 := u * m.x + v * m.y; var L := (hi.x - lo.x) / 2; var W := (hi.y - lo.y) / 2; print("markthal ", c0, " half ", L, " x ", W)
	var out := []; var inn := []
	for i in 17:
		var t := PI * i / 16.0; var x := -cos(t); var y := sin(t); var f := signf(x) * absf(x) ** 0.62
		out.append(Vector2(f * W, 39.0 * y ** 0.55)); inn.append(Vector2(f * (W - 11.0), 32.0 * y ** 0.6))
	var at := func(q: Vector2, e: float) -> Vector3: var w := c0 + u * e * L + v * q.x; return Vector3(w.x, q.y, w.y)
	var s := Shape.new(); var inside := Shape.new(); var rng := RandomNumberGenerator.new(); rng.seed = 5
	for i in 16:
		s.quad(at.call(out[i], -1), at.call(out[i + 1], -1), at.call(out[i + 1], 1), at.call(out[i], 1), Color(0.55, 0.55, 0.52))
		for e: float in [-1.0, 1.0]:
			var q := [at.call(out[i], e), at.call(out[i + 1], e), at.call(inn[i + 1], e), at.call(inn[i], e)]
			if e > 0: s.quad(q[0], q[1], q[2], q[3], Color(0.5, 0.5, 0.48))
			else: s.quad(q[3], q[2], q[1], q[0], Color(0.5, 0.5, 0.48))
		for j in 24:
			var a := -1.0 + j / 12.0; var b := a + 1.0 / 12.0; var col := Color.from_hsv(fposmod(rng.randf_range(-0.12, 0.34), 1.0), rng.randf_range(0.45, 0.8), rng.randf_range(0.45, 0.85))
			inside.quad(at.call(inn[i], b), at.call(inn[i + 1], b), at.call(inn[i + 1], a), at.call(inn[i], a), col)
		if out[i].y < 6.0 or out[i + 1].y < 6.0:
			for r in [out, inn]:
				var a: Vector3 = at.call(r[i], -1); var b: Vector3 = at.call(r[i + 1], -1); var c: Vector3 = at.call(r[i + 1], 1); var d: Vector3 = at.call(r[i], 1); _hit(a, PackedVector3Array([a, b, c, a, c, d]))
	var windows := Shape.new()
	for i in range(1, 15):
		for j in 26:
			var a := -0.97 + j * 0.0755; var A: Vector2 = out[i].lerp(out[i + 1], 0.25); var B: Vector2 = out[i].lerp(out[i + 1], 0.7); var n := Vector2(A.y - B.y, B.x - A.x).normalized() * 0.06
			if (A + n).length() < A.length(): n = -n
			windows.quad(at.call(A + n, a), at.call(B + n, a), at.call(B + n, a + 0.04), at.call(A + n, a + 0.04), Color(0.14, 0.17, 0.19))
	for m2 in [[s, "Markthal"], [inside, "MarkthalInside"], [windows, "MarkthalWindows"]]: _add(root, m2[1], m2[0].done(), mats.paint)
	var stalls := Shape.new()
	for i in 10:
		for side: float in [-1.0, 1.0]:
			var q: Vector3 = at.call(Vector2(side * 9.0, 0), -0.8 + i * 0.175); stalls.base = Transform3D(Basis(Vector3(u.x, 0, u.y), Vector3.UP, Vector3(-u.y, 0, u.x)), q)
			stalls.box(Vector3(0, 0.5, 0), Vector3(4, 1, 2), Color(0.42, 0.32, 0.22)); stalls.box(Vector3(0, 2.6, 0), Vector3(4.6, 0.12, 3), [Color(0.6, 0.15, 0.12), Color(0.2, 0.4, 0.3), Color(0.75, 0.55, 0.15)][i % 3]); stalls.tube(Vector3(-1.9, 0, 0.9), Vector3(-1.9, 2.6, 0.9), 0.04, Color(0.3, 0.3, 0.3)); stalls.tube(Vector3(1.9, 0, 0.9), Vector3(1.9, 2.6, 0.9), 0.04, Color(0.3, 0.3, 0.3))
			for g in 6: stalls.box(Vector3(-1.6 + g * 0.64, 1.06, 0), Vector3(0.5, 0.2, 1.5), Color.from_hsv(rng.randf_range(0, 0.33), 0.7, 0.65))
			_hit_box(stalls.base * Transform3D(Basis.IDENTITY, Vector3(0, 0.5, 0)), Vector3(4, 1, 2))
	_add(root, "MarketStalls", stalls.done(), mats.paint, true, 300.0)

func _shops() -> void:
	## A kapsalon shop against a real wall: counter, awning, sign and a bike rack.
	var root := Node3D.new(); root.name = "Shops"; city.add_child(root); var font := FontFile.new(); font.load_bitmap_font(tex + "/pixel_font.fnt"); font.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED; ResourceSaver.save(font, "res://city/pixel_font.res", ResourceSaver.FLAG_COMPRESS)
	for q in data.shops:
		var shop := Node3D.new(); shop.name = "Shop"; root.add_child(shop, true); var n := Vector3(q.nx, 0, q.nz); shop.transform = Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), Vector3(q.x, 0, q.z))
		var s := Shape.new(); var wood := Color(0.35, 0.23, 0.15); var dark := Color(0.12, 0.17, 0.15)
		s.box(Vector3(0, 1.55, 0.12), Vector3(6.2, 3.1, 0.24), dark); s.box(Vector3(0, 0.5, 0.42), Vector3(4.4, 1.0, 0.5), Color(0.5, 0.12, 0.1)); s.box(Vector3(0, 1.04, 0.5), Vector3(4.6, 0.08, 0.75), wood); s.box(Vector3(0, 3.45, 0.3), Vector3(6.2, 0.85, 0.3), Color(0.1, 0.09, 0.08))
		for i in 12: s.base = Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(-2.75 + i * 0.5, 2.72, 0.95)); s.box(Vector3.ZERO, Vector3(0.5, 0.05, 1.5), Color(0.62, 0.12, 0.1) if i % 2 else Color(0.85, 0.8, 0.68))
		s.base = Transform3D.IDENTITY
		for x in [-2.95, 2.95]: s.box(Vector3(x, 0.9, 0.5), Vector3(0.7, 1.7, 0.05), Color(0.16, 0.16, 0.14)) # Menu boards.
		for i in 5: s.tube(Vector3(4.2 + i * 0.75, 0, 1.0), Vector3(4.2 + i * 0.75, 0.75, 1.0), 0.03, Color(0.6, 0.62, 0.62)); s.tube(Vector3(4.2 + i * 0.75, 0.75, 1.0), Vector3(4.2 + i * 0.75, 0.75, 1.9), 0.03, Color(0.6, 0.62, 0.62)); s.tube(Vector3(4.2 + i * 0.75, 0.75, 1.9), Vector3(4.2 + i * 0.75, 0, 1.9), 0.03, Color(0.6, 0.62, 0.62))
		_add(shop, "Front", s.done(), mats.paint); var b := BoxMesh.new(); b.size = Vector3(4.2, 1.35, 0.06); _add(shop, "Light", b, mats.glow, false, 0.0, Vector3(0, 1.78, 0.26))
		var t := TextMesh.new(); t.text = "KAPSALON"; t.font = font; t.font_size = 16; t.pixel_size = 0.001
		var l := Label3D.new(); l.name = "Sign"; l.text = "KAPSALON"; l.font = font; l.font_size = 16; l.pixel_size = 0.044; l.modulate = Color(1.0, 0.76, 0.25); l.outline_size = 0; l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS; l.position = Vector3(0, 3.45, 0.47); shop.add_child(l)
		var o := OmniLight3D.new(); o.name = "Glow"; o.light_color = Color(1, 0.72, 0.38); o.light_energy = 1.6; o.omni_range = 6.0; o.position = Vector3(0, 2.1, 1.6); o.distance_fade_enabled = true; o.distance_fade_begin = 60.0; shop.add_child(o)
		_hit_box(shop.transform * Transform3D(Basis.IDENTITY, Vector3(0, 1, 0.35)), Vector3(6.2, 2, 0.7))

func _collisions() -> void:
	var body := StaticBody3D.new(); body.name = "Solid"; body.collision_layer = 1; body.collision_mask = 0; city.add_child(body); var n := 0
	for k in solid:
		var c := CollisionShape3D.new(); c.name = "Solid_%d_%d" % [k.x, k.y]; var s := ConcavePolygonShape3D.new(); s.backface_collision = true; var o := _centre(k); var f := PackedVector3Array(); f.resize(solid[k].size())
		for i in f.size(): f[i] = solid[k][i] - o
		s.set_faces(f); c.shape = s; c.position = o; body.add_child(c); n += f.size() / 3
	print("collision triangles ", n)
