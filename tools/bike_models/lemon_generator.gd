extends SceneTree
# Generator for the Lemon rental bike. Everything is described in root space (metres), then baked into each node's local space.

const OUT := "res://lemon.tscn"
const WHEEL_R := 0.335
const RHUB := Vector3(0, 0.335, 0.565)
const FHUB := Vector3(0, 0.335, -0.565)
const BB := Vector3(0, 0.285, 0.115)
const CRANK_L := 0.165
const HEAD_ANGLE := 71.5
const FORK_OFFSET := 0.03

var mats := {}
var root_node: Node3D
var steer_xf: Transform3D
var tris := 0

# ---------- mesh buffer ----------
class Buf:
	var surf := {}   # material name -> [verts, normals, indices]
	func s(mt: String) -> Array:
		if not surf.has(mt): surf[mt] = [PackedVector3Array(), PackedVector3Array(), PackedInt32Array()]
		return surf[mt]
	func tri(mt: String, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
		var q := s(mt); var i: int = q[0].size()
		if (c - a).cross(b - a).dot(n) < 0.0:
			var t := b; b = c; c = t
		for v in [a, b, c]: q[0].append(v); q[1].append(n)
		for k in 3: q[2].append(i + k)
	func quad(mt: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
		var q := s(mt); var i: int = q[0].size()
		for v in [a, b, c, d]: q[0].append(v); q[1].append(n)
		var fl := (c - a).cross(b - a).dot(n) + (d - a).cross(c - a).dot(n) < 0.0
		for k in ([0, 2, 1, 0, 3, 2] if fl else [0, 1, 2, 0, 2, 3]): q[2].append(i + k)
	# rings: Array of PackedVector3Array with equal size. Normals point away from the ring centroids (or towards them if inward).
	func loft(mt: String, rings: Array, closed_ring := true, closed_path := false, inward := false, cap0 := false, cap1 := false) -> void:
		var nr := rings.size(); var np: int = rings[0].size()
		var nrm := []; var cen := []
		for r in nr:
			var z := []; z.resize(np); z.fill(Vector3.ZERO); nrm.append(z)
			var c := Vector3.ZERO
			for p in rings[r]: c += p
			cen.append(c / np)
		var faces := []; var score := 0.0
		for r in (nr if closed_path else nr - 1):
			var r2 := (r + 1) % nr
			for p in (np if closed_ring else np - 1):
				var p2 := (p + 1) % np
				var a: Vector3 = rings[r][p]; var b: Vector3 = rings[r][p2]; var c: Vector3 = rings[r2][p2]; var d: Vector3 = rings[r2][p]
				var n1 := (c - a).cross(b - a); var n2 := (d - a).cross(c - a)
				var mid := (a + b + c + d) * 0.25
				score += (n1 + n2).dot(mid - (cen[r] + cen[r2]) * 0.5)
				nrm[r][p] += n1 + n2; nrm[r][p2] += n1; nrm[r2][p2] += n1 + n2; nrm[r2][p] += n2
				faces.append([r, p, p2, r2, n1.length_squared() > 1e-16, n2.length_squared() > 1e-16])
		var flip := (score < 0.0) != inward
		var q := s(mt); var base: int = q[0].size()
		for r in nr:
			var ext := 0.0
			for p in rings[r]: ext = maxf(ext, p.distance_to(cen[r]))
			var sum := Vector3.ZERO
			for v in nrm[r]: sum += v
			for p in np:
				var n: Vector3 = sum if ext < 1e-6 else nrm[r][p]
				if flip: n = -n
				q[0].append(rings[r][p]); q[1].append(n.normalized() if n.length_squared() > 1e-20 else Vector3.UP)
		for f in faces:
			var a: int = base + f[0] * np + f[1]; var b: int = base + f[0] * np + f[2]
			var c: int = base + f[3] * np + f[2]; var d: int = base + f[3] * np + f[1]
			if f[4]:
				for k in ([a, c, b] if flip else [a, b, c]): q[2].append(k)
			if f[5]:
				for k in ([a, d, c] if flip else [a, c, d]): q[2].append(k)
		if cap0: cap(mt, rings[0], cen[0] - cen[1])
		if cap1: cap(mt, rings[nr - 1], cen[nr - 1] - cen[nr - 2])
	func cap(mt: String, ring: PackedVector3Array, hint: Vector3) -> void:
		var c := Vector3.ZERO
		for p in ring: c += p
		c /= ring.size()
		var n := Vector3.ZERO
		for i in ring.size(): n += (ring[i] - c).cross(ring[(i + 1) % ring.size()] - c)
		n = n.normalized()
		if n.dot(hint) < 0.0: n = -n
		var q := s(mt); var b: int = q[0].size(); var m := ring.size()
		q[0].append(c); q[1].append(n)
		for p in ring: q[0].append(p); q[1].append(n)
		var fl := (ring[1] - c).cross(ring[0] - c).dot(n) < 0.0
		for i in m:
			var j := (i + 1) % m
			if (ring[i] - c).cross(ring[j] - c).length_squared() < 1e-18: continue
			fl = (ring[j] - c).cross(ring[i] - c).dot(n) < 0.0
			for k in ([0, j + 1, i + 1] if fl else [0, i + 1, j + 1]): q[2].append(b + k)

# ---------- helpers ----------
static func cr(a: float, b: float, c: float, d: float, t: float) -> float:
	return 0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t)
# interpolate rows of numbers, u in 0..rows-1
static func row(tab: Array, u: float) -> Array:
	var n := tab.size(); u = clampf(u, 0.0, n - 1.0)
	var i := mini(int(u), n - 2); var t := u - i; var o := []
	for k in tab[0].size():
		o.append(cr(tab[maxi(i - 1, 0)][k], tab[i][k], tab[i + 1][k], tab[mini(i + 2, n - 1)][k], t))
	return o
static func spw(v: float, e: float) -> float:
	return signf(v) * pow(absf(v), e)
# superellipse ring in the plane (ax, ay)
static func sring(c: Vector3, ax: Vector3, ay: Vector3, n: float, seg: int) -> PackedVector3Array:
	var o := PackedVector3Array()
	for i in seg:
		var f := TAU * (i + 0.5) / seg
		o.append(c + ax * spw(cos(f), 2.0 / n) + ay * spw(sin(f), 2.0 / n))
	return o
static func smooth_path(pts: Array, sub: int) -> Array:
	var tab := []
	for p in pts: tab.append([p.x, p.y, p.z])
	var o := []
	for i in (pts.size() - 1) * sub + 1:
		var r := row(tab, float(i) / sub); o.append(Vector3(r[0], r[1], r[2]))
	return o
# round/oval tube through pts. rad: Array of Vector2 (along side, along up) per control point, or one Vector2
func tube(b: Buf, mt: String, pts: Array, rad: Variant, seg := 8, sub := 4, up := Vector3.UP, n := 2.0, caps := true) -> void:
	var path := smooth_path(pts, sub) if sub > 1 else pts
	var rt := []
	if rad is Array:
		for r in rad: rt.append([r.x, r.y])
	var rings := []
	for i in path.size():
		var t: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var side := t.cross(up).normalized(); var u2 := side.cross(t).normalized()
		var r: Vector2
		if rad is Array:
			var q := row(rt, float(i) / (sub if sub > 1 else 1)); r = Vector2(q[0], q[1])
		else: r = rad
		rings.append(sring(path[i], side * r.x, u2 * r.y, n, seg))
	b.loft(mt, rings, true, false, false, caps, caps)
# surface of revolution. prof: Array of Vector2(offset along axis, radius); duplicate a point for a hard edge
func lathe(b: Buf, mt: String, c: Vector3, axis: Vector3, prof: Array, seg := 24, inward := false) -> void:
	axis = axis.normalized()
	var s := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized(); var u := s.cross(axis)
	var rings := []
	for p in prof:
		var g := PackedVector3Array()
		for i in seg:
			var f := TAU * i / seg; g.append(c + axis * p.x + (s * cos(f) + u * sin(f)) * p.y)
		rings.append(g)
	b.loft(mt, rings, true, false, inward)
func cyl(b: Buf, mt: String, a: Vector3, e: Vector3, r: float, seg := 12, bev := 0.0015) -> void:
	var l := a.distance_to(e)
	if r < 0.0125: # small bolts and rods: no bevel
		lathe(b, mt, a, e - a, [Vector2(0, 0), Vector2(0, r), Vector2(0, r), Vector2(l, r), Vector2(l, r), Vector2(l, 0)], seg)
		return
	bev = minf(bev, minf(r, l) * 0.4)
	lathe(b, mt, a, e - a, [Vector2(0, 0), Vector2(0, r - bev), Vector2(0, r - bev), Vector2(bev, r), Vector2(bev, r), Vector2(l - bev, r), Vector2(l - bev, r), Vector2(l, r - bev), Vector2(l, r - bev), Vector2(l, 0)], seg)
# box with rounded edges; xf places it, size = full size
func rbox(b: Buf, mt: String, xf: Transform3D, size: Vector3, n := 8.0, bev := 0.004, seg := 12) -> void:
	var h := size * 0.5; var rings := []
	for q in [[-h.z, bev], [-h.z + bev, 0.0], [-h.z + bev, 0.0], [h.z - bev, 0.0], [h.z - bev, 0.0], [h.z, bev]]:
		rings.append(sring(xf * Vector3(0, 0, q[0]), xf.basis.x * (h.x - q[1]), xf.basis.y * (h.y - q[1]), n, seg))
	b.loft(mt, rings, true, false, false, true, true)
# flat shape in the (z, y) plane, extruded along x
func extrude(b: Buf, mt: String, poly: PackedVector2Array, x0: float, x1: float) -> void:
	var ix := Geometry2D.triangulate_polygon(poly)
	for i in range(0, ix.size(), 3):
		for x in [x0, x1]:
			var n := Vector3(signf(x - (x0 + x1) * 0.5), 0, 0)
			b.tri(mt, Vector3(x, poly[ix[i]].y, poly[ix[i]].x), Vector3(x, poly[ix[i + 1]].y, poly[ix[i + 1]].x), Vector3(x, poly[ix[i + 2]].y, poly[ix[i + 2]].x), n)
	for i in poly.size():
		var p := poly[i]; var q := poly[(i + 1) % poly.size()]; var d := (q - p).normalized()
		var n := Vector3(0, d.x, -d.y)
		if Geometry2D.is_point_in_polygon((p + q) * 0.5 + Vector2(n.z, n.y) * 0.0005, poly): n = -n
		b.quad(mt, Vector3(x0, p.y, p.x), Vector3(x1, p.y, p.x), Vector3(x1, q.y, q.x), Vector3(x0, q.y, q.x), n)

func mat(nm: String, col: Color, rough: float, metal := 0.0, emit := 0.0, coat := 0.0) -> void:
	var m := StandardMaterial3D.new(); m.resource_name = nm
	m.albedo_color = col; m.roughness = rough; m.metallic = metal
	if emit > 0.0: m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = emit
	if coat > 0.0: m.clearcoat_enabled = true; m.clearcoat = coat; m.clearcoat_roughness = 0.12
	mats[nm] = m
func node(nm: String, parent: Node, xf := Transform3D(), marker := false) -> Node3D:
	var n: Node3D = Marker3D.new() if marker else Node3D.new()
	n.name = nm; parent.add_child(n); n.owner = root_node; n.transform = xf
	return n
# world = root-space transform of the parent node (the vertices are baked into its space)
func put(b: Buf, nm: String, parent: Node, world := Transform3D()) -> MeshInstance3D:
	var am := ArrayMesh.new(); var inv := world.affine_inverse()
	for k in b.surf:
		var q: Array = b.surf[k]
		if q[2].is_empty(): continue
		var v := PackedVector3Array(); var n := PackedVector3Array()
		for i in q[0].size(): v.append(inv * q[0][i]); n.append((inv.basis * q[1][i]).normalized())
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_INDEX] = q[2]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(am.get_surface_count() - 1, mats[k]); am.surface_set_name(am.get_surface_count() - 1, k)
		tris += q[2].size() / 3
	am.resource_name = nm
	var mi := MeshInstance3D.new(); mi.name = nm; mi.mesh = am
	parent.add_child(mi); mi.owner = root_node
	return mi

# ---------- lettering ("lemon", drawn with a thick pen; x-height = 1) ----------
const PEN := 0.27
const TEXT_W := 5.51
func arc(c: Vector2, r: float, a0: float, a1: float, steps: int) -> Array:
	var o := []
	for i in steps + 1:
		var a := deg_to_rad(lerpf(a0, a1, float(i) / steps)); o.append(c + Vector2(cos(a), sin(a)) * r)
	return o
func lemon_strokes(k := 1.0) -> Array:
	var h := PEN * 0.5; var o := []; var x := 0.0
	o.append([Vector2(x + h, 1.45), Vector2(x + h, 1.32), Vector2(x + h, 1.15), Vector2(x + h, 0.9), Vector2(x + h, 0.65)] + arc(Vector2(x + h + 0.3, h + 0.3), 0.3, 180, 270, int(6 * k)) + [Vector2(x + 0.6, h)])
	x += 0.73
	o.append([Vector2(x + h, 0.5), Vector2(x + 0.5, 0.5), Vector2(x + 0.985, 0.5)]); o.append(arc(Vector2(x + 0.5, 0.5), 0.5 - h, 0, 318, int(20 * k)))
	x += 1.17
	o.append([Vector2(x + h, 0), Vector2(x + h, 0.5), Vector2(x + h, 1.0)])
	o.append(arc(Vector2(x + h + 0.28, 1.0 - h - 0.28), 0.28, 180, 0, int(11 * k)) + [Vector2(x + h + 0.56, 0.3), Vector2(x + h + 0.56, 0)])
	o.append(arc(Vector2(x + h + 0.84, 1.0 - h - 0.28), 0.28, 180, 0, int(11 * k)) + [Vector2(x + h + 1.12, 0.3), Vector2(x + h + 1.12, 0)])
	x += 1.54
	o.append(arc(Vector2(x + 0.5, 0.5), 0.5 - h, 0, 360, int(22 * k)))
	x += 1.16
	o.append([Vector2(x + h, 0), Vector2(x + h, 0.5), Vector2(x + h, 1.0)])
	o.append(arc(Vector2(x + h + 0.32, 1.0 - h - 0.32), 0.32, 180, 0, int(12 * k)) + [Vector2(x + h + 0.64, 0.3), Vector2(x + h + 0.64, 0)])
	return o
# place: Callable(Vector2 text position) -> Vector3 ; nrm: outward direction
func text(b: Buf, mt: String, place: Callable, nrm: Vector3, small := false) -> void:
	for st in lemon_strokes(0.7 if small else 1.0):
		var l := []; var c := []; var r := []; var ring: bool = st[0].distance_to(st[-1]) < 0.001
		for i in st.size():
			var d: Vector2 = (st[mini(i + 1, st.size() - 1)] - st[maxi(i - 1, 0)]).normalized()
			if ring and (i == 0 or i == st.size() - 1): d = (st[1] - st[-2]).normalized()
			var p := Vector2(-d.y, d.x) * PEN * 0.5
			l.append(place.call(st[i] + p)); c.append(place.call(st[i])); r.append(place.call(st[i] - p))
		for i in st.size() - 1:
			if small: b.quad(mt, l[i], r[i], r[i + 1], l[i + 1], nrm); continue
			b.quad(mt, l[i], c[i], c[i + 1], l[i + 1], nrm); b.quad(mt, c[i], r[i], r[i + 1], c[i + 1], nrm)
# citrus slice, radius 1. place: Callable(Vector2) -> Vector3
func slice(b: Buf, mt: String, place: Callable, nrm: Vector3) -> void:
	var pt := func(r: float, a: float) -> Vector3: return place.call(Vector2(cos(a), sin(a)) * r)
	for i in 28:
		var a0 := TAU * i / 28.0; var a1 := TAU * (i + 1) / 28.0
		b.quad(mt, pt.call(0.88, a0), pt.call(1.0, a0), pt.call(1.0, a1), pt.call(0.88, a1), nrm)
	var ed := [[0.18, 0.0], [0.45, -0.25], [0.70, -0.30], [0.77, -0.24], [0.79, -0.12], [0.79, 0.12], [0.77, 0.24], [0.70, 0.30], [0.45, 0.25]]
	for k in 8:
		var am := TAU * (k + 0.5) / 8.0
		for i in ed.size():
			var q: Array = ed[i]; var w: Array = ed[(i + 1) % ed.size()]
			b.tri(mt, pt.call(0.52, am), pt.call(q[0], am + q[1]), pt.call(w[0], am + w[1]), nrm)

# ---------- frame body ----------
# z, y, half width, half depth, tilt of the section (deg), squareness
const BODY := [
	[-0.338, 0.768, 0.036, 0.098, 18.5, 4.5],
	[-0.298, 0.732, 0.041, 0.088, 30.0, 4.2],
	[-0.210, 0.659, 0.047, 0.077, 42.0, 4.0],
	[-0.120, 0.572, 0.048, 0.074, 45.0, 4.0],
	[-0.040, 0.490, 0.049, 0.074, 45.0, 4.0],
	[0.025, 0.429, 0.053, 0.066, 37.0, 4.0],
	[0.075, 0.395, 0.059, 0.049, 19.0, 4.0],
	[0.130, 0.379, 0.063, 0.034, 4.0, 4.5],
	[0.195, 0.376, 0.064, 0.029, 0.0, 5.0]]
var body_len := PackedFloat32Array() # arc length from station 1, every 0.02 u
func body_at(u: float) -> Dictionary:
	var r := row(BODY, u); var a := deg_to_rad(r[4])
	return {c = Vector3(0, r[1], r[0]), up = Vector3(0, cos(a), sin(a)), hw = r[2], hd = r[3], n = r[5]}
func body_u_at_len(s: float) -> float:
	if body_len.is_empty():
		var p: Vector3 = body_at(1.0).c; var acc := 0.0
		for i in 301:
			var q: Vector3 = body_at(1.0 + i * 0.02).c; acc += p.distance_to(q); p = q; body_len.append(acc)
	var k := clampi(body_len.bsearch(s), 1, 300)
	return 1.0 + 0.02 * (k - 1 + inverse_lerp(body_len[k - 1], body_len[k], s))

# rear cover: bottom z,y / top z,y / half width bottom, top / squareness
const COVER := [
	[0.835, 0.486, 0.838, 0.500, 0.040, 0.034, 2.6],
	[0.814, 0.474, 0.818, 0.530, 0.056, 0.046, 2.7],
	[0.768, 0.446, 0.775, 0.580, 0.072, 0.056, 2.8],
	[0.715, 0.414, 0.720, 0.632, 0.081, 0.060, 3.0],
	[0.668, 0.396, 0.668, 0.672, 0.085, 0.061, 3.2],
	[0.600, 0.396, 0.600, 0.692, 0.086, 0.061, 3.5],
	[0.500, 0.398, 0.500, 0.696, 0.086, 0.061, 3.5],
	[0.405, 0.398, 0.409, 0.694, 0.084, 0.060, 3.5],
	[0.340, 0.398, 0.350, 0.668, 0.080, 0.057, 3.3],
	[0.285, 0.398, 0.302, 0.624, 0.076, 0.053, 3.3],
	[0.240, 0.398, 0.262, 0.594, 0.072, 0.050, 3.4],
	[0.195, 0.398, 0.226, 0.582, 0.069, 0.049, 3.8],
	[0.150, 0.398, 0.190, 0.578, 0.066, 0.047, 4.0]]
func cover_ring(u: float, seg: int, off := 0.0) -> PackedVector3Array:
	var r := row(COVER, u); var o := PackedVector3Array()
	for i in seg + 1:
		var f := PI * i / seg
		var h := absf(spw(sin(f), 2.0 / r[6])); var x := spw(cos(f), 2.0 / r[6]) * (lerpf(r[4], r[5], h * h) + off)
		o.append(Vector3(x, lerpf(r[1], r[3] + off, h), lerpf(r[0], r[2], h)))
	return o
func cover_x(z: float, y: float) -> float:
	var lo := 0.0; var hi := COVER.size() - 1.0; var h := 0.0; var r := []
	for k in 24:
		var u := (lo + hi) * 0.5; r = row(COVER, u); h = clampf((y - r[1]) / (r[3] - r[1]), 0, 1)
		if lerpf(r[0], r[2], h) > z: lo = u
		else: hi = u
	return pow(1.0 - pow(h, r[6]), 1.0 / r[6]) * lerpf(r[4], r[5], h * h)

# basket: t 0 = floor, 1 = rim. outline point (x -1..1, q 0 back .. 1 front)
const BN := 2.5
func bz(t: float) -> Array: # back z, front z, half width, back y, front y
	return [lerpf(-0.440, -0.336, t), lerpf(-0.695, -0.758, t), lerpf(0.128, 0.172, t), lerpf(0.800, 1.060, t), lerpf(0.782, 0.968, t)]
func basket_pt(t: float, x: float, q: float, off := 0.0) -> Vector3:
	var b := bz(t); return Vector3(x * (b[2] + off), lerpf(b[3], b[4], q), lerpf(b[0] + off, b[1] - off, q))
func basket_outline() -> Array:
	var half := [Vector2(0.45, 0), Vector2(0.80, 0), Vector2(0.90, 0.010), Vector2(0.945, 0.036), Vector2(0.957, 0.085), Vector2(0.98, 0.2), Vector2(0.996, 0.33)]
	for i in 10:
		var f := PI * 0.5 * i / 10.0
		half.append(Vector2(pow(cos(f), 2.0 / BN), 0.45 + 0.55 * pow(sin(f), 2.0 / BN)))
	var o := [Vector2(0, 0)] + half + [Vector2(0, 1)]
	half.reverse()
	for p in half: o.append(Vector2(-p.x, p.y))
	return o
func basket_front(x: float, t: float, off: float) -> Vector3: # point on the front face, x in metres
	var xr: float = x / bz(t)[2]
	return basket_pt(t, xr, 0.45 + 0.55 * pow(1.0 - pow(absf(xr), BN), 1.0 / BN)) + Vector3(0, 0, -off)
func basket_side(s: float, q: float, t: float, off: float) -> Vector3: # point on a side face
	var x := 1.0
	if q > 0.45: x = pow(1.0 - pow((q - 0.45) / 0.55, BN), 1.0 / BN)
	else: x = lerpf(0.957, 0.98, (q - 0.085) / 0.115) if q < 0.2 else (lerpf(0.98, 0.996, (q - 0.2) / 0.13) if q < 0.33 else lerpf(0.996, 1.0, (q - 0.33) / 0.12))
	return basket_pt(t, s * x, q) + Vector3(s * off, 0, 0)

# ---------- build ----------
func _initialize() -> void:
	mat("Green", Color(0.43, 0.79, 0.10), 0.32, 0.0, 0.0, 0.5)
	mat("White", Color(0.90, 0.90, 0.89), 0.32, 0.0, 0.0, 0.4)
	mat("Black", Color(0.10, 0.10, 0.105), 0.5)
	mat("CoverBlack", Color(0.088, 0.088, 0.093), 0.46)
	mat("Rubber", Color(0.12, 0.12, 0.125), 0.88)
	mat("Tread", Color(0.20, 0.20, 0.205), 0.95)
	mat("Grip", Color(0.36, 0.36, 0.37), 0.85)
	mat("Silver", Color(0.80, 0.81, 0.82), 0.34, 0.55)
	mat("LightGrey", Color(0.78, 0.79, 0.80), 0.42, 0.1)
	mat("ReflectLine", Color(0.80, 0.82, 0.84), 0.35, 0.0, 0.12)
	mat("LogoGreen", Color(0.34, 0.68, 0.07), 0.42)
	mat("LogoWhite", Color(0.93, 0.93, 0.93), 0.5)
	mat("Lens", Color(0.92, 0.95, 1.0), 0.12, 0.0, 0.6)
	mat("Orange", Color(1.0, 0.45, 0.04), 0.3, 0.0, 0.15)
	mat("Red", Color(0.75, 0.03, 0.03), 0.25, 0.0, 0.25)

	root_node = Node3D.new(); root_node.name = "Lemon"
	var sb := Basis(Vector3.RIGHT, deg_to_rad(90.0 - HEAD_ANGLE))
	# steering axis passes FORK_OFFSET behind the front hub; origin where it reaches y = 0.80
	var p0 := FHUB + sb.z * FORK_OFFSET
	steer_xf = Transform3D(sb, p0 + sb.y * ((0.80 - p0.y) / sb.y.y))

	build_frame(); build_cover(); build_saddle(); build_drive()
	var rw := node("RearWheel", root_node, Transform3D(Basis(), RHUB)); build_wheel(rw, RHUB, false)
	build_steering()
	build_crank()
	var ps := PackedScene.new(); var e := ps.pack(root_node)
	var e2 := ResourceSaver.save(ps, OUT)
	print("pack ", e, " save ", e2, " tris ", tris, " bytes ", FileAccess.open(OUT, FileAccess.READ).get_length())
	root_node.free()
	quit()

func build_frame() -> void:
	var b := Buf.new(); var rings := []
	for i in 29:
		var d := body_at(8.0 * i / 28.0); rings.append(sring(d.c, Vector3(d.hw, 0, 0), d.up * d.hd, d.n, 22))
	b.loft("White", rings, true, false, false, true, true)
	# chainstay beams + dropouts
	for s in [-1.0, 1.0]:
		var st := [[0.150, 0.048, 0.379, 0.014, 0.031], [0.200, 0.054, 0.376, 0.014, 0.029], [0.250, 0.0605, 0.375, 0.0135, 0.029], [0.380, 0.0615, 0.375, 0.0135, 0.029], [0.525, 0.0615, 0.375, 0.0135, 0.029]]
		rings = []
		for i in 7:
			var r := row(st, 4.0 * i / 6.0); rings.append(sring(Vector3(s * r[1], r[2], r[0]), Vector3(r[3], 0, 0), Vector3(0, r[4], 0), 6.0, 12))
		b.loft("White", rings, true, false, false, true, true)
		extrude(b, "White", PackedVector2Array([Vector2(0.500, 0.402), Vector2(0.628, 0.402), Vector2(0.640, 0.392), Vector2(0.636, 0.372), Vector2(0.612, 0.345), Vector2(0.606, 0.318), Vector2(0.594, 0.308), Vector2(0.548, 0.308), Vector2(0.536, 0.318), Vector2(0.522, 0.342), Vector2(0.500, 0.348)]), s * 0.049, s * 0.0765)
		cyl(b, "Silver", Vector3(s * 0.074, 0.335, 0.565), Vector3(s * 0.086, 0.335, 0.565), 0.011, 6)
		cyl(b, "Silver", Vector3(s * 0.080, 0.335, 0.565), Vector3(s * 0.093, 0.335, 0.565), 0.006, 8)
	# bottom bracket housing
	cyl(b, "White", Vector3(-0.055, BB.y, BB.z), Vector3(0.046, BB.y, BB.z), 0.036, 20, 0.006)
	tube(b, "White", [Vector3(0, 0.375, 0.095), Vector3(0, 0.330, 0.106), Vector3(0, 0.285, 0.115)], [Vector2(0.046, 0.05), Vector2(0.044, 0.04), Vector2(0.042, 0.033)], 16, 3, Vector3.FORWARD, 3.5)
	# seat tube with the small white bracket behind it
	var dir := Vector3(0, sin(deg_to_rad(73)), cos(deg_to_rad(73)))
	var sp := func(y: float) -> Vector3: return BB + Vector3(0, 0, 0.025) + dir * ((y - BB.y) / dir.y)
	cyl(b, "White", sp.call(0.36), sp.call(0.655), 0.0215, 18)
	tube(b, "White", [sp.call(0.592) + Vector3(0, 0, 0.012), sp.call(0.600) + Vector3(0, 0, 0.045), sp.call(0.602) + Vector3(0, 0, 0.075)], Vector2(0.013, 0.016), 10, 2, Vector3.UP, 4.0)
	put(b, "Frame", root_node)
	b = Buf.new()
	cyl(b, "Silver", sp.call(0.640), sp.call(0.672), 0.0255, 18, 0.003)
	cyl(b, "Silver", sp.call(0.656) + Vector3(-0.022, 0, -0.030), sp.call(0.656) + Vector3(0.024, 0, -0.030), 0.006, 8)
	tube(b, "Silver", [sp.call(0.656) + Vector3(0.026, 0, -0.030), sp.call(0.655) + Vector3(0.034, 0.0, 0.0), sp.call(0.638) + Vector3(0.033, 0, 0.035)], Vector2(0.004, 0.008), 8, 3)
	cyl(b, "Silver", sp.call(0.60), sp.call(0.872), 0.0155, 16)
	for i in 5: # height marks on the post
		var c: Vector3 = sp.call(0.70 + 0.028 * i) + Vector3(0.0157, 0, 0); var u := dir * 0.0022; var w := Vector3(0, 0, 0.0045)
		b.quad("Black", c - u - w, c + u - w, c + u + w, c - u + w, Vector3.RIGHT)
	put(b, "SeatPost", root_node)
	# black head cover strip between the white frame and the green column
	b = Buf.new()
	rbox(b, "Black", steer_xf * Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3(0, -0.018, 0.037)), Vector3(0.082, 0.032, 0.200), 6.0, 0.004, 20)
	for s in [-1.0, 1.0]:
		for v in [-0.09, 0.055]: cyl(b, "Grip", steer_xf * Vector3(s * 0.039, v, 0.037), steer_xf * Vector3(s * 0.0425, v, 0.037), 0.0045, 8)
	put(b, "HeadCover", root_node)
	# battery on the upper face of the down tube
	b = Buf.new(); rings = []
	var bt := [[1.55, 0.6, 0.004], [1.58, 0.9, 0.018], [1.75, 1.0, 0.026], [2.4, 1.0, 0.030], [3.2, 1.0, 0.030], [3.95, 1.0, 0.028], [4.35, 0.95, 0.022], [4.52, 0.8, 0.004]]
	for i in 15:
		var r := row(bt, 7.0 * i / 14.0); var d := body_at(r[0])
		rings.append(sring(d.c + d.up * (d.hd - 0.012 + r[2] * 0.5), Vector3(0.035 * r[1], 0, 0), d.up * (0.012 + r[2] * 0.5), 4.5, 14))
	b.loft("LightGrey", rings, true, false, false, true, true)
	rings = []
	for i in 7:
		var d := body_at(lerpf(1.85, 4.05, i / 6.0)); var w := 0.024
		rings.append(sring(d.c + d.up * (d.hd + 0.0295), Vector3(w, 0, 0), d.up * 0.004, 5.0, 10))
	b.loft("Black", rings, true, false, false, true, true)
	var d0 := body_at(1.72) # silver pull handle at the top end
	tube(b, "Silver", [d0.c + d0.up * (d0.hd + 0.010) + Vector3(-0.030, 0, 0), d0.c + d0.up * (d0.hd + 0.034) + Vector3(-0.024, 0, 0), d0.c + d0.up * (d0.hd + 0.034) + Vector3(0.024, 0, 0), d0.c + d0.up * (d0.hd + 0.010) + Vector3(0.030, 0, 0)], Vector2(0.005, 0.005), 8, 3, Vector3.FORWARD)
	put(b, "Battery", root_node)
	# big green lettering on both sides of the down tube
	b = Buf.new(); var xh := 0.0675
	for s in [-1.0, 1.0]:
		var place := func(p: Vector2) -> Vector3:
			var l := p.x * xh
			var d := body_at(body_u_at_len(0.042 + (TEXT_W * xh - l if s > 0 else l))); var v := (p.y - 0.66) * xh
			var x: float = d.hw * pow(maxf(0.0, 1.0 - pow(absf(v / d.hd), d.n)), 1.0 / d.n)
			return d.c + d.up * v + Vector3(s * (x + 0.0012), 0, 0)
		text(b, "LogoGreen", place, Vector3(s, 0, 0))
	put(b, "LogoDownTube", root_node)

func build_cover() -> void:
	var b := Buf.new(); var rings := []; var inner := []
	for i in 27: rings.append(cover_ring(12.0 * i / 26.0, 18))
	b.loft("CoverBlack", rings, false)
	for i in 9: inner.append(cover_ring(12.0 * i / 8.0, 8, -0.005))
	b.loft("Black", inner, false, false, true)
	# rounded front end, then a flat face
	var f := cover_ring(12.0, 18); var g := []
	for k in 4:
		var t := k / 3.0; var o := PackedVector3Array(); var ins := 0.010 * (1.0 - cos(t * PI * 0.5)); var fw := 0.010 * sin(t * PI * 0.5)
		for p in f: o.append(Vector3(p.x * (1.0 - ins / 0.066), p.y - ins * (p.y - 0.398) / 0.18, p.z - fw))
		g.append(o)
	b.loft("CoverBlack", g, false)
	b.cap("CoverBlack", g[3], Vector3.FORWARD)
	b.cap("CoverBlack", rings[0], Vector3.BACK)
	# rack lip with the rear light under it, two ribs on the flat top
	tube(b, "CoverBlack", [Vector3(0, 0.680, 0.610), Vector3(0, 0.6835, 0.655), Vector3(0, 0.6850, 0.705), Vector3(0, 0.682, 0.737)], [Vector2(0.050, 0.010), Vector2(0.053, 0.0125), Vector2(0.053, 0.0125), Vector2(0.050, 0.009)], 16, 2, Vector3.UP, 5.0)
	rbox(b, "Black", Transform3D(Basis(), Vector3(0, 0.660, 0.715)), Vector3(0.080, 0.046, 0.030), 6.0)
	rbox(b, "Red", Transform3D(Basis(), Vector3(0, 0.658, 0.7305)), Vector3(0.062, 0.028, 0.006), 5.0, 0.002)
	for s in [-1.0, 1.0]:
		for q in [Vector2(0.20, 0.425), Vector2(0.64, 0.415)]:
			var x := cover_x(q.x, q.y); cyl(b, "Grip", Vector3(s * (x - 0.002), q.y, q.x), Vector3(s * (x + 0.0015), q.y, q.x), 0.005, 8)
	put(b, "RearCover", root_node)
	b = Buf.new(); var xh := 0.0205
	for s in [-1.0, 1.0]:
		var place := func(p: Vector2) -> Vector3:
			var z: float = 0.714 - s * (p.x - TEXT_W * 0.5) * xh; var y := 0.520 + (p.y - 0.5) * xh
			return Vector3(s * (cover_x(z, y) + 0.0012), y, z)
		text(b, "LogoWhite", place, Vector3(s, 0, 0), true)
	put(b, "LogoRearCover", root_node)

const SADDLE := [[0.176, 0.004, 0.906, 0.010], [0.181, 0.017, 0.917, 0.028], [0.200, 0.025, 0.923, 0.040], [0.240, 0.031, 0.919, 0.046], [0.285, 0.044, 0.914, 0.050], [0.330, 0.068, 0.917, 0.053], [0.380, 0.091, 0.925, 0.056], [0.425, 0.091, 0.928, 0.054], [0.452, 0.066, 0.921, 0.044], [0.463, 0.022, 0.908, 0.018]]
func build_saddle() -> void:
	var b := Buf.new(); var rings := []; var seat_y := 0.0; var best := 9.0
	for i in 19:
		var r := row(SADDLE, 9.0 * i / 18.0); var g := PackedVector3Array()
		for k in 18:
			var f := TAU * k / 18.0; var s := sin(f); var x := spw(cos(f), 2.0 / 2.4)
			var y: float = r[2] - r[3] * 0.62 + (spw(s, 2.0 / 2.4) * r[3] * 0.62 if s > 0 else spw(s, 0.6) * r[3] * 0.38)
			if s > 0: y -= 0.004 * exp(-pow(x * r[1] / 0.012, 2.0)) * smoothstep(0.02, 0.05, r[1]) # shallow centre groove
			g.append(Vector3(x * r[1] * (1.0 if s > -0.1 else 0.93), y, r[0]))
		rings.append(g)
		if absf(r[0] - 0.325) < best: best = absf(r[0] - 0.325); seat_y = r[2]
	b.loft("Black", rings, true, false, false, true, true)
	for s in [-1.0, 1.0]: # rails and the black loop under the rear
		tube(b, "Black", [Vector3(s * 0.012, 0.882, 0.205), Vector3(s * 0.020, 0.866, 0.250), Vector3(s * 0.022, 0.862, 0.310), Vector3(s * 0.030, 0.866, 0.360), Vector3(s * 0.045, 0.880, 0.400)], Vector2(0.004, 0.004), 5, 2)
		tube(b, "Black", [Vector3(s * 0.040, 0.880, 0.420), Vector3(s * 0.034, 0.846, 0.405), Vector3(s * 0.030, 0.840, 0.375), Vector3(s * 0.026, 0.856, 0.330)], Vector2(0.006, 0.007), 6, 3)
	rbox(b, "Black", Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-8)), Vector3(0, 0.866, 0.318)), Vector3(0.056, 0.022, 0.050), 5.0)
	put(b, "Saddle", root_node)
	node("SeatPoint", root_node, Transform3D(Basis(), Vector3(0, seat_y, 0.325)), true)

func build_drive() -> void:
	var b := Buf.new(); var pts := PackedVector2Array()
	for i in 48:
		var a := TAU * i / 48.0; pts.append(Vector2(BB.z, BB.y) + Vector2(cos(a), sin(a)) * 0.0535); pts.append(Vector2(RHUB.z, RHUB.y) + Vector2(cos(a), sin(a)) * 0.030)
	var hull := Geometry2D.convex_hull(pts); var total := 0.0
	if hull[0].distance_to(hull[-1]) > 1e-6: hull.append(hull[0])
	for i in hull.size() - 1: total += hull[i].distance_to(hull[i + 1])
	var n := int(total / 0.0145); n += n % 2; var seg := 0; var acc := 0.0
	for i in n:
		var d := total * (i + 0.5) / n
		while acc + hull[seg].distance_to(hull[seg + 1]) < d: acc += hull[seg].distance_to(hull[seg + 1]); seg += 1
		var t := (hull[seg + 1] - hull[seg]).normalized(); var p := hull[seg] + t * (d - acc)
		var fw := Vector3(0, t.y, t.x) * 0.0088; var up := Vector3(0, t.x, -t.y) * (0.0042 if i % 2 == 0 else 0.0033); var x := Vector3(0.0042 if i % 2 == 0 else 0.0028, 0, 0)
		var c := Vector3(0.057, p.y, p.x)
		for q in [[fw, up, x], [fw, -up, x], [fw, x, up]]:
			b.quad("Silver", c + q[1] - q[0] - q[2], c + q[1] + q[0] - q[2], c + q[1] + q[0] + q[2], c + q[1] - q[0] + q[2], q[1].normalized())
	put(b, "Chain", root_node)
	b = Buf.new() # kickstand, folded back along the left stay
	rbox(b, "Black", Transform3D(Basis(), Vector3(-0.045, 0.300, 0.172)), Vector3(0.050, 0.045, 0.045), 5.0)
	tube(b, "Black", [Vector3(-0.075, 0.296, 0.172), Vector3(-0.088, 0.294, 0.200), Vector3(-0.092, 0.296, 0.330), Vector3(-0.093, 0.300, 0.455)], Vector2(0.0085, 0.0085), 8, 2)
	tube(b, "Rubber", [Vector3(-0.093, 0.299, 0.448), Vector3(-0.094, 0.301, 0.468), Vector3(-0.094, 0.290, 0.482)], [Vector2(0.011, 0.011), Vector2(0.012, 0.012), Vector2(0.014, 0.008)], 10, 2)
	cyl(b, "Black", Vector3(-0.055, 0.296, 0.172), Vector3(-0.086, 0.296, 0.172), 0.014, 12)
	put(b, "Kickstand", root_node)

func build_wheel(parent: Node3D, hub: Vector3, front: bool) -> void:
	var xf := Transform3D(Basis(), hub); var b := Buf.new(); var seg := 48
	var ring := func(prof: Array, mt: String) -> void:
		var rings := []
		for i in seg:
			var f := TAU * i / seg; var g := PackedVector3Array(); var rd := Vector3(0, cos(f), sin(f))
			for p in prof: g.append(hub + rd * p.y + Vector3(p.x, 0, 0))
			rings.append(g)
		b.loft(mt, rings, true, true)
	var tp := []
	for i in 12:
		var f := TAU * i / 12.0; tp.append(Vector2(0.025 * sin(f), WHEEL_R - 0.025 + 0.025 * cos(f)))
	ring.call(tp, "Rubber")
	ring.call([Vector2(-0.0165, 0.291), Vector2(-0.0185, 0.284), Vector2(-0.015, 0.276), Vector2(0.0, 0.271), Vector2(0.015, 0.276), Vector2(0.0185, 0.284), Vector2(0.0165, 0.291)], "Black")
	for s in [-1.0, 1.0]: # reflective sidewall line
		for i in 48:
			var f0 := TAU * i / 48.0; var f1 := TAU * (i + 1) / 48.0; var q := []
			for w in [[f0, 0.2985], [f0, 0.3035], [f1, 0.3035], [f1, 0.2985]]:
				var x := sqrt(0.025 * 0.025 - pow(w[1] - 0.310, 2.0)) + 0.0010
				q.append(hub + Vector3(s * x, w[1] * cos(w[0]), w[1] * sin(w[0])))
			b.quad("ReflectLine", q[0], q[1], q[2], q[3], Vector3(s, 0, 0))
		for i in 48: # tread blocks
			var f := TAU * (i + (0.25 if s > 0 else -0.25)) / 48.0; var q := []
			for w in [[0.10, 0.0], [0.62, 0.55], [0.62, 0.95], [0.10, 0.42]]:
				var fa: float = f + w[1] * TAU / 48.0; var r: float = WHEEL_R - 0.025 + 0.0254 * cos(w[0])
				q.append(hub + Vector3(s * 0.0254 * sin(w[0]), r * cos(fa), r * sin(fa)))
			b.quad("Tread", q[0], q[1], q[2], q[3], Vector3(0, cos(f), sin(f)))
	put(b, "Tyre", parent, xf)
	b = Buf.new() # hub, axle, spokes
	var hr := 0.060 if front else 0.061; var hw := 0.040 if front else 0.036
	lathe(b, "Black", hub, Vector3.RIGHT, [Vector2(-hw, 0.0), Vector2(-hw, hr * 0.45), Vector2(-hw + 0.006, hr * 0.80), Vector2(-hw + 0.012, hr * 0.90), Vector2(-hw + 0.013, hr), Vector2(-hw + 0.013, hr), Vector2(hw - 0.013, hr), Vector2(hw - 0.013, hr), Vector2(hw - 0.012, hr * 0.90), Vector2(hw - 0.006, hr * 0.80), Vector2(hw, hr * 0.45), Vector2(hw, 0.0)], 20)
	cyl(b, "Silver", hub + Vector3(-0.050, 0, 0), hub + Vector3(0.050, 0, 0), 0.008, 10)
	if front: # silver motor side plates
		for s in [-1.0, 1.0]: cyl(b, "Silver", hub + Vector3(s * 0.036, 0, 0), hub + Vector3(s * 0.0435, 0, 0), 0.034, 14, 0.003)
	else: cyl(b, "Silver", hub + Vector3(0.052, 0, 0), hub + Vector3(0.059, 0, 0), 0.030, 18)
	for i in 24:
		var s := 1.0 if i % 2 == 0 else -1.0; var a1 := TAU * i / 24.0; var a0 := a1 + (0.75 if (i / 2) % 2 == 0 else -0.75)
		var p0 := hub + Vector3(s * (hw - 0.015), hr * cos(a0), hr * sin(a0)); var p1 := hub + Vector3(s * 0.003, 0.273 * cos(a1), 0.273 * sin(a1))
		tube(b, "Black", [p0, p1], Vector2(0.0013, 0.0013), 3, 1, Vector3.RIGHT, 2.0, false)
	cyl(b, "Black", hub + Vector3(0, -0.272, 0.0), hub + Vector3(0, -0.238, 0.0), 0.0035, 6) # valve
	var rdir := Vector3(0, cos(deg_to_rad(125.0)), sin(deg_to_rad(125.0))) # white spoke reflector
	rbox(b, "ReflectLine", Transform3D(Basis(Vector3.RIGHT, rdir, Vector3.RIGHT.cross(rdir)), hub + rdir * 0.205), Vector3(0.010, 0.030, 0.075), 3.0, 0.003, 12)
	put(b, "HubAndSpokes", parent, xf)

func build_steering() -> void:
	var st := node("Steering", root_node, steer_xf); var X := steer_xf
	var hub: Vector3 = X.affine_inverse() * FHUB
	var b := Buf.new(); var rings := []
	# column: local v along the axis, half width, half depth, centre w
	var col := [[-0.135, 0.064, 0.028, -0.006], [-0.080, 0.064, 0.030, -0.006], [0.0, 0.059, 0.030, -0.006], [0.10, 0.053, 0.030, -0.005], [0.19, 0.051, 0.028, -0.003], [0.245, 0.053, 0.023, 0.0], [0.268, 0.046, 0.017, 0.002], [0.274, 0.030, 0.008, 0.002]]
	for i in 15:
		var r := row(col, 7.0 * i / 14.0); rings.append(sring(X * Vector3(0, r[0], r[3]), X.basis.x * r[1], X.basis.z * r[2], 5.0, 20))
	b.loft("Green", rings, true, false, false, true, true)
	for s in [-1.0, 1.0]: # blades
		var bl := [[0.050, -0.085, -0.005, 0.0145, 0.030], [0.060, -0.135, -0.006, 0.0135, 0.029], [0.0655, -0.210, -0.008, 0.0120, 0.0265], [0.0665, -0.320, -0.013, 0.0105, 0.0235], [0.0640, -0.420, -0.022, 0.0090, 0.0200], [0.0600, hub.y + 0.022, hub.z + 0.002, 0.0075, 0.0175], [0.0590, hub.y - 0.006, hub.z, 0.0070, 0.0170], [0.0590, hub.y - 0.018, hub.z, 0.0065, 0.0090]]
		rings = []
		for i in 15:
			var r := row(bl, 7.0 * i / 14.0); rings.append(sring(X * Vector3(s * r[0], r[1], r[2]), X.basis.x * r[3], X.basis.z * r[4], 3.4, 12))
		b.loft("Green", rings, true, false, false, true, true)
		cyl(b, "Silver", FHUB + Vector3(s * 0.062, 0, 0), FHUB + Vector3(s * 0.074, 0, 0), 0.010, 6)
		cyl(b, "Silver", FHUB + Vector3(s * 0.070, 0, 0), FHUB + Vector3(s * 0.080, 0, 0), 0.0055, 8)
		cyl(b, "Black", X * Vector3(s * 0.050, 0.075, 0.0), X * Vector3(s * 0.0565, 0.075, 0.0), 0.0075, 10)
	put(b, "Fork", st, X)
	b = Buf.new() # black panel behind the column
	rbox(b, "Black", X * Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3(0, 0.170, 0.028)), Vector3(0.080, 0.018, 0.140), 6.0, 0.003, 16)
	put(b, "ColumnPanel", st, X)

	# handlebar arms, grips, levers. Overall width 0.63 m, overall height 1.12 m
	b = Buf.new(); var g := Buf.new()
	for s in [-1.0, 1.0]:
		var gd := Vector3(0.84, -0.10, 0.53).normalized(); var gm := Vector3(0.2545, 1.084, -0.170)
		var m := func(v: Vector3) -> Vector3: return Vector3(v.x * s, v.y, v.z)
		var path := []
		for v in [Vector3(0.020, 0.985, -0.322), Vector3(0.043, 1.028, -0.305), Vector3(0.076, 1.070, -0.295), Vector3(0.112, 1.095, -0.278), Vector3(0.146, 1.102, -0.249), gm - gd * 0.092, gm - gd * 0.06]: path.append(m.call(v))
		tube(b, "Green", path, [Vector2(0.028, 0.022), Vector2(0.028, 0.021), Vector2(0.024, 0.019), Vector2(0.021, 0.017), Vector2(0.015, 0.0145), Vector2(0.0115, 0.0115), Vector2(0.011, 0.011)], 12, 3, Vector3(0, 0.35, 0.94), 2.3)
		var P := func(d: float) -> Vector3: return m.call(gm + gd * d)
		var ax: Vector3 = P.call(1.0) - P.call(0.0)
		lathe(g, "Grip", P.call(-0.062), ax, [Vector2(0, 0.0), Vector2(0, 0.0165), Vector2(0.004, 0.0185), Vector2(0.012, 0.0172), Vector2(0.060, 0.0165), Vector2(0.112, 0.0172), Vector2(0.121, 0.0165), Vector2(0.125, 0.011), Vector2(0.125, 0.0)], 12)
		lathe(g, "Black", P.call(-0.080), ax, [Vector2(0, 0.0), Vector2(0, 0.019), Vector2(0, 0.019), Vector2(0.016, 0.0195), Vector2(0.016, 0.0195), Vector2(0.016, 0.0)], 12)
		lathe(g, "Silver", P.call(-0.096), ax, [Vector2(0, 0.0), Vector2(0, 0.016), Vector2(0.002, 0.023), Vector2(0.008, 0.0245), Vector2(0.014, 0.023), Vector2(0.016, 0.017), Vector2(0.016, 0.0)], 14)
		lathe(g, "Black", P.call(-0.112), ax, [Vector2(0, 0.0), Vector2(0, 0.0155), Vector2(0, 0.0155), Vector2(0.015, 0.0165), Vector2(0.015, 0.0165), Vector2(0.015, 0.0)], 12)
		var fw := Vector3(0.53, 0, -0.84).normalized() # forward from the grip
		var lv := func(d: float, f: float, h: float) -> Vector3: return m.call(gm + gd * d + fw * f + Vector3(0, h, 0))
		tube(g, "Black", [lv.call(-0.105, 0.004, -0.004), lv.call(-0.104, 0.018, -0.022), lv.call(-0.090, 0.034, -0.034), lv.call(-0.070, 0.040, -0.036)], [Vector2(0.009, 0.012), Vector2(0.009, 0.012), Vector2(0.008, 0.010), Vector2(0.006, 0.007)], 6, 2)
		tube(g, "Black", [lv.call(-0.080, 0.039, -0.036), lv.call(-0.045, 0.046, -0.034), lv.call(-0.005, 0.044, -0.034), lv.call(0.025, 0.041, -0.040), lv.call(0.036, 0.042, -0.046)], [Vector2(0.0055, 0.006), Vector2(0.0065, 0.0045), Vector2(0.007, 0.004), Vector2(0.0065, 0.004), Vector2(0.0055, 0.0055)], 6, 2)
		# brake cable, looping back into the column
		tube(g, "Black", [lv.call(-0.110, 0.022, -0.026), m.call(Vector3(0.125, 1.045, -0.255)), m.call(Vector3(0.090, 1.000, -0.268)), m.call(Vector3(0.049, 0.955, -0.316))], Vector2(0.0028, 0.0028), 4, 3)
		node("GripLeft" if s < 0 else "GripRight", st, X.affine_inverse() * Transform3D(Basis(), P.call(0.0)), true)
	put(b, "HandlebarArms", st, X); put(g, "GripsAndLevers", st, X)

	# phone holder
	b = Buf.new(); var pc := Vector3(0, 1.072, -0.312)
	tube(b, "Black", [Vector3(0, 1.020, -0.304), Vector3(0, 1.045, -0.306), pc], Vector2(0.013, 0.010), 8, 3, Vector3.FORWARD, 4.0)
	var ph := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-52.0)), pc)
	rbox(b, "Black", ph, Vector3(0.056, 0.082, 0.012), 5.0, 0.003)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			tube(b, "Black", [ph * Vector3(sx * 0.018, sy * 0.028, 0.002), ph * Vector3(sx * 0.040, sy * 0.044, 0.004), ph * Vector3(sx * 0.046, sy * 0.048, 0.022)], Vector2(0.004, 0.004), 5, 2, Vector3(0.1, 0.9, 0.3))
		tube(b, "Black", [ph * Vector3(sx * 0.046, 0.048, 0.020), ph * Vector3(sx * 0.044, 0.0, 0.026), ph * Vector3(sx * 0.046, -0.048, 0.020)], Vector2(0.0025, 0.0025), 5, 2, Vector3(0.9, 0.1, 0.1))
	put(b, "PhoneHolder", st, X)

	build_basket(st)

	# front mudguard + stays
	b = Buf.new(); rings = []
	for i in 16:
		var f := deg_to_rad(lerpf(-10.0, 96.0, i / 15.0)); var rd := Vector3(0, cos(f), sin(f)); var gq := PackedVector3Array(); var w := 0.031 * (0.86 if i == 0 or i == 15 else 1.0)
		for q in [[-1.0, -0.013], [-0.92, -0.004], [-0.6, 0.004], [0.0, 0.007], [0.6, 0.004], [0.92, -0.004], [1.0, -0.013], [0.90, -0.013], [0.82, -0.006], [0.5, 0.001], [0.0, 0.004], [-0.5, 0.001], [-0.82, -0.006], [-0.90, -0.013]]:
			gq.append(FHUB + rd * (0.353 + q[1]) + Vector3(q[0] * w, 0, 0))
		rings.append(gq)
	b.loft("Black", rings, true, false, false, true, true)
	for s in [-1.0, 1.0]:
		var f := deg_to_rad(88.0)
		tube(b, "Silver", [FHUB + Vector3(s * 0.072, 0.002, 0.004), FHUB + Vector3(s * 0.060, 0.345 * cos(f) * 0.6, 0.20), FHUB + Vector3(s * 0.030, 0.345 * cos(f), 0.345 * sin(f))], Vector2(0.0018, 0.0018), 5, 2)
	put(b, "FrontMudguard", st, X)

	var fwn := node("FrontWheel", st, X.affine_inverse() * Transform3D(Basis(), FHUB)); build_wheel(fwn, FHUB, true)

func build_basket(st: Node3D) -> void:
	var X := steer_xf; var b := Buf.new(); var ol := basket_outline(); var rings := []
	var ringf := func(t: float, off: float, dy: float, shrink: float) -> PackedVector3Array:
		var g := PackedVector3Array(); var mid := basket_pt(t, 0.0, 0.5, off)
		for p in ol: g.append(mid.lerp(basket_pt(t, p.x, p.y, off), shrink) + Vector3(0, dy, 0))
		return g
	# underside, rounded bottom edge, wall, rolled rim
	for q in [[0.0, -0.008, 0.0, 0.0], [0.0, -0.008, 0.0, 0.97], [0.0, -0.003, 0.001, 1.0], [0.0, 0.0, 0.008, 1.0], [0.45, 0.0, 0.0, 1.0], [0.885, 0.0, 0.0, 1.0], [0.89, 0.0, 0.0, 1.0], [0.90, 0.0022, 0.0, 1.0], [0.96, 0.0026, 0.0, 1.0], [0.985, 0.0045, 0.0, 1.0], [1.0, 0.0045, 0.0, 1.0], [1.0, 0.002, 0.0025, 1.0], [1.0, -0.002, 0.0025, 1.0], [1.0, -0.0045, 0.0, 1.0]]:
		rings.append(ringf.call(q[0], q[1], q[2], q[3]))
	b.loft("Green", rings)
	rings = []
	for q in [[1.0, -0.0045, 0.0, 1.0], [0.05, -0.0045, 0.0, 1.0], [0.0, -0.009, 0.006, 1.0], [0.0, -0.009, 0.006, 0.97], [0.0, -0.009, 0.006, 0.0]]: rings.append(ringf.call(q[0], q[1], q[2], q[3]))
	b.loft("Green", rings, true, false, true)
	# carrier under the basket
	rbox(b, "Green", Transform3D(Basis(), Vector3(0, 0.7725, -0.465)), Vector3(0.115, 0.050, 0.120), 6.0, 0.004)
	rbox(b, "Black", Transform3D(Basis(), Vector3(0, 0.738, -0.455)), Vector3(0.080, 0.030, 0.080), 6.0, 0.004)
	for s in [-1.0, 1.0]:
		for z in [-0.435, -0.505]: cyl(b, "Silver", Vector3(s * 0.056, 0.766, z), Vector3(s * 0.0605, 0.766, z), 0.005, 8)
	put(b, "Basket", st, X)
	# citrus slice on the front, slice + wordmark on both sides
	b = Buf.new(); var ir := 0.037; var hgt: float = bz(1.0)[4] - bz(0.0)[4]
	slice(b, "LogoWhite", func(p: Vector2) -> Vector3: return basket_front(p.x * ir, 0.60 + p.y * ir / hgt, 0.0016), Vector3(0, 0, -1))
	for s in [-1.0, 1.0]:
		var side := func(x: float, y: float) -> Vector3: # x = metres along the reading direction, from the middle of the group
			return basket_side(s, 0.42 + s * x / 0.37, 0.64 + y / 0.215, 0.0016)
		slice(b, "LogoWhite", func(p: Vector2) -> Vector3: return side.call(-0.078 + p.x * 0.0225, p.y * 0.0225), Vector3(s, 0, 0))
		text(b, "LogoWhite", func(p: Vector2) -> Vector3: return side.call(-0.046 + p.x * 0.0245, (p.y - 0.55) * 0.0245), Vector3(s, 0, 0), true)
	put(b, "BasketLogos", st, X)
	# round reflector and headlight
	b = Buf.new(); var rc := basket_front(0.0, 0.17, 0.0); var fd := Vector3(0, -0.36, -0.93).normalized()
	lathe(b, "Black", rc - fd * 0.004, fd, [Vector2(0, 0.026), Vector2(0.008, 0.026), Vector2(0.008, 0.026), Vector2(0.010, 0.0235), Vector2(0.010, 0.0235), Vector2(0.007, 0.022)], 18)
	lathe(b, "LightGrey", rc - fd * 0.004, fd, [Vector2(0.007, 0.0225), Vector2(0.0085, 0.021), Vector2(0.0095, 0.012), Vector2(0.010, 0.0)], 18)
	rbox(b, "Lens", Transform3D(Basis(Vector3.RIGHT, fd.cross(Vector3.RIGHT), -fd), rc + fd * 0.0055), Vector3(0.005, 0.036, 0.003), 4.0, 0.0008, 8)
	var hc := Vector3(0, 0.759, -0.670)
	rbox(b, "Black", Transform3D(Basis(), hc + Vector3(0, 0, 0.012)), Vector3(0.050, 0.034, 0.040), 4.0, 0.004)
	rbox(b, "Black", Transform3D(Basis(), Vector3(0, 0.778, -0.638)), Vector3(0.030, 0.014, 0.060), 5.0, 0.003)
	lathe(b, "Silver", hc + Vector3(0, 0, -0.004), Vector3.FORWARD, [Vector2(0, 0.017), Vector2(0.008, 0.017), Vector2(0.008, 0.017), Vector2(0.008, 0.0145)], 14)
	lathe(b, "Lens", hc + Vector3(0, 0, -0.004), Vector3.FORWARD, [Vector2(0.007, 0.0148), Vector2(0.011, 0.011), Vector2(0.013, 0.0)], 14)
	tube(b, "Black", [Vector3(0.01, 0.759, -0.645), Vector3(0.03, 0.742, -0.625), Vector3(0.035, 0.722, -0.580), Vector3(0.03, 0.735, -0.530), Vector3(0.02, 0.745, -0.485)], Vector2(0.0022, 0.0022), 4, 3)
	put(b, "HeadlightAndReflector", st, X)
	node("FoodPoint", st, X.affine_inverse() * Transform3D(Basis(), Vector3(0, lerpf(0.800, 0.785, 0.42) + 0.0065, -0.542)), true)

func build_crank() -> void:
	var xf := Transform3D(Basis(), BB); var c := node("Crank", root_node, xf); var b := Buf.new()
	var gear := PackedVector2Array()
	for i in 28:
		for q in [[-0.30, 0.0505], [-0.14, 0.0565], [0.14, 0.0565], [0.30, 0.0505]]:
			var a: float = TAU * (i + q[0]) / 28.0; gear.append(Vector2(BB.z, BB.y) + Vector2(cos(a), sin(a)) * q[1])
	extrude(b, "Black", gear, 0.0555, 0.0585)
	cyl(b, "Black", BB + Vector3(0.052, 0, 0), BB + Vector3(0.068, 0, 0), 0.030, 20, 0.004)
	for i in 5:
		var a := TAU * i / 5.0; var p := BB + Vector3(0, cos(a), sin(a)) * 0.037
		cyl(b, "Silver", p + Vector3(0.056, 0, 0), p + Vector3(0.0625, 0, 0), 0.005, 8)
	put(b, "Chainring", c, xf)
	b = Buf.new()
	cyl(b, "Silver", BB + Vector3(-0.094, 0, 0), BB + Vector3(0.090, 0, 0), 0.010, 12)
	for s in [-1.0, 1.0]:
		var d := Vector3(0, -s, 0)
		tube(b, "LightGrey", [BB + Vector3(s * 0.086, 0, 0) - d * 0.016, BB + Vector3(s * 0.086, 0, 0), BB + Vector3(s * 0.091, 0, 0) + d * 0.07, BB + Vector3(s * 0.096, 0, 0) + d * 0.14, BB + Vector3(s * 0.097, 0, 0) + d * CRANK_L, BB + Vector3(s * 0.097, 0, 0) + d * (CRANK_L + 0.012)], [Vector2(0.007, 0.010), Vector2(0.0095, 0.0175), Vector2(0.0075, 0.0135), Vector2(0.0070, 0.0125), Vector2(0.0075, 0.0140), Vector2(0.0060, 0.0080)], 12, 2, Vector3.BACK, 3.0)
		cyl(b, "Black", BB + Vector3(s * 0.092, 0, 0), BB + Vector3(s * 0.098, 0, 0), 0.0095, 12)
	put(b, "CrankArms", c, xf)
	for s in [-1.0, 1.0]:
		var pc := BB + Vector3(s * 0.156, -s * CRANK_L, 0); var side := "Right" if s > 0 else "Left"
		var pn := node("Pedal%sBody" % side, c, Transform3D(Basis(), pc - BB)); var px := Transform3D(Basis(), pc)
		b = Buf.new()
		cyl(b, "Silver", pc + Vector3(-s * 0.056, 0, 0), pc + Vector3(-s * 0.040, 0, 0), 0.007, 8)
		rbox(b, "Black", px, Vector3(0.088, 0.020, 0.030), 4.0, 0.003, 8)
		for z in [-1.0, 1.0]:
			rbox(b, "Black", Transform3D(Basis(), pc + Vector3(0, 0, z * 0.040)), Vector3(0.090, 0.026, 0.013), 5.0, 0.003, 8)
			rbox(b, "Orange", Transform3D(Basis(), pc + Vector3(0, 0, z * 0.0465)), Vector3(0.046, 0.013, 0.003), 6.0, 0.0008, 8)
		for x in [-1.0, 1.0]: rbox(b, "Black", Transform3D(Basis(), pc + Vector3(x * 0.037, 0, 0)), Vector3(0.012, 0.025, 0.082), 5.0, 0.003, 8)
		put(b, "Pedal%sMesh" % side, pn, px)
		node("Pedal" + side, c, Transform3D(Basis(), pc - BB + Vector3(0, 0.013, 0)), true)
