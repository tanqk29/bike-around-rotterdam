extends RefCounted
## One parked Dutch bike. kind: 0 granny bike, 1 sporty bike, 2 family bike with a crate and a child seat.
## build() gives two shapes: the frame, which gets a colour, and all the rest.
const Shape := preload("shape.gd")
const BLACK := Color(0.07, 0.07, 0.075)
const STEEL := Color(0.62, 0.63, 0.64)
var s := Shape.new()
var far := false


static func build(kind: int, simple := false) -> Array[ArrayMesh]:
	var frame := new(); frame.far = simple; frame._frame(kind)
	var rest := new(); rest.far = simple; rest._rest(kind)
	return [frame.s.done(), rest.s.done()]


func _ring(at: Vector3, big: float, thick: float, color: Color, turn := 0.0) -> void:
	var sides := 3 if far else 6; var parts := 14 if far else 28; var rings := []
	for i in parts + 1:
		var an := -TAU * i / parts; var out := Vector3(0, cos(an), sin(an)); var ring := []
		for j in sides: var a := TAU * j / sides; ring.append(at + ((out * (big + cos(a) * thick) + Vector3.RIGHT * sin(a) * thick)).rotated(Vector3.UP, turn))
		rings.append(ring)
	for i in parts: s.hull(rings[i], rings[i + 1], color, false, true)


func _line(points: Array, thick: float, color: Color) -> void:
	for i in points.size() - 1: s.tube(points[i], points[i + 1], thick, color, 4 if far else 8)


func _frame(kind: int) -> void:
	var back := Vector3(0, 0.34, 0.55); var crank := Vector3(0, 0.29, 0.1); var saddle := Vector3(0, 0.86, 0.27); var head := Vector3(0, 0.86, -0.3); var low := Vector3(0, 0.7, -0.36)
	_line([crank, saddle], 0.016, Color.WHITE)
	for x: float in [-0.045, 0.045]: _line([back + Vector3(x, 0, 0), crank + Vector3(x * 0.6, 0, 0)], 0.009, Color.WHITE); _line([back + Vector3(x, 0, 0), Vector3(x * 0.4, 0.74, 0.235)], 0.008, Color.WHITE)
	if kind == 1: _line([low, crank], 0.018, Color.WHITE); _line([head, Vector3(0, 0.79, 0.25)], 0.015, Color.WHITE)
	else: _line([low, Vector3(0, 0.47, -0.16), Vector3(0, 0.32, 0.0), crank], 0.018, Color.WHITE); _line([head, Vector3(0, 0.62, -0.13), Vector3(0, 0.5, 0.06), Vector3(0, 0.52, 0.17)], 0.015, Color.WHITE)
	_line([low, head + Vector3(0, 0.05, 0.02)], 0.021, Color.WHITE)
	var steer: float = [0.25, -0.12, 0.4][kind]; var fork := func(p: Vector3) -> Vector3: return Vector3(0, 0, -0.4) + p.rotated(Vector3.UP, steer)
	for x: float in [-0.05, 0.05]: _line([fork.call(Vector3(x, 0.34, -0.15)), fork.call(Vector3(x, 0.56, -0.05)), fork.call(Vector3(x * 0.6, 0.71, 0.03))], 0.01, Color.WHITE)
	if not far: # Mudguards.
		for wheel in 2:
			var from := 0.1 if wheel else -0.5; var to := 1.95 if wheel else 1.2
			for i in 9:
				var p := []
				for q: Vector2 in [Vector2(i, -1), Vector2(i + 1, -1), Vector2(i + 1, 1), Vector2(i, 1)]:
					var an := lerpf(from, to, q.x / 9.0) - (0.25 if wheel else 0.0); var o := Vector3(q.y * 0.026, cos(an) * 0.365, sin(an) * 0.365); p.append(Vector3(0, 0.34, 0.55) + o if wheel else fork.call(Vector3(0, 0.34, -0.15) + o))
				s.quad(p[0], p[1], p[2], p[3], Color.WHITE); s.quad(p[3], p[2], p[1], p[0], Color.WHITE)


func _rest(kind: int) -> void:
	var steer: float = [0.25, -0.12, 0.4][kind]; var fork := func(p: Vector3) -> Vector3: return Vector3(0, 0, -0.4) + p.rotated(Vector3.UP, steer)
	var front: Vector3 = fork.call(Vector3(0, 0.34, -0.15)); var back := Vector3(0, 0.34, 0.55)
	for w in 2:
		var at := back if w else front; var turn := 0.0 if w else steer; _ring(at, 0.325, 0.019, BLACK, turn)
		if far: continue
		_ring(at, 0.3, 0.011, STEEL, turn); s.tube(at - Vector3(0.04, 0, 0), at + Vector3(0.04, 0, 0), 0.022, STEEL, 8)
		for i in 14: var an := TAU * i / 14.0; s.tube(at + Vector3(0.025 if i % 2 else -0.025, 0, 0).rotated(Vector3.UP, turn), at + (Vector3(0, cos(an), sin(an)) * 0.295).rotated(Vector3.UP, turn), 0.0018, STEEL, 3)
	var bar: Array = [[Vector3(-0.3, 1.04, 0.2), Vector3(-0.27, 1.06, 0.04), Vector3(-0.12, 1.05, -0.02), Vector3(0.12, 1.05, -0.02), Vector3(0.27, 1.06, 0.04), Vector3(0.3, 1.04, 0.2)], [Vector3(-0.3, 1.0, 0.02), Vector3(0, 0.99, -0.04), Vector3(0.3, 1.0, 0.02)], [Vector3(-0.32, 1.08, 0.12), Vector3(-0.2, 1.08, -0.01), Vector3(0.2, 1.08, -0.01), Vector3(0.32, 1.08, 0.12)]][kind].map(func(p: Vector3) -> Vector3: return fork.call(p + Vector3(0, 0, 0.12)))
	_line(bar, 0.011, STEEL); s.tube(bar[0], bar[0].lerp(bar[1], 0.6), 0.017, BLACK, 6); s.tube(bar[-1], bar[-1].lerp(bar[-2], 0.6), 0.017, BLACK, 6); _line([fork.call(Vector3(0, 0.88, 0.09)), fork.call(Vector3(0, 1.05, 0.1))], 0.013, STEEL)
	# Saddle, a hull that is wide at the back and thin at the front.
	var low := []; var high := []
	for p: Vector2 in [Vector2(0, -0.15), Vector2(-0.03, -0.1), Vector2(-0.05, 0.02), Vector2(-0.1, 0.1), Vector2(-0.07, 0.15), Vector2(0.07, 0.15), Vector2(0.1, 0.1), Vector2(0.05, 0.02), Vector2(0.03, -0.1)]: low.append(Vector3(p.x, 0.92, 0.29 + p.y)); high.append(Vector3(p.x * 0.85, 0.965 + maxf(p.y, 0.0) * 0.15, 0.29 + p.y * 0.95))
	s.hull(low, high, Color(0.16, 0.1, 0.07) if kind == 0 else BLACK, true, not far); s.tube(Vector3(0, 0.85, 0.268), Vector3(0, 0.93, 0.285), 0.013, STEEL, 6)
	# Luggage rack, chain case, crank and pedals.
	for x: float in [-0.055, 0.0, 0.055]: s.tube(Vector3(x, 0.725, 0.3), Vector3(x, 0.725, 0.82), 0.006, BLACK, 4)
	for x: float in [-0.07, 0.07]: s.tube(Vector3(x, 0.725, 0.76), back + Vector3(x * 0.8, 0, 0.02), 0.006, BLACK, 4)
	s.box(Vector3(0.05, 0.315, 0.33), Vector3(0.022, 0.1, 0.62), BLACK if kind != 1 else STEEL, 0.8); s.tube(Vector3(0.062, 0.29, 0.1), Vector3(0.068, 0.29, 0.1), 0.085, BLACK if kind != 1 else STEEL, 16)
	s.tube(Vector3(0.09, 0.29, 0.1), Vector3(0.1, 0.14, 0.18), 0.009, STEEL, 5); s.tube(Vector3(-0.09, 0.29, 0.1), Vector3(-0.1, 0.44, 0.02), 0.009, STEEL, 5); s.box(Vector3(0.15, 0.13, 0.185), Vector3(0.09, 0.022, 0.08), BLACK); s.box(Vector3(-0.15, 0.45, 0.015), Vector3(0.09, 0.022, 0.08), BLACK)
	s.box(Vector3(0, 0.7, 0.86), Vector3(0.07, 0.045, 0.03), Color(0.6, 0.03, 0.02)); s.tube(fork.call(Vector3(0, 0.79, -0.02)), fork.call(Vector3(0, 0.79, -0.09)), 0.028, STEEL, 10, 0.034); s.tube(Vector3(0.05, 0.34, 0.56), Vector3(0.14, 0.03, 0.62), 0.008, STEEL, 4)
	if far: if kind == 2: s.box(fork.call(Vector3(0, 0.99, -0.13)), Vector3(0.4, 0.24, 0.3), Color(0.12, 0.13, 0.14)); return
	else: if kind == 1: return
	_ring(Vector3(0.0, 0.42, 0.5), 0.09, 0.011, [Color(0.35, 0.33, 0.12), BLACK, Color(0.12, 0.2, 0.4)][kind], 1.35) # The chain lock.
	if kind == 0: # Two bags on the rack.
		for x: float in [-0.13, 0.13]: s.box(Vector3(x, 0.55, 0.6), Vector3(0.1, 0.3, 0.34), Color(0.17, 0.2, 0.17), 1.03); s.box(Vector3(x * 1.02, 0.67, 0.6), Vector3(0.11, 0.09, 0.35), Color(0.12, 0.14, 0.12))
		s.box(Vector3(0, 0.735, 0.6), Vector3(0.24, 0.015, 0.33), Color(0.12, 0.14, 0.12)); return
	# An open crate in front, and a child seat behind.
	var crate := Color(0.13, 0.14, 0.16); var c := func(p: Vector3) -> Vector3: return fork.call(p + Vector3(0, 0.87, -0.13))
	var start := s.base; s.base = Transform3D(Basis(Vector3.UP, steer), c.call(Vector3.ZERO))
	s.box(Vector3(0, 0.0, 0), Vector3(0.4, 0.015, 0.3), crate)
	for y in 4:
		for side: float in [-1.0, 1.0]: s.box(Vector3(0, 0.035 + y * 0.062, side * 0.15), Vector3(0.41, 0.036 if y < 3 else 0.045, 0.012), crate); s.box(Vector3(side * 0.2, 0.035 + y * 0.062, 0), Vector3(0.012, 0.036 if y < 3 else 0.045, 0.3), crate)
	for x in [-1, -0.33, 0.33, 1]: for z in [-1, 1]: s.box(Vector3(x * 0.195, 0.11, z * 0.147), Vector3(0.022, 0.24, 0.018), crate)
	s.base = start; s.box(Vector3(0, 0.78, 0.62), Vector3(0.28, 0.09, 0.26), Color(0.2, 0.22, 0.25), 0.9); s.box(Vector3(0, 1.0, 0.76), Vector3(0.3, 0.44, 0.05), Color(0.2, 0.22, 0.25), 0.8)
	for x: float in [-0.14, 0.14]: s.box(Vector3(x, 0.58, 0.55), Vector3(0.03, 0.36, 0.12), Color(0.2, 0.22, 0.25))
