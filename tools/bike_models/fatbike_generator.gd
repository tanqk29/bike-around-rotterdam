extends SceneTree
# Generates fatbike.tscn. Every solid is a closed part, so its winding is fixed by its signed volume.
const OUT := "C:/Users/ADMIN/AppData/Local/Temp/claude/s/320662944354/scratchpad/fatbike/out/fatbike.tscn"
const R := 0.30
const WB := 1.03
const HEAD := deg_to_rad(21.0)          # tilt back from vertical = 69 deg head angle (measured from the photo)
const ORG := Vector3(0, 0.735, -0.31286)  # steering origin
const BB := Vector3(0, 0.268, 0.02)
const CR := 0.165
const RZ := WB / 2.0
const HUBL := Vector3(0, -0.47856, -0.03285)
const BEND := Vector3(.108,.330,-.046)
const BEND_END := Vector3(.370,.346,-.020)
var B := {}      # "node|mesh" -> {mat -> {t:PackedVector3Array, u:PackedVector2Array, p:PackedInt32Array}}
var pid := 0
var M := {}
var rt: Node3D
var nodes := {}

func add(key: String, mat: String, tr: PackedVector3Array, xf := Transform3D.IDENTITY, uv := PackedVector2Array(), closed := true) -> void:
	var vol := 0.0
	var t := PackedVector3Array(); t.resize(tr.size())
	var c := Vector3.ZERO
	for i in tr.size(): t[i] = xf * tr[i]; c += t[i]
	c /= maxf(1.0, tr.size())
	for i in range(0, t.size(), 3): vol += (t[i]-c).dot((t[i+1]-c).cross(t[i+2]-c))
	var flip := closed and vol < 0.0
	if not B.has(key): B[key] = {}
	if not B[key].has(mat): B[key][mat] = {t = PackedVector3Array(), u = PackedVector2Array(), p = PackedInt32Array()}
	var b: Dictionary = B[key][mat]
	var bt: PackedVector3Array = b.t; var bu: PackedVector2Array = b.u; var bp: PackedInt32Array = b.p
	pid += 1
	for i in range(0, t.size(), 3):
		if (t[i+1]-t[i]).cross(t[i+2]-t[i]).length() < 1e-11: continue
		var o := [i, i+2, i+1] if flip else [i, i+1, i+2]
		for k in o:
			bt.append(t[k]); bu.append(uv[k] if uv.size() else Vector2.ZERO)
		bp.append(pid)
	b.t = bt; b.u = bu; b.p = bp

func bake(b: Dictionary, crease := 48.0) -> Array:
	var t: PackedVector3Array = b.t
	var n := t.size() / 3
	var fn := PackedVector3Array(); fn.resize(n)
	var adj := {}
	var keys := []; keys.resize(t.size())
	for f in n:
		fn[f] = (t[f*3+1]-t[f*3]).cross(t[f*3+2]-t[f*3])
		for k in 3:
			var kk := Vector4i(roundi(t[f*3+k].x*2e5), roundi(t[f*3+k].y*2e5), roundi(t[f*3+k].z*2e5), b.p[f])
			keys[f*3+k] = kk
			if not adj.has(kk): adj[kk] = PackedInt32Array()
			adj[kk].append(f)
	var cc := cos(deg_to_rad(crease))
	var P := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var I := PackedInt32Array()
	var seen := {}
	for f in n:
		var a := fn[f].normalized()
		for k in [0, 2, 1]:   # Godot front faces are clockwise
			var i: int = f*3+k
			var s := Vector3.ZERO
			for g in adj[keys[i]]:
				if fn[g].normalized().dot(a) > cc: s += fn[g]
			s = s.normalized()
			var h := [keys[i], Vector3i(roundi(s.x*200), roundi(s.y*200), roundi(s.z*200)), Vector2i(roundi(b.u[i].x*5000), roundi(b.u[i].y*5000))]
			if not seen.has(h):
				seen[h] = P.size(); P.append(t[i]); N.append(s); U.append(b.u[i])
			I.append(seen[h])
	return [P, N, U, I]

# ---------- shape helpers ----------
func loft(secs: Array, caps := true, ring := false) -> PackedVector3Array:
	var t := PackedVector3Array()
	var m: int = secs[0].size()
	var last := secs.size() if ring else secs.size() - 1
	for i in last:
		var a: PackedVector3Array = secs[i]; var b: PackedVector3Array = secs[(i+1) % secs.size()]
		for j in m:
			var k := (j+1) % m
			t.append_array([a[j], b[j], b[k], a[j], b[k], a[k]])
	if caps and not ring:
		for e in 2:
			var s: PackedVector3Array = secs[0] if e == 0 else secs[-1]
			var c := Vector3.ZERO
			for v in s: c += v
			c /= m
			for j in m:
				if e == 0: t.append_array([c, s[j], s[(j+1) % m]])
				else: t.append_array([c, s[(j+1) % m], s[j]])
	return t

func tube(p: Array, r, sides := 10, ring := false) -> PackedVector3Array:
	var secs := []
	var n := p.size()
	var prev := Vector3.ZERO; var nr := Vector3.ZERO
	for i in n:
		var a: Vector3 = p[(i-1+n) % n] if (ring or i > 0) else p[0]
		var c: Vector3 = p[(i+1) % n] if (ring or i < n-1) else p[n-1]
		var d := (c-a).normalized()
		if i == 0:
			nr = d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP).normalized()
		else:
			var ax := prev.cross(d)
			if ax.length() > 1e-6: nr = nr.rotated(ax.normalized(), prev.angle_to(d))
			nr = (nr - d*nr.dot(d)).normalized()
		prev = d
		var bn := d.cross(nr)
		var rr: float = r[i] if r is Array else r
		var s := PackedVector3Array()
		for j in sides:
			var an := TAU*(j+0.5)/sides
			s.append(p[i] + (nr*cos(an) + bn*sin(an))*rr)
		secs.append(s)
	return loft(secs, true, ring)

func fil(p: Array, r, seg := 6) -> Array:   # polyline with rounded corners
	var o := [p[0]]
	for i in range(1, p.size()-1):
		var q: Vector3 = p[i]; var rr: float = r[i-1] if r is Array else r
		var a: Vector3 = p[i-1]-q; var c: Vector3 = p[i+1]-q
		var ta := minf(rr, a.length()*0.49); var tc := minf(rr, c.length()*0.49)
		var s := q + a.normalized()*ta; var e := q + c.normalized()*tc
		for k in seg+1:
			var w := float(k)/seg
			o.append(s.lerp(q, w).lerp(q.lerp(e, w), w))
	o.append(p[-1])
	return o

func curve(a: Vector3, b: Vector3, c: Vector3, d: Vector3, seg := 12) -> Array:
	var o := []
	for i in seg+1: o.append(a.bezier_interpolate(b, c, d, float(i)/seg))
	return o

func lathe(pr: Array, seg := 24, ring := false) -> PackedVector3Array:   # pr: Vector2(x, radius), about X
	var secs := []
	for v in pr:
		var s := PackedVector3Array()
		for j in seg:
			var an := TAU*j/seg
			s.append(Vector3(v.x, sin(an)*v.y, cos(an)*v.y))
		secs.append(s)
	return loft(secs, true, ring)

func cyl(x0: float, x1: float, r: float, seg := 16, bev := 0.0015) -> PackedVector3Array:
	return lathe([Vector2(x0, r-bev), Vector2(x0+bev, r), Vector2(x1-bev, r), Vector2(x1, r-bev)], seg)

func rbox(s: Vector3, b := 0.003) -> PackedVector3Array:
	var h := s*0.5; b = minf(b, minf(h.x, minf(h.y, h.z))*0.9)
	var secs := []
	for q in [[-h.z, b], [-h.z+b, 0.0], [h.z-b, 0.0], [h.z, b]]:
		var x: float = h.x-q[1]; var y: float = h.y-q[1]; var z: float = q[0]
		secs.append(PackedVector3Array([Vector3(x,-y+b,z), Vector3(x,y-b,z), Vector3(x-b,y,z), Vector3(-x+b,y,z), Vector3(-x,y-b,z), Vector3(-x,-y+b,z), Vector3(-x+b,-y,z), Vector3(x-b,-y,z)]))
	return loft(secs)

func plate(poly: PackedVector2Array, x0: float, x1: float) -> PackedVector3Array:   # poly = (z, y), extruded in x
	var t := PackedVector3Array()
	var ix := Geometry2D.triangulate_polygon(poly)
	var cw := Geometry2D.is_polygon_clockwise(poly)
	for i in range(0, ix.size(), 3):
		var a := poly[ix[i]]; var b := poly[ix[i+1]]; var c := poly[ix[i+2]]
		if (b-a).cross(c-a) < 0: var q := b; b = c; c = q
		t.append_array([Vector3(x1,a.y,a.x), Vector3(x1,c.y,c.x), Vector3(x1,b.y,b.x), Vector3(x0,a.y,a.x), Vector3(x0,b.y,b.x), Vector3(x0,c.y,c.x)])
	for i in poly.size():
		var a := poly[i]; var b := poly[(i+1) % poly.size()]
		if cw: var q := a; a = b; b = q
		t.append_array([Vector3(x0,a.y,a.x), Vector3(x1,a.y,a.x), Vector3(x1,b.y,b.x), Vector3(x0,a.y,a.x), Vector3(x1,b.y,b.x), Vector3(x0,b.y,b.x)])
	return t

func circ(c: Vector2, r: float, n := 16) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in n: o.append(c + Vector2.from_angle(TAU*i/n)*r)
	return o

func fan(p: Array, dir: Vector3) -> PackedVector3Array:   # flat patch facing dir
	var t := PackedVector3Array(); var ok: bool = (p[1]-p[0]).cross(p[2]-p[0]).dot(dir) > 0
	for i in range(1, p.size()-1): t.append_array([p[0], p[i], p[i+1]] if ok else [p[0], p[i+1], p[i]])
	return t

func T(o: Vector3, e := Vector3.ZERO) -> Transform3D: return Transform3D(Basis.from_euler(e), o)
func axisx(o: Vector3, d: Vector3) -> Transform3D:   # maps local X to d
	d = d.normalized(); var y := (Vector3.UP if absf(d.y) < 0.9 else Vector3.BACK)
	var z := d.cross(y).normalized(); return Transform3D(Basis(d, z.cross(d), z), o)
func V(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
func mir(p: Array, s: float) -> Array:
	var o := []
	for v in p: o.append(Vector3(v.x*s, v.y, v.z))
	return o

func mat(n: String, c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.resource_name = n; m.albedo_color = c; m.roughness = rough; m.metallic = metal; M[n] = m; return m

# ---------- tyre texture: herringbone tread in the middle, plain side walls ----------
func tyre_textures(m: StandardMaterial3D) -> void:
	var W := 256; var H := 64
	var h := []; h.resize(W*H)
	for y in H:
		for x in W:
			var v := (x+0.5)/W; var a := absf(v-0.5)*2.0
			var e := 0.0
			if a < 0.66:
				var z := absf(fposmod(v*7.0/0.66, 1.0)-0.5)*2.0       # zigzag columns
				var s := fposmod(float(y)/H*3.0 + z*1.0, 1.0)
				e = smoothstep(0.0, 0.14, s)*(1.0-smoothstep(0.62, 0.76, s))
			elif a < 0.70: e = 0.15
			else:
				e = 0.55 + (0.3 if absf(a-0.80) < 0.012 or absf(a-0.93) < 0.014 else 0.0)
			h[y*W+x] = e
	var al := Image.create(W, H, false, Image.FORMAT_RGB8); var nm := Image.create(W, H, false, Image.FORMAT_RGB8)
	for y in H:
		for x in W:
			var e: float = h[y*W+x]
			var g := lerpf(0.055, 0.215, e)
			al.set_pixel(x, y, Color(g*1.05, g, g*0.93))
			var dx: float = h[y*W+mini(x+1, W-1)] - h[y*W+maxi(x-1, 0)]
			var dy: float = h[((y+1) % H)*W+x] - h[((y+H-1) % H)*W+x]
			var nn := Vector3(-dx*1.1, dy*1.1, 1.0).normalized()
			nm.set_pixel(x, y, Color(nn.x*0.5+0.5, nn.y*0.5+0.5, nn.z*0.5+0.5))
	al.generate_mipmaps(); nm.generate_mipmaps(true)
	m.albedo_texture = ImageTexture.create_from_image(al)
	m.normal_enabled = true; m.normal_texture = ImageTexture.create_from_image(nm); m.normal_scale = 1.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

func wheel(key: String, front: bool) -> void:
	# tyre
	var seg := 64; var pr := []; var arc := [0.0]
	var K := 14
	for i in K+1:
		var ph := deg_to_rad(lerpf(-128.0, 128.0, float(i)/K))
		var c := cos(ph)
		pr.append(Vector2(0.051*signf(ph)*pow(absf(sin(ph)), 0.92), 0.253 + (0.047*pow(maxf(c,0.0), 0.92) if c > 0 else 0.062*c)))
		if i: arc.append(arc[-1] + pr[i].distance_to(pr[i-1]))
	pr[K/2] = Vector2(0, R)
	var tr := PackedVector3Array(); var uv := PackedVector2Array()
	for s in seg:
		var a0 := TAU*s/seg; var a1 := TAU*(s+1)/seg
		for i in K+1:
			var j := (i+1) % (K+1)
			var p := [pr[i], pr[j]]
			var q := []
			for aa in [a0, a1]:
				for z in 2: q.append(Vector3(p[z].x, sin(aa)*p[z].y, cos(aa)*p[z].y))
			var v0: float = arc[i]/arc[-1]; var v1: float = arc[j]/arc[-1]
			if j == 0: v0 = 0.95; v1 = 0.95
			var u0 := 72.0/64*s; var u1 := 72.0/64*(s+1)
			tr.append_array([q[0], q[2], q[3], q[0], q[3], q[1]])
			uv.append_array([Vector2(v0,u0), Vector2(v0,u1), Vector2(v1,u1), Vector2(v0,u0), Vector2(v1,u1), Vector2(v1,u0)])
	add(key+"|Tyre", "Tyre", tr, Transform3D.IDENTITY, uv)
	# rim
	add(key+"|Rim", "Rim", lathe([Vector2(-.0445,.216),Vector2(-.0445,.202),Vector2(-.037,.191),Vector2(-.014,.184),Vector2(.014,.184),Vector2(.037,.191),Vector2(.0445,.202),Vector2(.0445,.216),Vector2(.040,.217),Vector2(-.040,.217)], 48, true))
	# rim cut-outs (dark rim strip showing through)
	for i in 24:
		var a := TAU*(i+0.5)/24
		for s in [-1.0, 1.0]:
			var o := []
			for k in 8:
				var w := TAU*k/8
				var x: float = s*0.0250 + 0.0108*cos(w); var an := a + 0.085*sin(w)
				var rr := lerpf(0.184, 0.191, (absf(x)-0.014)/0.023)
				o.append(Vector3(x, sin(an)*(rr-0.0012), cos(an)*(rr-0.0012)))
			add(key+"|Rim", "RimHole", fan(o, -Vector3(0, sin(a), cos(a))), Transform3D.IDENTITY, PackedVector2Array(), false)
	# spokes
	var fr := 0.031 if front else 0.072; var fx := 0.036 if front else 0.036
	for i in 24:
		var s := 1.0 if i % 2 == 0 else -1.0
		var a := TAU*i/24; var tw := (0.62 if front else 0.42)*(1.0 if (i/2) % 2 == 0 else -1.0)
		var p0 := Vector3(s*fx, sin(a+tw)*fr, cos(a+tw)*fr); var p1 := Vector3(s*0.010, sin(a)*0.186, cos(a)*0.186)
		add(key+"|Spokes", "Spoke", tube([p0, p1], 0.0014, 3))
	# hub
	if front:
		add(key+"|Hub", "Black", lathe([Vector2(-.050,.014),Vector2(-.048,.020),Vector2(-.041,.022),Vector2(-.040,.035),Vector2(-.035,.035),Vector2(-.032,.022),Vector2(0,.019),Vector2(.032,.022),Vector2(.035,.035),Vector2(.040,.035),Vector2(.041,.022),Vector2(.050,.017)], 16))
	else:
		add(key+"|HubMotor", "Black", lathe([Vector2(-.052,.022),Vector2(-.050,.040),Vector2(-.044,.056),Vector2(-.041,.071),Vector2(-.040,.080),Vector2(-.034,.080),Vector2(-.033,.0755),Vector2(.033,.0755),Vector2(.034,.080),Vector2(.040,.080),Vector2(.041,.071),Vector2(.046,.056),Vector2(.049,.040),Vector2(.052,.022)], 26))
		add(key+"|HubMotor", "Steel", lathe([Vector2(-.0405,.066),Vector2(-.0435,.0655),Vector2(-.0435,.0625),Vector2(-.0405,.062)], 26, true))
		sprocket(key+"|Sprocket", 0.062, 0.0365, 0.012, 18, 0.004, 0.0035)
	# brake disc, left side
	var dx := -0.0585; var ro := 0.088 if front else 0.080
	add(key+"|BrakeDisc", "Disc", lathe([Vector2(dx-.001,ro-.019),Vector2(dx-.001,ro),Vector2(dx+.001,ro),Vector2(dx+.001,ro-.019)], 32, true))
	for i in 28:
		var a := TAU*i/28; var rr := ro - (0.0055 if i % 2 else 0.0125)
		for sd in [-1.0, 1.0]:
			var o := []
			for k in 6: o.append(Vector3(dx + sd*.0014, sin(a)*rr + sin(TAU*k/6)*.0028, cos(a)*rr + cos(TAU*k/6)*.0028))
			add(key+"|BrakeDisc", "RimHole", fan(o, Vector3(sd,0,0)), Transform3D.IDENTITY, PackedVector2Array(), false)
	for i in 6:
		var a := TAU*i/6
		add(key+"|BrakeDisc", "Disc", tube([Vector3(dx, sin(a)*.020, cos(a)*.020), Vector3(dx, sin(a+.45)*(ro-.016), cos(a+.45)*(ro-.016))], 0.0034, 4), Transform3D(Basis.from_scale(Vector3(1,1,1)), Vector3.ZERO))
	add(key+"|BrakeDisc", "Black", cyl(dx-.004, -0.045, 0.025, 18))

func sprocket(key: String, x: float, r: float, ri: float, teeth: int, tooth: float, w: float, m := "Black") -> void:
	var a := PackedVector3Array(); var b := PackedVector3Array(); var c := PackedVector3Array(); var d := PackedVector3Array()
	var secs := []
	for i in teeth*2:
		var an := TAU*i/(teeth*2.0)
		var ro := r + (tooth*0.5 if i % 2 == 0 else -tooth*0.5)
		var di := Vector3(0, sin(an), cos(an))
		secs.append(PackedVector3Array([di*ri+V(x-w/2,0,0), di*ro+V(x-w/2,0,0), di*ro+V(x+w/2,0,0), di*ri+V(x+w/2,0,0)]))
	add(key, m, loft(secs, false, true))

func seat_top(z: float) -> float:
	# nose -> flat middle -> slightly raised back
	return 0.752 + 0.026*smoothstep(0.10, 0.36, z) - 0.003*(1.0-smoothstep(-0.11, 0.05, z)) - 0.004*smoothstep(0.42, 0.50, z)

func rail_pt(s: float, w: float) -> Vector3: return Vector3(s*0.028, 0.727, -0.310).lerp(Vector3(s*0.080, 0.686, 0.07), w)

func text_on_rail(side: float) -> void:
	# FATBIKE as convex pieces in a unit-high box: [width, pieces]
	var box := func(x0: float, y0: float, x1: float, y1: float) -> Array: return [Vector2(x0,y0),Vector2(x1,y0),Vector2(x1,y1),Vector2(x0,y1)]
	var stem: Array = box.call(0,0,.23,1)
	var glyphs := [[.80, [stem, box.call(.2,.8,.80,1), box.call(.2,.40,.68,.60)]],
		[.92, [[Vector2(0,0),Vector2(.24,0),Vector2(.58,1),Vector2(.34,1)], [Vector2(.68,0),Vector2(.92,0),Vector2(.58,1),Vector2(.34,1)], box.call(.2,.18,.72,.36)]],
		[.84, [box.call(0,.8,.84,1), box.call(.305,0,.535,.82)]],
		[.84, [stem, box.call(.2,.81,.62,1), box.call(.2,.42,.62,.60), box.call(.2,0,.62,.19), [Vector2(.58,.5),Vector2(.72,.5),Vector2(.81,.62),Vector2(.81,.88),Vector2(.70,1),Vector2(.58,1)], [Vector2(.58,0),Vector2(.73,0),Vector2(.84,.12),Vector2(.84,.39),Vector2(.74,.51),Vector2(.58,.51)]]],
		[.23, [stem]],
		[.88, [stem, [Vector2(.2,.36),Vector2(.40,.36),Vector2(.86,1),Vector2(.58,1)], [Vector2(.60,0),Vector2(.88,0),Vector2(.50,.62),Vector2(.30,.46)]]],
		[.78, [stem, box.call(.2,.8,.78,1), box.call(.2,.40,.70,.60), box.call(.2,0,.78,.2)]]]
	var wd := -.16
	for g in glyphs: wd += g[0] + .16
	var polys := []; var pen := -wd/2
	for g in glyphs:
		for q in g[1]:
			var pg := PackedVector2Array()
			for v in q: pg.append(Vector2((v.x+pen)*.0215, (v.y-.5)*.0190))
			polys.append(pg)
		pen += g[0] + .16
	# stripe behind the word, like the photo's pin stripe
	for y in [[-.0062, -.0022], [.0022, .0062]]:
		polys.append(PackedVector2Array([Vector2(-.215, y[0]), Vector2(-.072, y[0]), Vector2(-.072, y[1]), Vector2(-.215, y[1])]))
	var a := rail_pt(side, 0.0); var b := rail_pt(side, 1.0)
	var along := (a-b).normalized()*side      # reading direction seen from outside
	var up := (Vector3.UP - along*along.y).normalized(); var out := along.cross(up)
	if out.x*side < 0: out = -out
	var c := rail_pt(side, 0.37); var rr := 0.0185+0.0006
	var t := PackedVector3Array()
	for g in polys:
		if side < 0 and absf(g[0].x) > 0.0719:
			for k in g.size(): g[k].x = -g[k].x
		var y := -0.0102
		while y < 0.0102:
			var strip := PackedVector2Array([Vector2(-1, y), Vector2(1, y), Vector2(1, y+0.0034), Vector2(-1, y+0.0034)])
			for s in Geometry2D.intersect_polygons(g, strip):
				var ix := Geometry2D.triangulate_polygon(s)
				for i in range(0, ix.size(), 3):
					var f := []
					for k in 3:
						var v: Vector2 = s[ix[i+k]]
						f.append(c + along*v.x + (up*sin(v.y/rr) + out*cos(v.y/rr))*rr)
					if (f[1]-f[0]).cross(f[2]-f[0]).dot(out) < 0: f.reverse()
					t.append_array(f)
			y += 0.0034
	add("Frame|Lettering", "Decal", t, Transform3D.IDENTITY, PackedVector2Array(), false)

func frame() -> void:
	var F := "Frame|FrameTubes"; var r := 0.0185
	# top rails: one tube, head -> under the bench -> loop round the tail -> head
	var rail := fil([rail_pt(1, 0), rail_pt(1, 1), V(.080,.720,.508), V(-.080,.720,.508), rail_pt(-1, 1), rail_pt(-1, 0)], [.06, .06, .06, .06], 5)
	add(F, "Paint", tube(rail, r, 11))
	for s in [1.0, -1.0]:
		# twin down tube + chain stay in one piece
		add(F, "Paint", tube(fil([V(s*.027,.676,-.300), V(s*.030,.232,-.028), V(s*.040,.234,.07), V(s*.083,.256,.20), V(s*.090,.284,.45)], [.06, .05, .06], 4), 0.0175, 11))
		# rear strut, bends down out of the rail
		add(F, "Paint", tube(fil([V(s*.080,.688,.09), V(s*.081,.689,.165), V(s*.090,.345,.468)], [.075], 6), r, 11))
		# short brace from the tail to the strut, with a gusset
		add(F, "Paint", tube([V(s*.080,.714,.478), V(s*.083,.575,.266)], 0.0135, 9))
		add(F, "Paint", plate(PackedVector2Array([Vector2(.225,.640), Vector2(.255,.575), Vector2(.285,.585), Vector2(.345,.628), Vector2(.295,.640)]), s*.079, s*.085))
		# axle plate
		add(F, "Paint", plate(PackedVector2Array([Vector2(.552,.318),Vector2(.556,.296),Vector2(.545,.274),Vector2(.520,.262),Vector2(.475,.256),Vector2(.425,.262),Vector2(.405,.284),Vector2(.425,.312),Vector2(.440,.350),Vector2(.462,.372),Vector2(.490,.366),Vector2(.530,.340)]), s*.086, s*.0955))
		add("Frame|Axle", "Steel", lathe([Vector2(-.0085,.010),Vector2(-.0085,.013),Vector2(.0085,.013),Vector2(.0085,.010)], 6), T(V(s*.103, R, RZ)))
		add("Frame|Axle", "Black", cyl(-.002,.002,.018,16,.0005), T(V(s*.097, R, RZ)))
	# head tube with collars, bottom bracket shell, cross braces
	var hx := axisx(ORG, V(0, cos(HEAD), sin(HEAD)))
	add(F, "Paint", lathe([Vector2(-.062,.031),Vector2(-.061,.035),Vector2(-.048,.035),Vector2(-.042,.032),Vector2(.048,.030),Vector2(.052,.033),Vector2(.067,.033),Vector2(.068,.030)], 20), hx)
	add(F, "Paint", cyl(-.046, .046, .0245, 16), T(BB))
	add(F, "Paint", plate(PackedVector2Array([Vector2(-.310,.712),Vector2(-.310,.660),Vector2(-.262,.612),Vector2(-.225,.705)]), -.006, .006))
	add(F, "Paint", cyl(-.080, .080, .011, 12), T(V(0,.680,.10)))
	add(F, "Paint", cyl(-.032, .032, .0125, 12), T(V(0,.258,-.036)))
	text_on_rail(1.0); text_on_rail(-1.0)

	# bench
	var secs := []; var z0 := -0.110; var z1 := 0.503
	var zs := []
	for i in 5: zs.append(z0 + 0.05*(1.0-cos(PI/2*i/5.0)))
	for i in 10: zs.append(lerpf(z0+0.05, z1-0.045, i/9.0))
	for i in range(1, 6): zs.append(z1-0.045 + 0.045*sin(PI/2*i/5.0))
	var seam := [[], []]
	for z in zs:
		var k := 1.0
		if z < z0+0.05: k = sqrt(maxf(0.0, 1.0-pow((z0+0.05-z)/0.05, 2.0)))
		if z > z1-0.045: k = sqrt(maxf(0.0, 1.0-pow((z-z1+0.045)/0.045, 2.0)))
		var w := lerpf(0.066, 0.098, smoothstep(-0.15, 0.22, z))*(0.45+0.55*k)
		var yb := 0.699 + 0.022*smoothstep(0.12, 0.46, z) + 0.006*(1.0-smoothstep(-0.11, 0.05, z)); var yt := seat_top(z)
		var ym := lerpf(yb, yt, 0.42)
		var up := (yt-ym)*(0.30+0.70*k); var dn := (ym-yb)*(0.45+0.55*k)
		var s := PackedVector3Array()
		for j in 18:
			var a := TAU*j/18; var ca := cos(a); var sa := sin(a)
			s.append(V(w*signf(ca)*pow(absf(ca), 0.62), ym + (up if sa > 0 else dn)*signf(sa)*pow(absf(sa), 0.72), z))
		secs.append(s)
		for q in 2:
			var a := 0.52; var sg := 1.0 if q == 0 else -1.0
			seam[q].append(V(sg*w*pow(cos(a), 0.62), ym + up*pow(sin(a), 0.72), z))
	add("Frame|Bench", "Leather", loft(secs))
	seam[1].reverse()
	add("Frame|Bench", "Seam", tube(seam[0]+seam[1], 0.0024, 3, true))
	add("Frame|Bench", "Black", rbox(V(.10,.012,.44), .004), T(V(0,.702,.15)))

	# battery pod
	var ps := []
	for q in [[-.080,.55,.620,.654],[-.066,.80,.598,.672],[.000,1.0,.580,.675],[.180,1.0,.558,.672],[.250,.97,.556,.670],[.264,.84,.574,.660]]:
		var w: float = q[1]*0.060; var yb: float = q[2]; var yt: float = q[3]; var ymid := lerpf(yb, yt, 0.46)
		var half := [V(w*.80,yt,q[0]), V(w,yt-.012,q[0]), V(w,ymid,q[0]), V(w*.80,yb+.008,q[0]), V(w*.62,yb,q[0])]
		var sec := PackedVector3Array(half); half.reverse()
		for v in half: sec.append(V(-v.x, v.y, v.z))
		ps.append(sec)
	add("Frame|BatteryPod", "Pod", loft(ps))
	add("Frame|BatteryPod", "Black", rbox(V(.080,.022,.30), .004), T(V(0,.680,.09)))
	for s in [1.0, -1.0]:
		add("Frame|BatteryPod", "Black", rbox(V(.003,.007,.20), .001), T(V(s*.0605,.636,.09)))
	add("Frame|BatteryPod", "Steel", cyl(-.003,.003,.007,12,.001), T(V(-.060,.606,.215)))

	# rear rack, tail light
	var K := "Frame|RearRack"
	var ry := .7225
	add(K, "Black", tube(fil([V(.058,ry,.500),V(.058,ry,.668),V(-.058,ry,.668),V(-.058,ry,.500)], .035, 4), .0065, 7))
	for x in [-.029, 0.0, .029]: add(K, "Black", tube([V(x,ry,.508),V(x,ry,.668)], .0045, 5))
	for z in [.555,.615]: add(K, "Black", tube([V(-.058,ry,z),V(.058,ry,z)], .0045, 5))
	for s in [1.0, -1.0]: add(K, "Black", tube(fil([V(s*.058,ry,.640),V(s*.066,ry-.012,.618),V(s*.080,.655,.394)], .02, 3), .0055, 7))
	add(K, "Black", rbox(V(.075,.026,.014), .003), T(V(0,ry-.0155,.678)))
	add(K, "TailLight", rbox(V(.066,.018,.008), .003), T(V(0,ry-.0155,.686)))

	# drive: chain, guard
	var c0 := Vector2(BB.z, BB.y); var c1 := Vector2(RZ, R); var r0 := 0.079; var r1 := 0.0365
	var dv := c1-c0; var L := dv.length(); var th := dv.angle(); var be := acos((r0-r1)/L)
	var cp := []
	for i in 23: cp.append(c0 + Vector2.from_angle(th+be + (TAU-2*be)*i/22.0)*r0)
	for i in 15: cp.append(c1 + Vector2.from_angle(th-be + 2*be*i/14.0)*r1)
	cp.append(cp[0])
	var cu := Curve2D.new()
	for p in cp: cu.add_point(p)
	var N := int(round(cu.get_baked_length()/0.0220/2))*2
	for i in N:
		var a := cu.sample_baked(cu.get_baked_length()*i/N); var b := cu.sample_baked(cu.get_baked_length()*(i+1)/N)
		var m := (a+b)/2; var d := b-a; var w := .0084 if i % 2 else .0050
		var bs := Basis(Vector3.RIGHT, Vector3(0, d.x, -d.y).normalized(), Vector3(0, d.y, d.x).normalized())
		var h := V(w, .0098 if i % 2 else .0070, .0232)*0.5; var sec := []
		for z in [-h.z, h.z]: sec.append(PackedVector3Array([V(h.x,h.y,z),V(-h.x,h.y,z),V(-h.x,-h.y,z),V(h.x,-h.y,z)]))
		add("Frame|Chain", "Chain", loft(sec), Transform3D(bs, V(.062, m.y, m.x)))
	# guard follows the outside of the chain: from the rear, along the top run, round the chainring
	var gp := []; var gn := []
	var top0 := c0 + Vector2.from_angle(th+be)*r0; var top1 := c1 + Vector2.from_angle(th+be)*r1
	var nt := Vector2.from_angle(th+be)
	for w in [.80, .74, .5, .25]: gp.append(top0.lerp(top1, w)); gn.append(nt)
	for i in 13:
		var n := Vector2.from_angle(th+be + deg_to_rad(165.0)*i/12.0); gp.append(c0+n*r0); gn.append(n)
	var s1 := []; var s2 := []
	for i in gp.size():
		var e: float = [0.35, 1.0][mini(i, 1)]
		var o: Vector2 = gp[i]+gn[i]*.0165; var q: Vector2 = gp[i]+gn[i]*.0135; var li: Vector2 = gp[i]-gn[i]*(.017*e)
		s1.append(PackedVector3Array([V(.050,q.y,q.x), V(.0785,q.y,q.x), V(.0785,o.y,o.x), V(.050,o.y,o.x)]))
		s2.append(PackedVector3Array([V(.0755,li.y,li.x), V(.0785,li.y,li.x), V(.0785,o.y,o.x), V(.0755,o.y,o.x)]))
	add("Frame|ChainGuard", "Guard", loft(s1)); add("Frame|ChainGuard", "Guard", loft(s2))

	# rear caliper and folded kickstand (left)
	add("Frame|RearBrake", "Black", rbox(V(.030,.036,.052), .006), T(V(-.062,.366,.468), V(-.7,0,0)))
	add("Frame|RearBrake", "Black", tube(curve(V(-.07,.385,.45),V(-.075,.45,.38),V(-.066,.55,.27),V(-.060,.665,.16)), .0026, 6))
	add("Frame|Kickstand", "Black", rbox(V(.030,.030,.040), .005), T(V(-.066,.232,.125)))
	add("Frame|Kickstand", "Black", tube(fil([V(-.068,.222,.115),V(-.092,.212,.165),V(-.108,.232,.44)], .03, 3), .0085, 8))
	add("Frame|Kickstand", "Grip", tube([V(-.1072,.2305,.425),V(-.1095,.234,.462)], .0115, 10))

func crank() -> void:
	sprocket("Crank|Chainring", .062, .0790, .062, 34, .0036, .0035)
	for i in 5:
		var a := TAU*i/5 + PI/2
		add("Crank|Chainring", "Black", tube([V(.066,0,0), V(.0635, sin(a)*.066, cos(a)*.066)], [.0105,.0070], 5))
	add("Crank|Chainring", "Black", cyl(.055,.073,.021,18))
	add("Crank|CrankArms", "Black", cyl(-.094,.094,.0115,14))
	for s in [1.0, -1.0]:
		var secs := []
		for q in [[.020,.0125,.0075],[.0,.0165,.009],[-.03,.0145,.0085],[-.13,.0112,.007],[-CR,.0135,.0075],[-CR-.013,.0095,.006]]:
			var y: float = q[0]; var x: float = s*(.0955+.008*clampf(-y/CR, 0, 1)); var sec := PackedVector3Array()
			for j in 10:
				var a := TAU*j/10
				sec.append(V(x + q[2]*signf(cos(a))*pow(absf(cos(a)), .6), y*s, q[1]*signf(sin(a))*pow(absf(sin(a)), .6)))
			secs.append(sec)
		add("Crank|CrankArms", "Black", loft(secs))
		add("Crank|CrankArms", "Steel", cyl(-.0015,.0015,.008,10,.0005), T(V(s*.1045,0,0)))
		# platform pedal: cage + body + pins
		var c := V(s*.163, -s*CR, 0); var K := "Crank|Pedal"+("Right" if s > 0 else "Left")
		add(K, "Black", tube([V(-s*.056,0,0),V(s*.044,0,0)],.0065,7), T(c))
		for z in [-.043,.043]: add(K, "Pedal", rbox(V(.094,.019,.009), .002), T(c+V(0,0,z)))
		for x in [-.043,.0,.043]: add(K, "Pedal", tube([V(x,0,-.041),V(x,0,.041)], .0075, 4), T(c))
		add(K, "Pedal", rbox(V(.036,.021,.036), .004), T(c))
		for x in [-.03,-.01,.01,.03]:
			for z in [-.043,.043]: add(K, "Steel", tube([c+V(x,-.0115,z), c+V(x,.0115,z)], .0016, 4))

func steering() -> void:
	var K := "Steering|Fork"; var zl := HUBL.z; var lx := .0865
	for s in [1.0, -1.0]:
		var p := []; var rr := []
		for q in [[.106,.013],[.104,.017],[-.054,.0175],[-.055,.0225],[-.106,.0225],[-.110,.0205],[-.30,.0195],[-.445,.0175],[-.470,.0165],[-.4705,.0165]]:
			p.append(V(s*lx, q[0], zl)); rr.append(q[1])
		add(K, "Fork", tube(p, rr, 11))
		add(K, "Fork", cyl(-.014,.014,.021,18,.003), T(V(s*(lx-.001), HUBL.y, zl)))
		add(K, "Black", cyl(-.004,.004,.012,6,.001), T(V(s*(lx+.0165), HUBL.y, zl)))
		add(K, "Black", rbox(V(.014,.036,.030), .003), T(V(s*lx, HUBL.y+.024, zl)))
	add(K, "Steel", cyl(-.08,.08,.0065,10), T(HUBL))
	# crowns: hull of the two leg clamps and the steerer clamp. plate() works in (z,y) extruded over x -> rotate x to y
	var rot := Basis(Vector3.UP, Vector3.RIGHT, Vector3.BACK)   # local x->up, y->right, z->back
	for q in [[.071,.095,.0265,.033],[-.097,-.065,.0285,.038]]:
		var pts := circ(Vector2(zl, lx), q[2], 12); pts.append_array(circ(Vector2(zl, -lx), q[2], 12)); pts.append_array(circ(Vector2(0.004, 0), q[3], 12))
		var hull := Geometry2D.convex_hull(pts); hull.remove_at(hull.size()-1)
		var a: PackedVector3Array; var secs := []
		for e in [[q[0], .0025],[q[0]+.0025, 0.0],[q[1]-.0025, 0.0],[q[1], .0025]]:
			a = PackedVector3Array()
			var cen := Vector2(zl*.5, 0)
			for h in hull:
				var g: Vector2 = h + (cen-h).normalized()*float(e[1]); a.append(V(g.y, e[0], g.x))
			secs.append(a)
		add(K, "Black", loft(secs))
		for s in [1.0, -1.0]: add(K, "Steel", cyl(-.001,.001,.004,8,.0003), T(V(s*(lx-.028), (q[0]+q[1])/2, zl-.026), V(0, PI/2, 0)))
	add(K, "Black", lathe([Vector2(.092,.022),Vector2(.109,.022),Vector2(.111,.019)], 18), axisx(Vector3.ZERO, Vector3.UP))
	# bar clamp
	add("Steering|Handlebar", "Black", rbox(V(.066,.040,.040), .006), T(V(0,.120,-.026)))
	add("Steering|Handlebar", "Black", rbox(V(.060,.036,.042), .008), T(V(0,.140,-.030)))
	for x in [-.021,.021]:
		for z in [-.015,.015]: add("Steering|Handlebar", "Steel", tube([V(x,.157,z-.030),V(x,.160,z-.030)], .0035, 6))
	# bar
	var half := [V(.0,.140,-.030), V(.080,.143,-.030), BEND, BEND_END]
	var pr := fil(half, [.055,.050], 6); var pl := mir(pr, -1.0); pl.reverse(); pl.pop_back()
	add("Steering|Handlebar", "Bar", tube(pl+pr, .0115, 10))
	add("Steering|Handlebar", "Bar", tube([V(-.100,.272,-.041), V(.100,.272,-.041)], .0095, 8))
	add("Steering|Handlebar", "Leather", lathe([Vector2(-.068,.012),Vector2(-.065,.0165),Vector2(.065,.0165),Vector2(.068,.012)], 12), T(V(0,.272,-.041)))
	for s in [1.0, -1.0]:
		var a: Vector3 = BEND*V(s,1,1); var b: Vector3 = BEND_END*V(s,1,1); var d := (b-a).normalized()
		var at := func(x: float) -> Vector3: return a.lerp(b, (x-.108)/.262)
		# grip with rubber rings
		var g := [Vector2(-.064,.0145),Vector2(-.063,.0205),Vector2(-.058,.0205),Vector2(-.057,.0165)]
		for i in 5:
			var x := -.054 + i*.0225; g.append_array([Vector2(x,.0178),Vector2(x+.0165,.0178),Vector2(x+.0195,.0160)])
		g.append_array([Vector2(.058,.0185),Vector2(.063,.0185),Vector2(.065,.0145)])
		var gc: Vector3 = at.call(.3040)
		add("Steering|Grips", "Grip", lathe(g, 11), axisx(gc, d))
		# brake lever + perch
		var pc: Vector3 = at.call(.222); var ax := axisx(pc, d)
		add("Steering|Levers", "Black", cyl(-.010,.010,.0175,14), ax)
		add("Steering|Levers", "Black", rbox(V(.040,.020,.030), .005), Transform3D(ax.basis, pc + V(s*.002,-.010,-.022)))
		add("Steering|Levers", "Black", tube(fil([pc+V(s*.004,-.012,-.030), pc+V(s*.028,-.016,-.052), pc+V(s*.075,-.016,-.052), pc+V(s*.128,-.018,-.040)], .02, 4), [.007,.0065,.006,.0058,.0056,.0055,.0054,.0054,.0054,.0056,.006,.0065], 6))
		add("Steering|Levers", "Black", rbox(V(.022,.026,.030), .005), Transform3D(ax.basis, at.call(.190) + V(0,.012,-.004)))
	# small display on the left, next to the grip
	add("Steering|Levers", "Black", rbox(V(.040,.012,.034), .004), T(V(-.155,.357,-.036), V(.35,0,0)))
	add("Steering|Levers", "Screen", rbox(V(.031,.002,.025), .0008), T(V(-.155,.3628,-.0339), V(.35,0,0)))
	# cables looping in front of the bars
	var C := "Steering|Cables"
	for q in [[V(.208,.320,-.066),V(.08,.31,-.18),V(-.03,.18,-.13),V(-.026,.035,-.040)], [V(-.208,.320,-.066),V(-.09,.30,-.17),V(-.080,.12,-.115),V(-.066,-.05,-.072)],
			[V(.188,.330,-.056),V(.14,.19,-.16),V(.03,.13,-.11),V(.022,.050,-.036)], [V(-.188,.336,-.056),V(-.05,.22,-.18),V(.03,.15,-.10),V(.030,.050,-.034)]]:
		add(C, "Cable", tube(curve(q[0],q[1],q[2],q[3],11), .0027, 4))
	add(C, "Cable", tube([V(-.066,-.05,-.072),V(-.082,-.12,-.062),V(-.086,-.32,-.058),V(-.078,-.40,-.036)], .0027, 4))
	# front caliper behind the left leg
	add("Steering|FrontBrake", "Black", rbox(V(.030,.052,.034), .006), T(V(-.060,-.411,.012), V(-.35,0,0)))
	add("Steering|FrontBrake", "Black", rbox(V(.014,.050,.030), .003), T(V(-.080,-.407,-.006)))
	# headlight on the crown
	var hb := axisx(V(0,.004,-.100), V(0,-.36,-1))
	add("Steering|Headlight", "Black", lathe([Vector2(-.034,.012),Vector2(-.030,.026),Vector2(-.018,.040),Vector2(.0,.0475),Vector2(.026,.0490),Vector2(.029,.0475),Vector2(.029,.0425),Vector2(.022,.0415)], 20), hb)
	add("Steering|Headlight", "Lens", lathe([Vector2(.020,.041),Vector2(.024,.0405),Vector2(.028,.028),Vector2(.030,.012),Vector2(.0305,.002)], 20), hb)
	add("Steering|Headlight", "Steel", lathe([Vector2(.0265,.0425),Vector2(.0300,.0425),Vector2(.0300,.0455),Vector2(.0265,.0455)], 20, true), hb)
	add("Steering|Headlight", "Black", rbox(V(.030,.020,.075), .004), T(V(0,-.036,-.066), V(.35,0,0)))
	add("Steering|Headlight", "Black", rbox(V(.030,.040,.012), .003), T(V(0,-.060,-.050)))

func node(path: String, n: Node3D, parent: String, nm: String, pos: Vector3, basis := Basis.IDENTITY) -> void:
	n.name = nm; n.transform = Transform3D(basis, pos)
	(rt if parent == "" else nodes[parent]).add_child(n); n.owner = rt; nodes[path] = n

func _init() -> void:
	mat("Paint", Color(.310,.455,.560), .34, .15).clearcoat_enabled = true
	M.Paint.clearcoat = .5; M.Paint.clearcoat_roughness = .2
	mat("Black", Color(.045,.045,.048), .45, .2); mat("Fork", Color(.040,.041,.048), .30, .35); mat("Bar", Color(.040,.040,.043), .32, .3)
	mat("Rim", Color(.035,.035,.038), .33, .3); mat("RimHole", Color(.085,.085,.085), .9); mat("Spoke", Color(.06,.06,.065), .35, .6)
	mat("Steel", Color(.60,.61,.63), .32, .9); mat("Disc", Color(.50,.50,.52), .35, .85); mat("Chain", Color(.24,.23,.22), .42, .8)
	mat("Leather", Color(.040,.040,.043), .48); mat("Seam", Color(.085,.085,.09), .6); mat("Pod", Color(.055,.055,.058), .55)
	mat("Guard", Color(.05,.05,.053), .5); mat("Grip", Color(.055,.055,.055), .85); mat("Pedal", Color(.06,.06,.063), .6); mat("Cable", Color(.03,.03,.03), .5)
	mat("Decal", Color(.02,.02,.022), .5); mat("Screen", Color(.02,.03,.04), .1)
	var l := mat("Lens", Color(.93,.94,.90), .08, .1); l.emission_enabled = true; l.emission = Color(1,.96,.85); l.emission_energy_multiplier = .35
	var tl := mat("TailLight", Color(.65,.02,.02), .2); tl.emission_enabled = true; tl.emission = Color(1,.03,.02); tl.emission_energy_multiplier = .5
	tyre_textures(mat("Tyre", Color.WHITE, .92))
	rt = Node3D.new(); rt.name = "Fatbike"
	node("Frame", Node3D.new(), "", "Frame", Vector3.ZERO)
	node("RearWheel", Node3D.new(), "", "RearWheel", V(0, R, RZ))
	node("Steering", Node3D.new(), "", "Steering", ORG, Basis(Vector3.RIGHT, HEAD))
	node("FrontWheel", Node3D.new(), "Steering", "FrontWheel", Vector3.ZERO)
	nodes.FrontWheel.transform = nodes.Steering.transform.affine_inverse() * Transform3D(Basis.IDENTITY, V(0, R, -RZ))
	print("front hub local ", nodes.FrontWheel.position, " wanted ", HUBL)
	node("Crank", Node3D.new(), "", "Crank", BB)
	var gm := BEND.lerp(BEND_END, (.3040-.108)/.262)
	node("GripLeft", Marker3D.new(), "Steering", "GripLeft", gm*V(-1,1,1)); node("GripRight", Marker3D.new(), "Steering", "GripRight", gm)
	node("PedalLeft", Marker3D.new(), "Crank", "PedalLeft", V(-.163, CR+.0115, 0)); node("PedalRight", Marker3D.new(), "Crank", "PedalRight", V(.163, -CR+.0115, 0))
	node("SeatPoint", Marker3D.new(), "", "SeatPoint", V(0, seat_top(.27), .27))
	node("FoodPoint", Marker3D.new(), "", "FoodPoint", V(0, .729, .590))
	frame(); wheel("RearWheel", false); wheel("FrontWheel", true); crank(); steering()
	var total := 0
	for key in B:
		var sp: PackedStringArray = key.split("|")
		var mesh := ArrayMesh.new(); mesh.resource_name = sp[1]; var cnt := 0
		for mt in B[key]:
			var a := bake(B[key][mt], 20.0 if mt == "Pod" else 48.0)
			var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in a[0].size():
				st.set_normal(a[1][i])
				if mt == "Tyre": st.set_uv(a[2][i])
				st.add_vertex(a[0][i])
			for i in a[3]: st.add_index(i)
			if mt == "Tyre": st.generate_tangents()
			st.set_material(M[mt]); st.commit(mesh); mesh.surface_set_name(mesh.get_surface_count()-1, mt); cnt += a[3].size()/3
		var mi := MeshInstance3D.new(); mi.mesh = mesh
		var nm: String = sp[1]
		if sp[0] == "Crank" and nm.begins_with("Pedal"): nm += "Mesh"
		mi.name = nm; nodes[sp[0]].add_child(mi); mi.owner = rt; total += cnt
		print("%-28s %6d" % [key, cnt])
	print("TRIANGLES ", total)
	var ps := PackedScene.new(); ps.pack(rt)
	print("save ", ResourceSaver.save(ps, OUT), " bytes ", FileAccess.get_file_as_bytes(OUT).size())
	rt.free(); quit()
