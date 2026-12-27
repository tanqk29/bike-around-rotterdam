class_name BodyShapes
## Makes the shapes of human body parts, in the style of early-2000s games.
## Every part is a stack of ovals along its own Y axis, like slices of a carrot.
## Used by person.gd (moving bodies) and crowd.gd (everybody on the pavement).

enum { SKIN, JACKET, TROUSERS, HAIR, SHOES }
## Where each material sits in people.png: x, y, width, height (0 to 1).
const PICTURE: Array[Rect2] = [Rect2(0.503, 0.55, 0.15, 0.3), Rect2(0.5, 0, 0.5, 0.5),
		Rect2(0, 0.5, 0.5, 0.5), Rect2(0.672, 0.5, 0.15, 0.5), Rect2(0.842, 0.5, 0.155, 0.5)]
const FACE := Rect2(0, 0, 0.5, 0.5)

var _tool := SurfaceTool.new()
var _count := 0


func _init() -> void:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func finish() -> ArrayMesh:
	return _tool.commit()


## Slices are [height, half width, half depth, how far backwards].
func stack(slices: Array, material: int, at := Transform3D.IDENTITY, limb := 0, sides := 9,
		picture := Rect2(), shape := Callable()) -> void:
	if picture.size == Vector2.ZERO:
		picture = PICTURE[material]
	var low: float = slices[0][0]
	var high: float = slices[-1][0]
	for s: Array in slices:
		for i in sides + 1:
			var angle := TAU * i / sides # Starts at the back, so the seam is behind.
			var out := Vector3(sin(angle), 0, cos(angle))
			var point := Vector3(out.x * s[1], s[0], out.z * s[2] + s[3])
			if shape.is_valid():
				point = shape.call(point, out)
			_tool.set_normal((at.basis * Vector3(out.x / maxf(s[1], 0.01), 0.0, out.z / maxf(s[2], 0.01))).normalized())
			_tool.set_uv(picture.position + picture.size * Vector2(1.0 - float(i) / sides, clampf(inverse_lerp(high, low, s[0]), 0.01, 0.99)))
			_tool.set_uv2(Vector2(material, limb))
			_tool.add_vertex(at * point)
	for row in slices.size() - 1:
		for i in sides:
			var a := _count + row * (sides + 1) + i
			var b := a + sides + 1
			for index: int in [a, b, a + 1, a + 1, b, b + 1]:
				_tool.add_index(index)
	_count += slices.size() * (sides + 1)


## The middle of the torso is at 0, the hips at -0.26 and the neck at 0.26.
func torso(at: Transform3D, long_coat := false, woman := false) -> void:
	var waist := 0.125 if woman else 0.15
	var hem := -0.62 if long_coat else -0.3
	stack([[hem, 0.0, 0.0, 0.0], [hem, 0.2 if long_coat else 0.172, 0.135, 0.0], [-0.2, 0.172, 0.125, 0.0],
			[-0.04, waist, 0.105, 0.0], [0.12, 0.182, 0.125, 0.0], [0.2, 0.205, 0.11, 0.0], [0.245, 0.175, 0.088, 0.003], [0.272, 0.11, 0.075, 0.005],
			[0.3, 0.068, 0.066, 0.0], [0.335, 0.062, 0.062, -0.005]], JACKET, at, 0, 12)
	stack([[0.25, 0.05, 0.052, 0.0], [0.4, 0.05, 0.052, -0.012]], SKIN, at)


## The middle of the head is at 0. style: 0 short hair, 1 long hair, 2 cap, 3 headscarf.
func head(at: Transform3D, style: int) -> void:
	var nose := func(p: Vector3, out: Vector3) -> Vector3:
		if out.z < -0.98 and p.y > -0.06 and p.y < 0.0:
			p.z -= 0.022 if p.y < -0.02 else 0.008
		return p
	stack([[-0.125, 0.0, 0.0, -0.03], [-0.122, 0.034, 0.036, -0.036], [-0.095, 0.054, 0.066, -0.016], [-0.045, 0.069, 0.086, -0.004], [-0.03, 0.071, 0.088, -0.003],
			[0.015, 0.075, 0.092, 0.0], [0.06, 0.077, 0.096, 0.002], [0.1, 0.066, 0.082, 0.003], [0.125, 0.036, 0.048, 0.003], [0.132, 0.0, 0.0, 0.003]],
			SKIN, at, 0, 12, FACE, nose)
	for side: float in [-1.0, 1.0]:
		stack([[-0.028, 0.0, 0.0, 0.0], [-0.02, 0.008, 0.012, 0.0], [0.02, 0.011, 0.018, 0.004], [0.03, 0.0, 0.0, 0.0]], SKIN, at * Transform3D(Basis.IDENTITY, Vector3(side * 0.078, -0.005, 0.01)), 0, 5)
	# Hair is a slightly bigger shell. Where the face is, it sinks into the head.
	var hairline := func(p: Vector3, out: Vector3) -> Vector3:
		var front := -out.z
		if (style < 3 and front > 0.25 and p.y < 0.07) or (style == 3 and front > 0.62 and p.y < 0.075):
			return Vector3(p.x * 0.8, p.y, p.z * 0.7)
		return p
	var low := -0.27 if style == 1 else (-0.2 if style == 3 else -0.055)
	var stuff := JACKET if style >= 2 else HAIR
	stack([[low, 0.075, 0.05, 0.05], [-0.05, 0.083, 0.098, 0.012], [0.01, 0.084, 0.102, 0.008], [0.06, 0.086, 0.106, 0.005], [0.105, 0.074, 0.093, 0.005], [0.137, 0.042, 0.055, 0.005], [0.147, 0.0, 0.0, 0.005]],
			stuff, at, 0, 12, Rect2(), hairline)
	if style == 2:
		stack([[0.066, 0.0, 0.0, 0.0], [0.066, 0.07, 0.075, 0.0], [0.076, 0.07, 0.075, 0.0], [0.078, 0.0, 0.0, 0.0]], JACKET, at * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.1)), 0, 8)


func upper_arm(at: Transform3D, limb := 0) -> void:
	stack([[-0.2, 0.0, 0.0, 0.0], [-0.185, 0.034, 0.04, 0.0], [-0.155, 0.053, 0.058, 0.0], [-0.1, 0.06, 0.063, 0.0], [0.05, 0.05, 0.053, 0.0], [0.17, 0.043, 0.045, 0.0]], JACKET, at, limb)


func forearm(at: Transform3D, limb := 0, with_hand := true) -> void:
	stack([[-0.17, 0.04, 0.043, 0.0], [-0.04, 0.045, 0.046, 0.0], [0.1, 0.037, 0.036, 0.0], [0.118, 0.038, 0.037, 0.0], [0.118, 0.0, 0.0, 0.0]], JACKET, at, limb)
	if with_hand:
		stack([[0.1, 0.02, 0.026, 0.0], [0.14, 0.021, 0.038, 0.0], [0.19, 0.019, 0.042, -0.004], [0.235, 0.014, 0.03, -0.008], [0.255, 0.0, 0.0, -0.008]], SKIN, at, limb, 7)


func thigh(at: Transform3D, limb := 0) -> void:
	stack([[-0.27, 0.05, 0.05, 0.0], [-0.2, 0.09, 0.098, 0.0], [-0.05, 0.08, 0.086, 0.0], [0.14, 0.063, 0.066, 0.0], [0.25, 0.056, 0.058, 0.0]], TROUSERS, at, limb)


func shin(at: Transform3D, limb := 0) -> void:
	stack([[-0.26, 0.054, 0.056, 0.0], [-0.12, 0.058, 0.066, 0.008], [0.08, 0.05, 0.056, 0.004], [0.2, 0.052, 0.062, 0.0], [0.2, 0.0, 0.0, 0.0]], TROUSERS, at, limb)


## The ankle is at 0, toes point forward (-Z).
func shoe(at: Transform3D, limb := 0) -> void:
	stack([[-0.09, 0.0, 0.0, -0.05], [-0.088, 0.043, 0.13, -0.055], [-0.062, 0.046, 0.134, -0.055], [-0.036, 0.042, 0.118, -0.045], [-0.006, 0.037, 0.066, -0.002], [0.03, 0.036, 0.046, 0.0]], SHOES, at, limb, 10)


## A gloved hand closed around a bar that runs along X. "side" is -1 for left.
func fist(side: float) -> void:
	for finger in 4:
		var x := side * (0.03 - finger * 0.021)
		var before := Vector3(x, 0.016, 0.034)
		for bend: float in [0.0, 1.0, 2.0, 3.0]: # Each finger is three short pieces.
			var turn := 1.1 + bend * 1.25
			var next := Vector3(x, sin(turn) * 0.027, cos(turn) * -0.0 - cos(turn - 1.57) * 0.027)
			if bend > 0.0:
				_piece(before, next, 0.0105)
			before = next
		_piece(Vector3(x, 0.014, 0.05), Vector3(x, 0.028, 0.004), 0.0125)
	_piece(Vector3(side * 0.012, 0.012, 0.085), Vector3(side * 0.0, 0.022, 0.03), 0.034, 0.5)
	_piece(Vector3(-side * 0.03, 0.004, 0.066), Vector3(-side * 0.05, -0.014, 0.004), 0.0125)
	_piece(Vector3(-side * 0.05, -0.014, 0.006), Vector3(-side * 0.036, -0.026, -0.022), 0.0115)


func _piece(from: Vector3, to: Vector3, thick: float, flat := 1.0) -> void:
	var y := from.direction_to(to)
	var z := Vector3.RIGHT.cross(y).normalized()
	var half := from.distance_to(to) / 2.0
	stack([[-half - thick * 0.7, 0.0, 0.0, 0.0], [-half, thick, thick * flat, 0.0], [half, thick, thick * flat, 0.0], [half + thick * 0.7, 0.0, 0.0, 0.0]],
			SHOES, Transform3D(Basis(y.cross(z), y, z), (from + to) / 2.0), 0, 6, Rect2(0.86, 0.56, 0.1, 0.2))


## A whole person as one mesh, standing with the feet at height 0.
static func whole_person(style: int, long_coat: bool, woman: bool) -> ArrayMesh:
	var shapes := BodyShapes.new()
	var down := Basis(Vector3.RIGHT, PI) # Limbs point down; their Y axis runs from joint to end.
	shapes.torso(Transform3D(Basis.IDENTITY, Vector3(0, 1.18, 0)), long_coat, woman)
	shapes.head(Transform3D(Basis.IDENTITY, Vector3(0, 1.63, -0.01)), style)
	for side: float in [-1.0, 1.0]:
		var extra := 0 if side < 0.0 else 1
		var flip := down * Basis(Vector3.UP, PI)
		shapes.upper_arm(Transform3D(flip, Vector3(side * 0.212, 1.25, 0)), 1 + extra)
		shapes.forearm(Transform3D(flip, Vector3(side * 0.222, 0.975, 0)), 3 + extra)
		shapes.thigh(Transform3D(flip, Vector3(side * 0.09, 0.69, 0)), 5 + extra)
		shapes.shin(Transform3D(flip, Vector3(side * 0.09, 0.27, 0)), 7 + extra)
		shapes.shoe(Transform3D(Basis.IDENTITY, Vector3(side * 0.09, 0.09, 0)), 7 + extra)
	return shapes.finish()
