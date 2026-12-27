class_name UmbrellaShape
## Makes an open umbrella: eight curved pieces of cloth, a stick and eight thin ribs.
## The hand holds it at 0, 0, 0.

const TOP := 0.92 ## Height of the top above the hand.
const RADIUS := 0.56
const DEEP := 0.24 ## How round it is.
const RINGS := 5


static func make() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_color(Color.WHITE) # White takes the colour of the person's umbrella.
	for piece in 8:
		for part in 3: # Every piece of cloth hangs a little inwards between two ribs.
			for ring in RINGS:
				var corners: Array[Vector3] = []
				for c: Array in [[ring, part], [ring + 1, part], [ring + 1, part + 1], [ring, part], [ring + 1, part + 1], [ring, part + 1]]:
					corners.append(_cloth(float(c[0]) / RINGS, piece, c[1] / 3.0))
				for corner in corners:
					var flat := Vector3(corner.x, 0, corner.z)
					tool.set_normal((flat * 1.3 + Vector3.UP * 0.45).normalized())
					tool.add_vertex(corner)
	tool.set_color(Color(0.02, 0.02, 0.02))
	_stick(tool, Vector3(0, -0.12, 0), Vector3(0, TOP + 0.05, 0), 0.007)
	_stick(tool, Vector3(0, -0.12, 0), Vector3(0, 0.02, 0), 0.014)
	for rib in 8:
		_stick(tool, Vector3(0, TOP - 0.22, 0), _cloth(0.55, rib, 0.0) - Vector3.UP * 0.006, 0.0025)
		_stick(tool, _cloth(0.55, rib, 0.0) - Vector3.UP * 0.006, _cloth(1.0, rib, 0.0) - Vector3.UP * 0.004, 0.0025)
	return tool.commit()


## A point of the cloth. "out" goes from the top (0) to the edge (1), "between" from one rib to the next.
static func _cloth(out: float, piece: int, between: float) -> Vector3:
	var first := Vector3.FORWARD.rotated(Vector3.UP, piece * TAU / 8.0)
	var second := Vector3.FORWARD.rotated(Vector3.UP, (piece + 1) * TAU / 8.0)
	var sag := sin(between * PI) * out
	return first.lerp(second, between) * RADIUS * sin(out * 1.25) / sin(1.25) * (1.0 - sag * 0.03) + Vector3.UP * (TOP - DEEP * (1.0 - cos(out * 1.25)) / (1.0 - cos(1.25)) - sag * 0.02)


static func _stick(tool: SurfaceTool, from: Vector3, to: Vector3, thick: float) -> void:
	var y := from.direction_to(to)
	var x := y.cross(Vector3(0.3, 0.1, 1.0)).normalized()
	var z := x.cross(y)
	for i in 4:
		var a := (x * cos(i * PI / 2.0) + z * sin(i * PI / 2.0)) * thick
		var b := (x * cos((i + 1) * PI / 2.0) + z * sin((i + 1) * PI / 2.0)) * thick
		for corner: Vector3 in [from + a, to + a, to + b, from + a, to + b, from + b]:
			tool.set_normal((a + b).normalized())
			tool.add_vertex(corner)
