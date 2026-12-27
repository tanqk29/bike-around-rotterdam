class_name BodyShapes
## Makes the shapes of human body parts. Every part is a grid of points around its own
## Y axis, like slices of a carrot. The head gets a nose, eye sockets, lips and a jaw
## by pushing some of those points in or out.
## Used by person.gd (moving bodies) and crowd.gd (everybody on the pavement).

enum { SKIN, JACKET, TROUSERS, HAIR, SHOES, FACE, ACCENT }
enum Head { SHORT, LONG, CAP, HEADSCARF, HOOD, BUN, BOB, CURLY, BALD, BEANIE, PONYTAIL }
enum Outfit { JACKET, LONG_COAT, HOODIE, SKIRT, PUFFER }
## Where each material sits in people.png: x, y, width, height (0 to 1).
const PICTURE: Array[Rect2] = [Rect2(0.76, 0.76, 0.1, 0.22), Rect2(0, 0.5, 0.5, 0.25), Rect2(0, 0.75, 0.5, 0.25),
		Rect2(0.51, 0.5, 0.23, 0.5), Rect2(0.88, 0.76, 0.11, 0.23), Rect2(0, 0, 0.25, 0.25), Rect2(0.76, 0.51, 0.23, 0.23)]

# The head from chin to crown: height, half width, depth to the front, depth to the back.
const SKULL := [[-0.117, 0.0, 0.05, 0.0], [-0.115, 0.022, 0.074, 0.0], [-0.106, 0.036, 0.083, 0.012], [-0.096, 0.045, 0.085, 0.028], [-0.086, 0.052, 0.085, 0.042],
		[-0.078, 0.055, 0.085, 0.052], [-0.071, 0.058, 0.086, 0.06], [-0.065, 0.06, 0.086, 0.066], [-0.058, 0.062, 0.086, 0.072], [-0.05, 0.064, 0.086, 0.077], [-0.042, 0.066, 0.085, 0.081],
		[-0.034, 0.067, 0.085, 0.085], [-0.025, 0.069, 0.085, 0.089], [-0.015, 0.07, 0.086, 0.092], [-0.006, 0.071, 0.087, 0.094], [0.004, 0.072, 0.088, 0.096], [0.014, 0.073, 0.09, 0.098],
		[0.026, 0.074, 0.092, 0.099], [0.042, 0.0745, 0.091, 0.098], [0.06, 0.072, 0.086, 0.093], [0.078, 0.066, 0.076, 0.084], [0.095, 0.054, 0.06, 0.068], [0.108, 0.036, 0.04, 0.046], [0.115, 0.016, 0.018, 0.02], [0.116, 0.0, 0.0, 0.0]]
# Bumps on the face: how far sideways, height, how far out, how wide, how high. Sideways ones come in pairs.
const FEATURES := [[0.0, -0.034, 0.021, 0.0085, 0.011], [0.0, -0.016, 0.013, 0.007, 0.018], [0.01, -0.041, 0.006, 0.006, 0.006], [0.031, 0.0, -0.0085, 0.013, 0.009], [0.026, 0.02, 0.0045, 0.018, 0.007],
		[0.044, -0.025, 0.005, 0.014, 0.014], [0.0, -0.0615, 0.0055, 0.015, 0.0045], [0.0, -0.0715, 0.006, 0.013, 0.005], [0.0, -0.082, -0.004, 0.02, 0.005], [0.0, -0.101, 0.006, 0.015, 0.01], [0.022, -0.053, -0.002, 0.008, 0.012]]
const SLEEVE := Rect2(0.02, 0.54, 0.09, 0.17) ## Plain cloth, without the zip.

var _tool := SurfaceTool.new()
var _count := 0
## Simple bodies are for people far away: fewer points, no fingers.
var _simple := false
var _around := 36


func _init(simple := false) -> void:
	_simple = simple
	_around = 12 if simple else 36
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func finish() -> ArrayMesh:
	_tool.generate_tangents()
	return _tool.commit()


## Joins rows of points into a skin. The first and last point of a row may be the same.
func _skin(rows: Array, uvs: Array, material: int, at: Transform3D, limb: int) -> void:
	var wide: int = rows[0].size()
	var closed: bool = rows[rows.size() / 2][0].distance_to(rows[rows.size() / 2][wide - 1]) < 0.0001
	for r in rows.size():
		for i in wide:
			var left: Vector3 = rows[r][i - 1] if i > 0 else (rows[r][wide - 2] if closed else rows[r][0])
			var right: Vector3 = rows[r][i + 1] if i < wide - 1 else (rows[r][1] if closed else rows[r][i])
			var low: Vector3 = rows[maxi(r - 1, 0)][i]
			var high: Vector3 = rows[mini(r + 1, rows.size() - 1)][i]
			var normal := (right - left).cross(high - low)
			if normal.length() < 0.0000001:
				normal = Vector3.DOWN if r == 0 else Vector3.UP
			_tool.set_normal((at.basis * -normal).normalized())
			_tool.set_uv(uvs[r][i])
			_tool.set_uv2(Vector2(material, limb))
			_tool.add_vertex(at * (rows[r][i] as Vector3))
	var mirrored := at.basis.determinant() < 0.0 # Then the front and back trade places.
	for r in rows.size() - 1:
		for i in wide - 1:
			var a := _count + r * wide + i
			var b := a + wide
			for index: int in ([a, a + 1, b, a + 1, b + 1, b] if mirrored else [a, b, a + 1, a + 1, b, b + 1]):
				_tool.add_index(index)
	_count += rows.size() * wide


## Slices are [height, half width, half depth, how far backwards].
func stack(slices: Array, material: int, at := Transform3D.IDENTITY, limb := 0, sides := 10,
		picture := Rect2(), square := 1.0) -> void:
	if picture.size == Vector2.ZERO:
		picture = PICTURE[material]
	if _simple:
		sides = maxi(5, sides / 2)
	var rows := []
	var uvs := []
	for s: Array in slices:
		var row := []
		var uv := []
		for i in sides + 1:
			var angle := TAU * (i % sides) / sides # Starts at the back, so the seam is behind.
			var x := signf(sin(angle)) * pow(absf(sin(angle)), square)
			var z := signf(cos(angle)) * pow(absf(cos(angle)), square)
			row.append(Vector3(x * s[1], s[0], z * s[2] + s[3]))
			uv.append(picture.position + picture.size * Vector2(1.0 - float(i) / sides, clampf(inverse_lerp(slices[-1][0], slices[0][0], s[0]), 0.01, 0.99)))
		rows.append(row)
		uvs.append(uv)
	_skin(rows, uvs, material, at, limb)


## The middle of the torso is at 0, the hips at -0.26 and the neck at 0.26.
func torso(at: Transform3D, outfit := Outfit.JACKET, woman := false, extras := {}) -> void:
	var waist := 0.128 if woman else 0.15
	var chest := 0.156 if woman else 0.17
	var hips := 0.168 if woman else 0.16
	var fat := 0.022 if outfit == Outfit.PUFFER else (0.008 if outfit == Outfit.HOODIE else 0.0)
	var body := [[-0.29, hips + fat, 0.115 + fat, 0.0], [-0.2, hips + 0.004 + fat, 0.12 + fat, 0.004], [-0.12, (hips + waist) / 2.0 + fat, 0.112 + fat, 0.0],
			[-0.03, waist + fat, 0.103 + fat, -0.002], [0.05, (waist + chest) / 2.0 + fat, 0.112 + fat, -0.004], [0.12, chest + 0.004 + fat, (0.128 if woman else 0.12) + fat, -0.006], [0.155, chest + 0.004 + fat, 0.11 + fat, 0.0],
			[0.185, chest - 0.008 + fat, 0.096 + fat, 0.004], [0.217, 0.132 + fat * 0.6, 0.08, 0.006], [0.238, 0.1, 0.068, 0.005], [0.258, 0.072, 0.066, 0.002], [0.27, 0.066, 0.064, 0.0], [0.271, 0.0, 0.0, 0.0]]
	if outfit == Outfit.PUFFER: # Rows of soft cushions.
		var bumps := []
		for i in 17:
			var y := lerpf(-0.29, 0.2, i / 16.0)
			var k := 1
			while k < body.size() - 1 and body[k][0] < y:
				k += 1
			var t := inverse_lerp(body[k - 1][0], body[k][0], y)
			var puff := 0.006 if i % 2 else -0.002
			bumps.append([y, lerpf(body[k - 1][1], body[k][1], t) + puff, lerpf(body[k - 1][2], body[k][2], t) + puff, 0.0])
		body = bumps + body.slice(8)
	if outfit == Outfit.LONG_COAT:
		body = [[-0.68, 0.215, 0.23, 0.0], [-0.5, 0.198, 0.196, 0.0], [-0.36, 0.186, 0.162, 0.0]] + body
	body = [[body[0][0], 0.0, 0.0, 0.0]] + body
	var back := 0.0
	if extras.get("no_neck", false): # Your own body: the chest leans back, out of your view.
		body = body.slice(0, 10) + [[0.225, 0.0, 0.0, 0.0]]
		for row: Array in body:
			row[3] += 0.1 * smoothstep(-0.25, 0.2, row[0])
		back = 0.09
	stack(body, JACKET, at, 0, 16, Rect2(), 0.86)
	for side: float in [-1.0, 1.0]: # Shoulders that slope from the collar into the sleeves.
		var from := Vector3(side * 0.03, 0.222, 0.004 + back)
		var to := Vector3(side * (0.162 if woman else 0.182), 0.166, 0.0)
		var along := Basis(Quaternion(Vector3.UP, from.direction_to(to)))
		var far := from.distance_to(to)
		var bulk := 1.0 + fat * 8.0
		stack([[-0.02, 0.0, 0.0, 0.0], [0.0, 0.026, 0.05, 0.0], [far * 0.5, 0.038 * bulk, 0.062 * bulk, 0.0], [far * 0.85, 0.045 * bulk, 0.058 * bulk, 0.0], [far + 0.022, 0.038 * bulk, 0.046 * bulk, 0.0], [far + 0.042, 0.02 * bulk, 0.026 * bulk, 0.0], [far + 0.048, 0.0, 0.0, 0.0]],
				JACKET, at * Transform3D(along, from), 0, 14, SLEEVE)
	if extras.get("no_neck", false):
		return
	# Collar, open at the front enough to show the neck.
	stack([[0.255, 0.07, 0.068, 0.0], [0.285, 0.066, 0.066, 0.004], [0.305, 0.064, 0.064, 0.008], [0.295, 0.055, 0.055, 0.008]], JACKET, at, 0, 14)
	stack([[0.2, 0.055, 0.058, 0.0], [0.27, 0.052, 0.056, 0.004], [0.32, 0.051, 0.055, 0.006], [0.4, 0.053, 0.056, 0.008]], SKIN, at, 0, 12)
	if outfit == Outfit.HOODIE:
		stack([[0.18, 0.0, 0.0, 0.1], [0.19, 0.08, 0.035, 0.095], [0.225, 0.105, 0.055, 0.085], [0.265, 0.1, 0.06, 0.07], [0.285, 0.07, 0.03, 0.06]], JACKET, at, 0, 12)
	if outfit == Outfit.SKIRT:
		stack([[-0.72, 0.0, 0.0, 0.0], [-0.72, 0.23, 0.22, 0.0], [-0.5, 0.206, 0.19, 0.0], [-0.32, 0.182, 0.15, 0.0], [-0.2, 0.15, 0.11, 0.0]], ACCENT, at, 0, 16)
	if extras.get("scarf", false):
		stack([[0.225, 0.075, 0.075, -0.004], [0.24, 0.1, 0.1, -0.008], [0.275, 0.098, 0.1, -0.006], [0.305, 0.083, 0.086, -0.002], [0.315, 0.06, 0.06, 0.0]], ACCENT, at, 0, 14)
		stack([[-0.06, 0.0, 0.0, 0.0], [-0.06, 0.038, 0.012, 0.0], [0.25, 0.034, 0.02, 0.012]], ACCENT, at * Transform3D(Basis(Vector3.BACK, 0.06), Vector3(0.05, 0, -0.128 - fat)), 0, 8)
	if extras.get("backpack", false):
		stack([[-0.2, 0.0, 0.0, 0.0], [-0.2, 0.12, 0.05, 0.0], [-0.17, 0.145, 0.075, 0.0], [0.0, 0.15, 0.085, 0.0], [0.13, 0.13, 0.07, -0.005], [0.18, 0.08, 0.04, -0.01], [0.19, 0.0, 0.0, -0.01]], ACCENT, at * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.185 + fat)), 0, 12, Rect2(), 0.7)
		for side: float in [-1.0, 1.0]:
			var path := [_on_body(body, side * 0.14, -0.15, 1.0), Vector3(side * (0.165 + fat), -0.14, 0.0), _on_body(body, side * 0.145, -0.13, -1.0)]
			for i in 9: # Up the chest, over the shoulder.
				path.append(_on_body(body, side * lerpf(0.125, 0.1, i / 8.0), lerpf(-0.1, 0.2, i / 8.0), -1.0))
			path.append(Vector3(side * 0.1, 0.238, 0.0))
			path.append(_on_body(body, side * 0.1, 0.16, 1.0))
			_strap(at, path, 0.019)
	if extras.get("bag", false):
		stack([[-0.13, 0.0, 0.0, 0.0], [-0.13, 0.055, 0.15, 0.0], [0.09, 0.045, 0.135, 0.0], [0.1, 0.0, 0.0, 0.0]], ACCENT, at * Transform3D(Basis.IDENTITY, Vector3(0.21 + fat, -0.28, 0.03)), 0, 10, Rect2(), 0.6)
		var band := [Vector3(0.2 + fat, -0.2, -0.06)]
		for i in 11: # From the bag, across the chest, over the other shoulder.
			band.append(_on_body(body, lerpf(0.15, -0.08, i / 10.0), lerpf(-0.17, 0.205, i / 10.0), -1.0))
		band.append(Vector3(-0.085, 0.24, 0.0))
		for i in 11:
			band.append(_on_body(body, lerpf(-0.08, 0.15, i / 10.0), lerpf(0.205, -0.17, i / 10.0), 1.0))
		band.append(Vector3(0.2 + fat, -0.2, 0.1))
		_strap(at, band, 0.013)


## The spot on the clothes at a certain height. front: -1 = chest, 1 = back.
func _on_body(body: Array, x: float, y: float, front: float) -> Vector3:
	var k := 1
	while k < body.size() - 1 and body[k][0] < y:
		k += 1
	var t := clampf(inverse_lerp(body[k - 1][0], body[k][0], y), 0.0, 1.0)
	var half: float = lerpf(body[k - 1][1], body[k][1], t)
	var deep: float = lerpf(body[k - 1][2], body[k][2], t)
	var side := minf(absf(x) / half, 0.97)
	return Vector3(x, y, front * (deep * pow(1.0 - pow(side, 2.33), 0.43) + 0.004) + lerpf(body[k - 1][3], body[k][3], t))


## A flat band over the clothes that follows some points.
func _strap(at: Transform3D, points: Array, half: float) -> void:
	for i in points.size() - 1:
		_piece(points[i], points[i + 1], half, 0.35, ACCENT, at, 6)


func _skull() -> Array:
	return SKULL.filter(func(s: Array) -> bool: return SKULL.find(s) % 2 == 0) if _simple else SKULL


## A point on the head. "angle" 0 is the back of the head, PI is the nose.
func _on_head(row: Array, angle: float) -> Vector3:
	var x: float = signf(sin(angle)) * pow(absf(sin(angle)), 0.92) * row[1]
	var forward := -cos(angle)
	var z: float = -forward * (row[2] if forward > 0.0 else row[3])
	var point := Vector3(x, row[0], z)
	if forward > 0.1:
		for f: Array in FEATURES:
			for side: float in ([-1.0, 1.0] if f[0] > 0.0 else [1.0]):
				var off := Vector2((x - side * f[0]) / f[3], (row[0] - f[1]) / f[4])
				point.z -= f[2] * exp(-off.length_squared() / 2.0)
	return point


## The middle of the head, between the eyes, is at 0. style: see Head, above.
func head(at: Transform3D, style: int, woman := false, extras := {}) -> void:
	var jaw := 0.94 if woman else 1.0
	var rows := []
	var uvs := []
	var face := PICTURE[FACE]
	for s: Array in _skull():
		var row := []
		var uv := []
		var narrow: float = s.duplicate()[1] * (jaw if s[0] < -0.03 else 1.0)
		for i in _around + 1:
			var t := 2.0 * i / _around - 1.0 # More points near the nose than behind.
			var angle := PI + PI * (0.42 * t + 0.58 * t * t * t)
			var p := _on_head([s[0], narrow, s[2], s[3]], angle)
			row.append(p)
			var side := clampf(p.x / 0.2, -0.48, 0.48) if p.z < 0.01 else signf(t) * 0.48
			uv.append(face.position + face.size * Vector2(0.5 - side, clampf(0.5 - p.y / 0.24, 0.02, 0.98)) + (Vector2(0, 0.25) if woman else Vector2.ZERO))
		rows.append(row)
		uvs.append(uv)
	_skin(rows, uvs, FACE, at, 0)
	if style not in [Head.HEADSCARF, Head.HOOD, Head.LONG]:
		for side: float in [-1.0, 1.0]:
			stack([[-0.03, 0.0, 0.0, 0.0], [-0.025, 0.007, 0.009, -0.003], [-0.008, 0.009, 0.013, 0.0], [0.014, 0.011, 0.019, 0.004], [0.026, 0.009, 0.015, 0.005], [0.032, 0.0, 0.0, 0.005]], SKIN,
					at * Transform3D(Basis(Vector3.UP, side * -0.35), Vector3(side * 0.074, -0.012, 0.012)), 0, 7)
	_hair(at, style)
	if extras.get("beard", false):
		_shell(at, HAIR, func(angle: float, y: float) -> float:
			var front := absf(angle - PI)
			var mouth := Vector2((front * 0.075) / 0.026, (y + 0.067) / 0.0075).length()
			var top := lerpf(-0.05, 0.0, smoothstep(0.35, 1.25, front))
			return 0.008 * smoothstep(0.0, 0.012, top - y) * smoothstep(0.95, 1.3, mouth) if front < 1.35 and y < top else -0.006)
	if extras.get("glasses", false) and not _simple:
		for side: float in [-1.0, 1.0]:
			for i in 10:
				var a := TAU * i / 10.0
				var b := TAU * (i + 1) / 10.0
				var middle := Vector3(side * 0.032, 0.0, -0.098)
				_piece(middle + Vector3(cos(a) * 0.021, sin(a) * 0.016, 0), middle + Vector3(cos(b) * 0.021, sin(b) * 0.016, 0), 0.0016, 1.0, SHOES, at, 4)
			_piece(Vector3(side * 0.053, 0.004, -0.097), Vector3(side * 0.077, 0.002, 0.0), 0.0016, 1.0, SHOES, at, 4)
		_piece(Vector3(-0.011, 0.003, -0.101), Vector3(0.011, 0.003, -0.101), 0.0016, 1.0, SHOES, at, 4)


func _hair(at: Transform3D, style: int) -> void:
	if style == Head.BALD:
		return
	# How thick the hair is at every spot. Below zero it hides inside the head.
	var thick: float = {Head.CURLY: 0.022, Head.BOB: 0.012, Head.LONG: 0.011, Head.BUN: 0.01, Head.PONYTAIL: 0.011, Head.CAP: 0.009, Head.BEANIE: 0.013, Head.HEADSCARF: 0.015, Head.HOOD: 0.026}.get(style, 0.014)
	var is_cloth := style in [Head.CAP, Head.BEANIE, Head.HEADSCARF, Head.HOOD]
	var stuff: int = {Head.CAP: ACCENT, Head.BEANIE: ACCENT, Head.HEADSCARF: ACCENT, Head.HOOD: JACKET}.get(style, HAIR)
	_shell(at, stuff, func(angle: float, y: float) -> float:
		var front := absf(angle - PI) # 0 = above the nose, PI = the back of the head.
		var edge: float
		if style == Head.HEADSCARF or style == Head.HOOD:
			edge = lerpf(0.062, -0.13, smoothstep(0.45, 0.95, front))
		elif style == Head.CAP or style == Head.BEANIE:
			edge = lerpf(0.045, 0.0, smoothstep(0.6, 2.4, front))
		else:
			edge = lerpf(0.073, 0.05, smoothstep(0.0, 0.75, front))
			edge = lerpf(edge, -0.012, smoothstep(0.85, 1.15, front))
			edge = lerpf(edge, -0.066, smoothstep(1.65, 2.2, front))
			if style == Head.CURLY or style == Head.BOB or style == Head.LONG:
				edge = lerpf(edge, -0.075, smoothstep(1.1, 1.45, front))
		if y < edge:
			return -0.012
		var wave := 0.0 if is_cloth else 0.0022 * sin(angle * 9.0 + y * 60.0) + 0.0016 * sin(angle * 17.0 - y * 90.0)
		if style == Head.CURLY:
			wave = 0.004 * sin(angle * 11.0) * sin(y * 130.0)
		var here := thick
		if style in [Head.SHORT, Head.BUN, Head.PONYTAIL]: # Short at the sides, fuller on top.
			here = lerpf(0.004, thick, smoothstep(-0.03, 0.075, y))
		return (here + wave) * smoothstep(0.0, 0.016 if is_cloth else 0.026, y - edge) + 0.0025)
	match style:
		Head.LONG, Head.BOB:
			var low := -0.11 if style == Head.BOB else -0.27
			_curtain(at, 1.22, [[0.05, 0.08, 0.103], [0.0, 0.083, 0.106], [-0.05, 0.084, 0.105], [low * 0.6 - 0.02, 0.085, 0.1], [low, 0.074, 0.092], [low - 0.012, 0.062, 0.076]])
		Head.HEADSCARF:
			stack([[-0.2, 0.11, 0.1, 0.005], [-0.16, 0.098, 0.094, 0.0], [-0.12, 0.076, 0.085, 0.004], [-0.095, 0.062, 0.07, 0.012]], ACCENT, at, 0, 16)
		Head.HOOD:
			stack([[-0.2, 0.105, 0.1, 0.012], [-0.15, 0.09, 0.09, 0.012], [-0.115, 0.078, 0.078, 0.022]], JACKET, at, 0, 16)
		Head.CAP:
			stack([[0.044, 0.0, 0.0, 0.0], [0.045, 0.066, 0.068, 0.0], [0.052, 0.068, 0.07, 0.0], [0.054, 0.0, 0.0, 0.0]], ACCENT, at * Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, -0.006, -0.088)), 0, 14)
		Head.BEANIE:
			stack([[0.016, 0.084, 0.106, -0.001], [0.018, 0.089, 0.111, -0.001], [0.052, 0.089, 0.111, -0.001], [0.056, 0.083, 0.104, -0.001]], ACCENT, at * Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 0.004, 0)), 0, 18)
		Head.BUN:
			stack([[-0.045, 0.0, 0.0, 0.0], [-0.035, 0.03, 0.03, 0.0], [0.0, 0.043, 0.041, 0.0], [0.034, 0.03, 0.03, 0.0], [0.045, 0.0, 0.0, 0.0]], HAIR, at * Transform3D(Basis.IDENTITY, Vector3(0, 0.075, 0.1)), 0, 12)
		Head.PONYTAIL:
			stack([[-0.26, 0.0, 0.0, 0.03], [-0.24, 0.012, 0.012, 0.03], [-0.14, 0.03, 0.027, 0.035], [-0.03, 0.03, 0.028, 0.02], [0.02, 0.018, 0.018, 0.0], [0.04, 0.0, 0.0, -0.02]], HAIR, at * Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 0.115)), 0, 10)


## A layer that lies over the head, like hair or a hat. "thickness" is asked everywhere.
func _shell(at: Transform3D, material: int, thickness: Callable) -> void:
	var rows := []
	var uvs := []
	var picture := PICTURE[material]
	for s: Array in _skull():
		var row := []
		var uv := []
		for i in _around + 1:
			var angle := TAU * (i % _around) / _around
			var smooth_row := [s[0], s[1], maxf(s[2] + 0.002, 0.0), s[3]]
			var x: float = signf(sin(angle)) * pow(absf(sin(angle)), 0.92) * smooth_row[1]
			var forward := -cos(angle)
			var p := Vector3(x, s[0], -forward * (smooth_row[2] if forward > 0.0 else smooth_row[3]))
			row.append(p + Vector3(p.x, p.y * (1.0 if p.y > 0.03 else 0.0), p.z).normalized() * (thickness.call(angle, s[0]) as float))
			uv.append(picture.position + picture.size * Vector2(1.0 - float(i) / _around, 0.5 - s[0] / 0.26))
		rows.append(row)
		uvs.append(uv)
	_skin(rows, uvs, material, at, 0)


## Hair that hangs down around the back of the head. slices: height, half width, depth.
func _curtain(at: Transform3D, opening: float, slices: Array) -> void:
	var rows := []
	var uvs := []
	var picture := PICTURE[HAIR]
	for s: Array in slices:
		var row := []
		var uv := []
		for i in 17:
			var angle := lerpf(-PI + opening, PI - opening, i / 16.0)
			var wave := 1.0 + 0.035 * sin(i * 2.3 + s[0] * 14.0)
			row.append(Vector3(sin(angle) * s[1] * wave, s[0] + 0.012 * sin(i * 1.9), cos(angle) * s[2] * wave))
			uv.append(picture.position + picture.size * Vector2(1.0 - i / 16.0, inverse_lerp(0.05, -0.3, s[0])))
		rows.push_front(row)
		uvs.push_front(uv)
	_skin(rows, uvs, HAIR, at, 0)


func upper_arm(at: Transform3D, limb := 0, outfit := Outfit.JACKET) -> void:
	var fat := 1.18 if outfit == Outfit.PUFFER else 1.0
	stack([[-0.138, 0.0, 0.0, 0.0], [-0.133, 0.02 * fat, 0.024 * fat, 0.0], [-0.118, 0.036 * fat, 0.042 * fat, 0.0], [-0.09, 0.045 * fat, 0.052 * fat, 0.0], [-0.04, 0.048 * fat, 0.054 * fat, 0.0], [0.05, 0.045 * fat, 0.048 * fat, 0.0], [0.14, 0.042 * fat, 0.044 * fat, 0.0], [0.17, 0.034 * fat, 0.036 * fat, 0.0], [0.18, 0.0, 0.0, 0.0]], JACKET, at, limb, 12, SLEEVE)


## side: -1 for the left arm, 1 for the right one.
func forearm(at: Transform3D, limb := 0, with_hand := true, outfit := Outfit.JACKET, side := 1.0) -> void:
	var fat := 1.18 if outfit == Outfit.PUFFER else 1.0
	stack([[-0.18, 0.0, 0.0, 0.0], [-0.17, 0.034 * fat, 0.036 * fat, 0.0], [-0.14, 0.0425 * fat, 0.0445 * fat, 0.0], [-0.06, 0.042 * fat, 0.044 * fat, 0.0], [0.08, 0.036 * fat, 0.037 * fat, 0.0], [0.09, 0.034, 0.0355, 0.0], [0.094, 0.0385, 0.04, 0.0], [0.119, 0.037, 0.0385, 0.0], [0.123, 0.034, 0.035, 0.0], [0.123, 0.0, 0.0, 0.0]], JACKET, at, limb, 12, SLEEVE)
	if with_hand and _simple:
		stack([[0.1, 0.02, 0.026, 0.0], [0.165, 0.018, 0.04, 0.0], [0.25, 0.014, 0.03, 0.0], [0.265, 0.0, 0.0, 0.0]], SKIN, at, limb)
	elif with_hand: # Palm, four fingers and a thumb, a little curled.
		at *= Transform3D(Basis.from_scale(Vector3(-side, 1, -1)), Vector3.ZERO)
		stack([[0.1, 0.02, 0.026, 0.0], [0.135, 0.018, 0.03, 0.0], [0.165, 0.017, 0.04, -0.002], [0.205, 0.015, 0.041, -0.004], [0.212, 0.0, 0.0, -0.004]], SKIN, at, limb, 9)
		for finger in 4:
			var z := -0.032 + finger * 0.0195
			var long: float = [0.03, 0.036, 0.034, 0.026][finger]
			_piece(Vector3(0.002, 0.2, z), Vector3(0.008, 0.2 + long, z), 0.0085, 1.0, SKIN, at, 5, limb)
			_piece(Vector3(0.008, 0.2 + long, z), Vector3(0.024, 0.2 + long * 1.9, z), 0.0078, 1.0, SKIN, at, 5, limb)
		_piece(Vector3(0.004, 0.145, -0.03), Vector3(0.014, 0.188, -0.054), 0.0105, 1.0, SKIN, at, 5, limb)
		_piece(Vector3(0.014, 0.188, -0.054), Vector3(0.022, 0.216, -0.055), 0.009, 1.0, SKIN, at, 5, limb)


func thigh(at: Transform3D, limb := 0) -> void:
	stack([[-0.27, 0.05, 0.06, 0.0], [-0.2, 0.082, 0.096, 0.004], [-0.1, 0.081, 0.09, 0.0], [0.06, 0.068, 0.074, 0.0], [0.18, 0.058, 0.063, 0.0], [0.25, 0.055, 0.06, 0.0]], TROUSERS, at, limb, 12)


func shin(at: Transform3D, limb := 0) -> void:
	stack([[-0.26, 0.053, 0.058, 0.0], [-0.14, 0.054, 0.063, 0.008], [0.0, 0.05, 0.057, 0.008], [0.12, 0.047, 0.053, 0.002], [0.175, 0.05, 0.058, 0.0], [0.2, 0.049, 0.06, -0.002], [0.2, 0.0, 0.0, 0.0]], TROUSERS, at, limb, 12)


## The ankle is at 0, toes point forward (-Z).
func shoe(at: Transform3D, limb := 0) -> void:
	stack([[-0.09, 0.0, 0.0, -0.05], [-0.09, 0.041, 0.132, -0.055], [-0.07, 0.044, 0.138, -0.056], [-0.066, 0.041, 0.132, -0.054], [-0.045, 0.04, 0.12, -0.046], [-0.022, 0.038, 0.09, -0.022], [0.0, 0.036, 0.058, 0.0], [0.03, 0.036, 0.046, 0.002]], SHOES, at, limb, 14, Rect2(), 0.85)


## A gloved hand closed around a bar that runs along X. "side" is -1 for left.
func fist(side: float) -> void:
	for finger in 4: # From the knuckle over the bar, and curled underneath it.
		var x := side * (0.031 - finger * 0.0208)
		var long: float = [0.92, 1.03, 1.0, 0.84][finger]
		var path: Array[Vector3] = [Vector3(x, 0.029, 0.048), Vector3(x, 0.036, 0.006 / long), Vector3(x, 0.012, -0.031 * long), Vector3(x, -0.022, -0.024), Vector3(x, -0.03, 0.004)]
		for i in 4:
			_piece(path[i], path[i + 1], [0.0118, 0.0112, 0.0106, 0.01][i], 1.0, SHOES, Transform3D.IDENTITY, 10)
		_piece(path[0] + Vector3(0, 0.003, 0.006), path[0] + Vector3(0, 0.004, -0.004), 0.0128, 0.8, SHOES, Transform3D.IDENTITY, 10) # Knuckle.
	# The back of the hand, from the wrist to the knuckles. The slices run along Z.
	var lying := Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3(0, 0.012, 0.115))
	stack([[-0.012, 0.0, 0.0, 0.0], [-0.01, 0.029, 0.024, 0.0], [0.012, 0.03, 0.022, 0.0], [0.03, 0.037, 0.021, 0.003], [0.052, 0.042, 0.019, 0.007], [0.07, 0.041, 0.015, 0.011], [0.082, 0.034, 0.008, 0.012], [0.086, 0.0, 0.0, 0.012]], SHOES, lying, 0, 18, Rect2(), 0.8)
	stack([[-0.004, 0.0, 0.0, 0.0], [-0.003, 0.0325, 0.027, 0.0], [0.013, 0.0335, 0.0265, 0.0], [0.014, 0.0, 0.0, 0.0]], ACCENT, lying, 0, 18, Rect2(), 0.8) # Strap.
	_piece(Vector3(-side * 0.026, 0.006, 0.075), Vector3(-side * 0.047, -0.004, 0.034), 0.0155, 1.0, SHOES, Transform3D.IDENTITY, 10) # Thumb.
	_piece(Vector3(-side * 0.047, -0.004, 0.034), Vector3(-side * 0.047, -0.024, 0.002), 0.0125, 1.0, SHOES, Transform3D.IDENTITY, 10)
	_piece(Vector3(-side * 0.047, -0.024, 0.002), Vector3(-side * 0.03, -0.033, -0.018), 0.0112, 1.0, SHOES, Transform3D.IDENTITY, 10)


## A short rounded stick between two points.
func _piece(from: Vector3, to: Vector3, thick: float, flat := 1.0, material: int = SHOES, at := Transform3D.IDENTITY, sides := 8, limb := 0) -> void:
	var y := from.direction_to(to)
	var z := Vector3.RIGHT.cross(y)
	z = z.normalized() if z.length() > 0.01 else Vector3.BACK
	var half := from.distance_to(to) / 2.0
	stack([[-half - thick * 0.75, 0.0, 0.0, 0.0], [-half - thick * 0.45, thick * 0.75, thick * flat * 0.75, 0.0], [-half + thick * 0.1, thick, thick * flat, 0.0], [half - thick * 0.1, thick, thick * flat, 0.0], [half + thick * 0.45, thick * 0.75, thick * flat * 0.75, 0.0], [half + thick * 0.75, 0.0, 0.0, 0.0]],
			material, at * Transform3D(Basis(y.cross(z), y, z), (from + to) / 2.0), limb, sides, Rect2(PICTURE[material].get_center(), PICTURE[material].size * 0.2))


## A whole person as one mesh, standing with the feet at height 0.
## look: head, outfit, woman, and extras such as scarf, backpack, bag, beard, glasses.
static func whole_person(look: Dictionary, simple := false) -> ArrayMesh:
	var shapes := BodyShapes.new(simple)
	var down := Basis(Vector3.RIGHT, PI) # Limbs point down; their Y axis runs from joint to end.
	var woman: bool = look.get("woman", false)
	var outfit: int = look.get("outfit", Outfit.JACKET)
	var wide := 0.163 if woman else 0.18
	shapes.torso(Transform3D(Basis.IDENTITY, Vector3(0, 1.18, 0)), outfit, woman, look)
	shapes.head(Transform3D(Basis.IDENTITY, Vector3(0, 1.57, -0.026)), look.get("head", 0), woman, look)
	for side: float in [-1.0, 1.0]:
		var extra := 0 if side < 0.0 else 1
		shapes.upper_arm(Transform3D(down * Basis(Vector3.BACK, side * 0.09), Vector3(side * wide, 1.232, 0)), 1 + extra, outfit)
		shapes.forearm(Transform3D(down, Vector3(side * (wide + 0.012), 0.955, 0)), 3 + extra, true, outfit, side)
		shapes.thigh(Transform3D(down, Vector3(side * 0.088, 0.69, 0)), 5 + extra)
		shapes.shin(Transform3D(down, Vector3(side * 0.088, 0.27, 0)), 7 + extra)
		shapes.shoe(Transform3D(Basis(Vector3.UP, -side * 0.12), Vector3(side * 0.09, 0.09, 0)), 7 + extra)
	return shapes.finish()


## An open umbrella. The hand holds it at 0.
static func umbrella() -> ArrayMesh:
	var shapes := BodyShapes.new()
	shapes._piece(Vector3(0, -0.08, 0), Vector3(0, 0.86, 0), 0.011, 1.0, SHOES, Transform3D.IDENTITY, 6)
	var rows := [[0.62, 0.53], [0.7, 0.47], [0.78, 0.35], [0.835, 0.19], [0.855, 0.0]].map(func(s: Array) -> Array: return [s[0], s[1], s[1], 0.0])
	shapes.stack(rows, JACKET, Transform3D.IDENTITY, 0, 8, Rect2(0.1, 0.52, 0.05, 0.05))
	return shapes.finish()
