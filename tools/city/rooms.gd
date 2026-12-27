extends SceneTree
## Builds small 3D rooms, lights them, and takes a photo of each from the street side.
## The walls of the city then show these photos behind their windows (see wall.gdshader).
## Needs a window. Usage: godot --path <game> --script rooms.gd -- <folder with pictures> [numbers]
## A room is 3 metres wide, 2.625 high and 5 deep. The window is at z = 0, the back wall at z = -5.
const SHOPS := ["books", "barber", "bread", "laundry", "snacks", "bikes", "plants", "records", "cafe", "butcher", "cafe", "glasses", "night", "clothes", "clothes", "cafe",
	"cafe", "glasses", "cheesemonger", "shoes", "barber", "toys", "snacks", "antiques", "plants", "clothes", "cafe", "shoes", "bread", "bikes", "laundry", "books"]
const HOMES := ["living", "living", "office", "living", "kitchen", "living", "office", "living", "bedroom", "living", "office", "kitchen", "living", "living", "office", "bedroom"]
const HUES := [Color(0.5, 0.13, 0.1), Color(0.14, 0.27, 0.36), Color(0.62, 0.44, 0.16), Color(0.24, 0.33, 0.15), Color(0.62, 0.57, 0.47), Color(0.26, 0.13, 0.22), Color(0.6, 0.27, 0.12), Color(0.12, 0.12, 0.14), Color(0.75, 0.73, 0.68), Color(0.1, 0.3, 0.28)]
const WOMEN := ["Female_Adult_04", "Female_Adult_05", "Female_Adult_07", "Female_Adult_09", "Female_Adult_11", "Female_Adult_14"]
const MEN := ["Male_Adult_02", "Male_Adult_03", "Male_Adult_04", "Male_Adult_07", "Male_Adult_17", "Male_Adult_20"]
var tex := ""
var dice := RandomNumberGenerator.new()
var room: Node3D
var stuff := {} ## Name -> material.
var people: Array[Person] = []


func _initialize() -> void:
	var words := OS.get_cmdline_user_args(); tex = words[0]
	for n in ["night", "rain", "wetness"]: RenderingServer.global_shader_parameter_set(n, 0.0)
	var photo := SubViewport.new(); photo.size = Vector2i(1024, 896); photo.own_world_3d = true; photo.msaa_3d = Viewport.MSAA_4X; photo.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	photo.positional_shadow_atlas_size = 4096; root.add_child(photo)
	var camera := Camera3D.new(); camera.position = Vector3(0, 1.3125, 3); camera.keep_aspect = Camera3D.KEEP_WIDTH; camera.fov = rad_to_deg(2.0 * atan(0.5)); camera.near = 2.9; photo.add_child(camera)
	var world := WorldEnvironment.new(); var e := Environment.new(); world.environment = e; photo.add_child(world)
	e.background_mode = Environment.BG_COLOR; e.background_color = Color.BLACK; e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(1.0, 0.9, 0.78); e.ambient_light_energy = 0.32
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.tonemap_white = 3.0; e.ssao_enabled = true; e.ssao_radius = 0.5; e.ssao_intensity = 3.0; e.ssil_enabled = true; e.ssil_radius = 3.0; e.ssil_intensity = 1.2; e.ssr_enabled = true; e.glow_enabled = true; e.glow_intensity = 0.4
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_ULTRA, false, 0.5, 4, 50, 300)
	for n: String in ["deck", "w_red", "w_concrete", "tiles", "w_dark", "w_yellow"]:
		var m := StandardMaterial3D.new(); m.albedo_texture = _load(n); m.normal_enabled = true; m.normal_texture = _load(n + "_n"); m.uv1_triplanar = true; m.uv1_scale = Vector3.ONE * 0.45; m.roughness = 0.6; stuff[n] = m
	var all := SHOPS + HOMES
	for i in all.size():
		if words.size() > 1 and not str(i) in words[1].split(","): continue
		dice.seed = i + 40; room = Node3D.new(); photo.add_child(room); people.clear()
		_shell(i, all[i] in HOMES or all[i] in ["office"]); call("_" + all[i])
		for k in 3: await process_frame
		for who in people: who.stand(0.0, Vector3(-0.2, 1.05, -0.24), Vector3(0.24, 0.98, -0.2)) if dice.randf() < 0.6 else who.stand()
		for k in 9: await process_frame
		var picture := photo.get_texture().get_image(); picture.convert(Image.FORMAT_RGB8); picture.resize(512, 448, Image.INTERPOLATE_LANCZOS); picture.save_png("%s/room_%02d.png" % [tex, i])
		room.free()
	quit()


# ------------------------------------------------------------ building blocks
func _load(n: String) -> Texture2D:
	var im := Image.load_from_file("%s/%s.png" % [tex, n]); im.generate_mipmaps(); return ImageTexture.create_from_image(im)
func _paint(c: Color, rough := 0.6, metal := 0.0, light := 0.0) -> StandardMaterial3D:
	var key := "%s %s %s %s" % [c.to_html(), rough, metal, light]
	if not stuff.has(key):
		var m := StandardMaterial3D.new(); m.albedo_color = c.linear_to_srgb(); m.roughness = rough; m.metallic = metal; stuff[key] = m
		if light > 0.0: m.emission_enabled = true; m.emission = c.linear_to_srgb(); m.emission_energy_multiplier = light
	return stuff[key]
func _hue(k := 1.0) -> Color: var c: Color = HUES[dice.randi() % HUES.size()] * k * 0.6 * dice.randf_range(0.7, 1.25); c.a = 1.0; return c
func _add(mesh: Mesh, at: Vector3, m: Material, turn := Vector3.ZERO) -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.mesh = mesh; i.material_override = m; i.position = at; i.rotation = turn; room.add_child(i); return i
func _box(at: Vector3, size: Vector3, m: Material, turn := Vector3.ZERO) -> MeshInstance3D: var b := BoxMesh.new(); b.size = size; return _add(b, at, m, turn)
func _can(at: Vector3, r: float, high: float, m: Material, top := -1.0, turn := Vector3.ZERO) -> MeshInstance3D:
	var c := CylinderMesh.new(); c.bottom_radius = r; c.top_radius = r if top < 0.0 else top; c.height = high; c.radial_segments = 20; return _add(c, at, m, turn)
func _ball(at: Vector3, size: Vector3, m: Material) -> MeshInstance3D: var b := SphereMesh.new(); b.radius = 0.5; b.height = 1.0; b.radial_segments = 20; b.rings = 10; var i := _add(b, at, m); i.scale = size; return i
func _lamp(at: Vector3, strength := 1.0, color := Color(1.0, 0.76, 0.5), shade := true) -> void:
	var l := OmniLight3D.new(); l.position = at - Vector3(0, 0.08, 0); l.light_color = color; l.light_energy = strength; l.omni_range = 5.0; l.omni_attenuation = 1.3; l.shadow_enabled = true; l.light_size = 0.06; l.shadow_blur = 2.0; room.add_child(l)
	if shade:
		var c := _hue(0.6); _can(Vector3(at.x, (at.y + 2.6) / 2.0, at.z), 0.004, 2.6 - at.y, _paint(Color(0.02, 0.02, 0.02))); _can(at + Vector3(0, 0.07, 0), 0.15, 0.13, _paint(c, 0.4), 0.04).cast_shadow = 0
		_ball(at, Vector3.ONE * 0.1, _paint(color, 0.5, 0.0, 5.0)).cast_shadow = 0
func _strip(z: float) -> void: _box(Vector3(0, 2.6, z), Vector3(1.4, 0.03, 0.12), _paint(Color(1, 0.95, 0.86), 0.5, 0.0, 4.0)).cast_shadow = 0; for x: float in [-0.5, 0.5]: _lamp(Vector3(x, 2.52, z), 0.7, Color(1.0, 0.92, 0.8), false)
func _spots(n: int, z: float) -> void:
	for i in n:
		var x := lerpf(-1.2, 1.2, (i + 0.5) / n); _can(Vector3(x, 2.5, z), 0.04, 0.14, _paint(Color(0.02, 0.02, 0.02)), -1.0, Vector3(0.4, 0, 0))
		var s := SpotLight3D.new(); s.position = Vector3(x, 2.42, z); s.rotation = Vector3(-1.1, 0, 0); s.spot_angle = 38; s.spot_range = 5; s.light_energy = 2.4; s.light_color = Color(1.0, 0.84, 0.64); s.shadow_enabled = true; room.add_child(s)
func _someone(at: Vector3, yaw: float, looks := WOMEN + MEN) -> void: var p := Person.new(); p.look = looks[dice.randi() % looks.size()]; p.position = at; p.rotation.y = yaw; room.add_child(p); people.append(p)
func _shell(i: int, home: bool) -> void:
	var walls := [_paint(Color(0.62, 0.55, 0.44), 0.9), _paint(Color(0.35, 0.4, 0.37), 0.9), _paint(Color(0.68, 0.66, 0.6), 0.9), _paint(Color(0.14, 0.19, 0.2), 0.9), stuff.w_red, stuff.w_concrete, _paint(Color(0.45, 0.3, 0.2), 0.9)]
	if not home: walls[0] = _paint(Color(0.36, 0.29, 0.2), 0.9); walls[2] = _paint(Color(0.34, 0.33, 0.3), 0.9)
	var w: Material = walls[(i * 5 + (0 if home else 3)) % walls.size()]; var w2: Material = w if i % 3 else walls[2]; var floor_kind: Material = stuff.deck if home or i % 2 else stuff.tiles
	_box(Vector3(0, -0.05, -2.4), Vector3(3.2, 0.1, 5.4), floor_kind); _box(Vector3(0, 2.68, -2.5), Vector3(3.2, 0.1, 5.2), _paint(Color(0.55, 0.53, 0.5) if home or i % 3 else Color(0.06, 0.06, 0.065), 0.9))
	_box(Vector3(-1.55, 1.3, -2.5), Vector3(0.1, 2.8, 5.2), w2); _box(Vector3(1.55, 1.3, -2.5), Vector3(0.1, 2.8, 5.2), w2); _box(Vector3(0, 1.3, -5.05), Vector3(3.2, 2.8, 0.1), w)
	if not home: # From the street you mostly see the side walls: they may not be empty.
		for x: float in [-1.0, 1.0]:
			if dice.randf() < 0.55: _box(Vector3(x * 1.488, 0.55, -2.5), Vector3(0.02, 1.0, 5), _paint([Color(0.12, 0.07, 0.04), Color(0.05, 0.08, 0.08), Color(0.09, 0.09, 0.1)][dice.randi() % 3], 0.5))
			for k in 4:
				var z := -0.55 - k * 0.85; var luck := dice.randf()
				if luck < 0.4: _frame(Vector3(x * 1.485, 1.6, z), Vector2(dice.randf_range(0.4, 0.62), dice.randf_range(0.55, 0.85)), -x * PI / 2)
				elif luck < 0.8:
					for level in 2:
						_box(Vector3(x * 1.4, 1.35 + level * 0.4, z), Vector3(0.2, 0.03, 0.75), stuff.deck)
						for q in 5:
							var at := Vector3(x * 1.4, 1.365 + level * 0.4, z - 0.3 + q * 0.15); var high := dice.randf_range(0.1, 0.26); var m := _paint(_hue(1.2), 0.35)
							match i % 5: # Jars, boxes, bottles, bowls or plants.
								0: _can(at + Vector3.UP * 0.08, 0.045, 0.16, m)
								1: _box(at + Vector3.UP * high / 2, Vector3(0.12, high, dice.randf_range(0.06, 0.13)), m)
								2: _can(at + Vector3.UP * 0.07, 0.035, 0.14, m); _can(at + Vector3.UP * 0.19, 0.03, 0.1, m, 0.012)
								3: if q % 2 == 0: _can(at + Vector3.UP * 0.05, 0.05, 0.1, m, 0.11)
								_: if q % 2 == 0: _plant(at, 0.3)
	for x: float in [-1.49, 1.49]: _box(Vector3(x, 0.05, -2.5), Vector3(0.02, 0.1, 5), _paint(Color(0.5, 0.48, 0.44)))
func _shelf(x: float, z: float, wide: float, levels: int, yaw: float, fill: Callable, wood: Material, first := 0.35, gap := 0.42) -> void:
	# A rack against a wall. "fill" puts one thing on a board and returns how wide it was.
	var way := Basis(Vector3.UP, yaw); var at := func(a: float, y: float, b := 0.0) -> Vector3: return Vector3(x, y, z) + way * Vector3(a, 0, b)
	var high := first + levels * gap
	for s: float in [-0.5, 0.5]: _box(at.call(s * wide, high / 2), Vector3(0.03, high, 0.3), wood, Vector3(0, yaw, 0))
	for k in levels + 1:
		_box(at.call(0.0, first + k * gap - 0.015), Vector3(wide, 0.03, 0.3), wood, Vector3(0, yaw, 0))
		if k == levels: break
		var a := -wide / 2 + 0.03
		while a < wide / 2 - 0.06: a += fill.call(at.call(a, first + k * gap, 0.02), way, yaw)
func _table(at: Vector3, size: Vector3, m: Material) -> void:
	_box(at + Vector3(0, size.y, 0), Vector3(size.x, 0.04, size.z), m)
	for q in [[-1, -1], [1, -1], [-1, 1], [1, 1]]: _box(at + Vector3(q[0] * (size.x / 2 - 0.05), size.y / 2, q[1] * (size.z / 2 - 0.05)), Vector3(0.045, size.y, 0.045), m)
func _chair(at: Vector3, yaw: float, m: Material) -> void:
	var b := Basis(Vector3.UP, yaw); _box(at + Vector3(0, 0.45, 0), Vector3(0.42, 0.04, 0.42), m, Vector3(0, yaw, 0)); _box(at + b * Vector3(0, 0.72, 0.2), Vector3(0.4, 0.28, 0.03), m, Vector3(-0.12, yaw, 0))
	for q in [[-1, -1], [1, -1], [-1, 1], [1, 1]]: _can(at + b * Vector3(q[0] * 0.18, 0.225 if q[1] < 0 else 0.36, q[1] * 0.18), 0.014, 0.45 if q[1] < 0 else 0.72, _paint(Color(0.03, 0.03, 0.03), 0.4, 0.5))
func _plant(at: Vector3, high: float, pot := true) -> void:
	if pot: _can(at + Vector3(0, high * 0.13, 0), high * 0.1, high * 0.26, _paint(_hue(0.9), 0.7), high * 0.14)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var n := 26; var wide := dice.randf_range(0.03, 0.13) * high; var hang := dice.randf_range(0.5, 1.3)
	for i in n:
		var an := i * 2.4; var out := Vector3(cos(an), 0, sin(an)); var long := high * dice.randf_range(0.45, 0.8); var lift := dice.randf_range(0.5, 1.25); var side := Vector3(-out.z, 0, out.x); var last := []
		for k in 7:
			var t := k / 6.0; var p := Vector3(0, high * 0.24, 0) + out * long * t * cos(lift) + Vector3.UP * long * (t * sin(lift) - t * t * 0.5 * hang); var w := side * wide * sin(PI * clampf(t * 0.94 + 0.06, 0, 1)); var now := [p - w + Vector3.UP * w.length() * 0.3, p, p + w + Vector3.UP * w.length() * 0.3]
			if k: for j in 2: for q in [last[j], now[j], now[j + 1], last[j], now[j + 1], last[j + 1]]: st.add_vertex(q)
			last = now
	st.generate_normals(); var green := StandardMaterial3D.new(); green.albedo_color = Color(0.2, 0.36, 0.14).lerp(Color(0.34, 0.42, 0.16), dice.randf()); green.cull_mode = BaseMaterial3D.CULL_DISABLED; green.roughness = 0.45; green.backlight_enabled = true; green.backlight = Color(0.12, 0.18, 0.04); _add(st.commit(), at, green)
func _frame(at: Vector3, size: Vector2, turn := 0.0) -> void: # A poster: a few flat shapes on paper.
	_box(at, Vector3(size.x + 0.04, size.y + 0.04, 0.02), _paint(Color(0.03, 0.03, 0.03)), Vector3(0, turn, 0)); var b := Basis(Vector3.UP, turn); _box(at + b * Vector3(0, 0, 0.012), Vector3(size.x, size.y, 0.01), _paint(_hue(1.3), 0.4), Vector3(0, turn, 0))
	for k in 3: _box(at + b * Vector3(dice.randf_range(-0.2, 0.2) * size.x, dice.randf_range(-0.3, 0.3) * size.y, 0.018 + k * 0.001), Vector3(size.x * dice.randf_range(0.2, 0.6), size.y * dice.randf_range(0.05, 0.4), 0.004), _paint(_hue()), Vector3(0, turn, 0))
func _menu(y: float, wide: float) -> void: # A board with prices.
	_box(Vector3(0, y, -4.97), Vector3(wide, 0.7, 0.03), _paint(Color(0.02, 0.022, 0.02), 0.8))
	for c in 3: for r in 6: var l := dice.randf_range(0.2, 0.42) * wide / 1.6; _box(Vector3((c - 1) * wide / 3.1 - 0.05 * wide + l / 4, y + 0.24 - r * 0.095, -4.95), Vector3(l, 0.025 if r else 0.05, 0.002), _paint(Color(0.85, 0.8, 0.66) if r else Color(0.9, 0.5, 0.15), 0.8, 0.0, 0.3))
func _counter(z: float, x0: float, x1: float, m: Material, glass := false) -> void:
	_box(Vector3((x0 + x1) / 2, 0.45, z), Vector3(x1 - x0, 0.9, 0.55), m); _box(Vector3((x0 + x1) / 2, 0.92, z), Vector3(x1 - x0 + 0.06, 0.05, 0.62), _paint(Color(0.32, 0.31, 0.3), 0.25))
	if glass:
		_box(Vector3((x0 + x1) / 2, 0.55, z + 0.28), Vector3(x1 - x0 - 0.1, 0.6, 0.02), _paint(Color(1, 0.86, 0.62), 0.5, 0.0, 0.5))
		for y: float in [0.34, 0.58]: var x := x0 + 0.12; while x < x1 - 0.1: var s := dice.randf_range(0.08, 0.13); _ball(Vector3(x, y, z + 0.33), Vector3(s, s * 0.6, 0.1), _paint([Color(0.5, 0.24, 0.07), Color(0.62, 0.36, 0.12), Color(0.4, 0.1, 0.06), Color(0.7, 0.55, 0.3)][dice.randi() % 4], 0.5)); x += s * 1.15
	_box(Vector3(x1 - 0.3, 1.05, z), Vector3(0.28, 0.22, 0.2), _paint(Color(0.03, 0.03, 0.035), 0.3)); _box(Vector3(x1 - 0.3, 1.2, z + 0.04), Vector3(0.3, 0.2, 0.02), _paint(Color(0.3, 0.5, 0.6), 0.2, 0.0, 0.6), Vector3(-0.3, 0, 0))


# ------------------------------------------------------------ things on shelves. Each returns its width.
func _book(p: Vector3, way: Basis, yaw: float) -> float: var w := dice.randf_range(0.018, 0.05); var h := dice.randf_range(0.17, 0.32); _box(p + way * Vector3(w / 2, h / 2, 0.02), Vector3(w * 0.96, h, 0.19), _paint(_hue(), 0.6), Vector3(0, yaw, 0.0 if dice.randf() < 0.9 else 0.15)); return w + (0.1 if dice.randf() < 0.04 else 0.0)
func _bottle(p: Vector3, _way: Basis, _yaw: float) -> float:
	var c: Color = [Color(0.03, 0.08, 0.03), Color(0.2, 0.07, 0.02), Color(0.45, 0.42, 0.3), Color(0.12, 0.015, 0.02)][dice.randi() % 4]; var q := p + _way * Vector3(0.045, 0, 0); _can(q + Vector3(0, 0.1, 0), 0.036, 0.2, _paint(c, 0.12)); _can(q + Vector3(0, 0.25, 0), 0.03, 0.1, _paint(c, 0.12), 0.012); _can(q + Vector3(0, 0.1, 0), 0.0375, 0.09, _paint(_hue(1.3), 0.7)); return 0.088
func _pack(p: Vector3, way: Basis, yaw: float) -> float: var s := Vector3(dice.randf_range(0.07, 0.2), dice.randf_range(0.1, 0.32), 0.16); var c := _hue(1.2); _box(p + way * Vector3(s.x / 2, s.y / 2, 0), s, _paint(c, 0.35), Vector3(0, yaw, 0)); _box(p + way * Vector3(s.x / 2, s.y * 0.6, 0.082), Vector3(s.x * 0.8, s.y * 0.25, 0.003), _paint(_hue(1.5), 0.35), Vector3(0, yaw, 0)); return s.x + 0.01
func _loaf(p: Vector3, _way: Basis, _yaw: float) -> float: var s := dice.randf_range(0.15, 0.27); _ball(p + _way * Vector3(s / 2, 0.055, 0), Vector3(s, 0.13, 0.17), _paint([Color(0.4, 0.17, 0.05), Color(0.55, 0.28, 0.08), Color(0.25, 0.1, 0.04)][dice.randi() % 3], 0.7)); return s * 0.95
func _cheese(p: Vector3, _way: Basis, _yaw: float) -> float:
	var r := dice.randf_range(0.1, 0.15); for k in dice.randi_range(1, 2): _can(p + _way * Vector3(r, 0.05 + k * 0.105, 0), r, 0.1, _paint([Color(0.75, 0.45, 0.05), Color(0.7, 0.35, 0.03), Color(0.35, 0.05, 0.03), Color(0.7, 0.6, 0.35)][dice.randi() % 4], 0.35))
	return r * 2.05
func _shoe(p: Vector3, way: Basis, yaw: float) -> float:
	var m := _paint(_hue(1.2), 0.5); for k in 2: var q := p + way * Vector3(0.06 + k * 0.1, 0, 0); _box(q + Vector3(0, 0.012, 0), Vector3(0.085, 0.025, 0.27), _paint(Color(0.7, 0.68, 0.62)), Vector3(0, yaw, 0)); _ball(q + way * Vector3(0, 0.04, 0.05), Vector3(0.085, 0.085, 0.17), m); _ball(q + way * Vector3(0, 0.07, -0.06), Vector3(0.08, 0.14, 0.13), m)
	return 0.25
func _pots(p: Vector3, _way: Basis, _yaw: float) -> float: var h := dice.randf_range(0.22, 0.34); _plant(p + _way * Vector3(0.1, 0, 0), h); return dice.randf_range(0.16, 0.26)
func _trinket(p: Vector3, way: Basis, yaw: float) -> float: return [_bottle, _pack, _book, _cheese][dice.randi() % 4].call(p, way, yaw) + 0.03


# ------------------------------------------------------------ shops
func _three_walls(fill: Callable, levels := 4) -> void:
	var wood: Material = stuff.deck if dice.randf() < 0.6 else _paint(Color(0.05, 0.05, 0.055))
	_shelf(0, -4.84, 2.3, levels, 0, fill, wood)
	for s: float in [-1.0, 1.0]: for z: float in [-1.7, -3.2]: _shelf(s * 1.34, z, 1.4, levels, -s * PI / 2, fill, wood)
func _books() -> void:
	_three_walls(_book, 5); _table(Vector3(0.1, 0, -2.2), Vector3(0.9, 0.72, 1.1), stuff.deck)
	for i in 14: _box(Vector3(-0.2 + i % 4 * 0.2, 0.77 + dice.randf() * 0.03, -2.6 + i / 4 * 0.26), Vector3(0.14, dice.randf_range(0.03, 0.12), 0.2), _paint(_hue(1.2)), Vector3(0, dice.randf_range(-0.2, 0.2), 0))
	_someone(Vector3(-0.65, 0, -3.3), 0.4); _lamp(Vector3(0.1, 1.95, -2.2), 1.6); _lamp(Vector3(-0.4, 2.1, -0.9), 1.1)
func _records() -> void: _books(); for i in 6: _frame(Vector3(-0.95 + i % 6 * 0.38, 2.3, -4.8), Vector2(0.3, 0.3))
func _night() -> void: _three_walls(_pack, 5); _counter(-3.4, 0.1, 1.1, _paint(_hue()), true); _someone(Vector3(0.6, 0, -4.0), PI, MEN); _strip(-1.6); _strip(-3.6)
func _toys() -> void:
	_three_walls(_pack, 4); _table(Vector3(0, 0, -2), Vector3(1, 0.5, 0.8), _paint(_hue(1.4)))
	for i in 12: _ball(Vector3(dice.randf_range(-0.4, 0.4), 0.6, -2 + dice.randf_range(-0.3, 0.3)), Vector3.ONE * dice.randf_range(0.08, 0.2), _paint(_hue(1.5), 0.3))
	_someone(Vector3(0.6, 0, -3.4), 2.9); _lamp(Vector3(-0.5, 2, -1.4), 1.4); _lamp(Vector3(0.5, 2, -3.0), 1.5)

func _cheesemonger() -> void: _shelf(0, -4.84, 2.3, 4, 0, _cheese, stuff.deck); for s: float in [-1.0, 1.0]: _shelf(s * 1.34, -2.3, 2.4, 4, -s * PI / 2, _bottle, stuff.deck); _counter(-3.2, -0.7, 0.8, stuff.deck, true); _someone(Vector3(0, 0, -3.9), PI); _lamp(Vector3(-0.3, 2, -1.5), 1.4); _lamp(Vector3(0.3, 2, -3.0), 1.4)
func _antiques() -> void: _three_walls(_trinket, 3); _table(Vector3(0.3, 0, -2), Vector3(0.9, 0.7, 0.6), stuff.deck); _chair(Vector3(-0.6, 0, -1.4), 2.6, stuff.deck); _can(Vector3(0.3, 0.86, -2), 0.05, 0.24, _paint(Color(0.7, 0.45, 0.1), 0.25, 0.9), 0.12); _lamp(Vector3(0.3, 1.4, -2.0), 1.5); _lamp(Vector3(-0.7, 2, -3.2), 1.4); _someone(Vector3(-0.3, 0, -3.8), 3.4, MEN); for i in 5: _frame(Vector3(-0.9 + i * 0.45, 2.15, -4.96), Vector2(dice.randf_range(0.2, 0.36), 0.32))
func _bread() -> void: _shelf(0, -4.8, 2.6, 3, 0, _loaf, stuff.deck, 1.0, 0.36); _menu(2.35, 1.7); _counter(-2.9, -1.1, 1.3, _paint(Color(0.6, 0.56, 0.48)), true); _someone(Vector3(-0.35, 0, -3.6), PI, ["Chef_Female_01"]); _someone(Vector3(0.75, 0, -1.9), 0.3); for i in 3: _lamp(Vector3(-0.85 + i * 0.85, 1.95, -2.8), 0.95)
func _butcher() -> void: _bread(); for i in 7: _can(Vector3(-1.0 + i * 0.3, 1.95, -4.6), 0.05, 0.4, _paint(Color(0.3, 0.05, 0.03), 0.4), 0.03)
func _snacks() -> void: _box(Vector3(0, 1.0, -4.95), Vector3(3, 2, 0.05), stuff.w_yellow); _menu(2.1, 2.4); _counter(-2.7, -1.45, 0.75, _paint(Color(0.5, 0.5, 0.5), 0.3, 0.8), true); _box(Vector3(1.15, 0.95, -4.3), Vector3(0.65, 1.9, 0.6), _paint(Color(0.6, 0.62, 0.62), 0.3)); _shelf(1.15, -4.05, 0.6, 4, 0, _bottle, _paint(Color(0.7, 0.8, 0.85), 0.2, 0.0, 0.8), 0.25, 0.4); _box(Vector3(-0.8, 1.1, -4.6), Vector3(0.9, 0.5, 0.5), _paint(Color(0.55, 0.55, 0.55), 0.25, 0.9)); _someone(Vector3(-0.4, 0, -3.5), PI, MEN); _someone(Vector3(0.6, 0, -1.7), 0.2); _strip(-1.8); _strip(-3.4)
func _cafe() -> void:
	var wood: Material = stuff.deck; _shelf(-0.3, -4.82, 1.8, 3, 0, _bottle, wood, 1.15, 0.38); _counter(-3.7, -1.45, 0.5, stuff.deck if dice.randf() < 0.5 else stuff.tiles); _box(Vector3(-0.9, 1.15, -3.75), Vector3(0.55, 0.4, 0.4), _paint(Color(0.6, 0.6, 0.6), 0.2, 0.95)); _someone(Vector3(-0.3, 0, -4.3), PI)
	for q: Vector3 in [Vector3(-0.75, 0, -1.0), Vector3(0.75, 0, -1.8), Vector3(0.95, 0, -3.3)]: _can(q + Vector3(0, 0.74, 0), 0.33, 0.035, wood); _can(q + Vector3(0, 0.37, 0), 0.025, 0.74, _paint(Color(0.02, 0.02, 0.02), 0.4)); _chair(q + Vector3(0.52, 0, 0.1), 1.4, _paint(_hue(0.8), 0.5)); _chair(q + Vector3(-0.5, 0, -0.1), -1.7, _paint(_hue(0.8), 0.5)); _can(q + Vector3(0.1, 0.8, 0.08), 0.035, 0.08, _paint(Color(0.8, 0.78, 0.72), 0.3)); _can(q + Vector3(-0.08, 0.8, -0.05), 0.02, 0.1, _paint(Color(1, 0.6, 0.2), 0.4, 0.0, 2.0)); _lamp(q + Vector3(0, 1.75, 0), 1.0)
	_someone(Vector3(0.1, 0, -2.9), dice.randf_range(-0.6, 0.6)); _plant(Vector3(1.2, 0, -0.5), 1.1); for i in 3: _frame(Vector3(1.47, 1.65, -1.3 - i * 0.9), Vector2(0.4, 0.55), -PI / 2)
func _clothes() -> void:
	for s: float in [-1.0, 1.0]:
		_can(Vector3(s * 1.15, 1.55, -2.7), 0.014, 3.2, _paint(Color(0.1, 0.1, 0.1), 0.3, 0.9), -1.0, Vector3(PI / 2, 0, 0)); var z := -1.2
		while z > -4.2: var h := dice.randf_range(0.6, 0.95); var m := _paint(_hue(), 0.9); _box(Vector3(s * 1.15, 1.42 - h / 2, z), Vector3(0.42, h, 0.035), m, Vector3(0, dice.randf_range(-0.2, 0.2), 0)); _box(Vector3(s * 1.15, 1.44, z), Vector3(0.28, 0.07, 0.03), m); z -= dice.randf_range(0.045, 0.1)
	_shelf(0, -4.82, 1.8, 4, 0, func(p: Vector3, _w: Basis, _y: float) -> float:
		for k in dice.randi_range(2, 5): _box(p + Vector3(0.13, 0.03 + k * 0.05, 0), Vector3(0.25, 0.045, 0.24), _paint(_hue(1.1), 0.9))
		return 0.3, stuff.deck)
	_someone(Vector3(-0.55, 0.12, -0.75), PI + 0.2, WOMEN); _someone(Vector3(0.5, 0.12, -0.85), PI - 0.25, MEN); _box(Vector3(0, 0.06, -0.7), Vector3(2.4, 0.12, 0.8), stuff.deck); _someone(Vector3(0.2, 0, -3.6), 2.5); _spots(4, -0.5); _lamp(Vector3(0, 2.1, -2.8), 1.7); _spots(3, -3.2)
func _shoes() -> void:
	_three_walls(_shoe, 5); _box(Vector3(0, 0.22, -2.4), Vector3(0.5, 0.42, 1.2), _paint(_hue(0.7), 0.8)); _table(Vector3(-0.2, 0, -0.7), Vector3(1.2, 0.4, 0.4), stuff.deck); for i in 4: _shoe(Vector3(-0.75 + i * 0.28, 0.42, -0.7), Basis.IDENTITY, 0.0)
	_someone(Vector3(0.65, 0, -3.3), 1.0); _spots(4, -1.0); _spots(4, -3.0); _lamp(Vector3(0, 2.2, -2.4), 1.2)
func _barber() -> void:
	for i in 3: var z := -1.2 - i * 1.25; _box(Vector3(-1.46, 1.45, z), Vector3(0.03, 1.0, 0.75), _paint(Color(0.7, 0.75, 0.76), 0.04, 1.0)); _box(Vector3(-1.44, 2.02, z), Vector3(0.04, 0.05, 0.75), _paint(Color(1, 0.9, 0.75), 0.5, 0.0, 4.0)); _box(Vector3(-1.32, 0.85, z), Vector3(0.3, 0.04, 0.9), stuff.deck); _box(Vector3(-0.65, 0.5, z), Vector3(0.55, 0.16, 0.55), _paint(Color(0.16, 0.03, 0.02), 0.35)); _box(Vector3(-0.38, 0.9, z), Vector3(0.12, 0.65, 0.5), _paint(Color(0.16, 0.03, 0.02), 0.35), Vector3(0, 0, -0.15)); _can(Vector3(-0.65, 0.22, z), 0.05, 0.44, _paint(Color(0.6, 0.6, 0.6), 0.15, 1.0)); _can(Vector3(-0.65, 0.02, z), 0.26, 0.04, _paint(Color(0.6, 0.6, 0.6), 0.15, 1.0)); _bottle(Vector3(-1.3, 0.87, z - 0.2), Basis.IDENTITY, 0); _bottle(Vector3(-1.3, 0.87, z), Basis.IDENTITY, 0)
	_someone(Vector3(-0.05, 0, -2.5), 1.4, MEN); _someone(Vector3(0.7, 0, -4.0), 2.8); for i in 3: _frame(Vector3(-0.8 + i * 0.8, 1.7, -4.96), Vector2(0.5, 0.7))
	_box(Vector3(1.2, 0.42, -1.6), Vector3(0.5, 0.12, 1.6), _paint(_hue(0.7), 0.5)); _box(Vector3(1.42, 0.72, -1.6), Vector3(0.1, 0.55, 1.6), _paint(_hue(0.7), 0.5)); _strip(-1.4); _strip(-3.4)
func _laundry() -> void:
	var white := _paint(Color(0.66, 0.67, 0.66), 0.3)
	for r in 2: for i in 4: var p := Vector3(-1.05 + i * 0.7, 0.55 + r * 0.95, -4.6); _box(p, Vector3(0.66, 0.9, 0.7), white); _can(p + Vector3(0, -0.03, 0.36), 0.24, 0.05, _paint(Color(0.5, 0.5, 0.5), 0.2, 1.0), -1.0, Vector3(PI / 2, 0, 0)); _can(p + Vector3(0, -0.03, 0.375), 0.19, 0.05, _paint(_hue(0.35), 0.06), -1.0, Vector3(PI / 2, 0, 0)); _box(p + Vector3(0, 0.36, 0.355), Vector3(0.6, 0.1, 0.01), _paint(Color(0.08, 0.1, 0.13), 0.3)); _box(p + Vector3(0.18, 0.36, 0.362), Vector3(0.1, 0.03, 0.01), _paint(Color(0.2, 0.9, 0.4), 0.3, 0.0, 2.0))
	for s: float in [-1.0, 1.0]: for i in 3: var p := Vector3(s * 1.18, 0.5, -1.4 - i * 0.72); _box(p, Vector3(0.6, 0.95, 0.66), white); _can(p + Vector3(-s * 0.31, 0, 0), 0.22, 0.05, _paint(Color(0.12, 0.13, 0.14), 0.1), -1.0, Vector3(0, 0, PI / 2)); _box(p + Vector3(0, 0.6, 0), Vector3(0.4, 0.25, 0.4), _paint(_hue(1.2), 0.9))
	_box(Vector3(0, 0.42, -2.3), Vector3(0.4, 0.05, 1.5), stuff.deck); _someone(Vector3(0.45, 0, -3.5), 0.4); _strip(-1.3); _strip(-3.3)
func _bikes() -> void:
	for q: Array in [[-0.6, 0.1, -1.1, 1.2], [0.75, 0.0, -1.9, -0.9], [-0.7, 0.0, -2.9, 1.1], [0.8, 0.0, -3.4, -1.0], [-1.2, 1.35, -2.2, 0.05], [1.2, 1.35, -3.0, 0.0]]: _bike(Vector3(q[0], q[1], q[2]), q[3])
	_shelf(0, -4.84, 2.4, 4, 0, _pack, _paint(Color(0.05, 0.05, 0.05))); _someone(Vector3(0.15, 0, -3.9), 2.9, MEN); _strip(-1.4); _strip(-3.2)
func _bike(at: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw); var c := _paint(_hue(1.2), 0.25); var black := _paint(Color(0.02, 0.02, 0.02), 0.5); var steel := _paint(Color(0.5, 0.5, 0.5), 0.2, 1.0)
	var bar := func(p: Vector3, q: Vector3, r: float, m: Material) -> void: var i := _can(at + b * ((p + q) / 2), r, p.distance_to(q), m); var y := (b * (q - p)).normalized(); var x := y.cross(Vector3(0.3, 0.5, 0.81)).normalized(); i.basis = Basis(x, y, x.cross(y))
	for z: float in [-0.55, 0.52]:
		var t := TorusMesh.new(); t.inner_radius = 0.315; t.outer_radius = 0.35; t.rings = 40; _add(t, at + b * Vector3(0, 0.35, z), black, Vector3(0, yaw, PI / 2)); for k in 12: var an := TAU * k / 12; bar.call(Vector3(0, 0.35, z), Vector3(0, 0.35 + cos(an) * 0.32, z + sin(an) * 0.32), 0.0016, steel)
	for q in [[Vector3(0, 0.35, 0.52), Vector3(0, 0.3, 0.08)], [Vector3(0, 0.3, 0.08), Vector3(0, 0.9, 0.25)], [Vector3(0, 0.3, 0.08), Vector3(0, 0.82, -0.36)], [Vector3(0, 0.72, 0.2), Vector3(0, 0.86, -0.36)], [Vector3(0, 0.35, 0.52), Vector3(0, 0.72, 0.2)], [Vector3(0, 0.35, -0.55), Vector3(0, 1.0, -0.33)]]: bar.call(q[0], q[1], 0.016, c)
	bar.call(Vector3(-0.3, 1.05, -0.25), Vector3(0.3, 1.05, -0.25), 0.012, steel); bar.call(Vector3(0, 1.05, -0.3), Vector3(0, 0.95, -0.34), 0.014, steel); _box(at + b * Vector3(0, 0.95, 0.27), Vector3(0.15, 0.06, 0.26), black, Vector3(0, yaw, 0))
func _plants() -> void:
	_shelf(0, -4.8, 2.6, 3, 0, _pots, stuff.deck, 0.5, 0.6); for i in 16: _plant(Vector3([-1.1, -0.65, 0.7, 1.15][i % 4] + dice.randf_range(-0.12, 0.12), 0, -0.6 - i / 4 * 0.95 + dice.randf_range(-0.2, 0.2)), dice.randf_range(0.5, 1.5))
	for i in 5: _plant(Vector3(-1.1 + i * 0.55, 1.9, -1.0 - (i % 3) * 0.9), 0.5)
	_table(Vector3(0.1, 0, -3.2), Vector3(0.8, 0.8, 0.5), stuff.deck); for i in 24: _ball(Vector3(-0.2 + (i % 6) * 0.11, 0.95 + dice.randf() * 0.12, -3.35 + i / 6 * 0.1), Vector3.ONE * 0.075, _paint([Color(0.7, 0.1, 0.2), Color(0.8, 0.5, 0.08), Color(0.75, 0.72, 0.65), Color(0.45, 0.15, 0.45)][i / 6], 0.7))
	_someone(Vector3(0.1, 0, -4.0), PI, WOMEN); _lamp(Vector3(-0.4, 2.1, -1.5), 1.5); _lamp(Vector3(0.5, 2.1, -3.2), 1.5)
func _glasses() -> void:
	for s: float in [-1.0, 1.0]: for y in 5: _box(Vector3(s * 1.4, 0.95 + y * 0.28, -2.6), Vector3(0.16, 0.02, 3.4), _paint(Color(0.85, 0.82, 0.74), 0.3, 0.0, 0.35)); for i in 18: _box(Vector3(s * 1.36, 0.99 + y * 0.28, -1.05 - i * 0.185), Vector3(0.02, 0.045, 0.13), _paint(_hue(0.5), 0.15, 0.3))
	for i in 2: _box(Vector3(0, 0.5, -1.7 - i * 1.5), Vector3(0.9, 0.9, 0.5), _paint(Color(0.6, 0.57, 0.5), 0.3)); _box(Vector3(0, 0.98, -1.7 - i * 1.5), Vector3(0.86, 0.08, 0.46), _paint(Color(0.2, 0.04, 0.05), 0.9)); for k in 12: _ball(Vector3(-0.36 + k * 0.065, 1.04, -1.7 - i * 1.5 + dice.randf_range(-0.15, 0.15)), Vector3.ONE * 0.03, _paint(Color(0.9, 0.65, 0.2), 0.1, 1.0))
	_frame(Vector3(0, 1.7, -4.96), Vector2(1.3, 0.9)); _someone(Vector3(0.45, 0, -4.0), PI); _spots(4, -1.0); _spots(4, -2.8); _strip(-3.8)


# ------------------------------------------------------------ homes and offices
func _cloth(open: float) -> void: # Curtains beside the window.
	var m := _paint(_hue(1.1), 0.95)
	for s: float in [-1.0, 1.0]: for i in int(open * 14): _can(Vector3(s * (1.48 - i * 0.05), 1.3, -0.12 + 0.02 * (i % 2)), 0.032, 2.6, m)
func _living() -> void:
	_box(Vector3(-0.35, 0.28, -4.1), Vector3(1.9, 0.36, 0.8), _paint(_hue(0.8), 0.95)); _box(Vector3(-0.35, 0.62, -4.45), Vector3(1.9, 0.5, 0.2), _paint(_hue(0.8), 0.95)); for i in 3: _box(Vector3(-1.0 + i * 0.6, 0.62, -4.25), Vector3(0.4, 0.36, 0.14), _paint(_hue(1.2), 0.95), Vector3(-0.25, 0, dice.randf_range(-0.2, 0.2)))
	for i in dice.randi_range(1, 4): _frame(Vector3(-1.0 + i * 0.6, dice.randf_range(1.6, 1.8), -4.97), Vector2(dice.randf_range(0.25, 0.45), dice.randf_range(0.3, 0.6)))
	_shelf(1.32, -3.2, 1.3, 5, -PI / 2, _book, stuff.deck, 0.2, 0.4); _table(Vector3(-0.2, 0, -2.9), Vector3(0.9, 0.4, 0.5), stuff.deck)
	if dice.randf() < 0.6: _plant(Vector3(-1.15, 0, -1.2), dice.randf_range(0.9, 1.7))
	for i in dice.randi_range(0, 3): _plant(Vector3(dice.randf_range(-1, 1), 0.72, -0.2), dice.randf_range(0.25, 0.45))
	_cloth(dice.randf_range(0.2, 0.75))
	if dice.randf() < 0.5: _someone(Vector3(dice.randf_range(-0.5, 0.7), 0, -2.2), dice.randf() * TAU)
	_can(Vector3(1.1, 0.75, -4.6), 0.012, 1.5, _paint(Color(0.05, 0.05, 0.05))); _can(Vector3(1.1, 1.6, -4.6), 0.2, 0.28, _paint(Color(1, 0.72, 0.42), 0.8, 0.0, 1.6), 0.14).cast_shadow = 0; _lamp(Vector3(1.1, 1.6, -4.4), 1.0, Color(1, 0.7, 0.42), false); _lamp(Vector3(-0.1, 1.95, -2.7), 1.5)
func _kitchen() -> void:
	_box(Vector3(0, 0.45, -4.7), Vector3(3, 0.9, 0.6), _paint(_hue(1.1), 0.4)); _box(Vector3(0, 0.92, -4.68), Vector3(3, 0.04, 0.66), stuff.deck); _box(Vector3(-0.4, 1.9, -4.82), Vector3(2.0, 0.6, 0.36), _paint(Color(0.6, 0.58, 0.54), 0.4)); _box(Vector3(1.15, 1.05, -4.65), Vector3(0.62, 2.1, 0.66), _paint(Color(0.6, 0.6, 0.6), 0.25, 0.7)); for i in 6: _bottle(Vector3(-1.2 + i * 0.3, 0.94, -4.7), Basis.IDENTITY, 0)
	_table(Vector3(-0.1, 0, -2.3), Vector3(1.5, 0.74, 0.8), stuff.deck)
	for i in 4: _chair(Vector3(-0.5 + i % 2 * 0.8, 0, -2.9 + i / 2 * 1.2), 0.0 if i > 1 else PI, _paint(_hue(0.9), 0.5))
	_can(Vector3(0, 0.82, -2.3), 0.13, 0.08, _paint(_hue(1.2), 0.3), 0.18); _cloth(0.25); _plant(Vector3(0.8, 0.72, -0.2), 0.35)
	if dice.randf() < 0.7: _someone(Vector3(0.3, 0, -3.9), 0.2)
	_lamp(Vector3(-0.1, 1.7, -2.3), 1.9); _box(Vector3(-0.4, 1.58, -4.7), Vector3(1.9, 0.02, 0.05), _paint(Color(1, 0.88, 0.7), 0.5, 0.0, 4.0)); _lamp(Vector3(-0.4, 1.5, -4.5), 0.5, Color(1, 0.85, 0.66), false)
func _bedroom() -> void:
	_box(Vector3(-0.4, 0.3, -3.8), Vector3(1.7, 0.4, 2.0), _paint(Color(0.6, 0.57, 0.52), 0.95)); _box(Vector3(-0.4, 0.45, -3.3), Vector3(1.75, 0.2, 1.4), _paint(_hue(1.1), 0.95)); for s: float in [-0.8, 0.0]: _ball(Vector3(s, 0.62, -4.5), Vector3(0.65, 0.22, 0.4), _paint(Color(0.7, 0.68, 0.64), 0.95))
	_box(Vector3(1.1, 1.1, -4.2), Vector3(0.7, 2.2, 1.2), stuff.deck); _frame(Vector3(-0.4, 1.7, -4.96), Vector2(0.9, 0.6)); _cloth(0.8); _lamp(Vector3(-1.2, 1.1, -4.3), 0.9, Color(1, 0.66, 0.4)); _lamp(Vector3(0, 2.1, -2.4), 0.9)
func _office() -> void:
	for i in 4: var p := Vector3([-0.85, 0.75][i % 2], 0, -1.6 - i / 2 * 1.8); _table(p, Vector3(1.2, 0.73, 0.7), _paint(Color(0.55, 0.52, 0.47), 0.5)); _box(p + Vector3(0, 1.05, -0.15), Vector3(0.6, 0.36, 0.03), _paint(Color(0.03, 0.03, 0.03), 0.3)); _box(p + Vector3(0, 1.05, -0.13), Vector3(0.57, 0.33, 0.01), _paint(Color(0.35, 0.5, 0.65), 0.3, 0.0, 1.0)); _box(p + Vector3(0, 0.8, -0.15), Vector3(0.05, 0.14, 0.05), _paint(Color(0.05, 0.05, 0.05))); _chair(p + Vector3(0.05, 0, 0.55), 0.2, _paint(Color(0.05, 0.05, 0.06), 0.8)); _box(p + Vector3(0.45, 0.8, 0.1), Vector3(0.22, 0.09, 0.3), _paint(Color(0.7, 0.68, 0.63)))
	_shelf(0, -4.84, 2.6, 4, 0, _book, _paint(Color(0.5, 0.48, 0.45))); _plant(Vector3(1.2, 0, -0.6), 1.3)
	if dice.randf() < 0.7: _someone(Vector3(-0.05, 0, -3.0), dice.randf() * TAU)
	_strip(-1.2); _strip(-2.8); _strip(-4.2)
