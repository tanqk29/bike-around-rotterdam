class_name KapsalonDish
extends MeshInstance3D
## Builds the food itself: a foil tray with fries, meat, melted cheese, lettuce and
## two stripes of sauce. Every part is a simple bent strip or stick.

static var _made: ArrayMesh ## Made once, then used for every order.

var _tool: SurfaceTool
var _dice := RandomNumberGenerator.new()


func _ready() -> void:
	if _made == null:
		_dice.seed = 11
		_made = _cook()
	mesh = _made


func _cook() -> ArrayMesh:
	var food := StandardMaterial3D.new()
	food.vertex_color_use_as_albedo = true
	food.vertex_color_is_srgb = true
	food.cull_mode = BaseMaterial3D.CULL_DISABLED
	food.roughness = 0.42 # Greasy.
	food.backlight_enabled = true
	food.backlight = Color(0.12, 0.08, 0.03)
	var foil := StandardMaterial3D.new()
	foil.albedo_color = Color(0.8, 0.81, 0.82)
	foil.metallic = 0.9
	foil.roughness = 0.27
	foil.cull_mode = BaseMaterial3D.CULL_DISABLED

	_start()
	_tray()
	var dish := _tool.commit()
	dish.surface_set_material(0, foil)
	_start()
	for i in 70: # Fries, on a little hill.
		var spot := _somewhere(0.94)
		var way := Vector3(_dice.randfn(), _dice.randfn() * 0.25, _dice.randfn()).normalized()
		var long := _dice.randf_range(0.025, 0.04)
		_stick(spot - way * long, spot + way * long, 0.0052, Color(0.96, 0.74, 0.3).lerp(Color(0.8, 0.5, 0.16), _dice.randf() * 0.7))
	for i in 34: # Strips of meat.
		_strip(_somewhere(0.78) + Vector3.UP * 0.012, _dice.randf_range(0.016, 0.03), 0.009, 0.004, Color(0.42, 0.22, 0.11).lerp(Color(0.66, 0.38, 0.18), _dice.randf()))
	for i in 16: # Melted cheese.
		_strip(_somewhere(0.72) + Vector3.UP * 0.017, _dice.randf_range(0.02, 0.034), 0.015, 0.002, Color(1.0, 0.77, 0.27).lerp(Color(0.92, 0.58, 0.16), _dice.randf() * 0.6))
	for i in 30: # Lettuce, curly.
		_strip(_somewhere(0.62) + Vector3.UP * 0.023, _dice.randf_range(0.014, 0.027), 0.008, 0.007, Color(0.34, 0.56, 0.14).lerp(Color(0.72, 0.84, 0.42), _dice.randf()))
	for i in 6: # Tomato.
		_strip(_somewhere(0.6) + Vector3.UP * 0.027, 0.011, 0.007, 0.002, Color(0.78, 0.12, 0.07))
	_sauce(Color(0.97, 0.95, 0.88), 0.0)
	_sauce(Color(0.72, 0.09, 0.04), 0.013)
	_tool.generate_normals()
	dish = _tool.commit(dish)
	dish.surface_set_material(1, food)
	return dish


func _start() -> void:
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tool.set_smooth_group(0)


## A spot on the heap: high in the middle, low at the edge.
func _somewhere(reach: float) -> Vector3:
	var angle := _dice.randf() * TAU
	var far := sqrt(_dice.randf()) * reach
	return Vector3(cos(angle) * far * 0.1, _height(far), sin(angle) * far * 0.074)


func _height(far: float) -> float:
	return 0.052 + 0.042 * (1.0 - far * far)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	for p: Vector3 in [a, b, c, a, c, d]:
		_tool.set_color(color)
		_tool.add_vertex(p)


func _tray() -> void:
	# [part of the size, height] from the middle of the bottom to the rolled edge.
	var rings := [[0.0, 0.004], [0.8, 0.004], [0.84, 0.01], [0.97, 0.05], [1.05, 0.053], [1.07, 0.049]]
	for r in rings.size() - 1:
		for i in 64:
			var p := []
			for q: Array in [[r, i], [r + 1, i], [r + 1, i + 1], [r, i + 1]]:
				var angle: float = TAU * q[1] / 64.0
				var side := Vector2(signf(cos(angle)) * pow(absf(cos(angle)), 0.45) * 0.108, signf(sin(angle)) * pow(absf(sin(angle)), 0.45) * 0.082)
				var fold: float = 1.0 + (0.012 if int(q[1]) % 2 else 0.0) * float(q[0] in [3, 4]) # Crinkled foil.
				side *= rings[q[0]][0] * fold
				p.append(Vector3(side.x, rings[q[0]][1], side.y))
			_quad(p[0], p[1], p[2], p[3], Color.WHITE)
	_tool.generate_normals()


func _stick(a: Vector3, b: Vector3, thick: float, color: Color) -> void:
	var x := a.direction_to(b).cross(Vector3.UP).normalized() * thick
	var y := x.cross(a.direction_to(b)).normalized() * thick
	var ring := [x + y, y - x, -x - y, x - y]
	for i in 4:
		var j := (i + 1) % 4
		_tool.set_smooth_group(-1)
		_quad(a + ring[i], b + ring[i], b + ring[j], a + ring[j], color)
	_quad(a + ring[0], a + ring[1], a + ring[2], a + ring[3], color.lightened(0.15))
	_quad(b + ring[3], b + ring[2], b + ring[1], b + ring[0], color.lightened(0.15))
	_tool.set_smooth_group(0)


## A soft strip that follows the heap and curls up and down.
func _strip(at: Vector3, long: float, wide: float, curl: float, color: Color) -> void:
	var angle := _dice.randf() * TAU
	var way := Vector3(cos(angle), 0, sin(angle))
	var across := Vector3(-way.z, _dice.randf_range(-0.5, 0.5), way.x).normalized() * wide / 2.0
	var phase := _dice.randf() * TAU
	var before := Vector3.INF
	for i in 6:
		var t := i / 5.0 * 2.0 - 1.0
		var spot := at + way * t * long + Vector3.UP * (sin(t * 3.0 + phase) * curl - t * t * 0.005)
		if before.is_finite():
			_quad(before - across, spot - across, spot + across, before + across, color.darkened(0.12 * absf(t)))
		before = spot


func _sauce(color: Color, aside: float) -> void:
	var before := Vector3.INF
	for i in 90: # A zigzag over the top.
		var t := i / 89.0 * 2.0 - 1.0
		var x := t * 0.07
		var z := sin(t * 17.0 + aside * 90.0) * 0.042 * sqrt(1.0 - t * t * 0.8) + aside
		var spot := Vector3(x, _height(Vector2(x / 0.1, z / 0.074).length()) + 0.029, z)
		if before.is_finite():
			_stick(before, spot, 0.0024, color)
		before = spot
