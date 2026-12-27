extends SceneTree
## Step 3 of building the city: makes the Godot scene from the shapes and textures.
## godot --headless --path <project> --script build_city.gd -- <data>/out <textures> <this folder>

const Shape := preload("shape.gd")
const Squares := preload("squares.gd")
const Car := preload("car.gd")
const Details := preload("details.gd")
const HIDE_AT := {mark = 260.0, kerb = 260.0, gutter = 120.0, path = 500.0, rail = 260.0} # metres
const PAINTS := [Color(0.5, 0.12, 0.1), Color(0.75, 0.75, 0.72), Color(0.2, 0.24, 0.33), Color(0.16, 0.17, 0.17), Color(0.48, 0.5, 0.5), Color(0.27, 0.34, 0.28), Color(0.6, 0.55, 0.43), Color(0.33, 0.42, 0.5)] # Colours of parked cars.
const NEON := {pink = Color(1.0, 0.2, 0.45), blue = Color(0.15, 0.7, 1.0), amber = Color(1.0, 0.6, 0.18), violet = Color(0.6, 0.3, 1.0), green = Color(0.25, 1.0, 0.55), cream = Color(1.0, 0.82, 0.55)}
const WORDS := ["BAR", "CAFÉ", "010", "HOTEL", "OPEN", "ROFFA", "TATTOO", "JAZZ", "CLUB", "WELKOM", "24 UUR", "DANSEN", "LIVE", "NACHTWINKEL", "BIOSCOOP", "MAAS", "ROTTERDAM", "KARAOKE", "GEZELLIG", "KUNST"]
var lights := [] # Every lamp and sign: x, y, z, red, green, blue, reach.
var bottoms := [] # The foot of every wall: from, to, outward.
var data: Dictionary
var surface: Image
var walks := {}
var near := {} # Map square of 8 m -> what stands there. See _know().
var posts := [] # Where people stand still: x, z, and which way they look.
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
	_landmarks(); _shops(); _neon(); _on_the_walls(); print("landmarks ", Time.get_ticks_msec() - t)
	_collisions()
	var p := PackedScene.new(); _own(city); p.pack(city)
	print("save ", ResourceSaver.save(p, "res://city/city.scn", ResourceSaver.FLAG_COMPRESS))
	var info := {}
	for k in ["bounds", "shops", "customers", "sidewalks", "names", "spots", "chunk"]: info[k] = data[k]
	info.lights = lights; info.posts = posts
	info.bridges = data.decks.values().map(func(e: Dictionary) -> Dictionary: return {a = e.a, b = e.b, h = e.h})
	var f := FileAccess.open("res://city/info.json", FileAccess.WRITE); f.store_string(JSON.stringify(info)); f.close()
	for n in ["surface", "map"]: DirAccess.copy_absolute(src + "/" + n + ".png", "res://city/" + n + ".png")
	print("done ", Time.get_ticks_msec() - t); quit()

func _own(n: Node) -> void:
	for c in n.get_children(): c.owner = city; _own(c)

# ------------------------------------------------------------------ materials
## True if this was already made from the newest picture: that saves a lot of waiting.
func _is_made(path: String, from: String) -> bool: return FileAccess.file_exists(path) and FileAccess.get_modified_time(path) > FileAccess.get_modified_time(from)
func _picture(n: String, scissor := false) -> Texture2D:
	var path := "res://city/textures/" + n + ".res"
	if _is_made(path, tex + "/" + n + ".png"): return load(path)
	var im := Image.load_from_file(tex + "/" + n + ".png")
	im.generate_mipmaps()
	im.compress(Image.COMPRESS_BPTC if n.ends_with("_n") else Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_GENERIC if n.ends_with("_n") else Image.COMPRESS_SOURCE_SRGB)
	ResourceSaver.save(ImageTexture.create_from_image(im), path, ResourceSaver.FLAG_COMPRESS); return load(path)
## Several pictures of the same size as one: the shader can pick any of them.
func _pictures(n: String, names: Array, ending: String) -> Texture2DArray:
	var layers: Array[Image] = []; var path := "res://city/textures/" + n + ".res"
	if names.all(func(k) -> bool: return _is_made(path, tex + "/" + k + ending + ".png")): return load(path)
	for k in names:
		var im := Image.load_from_file(tex + "/" + k + ending + ".png"); im.convert(Image.FORMAT_RGBA8); im.generate_mipmaps()
		if ending: im.compress_from_channels(Image.COMPRESS_BPTC, Image.USED_CHANNELS_RGB)
		else: im.compress_from_channels(Image.COMPRESS_S3TC, Image.USED_CHANNELS_RGBA)
		layers.append(im)
	var arr := Texture2DArray.new(); arr.create_from_images(layers); ResourceSaver.save(arr, path, ResourceSaver.FLAG_COMPRESS); return load(path)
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
	var fronts := []; for i in 24: fronts.append("facade_%02d" % i)
	var walls := ["w_red", "w_yellow", "w_dark", "w_concrete", "w_stone", "w_metal"]; var bumps := _picture("bumps")
	_shader_mat("wall", "wall", {fronts = _pictures("fronts", fronts, ""), fronts_n = _pictures("fronts_n", fronts, "_n"), walls = _pictures("walls", walls, ""), walls_n = _pictures("walls_n", walls, "_n"), bumps = bumps})
	var sizes := {asphalt = 3.2, cycle = 3.2, tiles = 2.4, brick = 2.4, clinker = 2.4, grass = 3.0, path = 2.5, kerb = 3.0, deck = 3.2}
	for k in sizes: _shader_mat(k, "ground", {picture = _picture(k), picture_n = _picture(k + "_n"), bumps = bumps, metres = sizes[k], puddles = {grass = 0.35, deck = 0.6}.get(k, 1.0)})
	_shader_mat("mark", "ground", {picture = load("res://city/textures/deck.res"), picture_n = load("res://city/textures/deck_n.res"), bumps = bumps, metres = 3.2, tint = Color(1.45, 1.44, 1.4)})
	_shader_mat("roof", "roof", {flat_roof = _picture("roof_flat"), tiles = _picture("roof_tiles"), bumps = bumps})
	_shader_mat("water", "water", {bumps = bumps}); _shader_mat("bark", "bark", {bumps = bumps}); _plain("sign_white", Color(0.9, 0.9, 0.88), 0.5)
	_shader_mat("leaves", "leaves", {picture = _picture("leaves")})
	_shader_mat("sky", "sky", {clouds = _picture("clouds")})
	_shader_mat("quay", "quay", {picture = _picture("quay"), picture_n = _picture("quay_n"), bumps = bumps})
	for k in ["concrete"]:
		var m := StandardMaterial3D.new(); m.albedo_texture = _picture("w_concrete" if k == "concrete" else k); m.normal_enabled = false; m.vertex_color_use_as_albedo = true; m.roughness = 0.9; m.metallic_specular = 0.2; _keep(k, m)
	_plain("gutter", Color(0.035, 0.033, 0.032), 0.4)
	var iron := StandardMaterial3D.new(); iron.albedo_texture = _picture("cover"); iron.normal_enabled = true; iron.normal_texture = _picture("cover_n"); iron.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; iron.metallic = 0.5; iron.roughness = 0.42; _keep("cover", iron)
	_plain("rail", Color(0.42, 0.42, 0.41), 0.25, 0.7); _shader_mat("paint", "paint", {bumps = bumps}); _shader_mat("pool", "pool", {}); _shader_mat("low_pool", "pool", {always = true}); _plain("steel", Color(0.72, 0.77, 0.79), 0.6)
	var g := StandardMaterial3D.new(); g.albedo_color = Color(1, 0.86, 0.55); g.emission_enabled = true; g.emission = Color(1, 0.75, 0.38); g.emission_energy_multiplier = 0.75; _keep("glow", g)
	var kit := StandardMaterial3D.new(); kit.albedo_color = Color(0.1, 0.1, 0.1); kit.emission_enabled = true; kit.emission_texture = _picture("kapsalon"); kit.emission = Color.BLACK; kit.emission_operator = BaseMaterial3D.EMISSION_OP_ADD; kit.emission_energy_multiplier = 0.95; _keep("kitchen", kit)
	for k in NEON: _shader_mat("neon_" + k, "neon", {color = NEON[k]})
	_shader_mat("neon_shop", "neon", {color = Color(1.0, 0.5, 0.12), strength = 0.4})
	_shader_mat("car", "car", {paints = PackedColorArray(PAINTS)})
	_shader_mat("car_shade", "shade", {square = 0.45, strength = 0.8}); _shader_mat("shade", "shade", {strength = 0.6})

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
				if kind == "wall" and maxf(a.y, maxf(b.y, d.y)) > 5.0:
					for e in [[a, b, 0, 1], [b, d, 1, 2], [d, a, 2, 0]]:
						if e[0].y < 0.3 and e[1].y < 0.3 and e[0].distance_to(e[1]) > 5.0:
							var top := maxf(a.y, maxf(b.y, d.y)); var one: int = idx[i + e[2]]; var two: int = idx[i + e[3]]
							# Also: which window it starts and ends with, colour, height, and how high one floor is.
							bottoms.append([e[0] + o, e[1] + o, n[idx[i]], uv[one].x, uv[two].x, c[one], top, top / maxf(maxf(uv[idx[i]].y, uv[idx[i + 1]].y), uv[idx[i + 2]].y)])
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
func _scatter(n: String, mesh: Mesh, mat: Material, list: Array, place: Callable, tint: Callable, hide: float, shadow := true) -> void:
	# Hiding is measured from the middle of a group. So small things, which hide early, go in small groups.
	var small := hide > 0.0 and hide < 200.0; var size: float = data.chunk / 2.0 if small else data.chunk; var by := {}
	for q in list:
		var t: Transform3D = place.call(q); var k := Vector2i(floori(t.origin.x / size), floori(t.origin.z / size))
		by.get_or_add(k, []).append([t, q])
	for k in by:
		var middle := Vector3((k.x + 0.5) * size, 0, (k.y + 0.5) * size); var big := _chunk(middle.x, middle.z)
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = mesh; mm.instance_count = by[k].size()
		for i in by[k].size(): var t: Transform3D = by[k][i][0]; t.origin -= middle; mm.set_instance_transform(i, t); mm.set_instance_color(i, tint.call(by[k][i][1]))
		var i := MultiMeshInstance3D.new(); i.name = n; i.multimesh = mm; i.material_override = mat; i.visibility_range_end = hide + (25.0 if small else 0.0); i.position = middle - _centre(big)
		if not shadow: i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_chunk_node(big).add_child(i, true)
func _things() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 3
	for q in data.shops: # No tree in front of our own shops.
		data.trees = data.trees.filter(func(t) -> bool: var d := Vector2(t[0] - q.x, t[1] - q.z); var out := d.dot(Vector2(q.nx, q.nz)); return out < -1.0 or out > 12.0 or absf(d.dot(Vector2(q.nz, -q.nx))) > 6.5)
	_more_lamps(); Squares.new().build(self) # First, because it also adds trees, lamps, bikes and walks.
	# Trees: a trunk, and pictures of leaves standing through each other.
	var s := Shape.new(); s.tube(Vector3(0, -0.1, 0), Vector3(0, 0.4, 0), 0.27, Color(0.24, 0.2, 0.17), 10, 0.165); s.tube(Vector3(0, 0.38, 0), Vector3(0, 3.4, 0), 0.167, Color(0.24, 0.2, 0.17), 10, 0.1); s.tube(Vector3(0, 2.7, 0), Vector3(0.9, 4.4, 0.3), 0.08, Color(0.28, 0.23, 0.19), 3, 0.04); s.tube(Vector3(0, 2.9, 0), Vector3(-0.7, 4.6, -0.5), 0.08, Color(0.28, 0.23, 0.19), 3, 0.04)
	var trunk := s.done(); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 16: # Tufts around the middle, each turned another way.
		var an := i * 2.4; var y := 1.0 - 2.0 * (i + 0.5) / 16.0; var out := Vector3(cos(an) * sqrt(1 - y * y), y * 0.85, sin(an) * sqrt(1 - y * y)); var mid := Vector3(0, 5.1, 0) + out * 1.15
		var bs := Basis(Vector3.UP, an * 1.7) * Basis(Vector3.RIGHT, rng.randf_range(-0.7, 0.7)); var h := rng.randf_range(1.05, 1.4)
		for c in [[-1, 1], [1, 1], [1, -1], [-1, 1], [1, -1], [-1, -1]]:
			var p: Vector3 = mid + bs * Vector3(c[0] * h, c[1] * h, 0); st.set_uv(Vector2(c[0] + 1, 1 - c[1]) / 2); st.set_normal((p - Vector3(0, 4.6, 0)).normalized()); st.set_color(Color.WHITE); st.add_vertex(p)
	var crown := st.commit()
	var tp := func(q) -> Transform3D: return Transform3D(Basis(Vector3.UP, q[3]).scaled(Vector3.ONE * q[2]), Vector3(q[0], 0, q[1]))
	_scatter("Trunks", trunk, mats.bark, data.trees, tp, func(_q) -> Color: return Color.WHITE, 220.0)
	_scatter("Leaves", crown, mats.leaves, data.trees, tp, func(q) -> Color: var f := fposmod(q[0] * 7.3 + q[1] * 3.1, 1.0); return Color(0.85 + f * 0.4, 0.85 + f * 0.15, 0.8), 520.0)
	for q in data.trees: _hit_box(Transform3D(Basis.IDENTITY, Vector3(q[0], 1, q[1])), Vector3(0.24, 2, 0.24))
	# Street lamps.
	s = Shape.new(); var g := Color(0.27, 0.3, 0.29); s.tube(Vector3.ZERO, Vector3(0, 5.2, 0), 0.07, g, 6, 0.045); s.tube(Vector3(0, 0, 0), Vector3(0, 0.9, 0), 0.1, g, 8, 0.085); s.tube(Vector3(0, 0, 0), Vector3(0, 0.05, 0), 0.17, g, 8, 0.15); s.box(Vector3(0, 0.62, 0.075), Vector3(0.09, 0.26, 0.04), Color(0.2, 0.22, 0.21)); s.tube(Vector3(0, 5.15, 0), Vector3(0, 5.35, 1.0), 0.035, g); s.box(Vector3(0, 5.33, 1.2), Vector3(0.26, 0.09, 0.66), g, 0.7); s.box(Vector3(0, 5.27, 1.2), Vector3(0.2, 0.03, 0.56), Color(1.0, 0.78, 0.5, 0.5))
	_scatter("Lamps", s.done(), mats.paint, data.lamps, func(q) -> Transform3D: return Transform3D(Basis(Vector3.UP, q[3]), Vector3(q[0], q[1], q[2])), func(_q) -> Color: return Color.WHITE, 260.0)
	var disc := PlaneMesh.new(); disc.size = Vector2(13, 13)
	_scatter("LampPools", disc, mats.pool, data.lamps, func(q) -> Transform3D: return Transform3D(Basis(Vector3.UP, q[3]), Vector3(q[0], q[1] + 0.06, q[2]) + Basis(Vector3.UP, q[3]) * Vector3(0, 0, 1.2)), func(_q) -> Color: return Color.WHITE, 250.0, false)
	for q in data.lamps: var l := Vector3(q[0], q[1] + 5.0, q[2]) + Basis(Vector3.UP, q[3]) * Vector3(0, 0, 1.2); lights.append([snappedf(l.x, 0.1), snappedf(l.y, 0.1), snappedf(l.z, 0.1), 1.0, 0.6, 0.28, 13.0])
	for q in data.lamps: _hit_box(Transform3D(Basis.IDENTITY, Vector3(q[0], q[1] + 1, q[2])), Vector3(0.14, 2, 0.14))
	_furniture()
	# Parked cars.
	var lid := PlaneMesh.new(); lid.size = Vector2.ONE * 0.66; var covers := []
	for q in data.spots: # Manhole covers, a bit aside from the middle of the road.
		var at := Vector2(q[0], q[2]) + Vector2(cos(q[3]), -sin(q[3])) * (0.7 if int(q[0]) % 2 else -0.7)
		if q[1] < 0.1 and _surface_at(at) in [2, 6] and _is_clear(at, {rail = 1.6}) and covers.all(func(c) -> bool: return c.distance_to(at) > 34.0): covers.append(at)
	_scatter("Covers", lid, mats.cover, covers, func(q) -> Transform3D: return Transform3D(Basis(Vector3.UP, q.x), Vector3(q.x, 0.037, q.y)), func(_q) -> Color: return Color.WHITE, 45.0, false); print("covers ", covers.size())
	var w := Color(1, 1, 1); var flat := PlaneMesh.new(); flat.size = Vector2(2.7, 5.2); var under := func(q) -> Transform3D: return Transform3D(Basis(Vector3.UP, q[2]), Vector3(q[0], 0.045, q[1]))
	_scatter("CarShade", flat, mats.car_shade, data.cars, under, func(_q) -> Color: return Color.WHITE, 110.0, false)
	for kind in 3: _scatter("Cars", Car.build(kind), mats.car, data.cars.filter(func(q) -> bool: return [0, 1, 0, 1, 0, 2, 1, 0][posmod(int(q[0] * 3.7 + q[1]), 8)] == kind), func(q) -> Transform3D: return Transform3D(Basis(Vector3.UP, q[2]), Vector3(q[0], 0.02, q[1])), func(q) -> Color: return Color(1, 1, 1, (q[3] + 1) / 16.0), 240.0)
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
		for i in d.size(): # Warm cabin windows.
			var one: Vector3 = d[i]; var two: Vector3 = d[(i + 1) % d.size()]; var far := one.distance_to(two)
			for step in int(far / 2.2): var o := one.lerp(two, (step + 0.5) / int(far / 2.2)); z.tube(o + Vector3(0, 1.2, 0) - (two - one) / far * 0.35, o + Vector3(0, 1.2, 0) + (two - one) / far * 0.35, 0.2, Color(1.0, 0.72, 0.4, 0.5), 4)
		z.tube(Vector3(mid.x, 0, mid.y), Vector3(mid.x, 9.5, mid.y), 0.09, Color(0.45, 0.33, 0.2), 5, 0.05)
	for key in ships: _add(_chunk_node(key), "Ships", ships[key].done(), mats.paint)

## Benches, bins, flower boxes and bollards on the pavements.
func _furniture() -> void:
	var wood := Color(0.36, 0.24, 0.15); var iron := Color(0.1, 0.11, 0.11); var shapes: Array[Shape] = []
	for i in 4: shapes.append(Shape.new())
	for i in 4: shapes[0].box(Vector3(0, 0.45, -0.18 + i * 0.12), Vector3(1.8, 0.045, 0.095), wood)
	for i in 3: shapes[0].box(Vector3(0, 0.6 + i * 0.13, -0.27), Vector3(1.8, 0.095, 0.04), wood)
	for x in [-0.75, 0.75]: shapes[0].box(Vector3(x, 0.22, 0), Vector3(0.06, 0.44, 0.42), iron); shapes[0].box(Vector3(x, 0.65, -0.3), Vector3(0.05, 0.5, 0.04), iron)
	shapes[1].tube(Vector3(0, 0, 0), Vector3(0, 0.95, 0), 0.23, Color(0.13, 0.17, 0.15), 14, 0.26); shapes[1].tube(Vector3(0, 0.95, 0), Vector3(0, 1.05, 0), 0.28, iron, 14, 0.18); shapes[1].box(Vector3(0, 0.75, 0.24), Vector3(0.24, 0.1, 0.06), Color(0.02, 0.02, 0.02))
	shapes[2].box(Vector3(0, 0.3, 0), Vector3(1.3, 0.6, 0.55), Color(0.3, 0.3, 0.29), 1.06); shapes[2].box(Vector3(0, 0.58, 0), Vector3(1.2, 0.06, 0.46), Color(0.1, 0.07, 0.05)); var rng := RandomNumberGenerator.new(); rng.seed = 12
	for i in 26: var p := Vector3(rng.randf_range(-0.55, 0.55), 0.58, rng.randf_range(-0.18, 0.18)); shapes[2].tube(p, p + Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(0.2, 0.5), rng.randf_range(-0.12, 0.12)), 0.05, Color(0.13, 0.2, 0.08) * rng.randf_range(0.8, 1.6), 4, 0.01)
	for i in 3: var x := -1.4 + i * 1.4; shapes[3].tube(Vector3(x, 0, 0), Vector3(x, 0.9, 0), 0.075, iron, 10, 0.065); shapes[3].tube(Vector3(x, 0.72, 0), Vector3(x, 0.79, 0), 0.08, Color(0.75, 0.75, 0.72), 10)
	# Tables, chairs and a parasol in front of the houses.
	var set_out := Shape.new(); var cane := Color(0.45, 0.31, 0.18)
	for t in [-1.0, 1.0]:
		set_out.tube(Vector3(t, 0, 0), Vector3(t, 0.72, 0), 0.03, iron, 6); set_out.tube(Vector3(t, 0, 0), Vector3(t, 0.02, 0), 0.2, iron, 12); set_out.tube(Vector3(t, 0.72, 0), Vector3(t, 0.75, 0), 0.34, cane, 18); set_out.tube(Vector3(t, 0.75, 0.05), Vector3(t, 0.83, 0.05), 0.035, Color(1.0, 0.62, 0.25, 0.5), 8)
		for c in [-0.55, 0.55]:
			set_out.box(Vector3(t + c, 0.45, 0), Vector3(0.4, 0.04, 0.4), cane); set_out.box(Vector3(t + c * 1.36, 0.72, 0), Vector3(0.04, 0.42, 0.4), cane)
			for q in [[-0.17, -0.17], [0.17, -0.17], [-0.17, 0.17], [0.17, 0.17]]: set_out.box(Vector3(t + c + q[0], 0.22, q[1]), Vector3(0.03, 0.44, 0.03), iron)
	set_out.tube(Vector3(0, 0, 0), Vector3(0, 2.4, 0), 0.03, Color(0.75, 0.72, 0.65), 8); set_out.tube(Vector3(0, 2.0, 0), Vector3(0, 2.5, 0), 1.3, Color(0.5, 0.13, 0.1), 8, 0.03)
	var terraces := []; var seat_rng := RandomNumberGenerator.new(); seat_rng.seed = 31
	for b in bottoms:
		var out: Vector3 = b[2]; out.y = 0; out = out.normalized(); var spot: Vector3 = b[0].lerp(b[1], seat_rng.randf_range(0.25, 0.75)) + out * 1.35; spot.y = 0
		if b[0].distance_to(b[1]) < 8.0 or seat_rng.randf() > 0.4 or terraces.any(func(q) -> bool: return q[0].distance_to(spot) < 30.0) or not _is_free(Vector2(spot.x, spot.z)): continue
		if not data.sidewalks.any(func(w) -> bool: return absf(w[0] - spot.x) < 60.0 and range(0, w.size() - 1, 4).any(func(i) -> bool: return Vector2(w[i], w[i + 1]).distance_to(Vector2(spot.x, spot.z)) < 7.0)): continue
		var turn := Basis(Vector3.UP.cross(out), Vector3.UP, out); terraces.append([spot, turn]); _hit_box(Transform3D(turn, spot + Vector3.UP * 0.5), Vector3(3.4, 1, 0.7))
	_scatter("Terraces", set_out.done(), mats.paint, terraces, func(q) -> Transform3D: return Transform3D(q[1], q[0]), func(_q) -> Color: return Color.WHITE, 110.0, false); print("terraces ", terraces.size())
	var lists := [[], [], [], []]; var sizes := [Vector3(1.8, 0.9, 0.5), Vector3(0.5, 1, 0.5), Vector3(1.3, 0.8, 0.55), Vector3(0.2, 0.9, 0.2)]
	for i in range(0, data.lamps.size()): # Each lamp has something standing a few steps further.
		var q: Array = data.lamps[i]; if q[1] > 0.3 or rng.randf() < 0.25: continue
		var turn := Basis(Vector3.UP, q[3]); var at := Vector3(q[0], 0, q[2]) + turn * Vector3(4.5 if i % 2 else -4.5, 0, -0.5); var kind: int = [0, 1, 2, 3, 1, 0][rng.randi() % 6]
		var here := Vector2(at.x, at.z); if not _is_free(here): continue
		lists[kind].append([at, turn]); 
		for x in ([-1.4, 0.0, 1.4] if kind == 3 else [0.0]): _hit_box(Transform3D(turn, at + turn.x * x + Vector3.UP * 0.45), sizes[kind])
	for i in 4: _scatter(["Benches", "Bins", "Flowers", "Bollards"][i], shapes[i].done(), mats.paint, lists[i], func(q) -> Transform3D: return Transform3D(q[1], q[0]), func(_q) -> Color: return Color.WHITE, 90.0, false)
	Details.new().build(self)
	print("furniture ", lists.map(func(l) -> int: return l.size()))
## Awnings above some of the shops, and rain pipes at the corners of houses.
func _on_the_walls() -> void:
	var dice := func(x: float, y: float) -> float: return fposmod(sin(x * 127.1 + y * 311.7) * 43758.5, 1.0)
	var walked := {}
	for w in data.sidewalks:
		for i in range(0, w.size() - 3, 2):
			var a := Vector2(w[i], w[i + 1]); var b := Vector2(w[i + 2], w[i + 3]); var steps := ceili(a.distance_to(b) / 2.0) + 1
			for j in steps:
				for off in [Vector2.ZERO, Vector2(2, 2), Vector2(-2, 2), Vector2(2, -2), Vector2(-2, -2)]: walked[Vector2i(((a.lerp(b, float(j) / steps) + off) / 5.0).floor())] = true
	var awnings := []; var pipes := []; var cloth := [Color(0.42, 0.1, 0.09), Color(0.1, 0.22, 0.17), Color(0.62, 0.55, 0.42), Color(0.12, 0.16, 0.26), Color(0.55, 0.3, 0.1), Color(0.2, 0.2, 0.21)]
	for b in bottoms:
		var out: Vector3 = b[2]; out.y = 0; out = out.normalized(); var turn := Basis(Vector3.UP.cross(out), Vector3.UP, out); var c: Color = b[5]; var long: float = b[0].distance_to(b[1])
		var brick: bool = roundi(c.a * 255.0) / 3 % 8 in [0, 1, 2, 5]
		if brick and b[6] < 24.0: pipes.append([b[0].lerp(b[1], 0.22 / long) + out * 0.08, turn, b[6]])
		# The same sum as in wall.gdshader: is there a row of shops at the bottom of this wall?
		c = Color(int(c.r * 255.0) / 255.0, int(c.g * 255.0) / 255.0, int(c.b * 255.0) / 255.0, c.a) # The graphics card keeps colours in 256 steps.
		var house := fposmod(sin(Vector3(c.r, c.g, c.b).dot(Vector3(12.9, 78.2, 37.7))) * 4375.5, 1.0)
		var mid: Vector3 = b[0].lerp(b[1], 0.5) + out * 2.5
		if roundi(c.a * 255.0) % 3 != 0 or house > 0.42 or not walked.has(Vector2i(floori(mid.x / 5.0), floori(mid.z / 5.0))): continue
		var from: float = minf(b[3], b[4]); var to: float = maxf(b[3], b[4]); var wide := long / (to - from)
		for number in range(ceili(from), floori(to)):
			var at: Vector3 = b[0].lerp(b[1], (number + 0.5 - b[3]) / (b[4] - b[3])); at.y = 0
			if dice.call(number, house) > 0.4 or b[7] < 2.5 or data.shops.any(func(q) -> bool: return Vector2(q.x - at.x, q.z - at.z).length() < 8.0): continue
			awnings.append([at + Vector3.UP * b[7] * 0.805, turn, wide * 0.93, cloth[int(dice.call(house * 9.0, number * 3.0) * 5.99)]])
	var s := Shape.new(); var canvas := Color(1, 1, 1, 0.8); var dark := Color(0.55, 0.55, 0.55, 0.8)
	for i in 10: # One metre wide, in stripes. Drawn from above and from below.
		var x := i / 10.0 - 0.5; var col := canvas if i % 2 else dark; var p := [Vector3(x, 0, 0.02), Vector3(x + 0.1, 0, 0.02), Vector3(x + 0.1, -0.26, 1.05), Vector3(x, -0.26, 1.05), Vector3(x, -0.42, 1.06), Vector3(x + 0.1, -0.42, 1.06)]
		s.quad(p[0], p[1], p[2], p[3], col); s.quad(p[3], p[2], p[1], p[0], col); s.quad(p[3], p[2], p[5], p[4], col); s.quad(p[4], p[5], p[2], p[3], col)
	for x in [-0.5, 0.5]: s.tube(Vector3(x, -0.4, 0.02), Vector3(x, -0.27, 1.04), 0.008, Color(0.3, 0.3, 0.3), 4)
	_scatter("Awnings", s.done(), mats.paint, awnings, func(q) -> Transform3D: return Transform3D(q[1] * Basis.from_scale(Vector3(q[2], 1, 1)), q[0]), func(q) -> Color: return q[3], 140.0)
	s = Shape.new(); s.tube(Vector3.ZERO, Vector3.UP, 0.045, Color(0.3, 0.31, 0.31), 6)
	_scatter("RainPipes", s.done(), mats.paint, pipes, func(q) -> Transform3D: return Transform3D(q[1] * Basis.from_scale(Vector3(1, q[2] - 0.1, 1)), q[0]), func(_q) -> Color: return Color.WHITE, 110.0, false)
	print("awnings ", awnings.size(), ", rain pipes ", pipes.size())
## Nothing stands on a road, in a car, in a wall or in front of our shops.
func _is_free(at: Vector2) -> bool:
	for x in [-1.5, 0.0, 1.5]:
		for y in [-1.5, 0.0, 1.5]:
			if _surface_at(at + Vector2(x, y)) in [1, 2, 3, 6, 7]: return false # Only on pavement and grass.
	if walks.is_empty(): # Every spot where people walk, in squares of 1 metre.
		for w in data.sidewalks:
			for i in range(0, w.size() - 3, 2):
				var a := Vector2(w[i], w[i + 1]); var b := Vector2(w[i + 2], w[i + 3]); var steps := ceili(a.distance_to(b)) + 1
				for step in steps + 1: walks[Vector2i(a.lerp(b, float(step) / steps).floor())] = true
	for x in range(-1, 2):
		for y in range(-1, 2):
			if walks.has(Vector2i(at.floor()) + Vector2i(x, y)): return false
	return _is_clear(at, {spot = 4.0, customer = 3.0, car = 3.0, bike = 3.0, tree = 1.9, shop = 11.0, wall = 1.1, rail = 2.4, thing = 0.0})
## Remembers where things are, in squares of 8 metres. Then _is_clear only has to look at what is close by.
func _know(kind: String, from: Vector2, reach: float, to := Vector2.INF) -> void:
	if to == Vector2.INF: to = from
	var low := ((from.min(to) - Vector2.ONE * reach) / 8.0).floor(); var high := ((from.max(to) + Vector2.ONE * reach) / 8.0).floor()
	for x in range(int(low.x), int(high.x) + 1):
		for y in range(int(low.y), int(high.y) + 1): near.get_or_add(Vector2i(x, y), []).append([kind, from, to, reach])
func _know_walk(w: Array) -> void:
	for i in range(0, w.size() - 3, 2): _know("walk", Vector2(w[i], w[i + 1]), 1.4, Vector2(w[i + 2], w[i + 3]))
## "room" says how far to stay from each kind of thing. A "thing" brings its own distance.
func _is_clear(at: Vector2, room: Dictionary) -> bool:
	if near.is_empty():
		for q in data.spots: _know("spot", Vector2(q[0], q[2]), 4.0)
		for q in data.customers: _know("customer", Vector2(q.x, q.z), 5.0)
		for q in data.cars: _know("car", Vector2(q[0], q[1]), 3.0)
		for q in data.bikes: _know("bike", Vector2(q[0], q[1]), 3.0)
		for q in data.trees: _know("tree", Vector2(q[0], q[1]), 2.0)
		for q in data.lamps: _know("lamp", Vector2(q[0], q[2]), 1.6)
		for q in data.shops: _know("shop", Vector2(q.x, q.z), 11.0)
		for w in data.sidewalks: _know_walk(w)
		for w in data.tracks:
			for i in range(0, w.size() - 3, 2): _know("rail", Vector2(w[i], w[i + 1]), 2.4, Vector2(w[i + 2], w[i + 3]))
		for b in bottoms: _know("wall", Vector2(b[0].x, b[0].z), 1.2, Vector2(b[1].x, b[1].z))
	for q in near.get(Vector2i((at / 8.0).floor()), []):
		if room.has(q[0]) and Geometry2D.get_closest_point_to_segment(at, q[1], q[2]).distance_to(at) < (q[3] if q[0] == "thing" else room[q[0]]): return false
	return true
## What is on the ground: 0 pavement, 1 water, 2 road, 3 cycle path, 4 house, 5 grass, 6 brick, 7 bridge.
func _surface_at(at: Vector2) -> int:
	if surface == null: surface = Image.load_from_file(src + "/surface.png")
	var x := floori(at.x - data.bounds[0]); var y := floori(at.y - data.bounds[2])
	return surface.get_pixel(x, y).r8 if x >= 0 and y >= 0 and x < surface.get_width() and y < surface.get_height() else 1
## The map only knows some street lamps, so empty pavements and bridges get extra ones.
func _more_lamps() -> void:
	data.lamps = data.lamps.filter(func(q) -> bool: return not _surface_at(Vector2(q[0], q[2])) in [2, 3, 6]) # No lamp where you ride.
	data.cars = data.cars.filter(func(c) -> bool: return not data.lamps.any(func(q) -> bool: return Vector2(q[0], q[2]).distance_to(Vector2(c[0], c[1])) < 2.4))
	var there := {}
	var put := func(x: float, y: float, z: float, yaw: float, room: float) -> void:
		var at := Vector2(x, z); var k := Vector2i((at / 30.0).floor())
		for i in range(-1, 2):
			for j in range(-1, 2):
				for q in there.get(k + Vector2i(i, j), []):
					if q.distance_to(at) < room: return
		if room > 0.0 and data.cars.any(func(c) -> bool: return Vector2(c[0], c[1]).distance_to(at) < 3.2): return
		there.get_or_add(k, []).append(at)
		if room > 0.0: data.lamps.append([x, y, z, yaw])
	for q in data.lamps: put.call(q[0], q[1], q[2], 0.0, 0.0)
	var roads := {}
	for q in data.spots: roads.get_or_add(Vector2i(floori(q[0] / 20.0), floori(q[2] / 20.0)), []).append(Vector2(q[0], q[2]))
	for w in data.sidewalks:
		for i in range(0, w.size() - 3, 2):
			var a := Vector2(w[i], w[i + 1]); var b := Vector2(w[i + 2], w[i + 3])
			for step in maxi(1, int(a.distance_to(b) / 10.0)):
				var p := a.lerp(b, (step + 0.5) / maxi(1, int(a.distance_to(b) / 10.0))); var best := Vector2.INF; var k := Vector2i((p / 20.0).floor())
				for x in range(-1, 2):
					for y in range(-1, 2):
						for r: Vector2 in roads.get(k + Vector2i(x, y), []):
							if r.distance_to(p) < best.distance_to(p): best = r
				if best == Vector2.INF or best.distance_to(p) < 5.0 or best.distance_to(p) > 18.0: continue
				var d := (best - p).normalized(); p += d * 1.1; put.call(p.x, 0.0, p.y, atan2(d.x, d.y), 27.0)
	for n in data.decks:
		var e: Dictionary = data.decks[n]; var middle := (Vector2(e.a[0], e.a[1]) + Vector2(e.b[0], e.b[1])) / 2.0; var along := (Vector2(e.b[0], e.b[1]) - Vector2(e.a[0], e.a[1])).normalized()
		for r in e.rails:
			var p := Vector2(r[0], r[2]); var in_way := along.orthogonal(); in_way *= signf(in_way.dot(middle - p)); p += in_way * 0.35; put.call(p.x, r[1], p.y, atan2(in_way.x, in_way.y), 30.0)
	print("lamps ", data.lamps.size())
# ------------------------------------------------------------------ landmarks
func _landmarks() -> void:
	var root := Node3D.new(); root.name = "Landmarks"; city.add_child(root)
	# Erasmusbrug: legs lean back to a bend, then go almost straight up.
	var s := Shape.new(); var pale := Color(0.74, 0.8, 0.83, 0.8); var al := Vector3(0.821, 0, 0.571); var ac := Vector3(-0.571, 0, 0.821); var foot := Vector3(167, 0, 413)
	var deck_y := func(d: float) -> float: var e: Dictionary = data.decks.Erasmusbrug; var A := Vector2(e.a[0], e.a[1]); var B := Vector2(e.b[0], e.b[1]); var p := foot + al * d; var u := (Vector2(p.x, p.z) - A).dot(B - A) / (B - A).length_squared(); return 9.0 * sin(PI * clampf(u, 0, 1)) ** 2
	var at_rail := func(p: Vector3) -> Vector3: # The spot on the railing closest to p.
		var best := Vector3.INF
		for r in data.decks.Erasmusbrug.rails:
			var q := Geometry3D.get_closest_point_to_segment(p, Vector3(r[0], r[1], r[2]), Vector3(r[3], r[4], r[5]))
			if Vector2(q.x - p.x, q.z - p.z).length() < Vector2(best.x - p.x, best.z - p.z).length(): best = q
		return best
	var slab := func(p: Vector3, hx: float, hz: float) -> Array: return [p - al * hx - ac * hz, p - al * hx + ac * hz, p + al * hx + ac * hz, p + al * hx - ac * hz]
	for side: float in [-1.0, 1.0]:
		var a := foot + ac * side * 18.2 + Vector3.DOWN * 2.5; var bend := foot + al * 33 + ac * side * 2.2 + Vector3.UP * 76
		var low: Array = slab.call(a, 5.5, 1.7); var high: Array = slab.call(bend, 3.6, 1.9); s.hull(low, high, pale); _hit_box(Transform3D(Basis(al, Vector3.UP, ac), foot + ac * side * 18.2 + al * 4 + Vector3.UP * 9), Vector3(12, 14, 3.4))
		s.hull(slab.call(foot + ac * side * 18.4 + al * 45 + Vector3.UP * 1.0, 52.0, 1.1), slab.call(foot + ac * side * 18.4 + al * 45 + Vector3.UP * 5.5, 52.0, 1.1), pale)
	s.hull(slab.call(foot + al * 33 + Vector3.UP * 75, 3.6, 4.1), slab.call(foot + al * 36.5 + Vector3.UP * 139, 1.6, 1.6), pale)
	s.hull(slab.call(foot + al * 97 + Vector3.DOWN * 3, 9, 21), slab.call(foot + al * 97 + Vector3.UP * 3.5, 9, 21), Color(0.5, 0.5, 0.47))
	for side: float in [-1.0, 1.0]:
		for i in 16:
			var t := foot + al * (33.4 + i * 0.14) + ac * side * 1.4 + Vector3.UP * (82 + i * 3.1); var d := -28.0 - i * 15.4; var low_end: Vector3 = at_rail.call(foot + al * d + ac * side * 16.6); s.tube(low_end + Vector3.UP * 0.2, t, 0.13, Color(0.82, 0.85, 0.86, 0.8), 4); s.box(low_end, Vector3(0.7, 0.9, 0.7), pale, 0.7)
		for i in 4: s.tube(foot + al * (97 + i * 1.2) + ac * side * 15 + Vector3.UP * 3, foot + al * 36.6 + ac * side * 1.2 + Vector3.UP * (126 + i * 2), 0.32, pale, 5)
	# Willemsbrug: two red gates.
	var red := Color(0.68, 0.12, 0.1, 0.8); var d2 := Vector3(-0.598, 0, -0.801); var c2 := Vector3(0.801, 0, -0.598)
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
	_add(root, "Railings", s.done(), mats.paint)
	if data.marks.has("markthal"): _markthal(root)
	_cube_houses(root)
func _cube_houses(root: Node3D) -> void:
	## Cubes of 7.5 metres that balance on one corner, each on its own pole.
	var s := Shape.new(); var yellow := Color(0.78, 0.6, 0.17); var grey := Color(0.4, 0.41, 0.4); var glass := Color(0.13, 0.16, 0.18); var warm := Color(1.0, 0.72, 0.4, 0.5); var frame := Color(0.85, 0.84, 0.78)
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
					s.quad(pane[0], pane[1], pane[2], pane[3], frame if layer == 0 else (warm if fposmod(c[0] * 7.7 + i * 3.1 + w[0] * 9.0, 1.0) < 0.45 else glass))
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
			windows.quad(at.call(A + n, a), at.call(B + n, a), at.call(B + n, a + 0.04), at.call(A + n, a + 0.04), Color(1.0, 0.74, 0.42, 0.5) if fposmod(i * 7.31 + j * 3.77, 1.0) < 0.35 else Color(0.14, 0.17, 0.19))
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
	var root := Node3D.new(); root.name = "Shops"; city.add_child(root)
	var letters := _letters("KAPSALON", 0.62)
	for q in data.shops:
		var shop := Node3D.new(); shop.name = "Shop"; root.add_child(shop, true); var n := Vector3(q.nx, 0, q.nz); shop.transform = Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), Vector3(q.x, 0, q.z))
		var s := Shape.new(); var wood := Color(0.35, 0.23, 0.15); var dark := Color(0.12, 0.17, 0.15)
		s.box(Vector3(0, 1.55, 0.12), Vector3(6.2, 3.1, 0.24), dark); s.box(Vector3(0, 0.5, 0.42), Vector3(4.4, 1.0, 0.5), Color(0.5, 0.12, 0.1)); s.box(Vector3(0, 1.04, 0.5), Vector3(4.6, 0.08, 0.75), wood); s.box(Vector3(0, 3.45, 0.3), Vector3(6.2, 0.85, 0.3), Color(0.1, 0.09, 0.08))
		for i in 12: s.base = Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(-2.75 + i * 0.5, 2.72, 0.95)); s.box(Vector3.ZERO, Vector3(0.5, 0.05, 1.5), Color(0.62, 0.12, 0.1) if i % 2 else Color(0.85, 0.8, 0.68))
		s.base = Transform3D.IDENTITY
		for i in 13: var x := -3.0 + i * 0.5; s.box(Vector3(x, 2.95 - 0.18 * (1.0 - absf(fposmod(i, 6) - 3.0) / 3.0), 1.75), Vector3(0.07, 0.09, 0.07), Color(1.0, 0.8, 0.5, 0.5))
		# On the counter: a real spit, sauce bottles, boxes and a till.
		s.tube(Vector3(-1.75, 1.08, 0.5), Vector3(-1.75, 1.13, 0.5), 0.19, Color(0.55, 0.56, 0.57), 14); s.tube(Vector3(-1.75, 1.16, 0.5), Vector3(-1.75, 1.72, 0.5), 0.085, Color(0.5, 0.27, 0.13), 12, 0.17); s.tube(Vector3(-1.75, 1.1, 0.5), Vector3(-1.75, 1.86, 0.5), 0.012, Color(0.7, 0.7, 0.7), 6); s.box(Vector3(-1.98, 1.45, 0.42), Vector3(0.04, 0.74, 0.2), Color(1.0, 0.42, 0.12, 0.5))
		for i in 3: s.tube(Vector3(-1.2 + i * 0.09, 1.08, 0.62), Vector3(-1.2 + i * 0.09, 1.24, 0.62), 0.03, [Color(0.7, 0.1, 0.06), Color(0.85, 0.82, 0.72), Color(0.75, 0.5, 0.08)][i], 8, 0.024); s.tube(Vector3(-1.2 + i * 0.09, 1.24, 0.62), Vector3(-1.2 + i * 0.09, 1.29, 0.62), 0.012, Color(0.8, 0.78, 0.7), 6, 0.004)
		for i in 5: s.box(Vector3(1.55, 1.11 + i * 0.055, 0.5), Vector3(0.24, 0.05, 0.18), Color(0.66, 0.67, 0.68), 1.12)
		s.box(Vector3(1.0, 1.17, 0.48), Vector3(0.3, 0.18, 0.26), Color(0.12, 0.12, 0.13), 0.85)
		for x in [-2.95, 2.95]: s.box(Vector3(x, 0.9, 0.5), Vector3(0.7, 1.7, 0.05), Color(0.16, 0.16, 0.14)) # Menu boards.
		for i in 5: s.tube(Vector3(4.2 + i * 0.75, 0, 1.0), Vector3(4.2 + i * 0.75, 0.75, 1.0), 0.03, Color(0.6, 0.62, 0.62)); s.tube(Vector3(4.2 + i * 0.75, 0.75, 1.0), Vector3(4.2 + i * 0.75, 0.75, 1.9), 0.03, Color(0.6, 0.62, 0.62)); s.tube(Vector3(4.2 + i * 0.75, 0.75, 1.9), Vector3(4.2 + i * 0.75, 0, 1.9), 0.03, Color(0.6, 0.62, 0.62))
		_add(shop, "Front", s.done(), mats.paint); var b := QuadMesh.new(); b.size = Vector2(4.2, 1.5); _add(shop, "Kitchen", b, mats.kitchen, false, 0.0, Vector3(0, 1.8, 0.26))
		_add(shop, "Sign", letters, mats.neon_shop, false, 300.0, Vector3(0, 3.45, 0.5))
		var o := OmniLight3D.new(); o.name = "Glow"; o.light_color = Color(1, 0.72, 0.38); o.light_energy = 2.2; o.light_specular = 0.0; o.omni_range = 9.0; o.position = Vector3(0, 2.1, 1.6); o.distance_fade_enabled = true; o.distance_fade_begin = 60.0; shop.add_child(o)
		_hit_box(shop.transform * Transform3D(Basis.IDENTITY, Vector3(0, 1, 0.35)), Vector3(6.2, 2, 0.7))

# ------------------------------------------------------------------ neon signs on real walls
func _letters(text: String, high: float) -> ArrayMesh:
	var t := TextMesh.new(); t.text = text; t.font = ThemeDB.fallback_font; t.font_size = 64; t.pixel_size = high / 46.0; t.depth = 0.07; t.curve_step = 2.0
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t.surface_get_arrays(0)); return m
func _neon() -> void:
	## Signs hang where people walk past: on walls with a pavement in front of them.
	var root := Node3D.new(); root.name = "Neon"; city.add_child(root); var rng := RandomNumberGenerator.new(); rng.seed = 8
	var walked := {}
	for w in data.sidewalks:
		for i in range(0, w.size() - 1, 2): walked[Vector2i(floori(w[i] / 5.0), floori(w[i + 1] / 5.0))] = true
	var meshes := {}; var taken: Array[Vector3] = []; var hues := NEON.keys(); var back := Shape.new()
	for b in bottoms:
		var out: Vector3 = b[2]; out.y = 0; out = out.normalized(); var mid: Vector3 = b[0].lerp(b[1], rng.randf_range(0.3, 0.7)); var busy := false
		for d in [2.5, 5.0]: busy = busy or walked.has(Vector2i(floori((mid + out * d).x / 5.0), floori((mid + out * d).z / 5.0)))
		if not busy or rng.randf() > 0.75: continue
		var near := false
		for t in taken: near = near or t.distance_to(mid) < 24.0
		for q in data.shops: near = near or Vector3(q.x, 0, q.z).distance_to(mid) < 9.0
		if near: continue
		taken.append(mid); var word: String = WORDS[rng.randi() % WORDS.size()]; var hue: String = hues[rng.randi() % hues.size()]; var c: Color = NEON[hue]; var blade := word.length() < 7 and rng.randf() < 0.45
		if blade: word = "\n".join(word.split(""))
		var high := 0.55 if blade else rng.randf_range(0.55, 0.85)
		if not meshes.has([word, high]): meshes[[word, high]] = _letters(word, high)
		var m: ArrayMesh = meshes[[word, high]]; var size := m.get_aabb().size; var at := mid + Vector3.UP * (4.6 if blade else 3.55) + out * ((size.x / 2 + 0.35) if blade else 0.16)
		var turn := Basis(Vector3.UP.cross(out), Vector3.UP, out)
		if blade: turn = turn * Basis(Vector3.UP, PI / 2)
		var sign := _add(root, "Sign", m, mats["neon_" + hue], false, 260.0); sign.transform = Transform3D(turn, at)
		if blade: # Readable from both sides, with a dark board in between.
			sign.position += turn.z * 0.1; var other := _add(root, "Sign", m, mats["neon_" + hue], false, 260.0); other.transform = Transform3D(turn * Basis(Vector3.UP, PI), at - turn.z * 0.1)
			back.base = Transform3D(turn, at + Vector3.UP * m.get_aabb().get_center().y); back.box(Vector3.ZERO, Vector3(size.x + 0.25, size.y + 0.25, 0.12), Color(0.08, 0.08, 0.09))
		var g := at + out * 0.9; lights.append([snappedf(g.x, 0.1), snappedf(g.y, 0.1), snappedf(g.z, 0.1), snappedf(c.r * 0.9, 0.01), snappedf(c.g * 0.9, 0.01), snappedf(c.b * 0.9, 0.01), 12.0])
	_add(root, "Boards", back.done(), mats.paint, false); print("neon signs ", taken.size(), ", lights ", lights.size())

func _collisions() -> void:
	var body := StaticBody3D.new(); body.name = "Solid"; body.collision_layer = 1; body.collision_mask = 0; city.add_child(body); var n := 0
	for k in solid:
		var c := CollisionShape3D.new(); c.name = "Solid_%d_%d" % [k.x, k.y]; var s := ConcavePolygonShape3D.new(); s.backface_collision = true; var o := _centre(k); var f := PackedVector3Array(); f.resize(solid[k].size())
		for i in f.size(): f[i] = solid[k][i] - o
		s.set_faces(f); c.shape = s; c.position = o; body.add_child(c); n += f.size() / 3
	print("collision triangles ", n)
