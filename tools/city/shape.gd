extends RefCounted
## Collects simple coloured blocks into one mesh.
var st := SurfaceTool.new()
var base := Transform3D.IDENTITY
var smooth := false # True while drawing something round.
func _init() -> void: st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
func tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	st.set_smooth_group(0 if smooth else -1)
	for q: Vector3 in [a, b, c]: st.set_color(col); st.set_uv(Vector2(q.x + q.z, -q.y) / 4.0); st.add_vertex(base * q)
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void: tri(a, b, c, col); tri(a, c, d, col)
func hull(low: Array, high: Array, col: Color, caps := true, is_round := false) -> void:
	## Joins two rings of points, given clockwise seen from above.
	var n := low.size()
	smooth = is_round
	for i in n: var j := (i + 1) % n; quad(high[i], high[j], low[j], low[i], col)
	smooth = false
	if caps:
		for i in range(1, n - 1): tri(high[0], high[i + 1], high[i], col); tri(low[0], low[i], low[i + 1], col)
func box(at: Vector3, s: Vector3, col: Color, top := 1.0) -> void:
	var h := s / 2; var l := []; var t := []
	for q in [[-1, -1], [-1, 1], [1, 1], [1, -1]]: l.append(at + Vector3(q[0] * h.x, -h.y, q[1] * h.z)); t.append(at + Vector3(q[0] * h.x * top, h.y, q[1] * h.z * top))
	hull(l, t, col)
func tube(a: Vector3, b: Vector3, r: float, col: Color, sides := 4, r2 := -1.0) -> void:
	var y := (b - a).normalized(); var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.UP).normalized(); var z := x.cross(y); var l := []; var t := []
	for i in sides: var an := -TAU * i / sides; var d := x * cos(an) + z * sin(an); l.append(a + d * r); t.append(b + d * (r2 if r2 >= 0.0 else r))
	hull(l, t, col, sides > 3, sides > 5)
func wheel(at: Vector3, r: float, thick: float, col: Color, sides := 10) -> void:
	for i in sides:
		var p := at + Vector3(0, cos(TAU * i / sides), sin(TAU * i / sides)) * r; var q := at + Vector3(0, cos(TAU * (i + 1) / sides), sin(TAU * (i + 1) / sides)) * r
		tube(p, q, thick, col, 3)
func done() -> ArrayMesh: st.generate_normals(); return st.commit()
