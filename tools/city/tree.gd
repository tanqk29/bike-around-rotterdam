extends RefCounted
## Grows a plane tree: a trunk, big branches, twigs, and pictures of leaves on the twigs.
## Every number gives another tree. "far" makes the simple one that you see from a distance.
var rng := RandomNumberGenerator.new()
var wood := SurfaceTool.new()
var green := SurfaceTool.new()
var far := false
const MIDDLE := Vector3(0, 5.4, 0) ## The middle of the crown.


func build(number: int, simple := false) -> Array[ArrayMesh]:
	rng.seed = number; far = simple
	wood.begin(Mesh.PRIMITIVE_TRIANGLES); wood.set_smooth_group(0); green.begin(Mesh.PRIMITIVE_TRIANGLES)
	_branch(Vector3(0, -0.1, 0), Vector3(0, 0.55, 0), 0.26, 0.17, 10) # The foot is a bit wider.
	var top := _branch(Vector3(0, 0.45, 0), Vector3(rng.randf_range(-0.12, 0.12), 3.1, rng.randf_range(-0.12, 0.12)), 0.17, 0.125, 10)
	var first := rng.randf() * TAU
	for i in 7:
		var lean := 0.18 if i == 0 else rng.randf_range(0.6, 1.05) # The first one goes on straight up.
		var way := Vector3.UP.rotated(Vector3.RIGHT, lean).rotated(Vector3.UP, first + i * 2.4)
		var from := top - Vector3.UP * (0.0 if i == 0 else rng.randf_range(0.0, 0.7))
		_big_branch(from, way, rng.randf_range(2.5, 3.0) if i == 0 else rng.randf_range(1.9, 2.5))
	wood.generate_normals()
	return [wood.commit(), green.commit()]


func _big_branch(from: Vector3, way: Vector3, long: float) -> void:
	var at := from
	for part in 3:
		way = (way + Vector3.UP * 0.16 + _anywhere() * 0.16).normalized()
		var end := _branch(at, at + way * long / 3.0, 0.075 - part * 0.018, 0.057 - part * 0.018, 3 if far else 6)
		for i in 2: _twig(at.lerp(end, rng.randf_range(0.4, 1.0)), (way * 0.5 + _anywhere() + Vector3.UP * 0.15).normalized(), rng.randf_range(0.7, 1.15))
		at = end
	_twig(at, way, 0.8)


func _twig(from: Vector3, way: Vector3, long: float) -> void:
	var end := from + way * long
	if not far:
		_branch(from, from.lerp(end, 0.5) + _anywhere() * 0.05, 0.016, 0.011, 3); _branch(from.lerp(end, 0.5), end, 0.011, 0.005, 3)
		for i in 5: _leaves(from.lerp(end, 0.25 + 0.18 * i), (way * 0.6 + _anywhere() * 0.9).normalized(), rng.randf_range(0.62, 0.85))
	else:
		for i in 3: _leaves(from.lerp(end, 0.2 + 0.32 * i), (way * 0.5 + _anywhere() * 0.8).normalized(), rng.randf_range(0.95, 1.2))


func _anywhere() -> Vector3: return Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()


## A picture of a twig with leaves. It grows out of "at".
func _leaves(at: Vector3, way: Vector3, size: float) -> void:
	var side := way.cross(_anywhere()).normalized() * size / 2.0; var shade := rng.randf_range(0.93, 1.03) if far else rng.randf_range(0.82, 1.1)
	var out := (at + way * size * 0.5 - MIDDLE).normalized()
	for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		green.set_uv(Vector2(c.x, 1.0 - c.y)); green.set_normal(out); green.set_color(Color(shade, shade, shade)); green.add_vertex(at + side * (c.x * 2.0 - 1.0) + way * size * c.y)


func _branch(a: Vector3, b: Vector3, r: float, r2: float, sides: int) -> Vector3:
	var y := a.direction_to(b); var x := y.cross(Vector3(0.31, 0.2, 0.93)).normalized(); var z := x.cross(y); var around := maxf(1.0, roundf(r * 7.0)); var long := a.distance_to(b)
	for i in sides:
		for c: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
			var an := TAU * (i + c.x) / sides
			wood.set_uv(Vector2(float(i + c.x) / sides * around / 2.0, -(a.y + long * c.y) / 1.1)); wood.set_color(Color.WHITE)
			wood.add_vertex((b if c.y else a) + (x * cos(an) + z * sin(an)) * (r2 if c.y else r))
	return b
