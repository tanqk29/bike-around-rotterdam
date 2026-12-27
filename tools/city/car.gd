extends RefCounted
## Builds one parked car as a row of slices from nose to tail.
## kind: 0 hatchback, 1 crossover, 2 van. Colours that are not a real colour tell
## car.gdshader what a part is made of: WHITE paint, GLASS, RIM, HEAD and TAIL lights, PLATE.
const Shape := preload("shape.gd")
const PAINT := Color(1, 1, 1)
const GLASS := Color(0, 0, 1)
const RIM := Color(0, 1, 1)
const HEAD := Color(1, 1, 0) # The blue part tells how high the lamp sits (half of it, in metres).
const TAIL := Color(1, 0, 0)
const DARK := Color(0.035, 0.035, 0.04)
const RUBBER := Color(0.012, 0.012, 0.013)
const PLATE := Color(1, 0.5, 0)
# How a slice is rounded: [part of the width, part of the height].
const ROUND := [[0.0, 1.0], [0.6, 1.0], [0.88, 0.975], [0.965, 0.9], [1.0, 0.7], [0.985, 0.4], [0.97, 0.15], [0.88, 0.0], [0.0, 0.0]]
const ROUND_TOP := [[0.0, 1.0], [0.8, 0.995], [0.95, 0.955], [1.0, 0.89]]
# body: z along the car, half the width, top, bottom. top: z, half the width, height of the roof.
# From slice "back" on the rear window begins; "sides" is the last slice with a side window.
const KINDS := [
	{body = [[-2.0, 0.0, 0.5, 0.45], [-2.0, 0.6, 0.62, 0.32], [-1.97, 0.72, 0.72, 0.24], [-1.86, 0.81, 0.8, 0.2], [-1.6, 0.86, 0.87, 0.19], [-1.2, 0.88, 0.93, 0.19], [-0.85, 0.885, 0.97, 0.19], [0.0, 0.89, 0.97, 0.19], [1.0, 0.89, 0.99, 0.19], [1.55, 0.87, 1.0, 0.2], [1.85, 0.83, 0.99, 0.24], [1.97, 0.76, 0.92, 0.32], [2.0, 0.66, 0.8, 0.42], [2.0, 0.0, 0.62, 0.55]],
		top = [[-0.92, 0.72, 0.97], [-0.58, 0.69, 1.2], [-0.24, 0.65, 1.41], [0.1, 0.64, 1.475], [0.7, 0.64, 1.49], [1.2, 0.63, 1.46], [1.58, 0.62, 1.4], [1.78, 0.68, 1.16], [1.86, 0.74, 0.98]], belt = 0.95, foot = 0.83, back = 6, sides = 6, wheels = [-1.27, 1.25], r = 0.33},
	{body = [[-2.12, 0.0, 0.56, 0.5], [-2.12, 0.66, 0.72, 0.4], [-2.09, 0.78, 0.86, 0.32], [-1.98, 0.86, 0.95, 0.28], [-1.7, 0.905, 1.01, 0.27], [-1.3, 0.92, 1.05, 0.27], [-0.95, 0.925, 1.08, 0.27], [0.0, 0.93, 1.09, 0.27], [1.0, 0.93, 1.11, 0.27], [1.6, 0.91, 1.12, 0.29], [1.95, 0.87, 1.1, 0.34], [2.08, 0.8, 1.02, 0.42], [2.12, 0.68, 0.88, 0.52], [2.12, 0.0, 0.7, 0.62]],
		top = [[-1.0, 0.76, 1.08], [-0.66, 0.73, 1.32], [-0.3, 0.7, 1.55], [0.05, 0.69, 1.62], [0.7, 0.69, 1.635], [1.35, 0.68, 1.61], [1.78, 0.67, 1.54], [1.93, 0.72, 1.3], [2.0, 0.77, 1.1]], belt = 1.06, foot = 0.87, back = 6, sides = 6, wheels = [-1.33, 1.32], r = 0.365},
	{body = [[-2.2, 0.0, 0.55, 0.5], [-2.2, 0.68, 0.75, 0.36], [-2.16, 0.8, 0.9, 0.28], [-2.05, 0.87, 1.0, 0.24], [-1.8, 0.91, 1.07, 0.23], [-1.5, 0.925, 1.12, 0.23], [-1.2, 0.93, 1.15, 0.23], [0.0, 0.935, 1.16, 0.23], [1.0, 0.935, 1.16, 0.23], [1.8, 0.93, 1.16, 0.24], [2.12, 0.91, 1.16, 0.27], [2.18, 0.86, 1.14, 0.34], [2.2, 0.8, 1.1, 0.4], [2.2, 0.0, 1.0, 0.5]],
		top = [[-1.62, 0.8, 1.1], [-1.28, 0.78, 1.46], [-0.94, 0.75, 1.78], [-0.55, 0.75, 1.88], [-0.1, 0.75, 1.9], [1.2, 0.75, 1.9], [2.0, 0.75, 1.87], [2.14, 0.76, 1.6], [2.19, 0.79, 1.14]], belt = 1.12, foot = 0.89, back = 6, sides = 3, wheels = [-1.42, 1.38], r = 0.345}]

var look: Dictionary


# The seams between the doors, and the post between the side windows.
const DOORS := [[-0.72, 0.28, 1.12, 0.3], [-0.8, 0.28, 1.2, 0.3], [-1.12, -0.12, 1.02, -0.06]]


static func build(kind: int) -> ArrayMesh:
	var car := new()
	car.look = KINDS[kind]
	return car._mesh(kind)


## The measurements that car.gdshader needs to draw seams, windows and plates.
static func sizes(kind: int) -> Dictionary:
	var k: Dictionary = KINDS[kind]; var low: float = k.body[6][3]; var d: Array = DOORS[kind]
	return {doors = Vector4(d[0], d[1], d[2], d[3]), glass = Vector4(k.top[1][0], k.top[k.sides + 1][0], k.belt, k.top[4][2] - 0.02),
		shape = Vector4(low + 0.1, k.top[0][0], low + 0.26, k.belt - 0.33)}


## Puts an extra slice between every two, on a smooth curve, so the car is round and not folded.
func _finer(rows: Array) -> Array:
	var out := []
	for i in rows.size() - 1:
		var a: Array = rows[maxi(i - 1, 0)]; var b: Array = rows[i]; var c: Array = rows[i + 1]; var d: Array = rows[mini(i + 2, rows.size() - 1)]
		out.append(b); out.append(range(b.size()).map(func(j: int) -> Vector3: return b[j].cubic_interpolate(c[j], a[j], d[j], 0.5)))
	out.append(rows[-1]); return out


func _mesh(kind: int) -> ArrayMesh:
	var skin := SurfaceTool.new(); skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := []
	for b: Array in look.body: rows.append(ROUND.map(func(p) -> Vector3: return Vector3(b[1] * p[0], lerpf(b[3], b[2], p[1]), b[0])))
	_skin(skin, _finer(rows), func(_i: int, j: int) -> Color: return DARK if j >= 6 else PAINT)
	rows = []
	for b: Array in look.top:
		var r := ROUND_TOP.map(func(p) -> Vector3: return Vector3(b[1] * p[0], lerpf(look.belt, b[2], p[1]), b[0]))
		r.append(Vector3(lerpf(b[1], look.foot, 0.7), look.belt, b[0])); rows.append(r)
	_skin(skin, _finer(rows), func(i: int, j: int) -> Color:
		i = floori(i / 2.0)
		if j == 3: return GLASS if i > 0 and i <= look.sides else PAINT
		return GLASS if (i < 2 or i >= look.back) and j < 2 else PAINT)
	skin.generate_normals()
	var both := SurfaceTool.new()
	both.append_from(skin.commit(), 0, Transform3D.IDENTITY)
	both.append_from(_parts(kind), 0, Transform3D.IDENTITY)
	return both.commit()


## Stretches a skin over the slices: left side, and mirrored for the right side.
func _skin(st: SurfaceTool, rows: Array, color: Callable) -> void:
	st.set_smooth_group(0)
	for side: float in [1.0, -1.0]:
		for i in rows.size() - 1:
			for j: int in rows[i].size() - 1:
				var corners := [[i, j], [i + 1, j], [i, j + 1], [i + 1, j], [i + 1, j + 1], [i, j + 1]]
				if side > 0.0: corners.reverse()
				for q: Array in corners:
					var p: Vector3 = rows[q[0]][q[1]]
					st.set_color(color.call(i, j)); st.add_vertex(Vector3(p.x * side, p.y, p.z))


## Where the side of the body is, at this height and this far along the car.
func _side(y: float, z: float) -> float:
	var body: Array = look.body; var i := 0
	while i < body.size() - 2 and body[i + 1][0] < z: i += 1
	var t := clampf((z - body[i][0]) / maxf(body[i + 1][0] - body[i][0], 0.001), 0.0, 1.0)
	var part := clampf((y - lerpf(body[i][3], body[i + 1][3], t)) / (lerpf(body[i][2], body[i + 1][2], t) - lerpf(body[i][3], body[i + 1][3], t)), 0.0, 1.0)
	for k in ROUND.size() - 1:
		if part <= ROUND[k][1] and part >= ROUND[k + 1][1]:
			return lerpf(body[i][1], body[i + 1][1], t) * lerpf(ROUND[k + 1][0], ROUND[k][0], inverse_lerp(ROUND[k + 1][1], ROUND[k][1], part) if ROUND[k][1] > ROUND[k + 1][1] else 0.0)
	return lerpf(body[i][1], body[i + 1][1], t)


## A patch that lies on the side of the body: lights, seams, handles.
func _patch(s: Shape, y0: float, y1: float, z0: float, z1: float, color: Color, out := 0.004) -> void:
	for side: float in [1.0, -1.0]:
		for i in 4:
			var a := lerpf(y0, y1, i / 4.0); var b := lerpf(y0, y1, (i + 1) / 4.0); var p := []
			for q: Array in [[a, z0], [b, z0], [b, z1], [a, z1]]: p.append(Vector3((_side(q[0], q[1]) + out) * side, q[0], q[1]))
			if side > 0.0: p.reverse()
			s.quad(p[0], p[1], p[2], p[3], color)


func _parts(kind: int) -> ArrayMesh:
	var s := Shape.new(); var r: float = look.r; var body: Array = look.body; var belt: float = look.belt
	var nose: float = body[0][0]; var end: float = body[-1][0]; var low: float = body[6][3]
	for z: float in look.wheels:
		var x := maxf(_side(r + 0.1, z), _side(r * 2.0 + 0.1, z)) + 0.002
		for side: float in [1.0, -1.0]:
			var out := func(far: float) -> Vector3: return Vector3(side * (x + far), r, z)
			s.tube(out.call(-0.25) + Vector3.UP * 0.02, out.call(0.003) + Vector3.UP * 0.02, r + 0.045, DARK, 32) # The dark arch.
			s.tube(out.call(-0.25), out.call(0.0), r, RUBBER, 32); s.tube(out.call(0.0), out.call(0.016), r, RUBBER, 32, r * 0.93) # The tyre, with a round shoulder.
			s.tube(out.call(0.0), out.call(0.018), r * 0.72, Color(0.05, 0.05, 0.055), 28); s.tube(out.call(0.012), out.call(0.021), r * 0.45, Color(0.3, 0.3, 0.31), 20) # The brake.
			for i in 10: # Spokes in pairs, and the ring around them.
				var an := TAU * (i / 2) / 5.0 + (0.17 if i % 2 else -0.17); var tip := Vector3(0, cos(an), sin(an)) * r * 0.7
				s.tube(out.call(0.03) + tip * 0.16, out.call(0.022) + tip, 0.017, RIM, 4, 0.013)
			s.tube(out.call(0.015), out.call(0.036), r * 0.17, RIM, 12, r * 0.13)
			for i in 28: s.tube(out.call(0.018) + Vector3(0, cos(TAU * i / 28.0), sin(TAU * i / 28.0)) * r * 0.71, out.call(0.018) + Vector3(0, cos(TAU * (i + 1) / 28.0), sin(TAU * (i + 1) / 28.0)) * r * 0.71, 0.011, RIM, 4)
	# Door handles: a dark dent with a bar of paint over it.
	var doors: Array = DOORS[kind]
	for i in (2 if kind < 2 else 1):
		_patch(s, belt - 0.165, belt - 0.105, doors[i + 1] - 0.25, doors[i + 1] - 0.07, DARK, 0.002)
		for side: float in [1.0, -1.0]: s.box(Vector3(side * (_side(belt - 0.13, doors[i + 1] - 0.16) + 0.022), belt - 0.13, doors[i + 1] - 0.16), Vector3(0.018, 0.026, 0.2), PAINT, 0.9)
	# Lights reach around the corners.
	var eye: float = body[2][2] - 0.05; var lamp := Color(1, 1, (eye - 0.057) / 2.0)
	_patch(s, eye - 0.12, eye + 0.01, nose + 0.035, nose + 0.3, lamp, 0.006)
	_patch(s, belt - 0.24 if kind < 2 else 0.7, belt - 0.05, end - 0.16, end - 0.02, TAIL, 0.006)
	for x: float in [1.0, -1.0]:
		s.box(Vector3(x * 0.55, eye - 0.06, nose + 0.005), Vector3(0.3, 0.1, 0.05), lamp, 0.95)
		s.box(Vector3(x * 0.58, belt - 0.15, end - 0.03), Vector3(0.24, 0.13, 0.08), TAIL, 0.95)
		var mirror := Vector3(x * (_side(belt - 0.05, look.top[1][0]) + 0.1), belt + 0.07, look.top[1][0] + 0.03)
		_egg(s, mirror, Vector3(0.1, 0.07, 0.055), PAINT); s.box(mirror + Vector3(0, 0, 0.05), Vector3(0.15, 0.1, 0.012), GLASS); s.tube(mirror - Vector3(0, 0.03, 0), mirror - Vector3(x * 0.14, 0.09, 0), 0.02, DARK, 6)
		s.tube(Vector3(x * 0.12 - 0.1, belt + 0.025, look.top[0][0]), Vector3(x * 0.12 + 0.38, belt + 0.06, look.top[0][0] + 0.055), 0.009, DARK, 4) # Wipers.
	s.box(Vector3(0, eye - 0.07, nose - 0.005), Vector3(0.74, 0.07, 0.03), DARK) # Grille and bumpers.
	s.box(Vector3(0, low + 0.14, nose - 0.005), Vector3(1.15, 0.13, 0.05), DARK)
	s.box(Vector3(0, low + 0.14, end), Vector3(1.2, 0.14, 0.05), DARK)
	s.box(Vector3(0, low + 0.26, nose - 0.02), Vector3(0.52, 0.11, 0.02), PLATE)
	s.box(Vector3(0, belt - 0.33, end + 0.005), Vector3(0.52, 0.11, 0.02), PLATE)
	for y in 3: s.box(Vector3(0, low + 0.09 + y * 0.045, nose - 0.032), Vector3(0.95, 0.012, 0.01), Color(0.1, 0.1, 0.105)) # Bars of the grille.
	s.box(Vector3(0, low - 0.02, 0), Vector3(look.body[7][1] * 1.7, 0.08, end - nose - 0.7), DARK) # You cannot look under it.
	s.tube(Vector3(0.0, look.top[-3][2], look.top[-3][0] - 0.1), Vector3(0.0, look.top[-3][2] + 0.07, look.top[-3][0] + 0.06), 0.014, DARK, 5, 0.006) # The aerial.
	return s.done()


## A round pod.
func _egg(s: Shape, at: Vector3, half: Vector3, color: Color) -> void:
	var rings := []
	for i in 7:
		var up := -PI / 2 + PI * i / 6.0; var ring := []
		for j in 12: var an := -TAU * j / 12.0; ring.append(at + Vector3(cos(an) * cos(up), sin(up), sin(an) * cos(up)) * half)
		rings.append(ring)
	for i in 6: s.hull(rings[i], rings[i + 1], color, false, true)
