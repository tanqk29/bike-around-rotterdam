extends SceneTree
## Turns the Microsoft Rocketbox people (FBX files) into people for this game.
## Every person becomes: a body with a skeleton (for you and the people you talk to),
## and two light bodies plus a "moves" picture (for the crowd, see people/human.gdshaderinc).
## Run: godot --headless --path . --script tools/people/build_people.gd -- <folder with the downloads>

const OUT := "res://people/looks/"
const WALK := 32 ## Pictures of one full step, left and right.
const STAND := 50 ## Pictures of one standing move, 10 per second.
const RIGHT_ARM := ["R Clavicle", "R UpperArm", "R Forearm", "R Hand", "R Finger"]
## Everybody can: walk, walk with an umbrella, stand, look at a phone, wait with an umbrella, talk.
const STANDING := ["idle_neutral", "cell_phone_textmessage", "umbrella", "gestic_talk_neutral_01"]
const HOLDING := "cell_phone_textmessage" ## In this move the right hand holds something up: a phone, or an umbrella.

var folder := ""
var moves := {} # Name of an animation file -> its skeleton and its movement.


func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	var chosen := OS.get_cmdline_user_args().slice(1) # Name one or more people to do only those.
	for look in DirAccess.get_directories_at(folder + "/small"):
		if chosen.is_empty() or look in chosen: await _build(look)
	quit()


func _load(path: String) -> Node:
	var file := FBXDocument.new(); var state := FBXState.new()
	file.append_from_file(path, state); return file.generate_scene(state)


func _move(name: String) -> Dictionary:
	if not moves.has(name):
		var kind := "xy" if "walk" in name else "static"
		var scene := _load("%s/Assets/Animations/all_animations_max_motextr_%s/%s.max.fbx" % [folder, kind, name])
		var film: Animation = scene.find_children("*", "AnimationPlayer", true, false)[0].get_animation("Take 001")
		var tracks := {}
		for i in film.get_track_count(): tracks["%s %d" % [film.track_get_path(i).get_concatenated_subnames(), film.track_get_type(i)]] = i
		moves[name] = {bones = scene.find_children("*", "Skeleton3D", true, false)[0], film = film, tracks = tracks}
	return moves[name]


## Puts the skeleton in the pose of an animation. "only" limits it to some bones.
func _pose(bones: Skeleton3D, move: Dictionary, time: float, only: Array = []) -> void:
	var from: Skeleton3D = move.bones
	for i in bones.get_bone_count():
		var bone := String(bones.get_bone_name(i)); var other := from.find_bone(bone)
		if other < 0 or (only and not only.any(func(o: String) -> bool: return o in bone)) or "Eye" in bone or "Mouth" in bone or "Jaw" in bone or "Lip" in bone: continue
		var track: int = move.tracks.get("%s %d" % [bone, Animation.TYPE_ROTATION_3D], -1)
		bones.set_bone_pose_rotation(i, move.film.rotation_track_interpolate(track, time) if track >= 0 else from.get_bone_rest(other).basis.get_rotation_quaternion())
		if i == 0:
			var scale := bones.get_bone_rest(0).origin.y / from.get_bone_rest(other).origin.y
			track = move.tracks.get("%s %d" % [bone, Animation.TYPE_POSITION_3D], -1)
			var at: Vector3 = move.film.position_track_interpolate(track, time) if track >= 0 else from.get_bone_rest(other).origin
			bones.set_bone_pose_position(0, at * scale)


func _build(look: String) -> void:
	var path := ""
	for group in DirAccess.get_directories_at(folder + "/Assets/Avatars"):
		if FileAccess.file_exists("%s/Assets/Avatars/%s/%s/Export/%s.fbx" % [folder, group, look, look]): path = "%s/Assets/Avatars/%s/%s/Export/%s.fbx" % [folder, group, look, look]
	var scene := _load(path); var bones: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]; var body: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	get_root().add_child(scene); await process_frame; await process_frame # A skeleton only moves in a running scene.
	DirAccess.make_dir_recursive_absolute(OUT + look)
	var materials := {}
	for part in ["body", "head", "opacity"]:
		if FileAccess.file_exists("%s/small/%s/%s_color.webp" % [folder, look, part]): materials[part] = _material(look, part)
	# The file keeps every bone in its own space. Put the whole body in one space: standing at 0, 0, 0.
	var stand: Array[Transform3D] = []; var number: Array[int] = []
	for i in body.skin.get_bind_count():
		var bone := bones.find_bone(body.skin.get_bind_name(i)) if body.skin.get_bind_name(i) else body.skin.get_bind_bone(i)
		number.append(bone); stand.append(bones.get_bone_global_rest(bone) * body.skin.get_bind_pose(i))
	var turn := Basis(Vector3.UP, PI) # The files look the other way.
	var root := Node3D.new(); root.name = look; var rig := Skeleton3D.new(); rig.name = "Bones"; rig.basis = turn; root.add_child(rig); rig.owner = root
	for i in bones.get_bone_count(): rig.add_bone(bones.get_bone_name(i))
	for i in bones.get_bone_count(): rig.set_bone_parent(i, bones.get_bone_parent(i)); rig.set_bone_rest(i, bones.get_bone_rest(i)); rig.set_bone_pose(i, bones.get_bone_rest(i))
	var near := ArrayMesh.new(); var far := ArrayMesh.new(); var count := [0, 0]
	for s in body.mesh.get_surface_count():
		var part: String = ["body", "head", "opacity"].filter(func(o: String) -> bool: return o in body.mesh.surface_get_name(s).to_lower())[0]; var a: Array = body.mesh.surface_get_arrays(s); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var t: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
		var b: PackedInt32Array = a[Mesh.ARRAY_BONES]; var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]; var which := PackedByteArray(); var how_much := PackedByteArray()
		for i in v.size():
			var m := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO); var all := 0.0
			for k in 4:
				var f := w[i * 4 + k]; var q := stand[b[i * 4 + k]]; all += f
				m.basis.x += q.basis.x * f; m.basis.y += q.basis.y * f; m.basis.z += q.basis.z * f; m.origin += q.origin * f
				b[i * 4 + k] = number[b[i * 4 + k]]; which.append(b[i * 4 + k]); how_much.append(roundi(f * 255.0))
			v[i] = m * v[i]; n[i] = (m.basis * n[i]).normalized(); var g := (m.basis * Vector3(t[i * 4], t[i * 4 + 1], t[i * 4 + 2])).normalized(); t[i * 4] = g.x; t[i * 4 + 1] = g.y; t[i * 4 + 2] = g.z
		var c := []; c.resize(Mesh.ARRAY_MAX); c[Mesh.ARRAY_VERTEX] = v; c[Mesh.ARRAY_NORMAL] = n; c[Mesh.ARRAY_TANGENT] = t; c[Mesh.ARRAY_TEX_UV] = a[Mesh.ARRAY_TEX_UV]; c[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
		var with_bones := c.duplicate(); with_bones[Mesh.ARRAY_BONES] = b; with_bones[Mesh.ARRAY_WEIGHTS] = w
		var one := ArrayMesh.new(); one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, with_bones); one.surface_set_material(0, materials[part][0])
		var skin := Skin.new()
		for i in bones.get_bone_count(): skin.add_bind(i, bones.get_bone_global_rest(i).affine_inverse())
		var shown := MeshInstance3D.new(); shown.name = part.capitalize(); shown.mesh = one; shown.skin = skin; rig.add_child(shown); shown.owner = root; shown.skeleton = NodePath("..")
		c[Mesh.ARRAY_CUSTOM0] = which; c[Mesh.ARRAY_CUSTOM1] = how_much
		var kind := (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
		near.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, c, [], {}, kind); near.surface_set_material(near.get_surface_count() - 1, materials[part][1])
		var small := _simpler(c, 0.16 if part != "opacity" else 0.5); far.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, small, [], {}, kind); far.surface_set_material(far.get_surface_count() - 1, materials[part][1])
		count[0] += c[Mesh.ARRAY_INDEX].size() / 3; count[1] += small[Mesh.ARRAY_INDEX].size() / 3
	var pack := PackedScene.new(); pack.pack(root); ResourceSaver.save(pack, OUT + look + "/body.scn", ResourceSaver.FLAG_COMPRESS)
	# The moves: for every picture (row) and bone (3 dots) where that bone is.
	var sex := "f_" if "Female" in look else "m_"; var rows: Array[PackedFloat32Array] = []; var hand := Vector3.ZERO
	var walk := _move(sex + "walk_neutral"); var long: float = walk.film.length; var step: float = walk.film.position_track_interpolate(walk.tracks["Bip01 %d" % Animation.TYPE_POSITION_3D], long).z * bones.get_bone_rest(0).origin.y / walk.bones.get_bone_rest(0).origin.y
	for umbrella in 2:
		for i in WALK:
			_pose(bones, walk, long * i / WALK)
			if umbrella: _pose(bones, _move(sex + HOLDING), 2.0, RIGHT_ARM)
			var at := bones.get_bone_pose_position(0); at.z -= step * i / WALK; bones.set_bone_pose_position(0, at)
			rows.append(_row(bones, turn))
	for name: String in STANDING:
		for i in STAND: # The last second slides back to the beginning, so it can go round.
			_stand(bones, sex, name, 2.0 + i / 10.0); var now := _row(bones, turn)
			if name == HOLDING: hand += turn * bones.get_bone_global_pose(bones.find_bone("Bip01 R Finger1")).origin / STAND
			if i >= STAND - 10:
				_stand(bones, sex, name, 2.0 + (i - STAND) / 10.0); var before := _row(bones, turn); var f := (i - STAND + 10) / 10.0
				for k in now.size(): now[k] = lerpf(now[k], before[k], f)
			rows.append(now)
	var bytes := PackedByteArray()
	for r in rows: bytes.append_array(r.to_byte_array())
	var picture := Image.create_from_data(bones.get_bone_count() * 3, rows.size(), false, Image.FORMAT_RGBAF, bytes); picture.convert(Image.FORMAT_RGBAH)
	var film := ImageTexture.create_from_image(picture); ResourceSaver.save(film, OUT + look + "/moves.res", ResourceSaver.FLAG_COMPRESS); film.take_over_path(OUT + look + "/moves.res")
	for part in materials: materials[part][1].set_shader_parameter("moves", film)
	for m: ArrayMesh in [near, far]: m.set_meta("step", step); m.set_meta("hand", hand); m.custom_aabb = AABB(Vector3(-1, 0, -1), Vector3(2, 2.2, 2))
	ResourceSaver.save(near, OUT + look + "/near.res", ResourceSaver.FLAG_COMPRESS); ResourceSaver.save(far, OUT + look + "/far.res", ResourceSaver.FLAG_COMPRESS)
	scene.queue_free()
	print(look, ": ", count[0], " triangles, far ", count[1], ", step %.2f m, hand %s" % [step, hand.snapped(Vector3.ONE * 0.01)])


func _stand(bones: Skeleton3D, sex: String, name: String, time: float) -> void:
	var calm := sex + ("idle_neutral_02" if sex == "f_" else "idle_neutral_01")
	_pose(bones, _move(calm if name in ["idle_neutral", "umbrella"] else sex + name), time)
	if name == "umbrella": _pose(bones, _move(sex + HOLDING), 2.0, RIGHT_ARM)


func _row(bones: Skeleton3D, turn: Basis) -> PackedFloat32Array:
	var row := PackedFloat32Array(); var t := Transform3D(turn, Vector3.ZERO)
	for i in bones.get_bone_count():
		var m := t * bones.get_bone_global_pose(i) * bones.get_bone_global_rest(i).affine_inverse()
		row.append_array([m.basis.x.x, m.basis.y.x, m.basis.z.x, m.origin.x, m.basis.x.y, m.basis.y.y, m.basis.z.y, m.origin.y, m.basis.x.z, m.basis.y.z, m.basis.z.z, m.origin.z])
	return row


## The same shape with fewer triangles. "keep" = which part of them stays.
func _simpler(a: Array, keep: float) -> Array:
	var m := ImporterMesh.new(); m.add_surface(Mesh.PRIMITIVE_TRIANGLES, a.slice(0, Mesh.ARRAY_CUSTOM0) + [null, null, null, null, null, null, a[Mesh.ARRAY_INDEX]]); m.generate_lods(60, 25, [])
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var best := index
	for i in m.get_surface_lod_count(0):
		var now := m.get_surface_lod_indices(0, i)
		if now.size() >= index.size() * keep * 0.6: best = now
	var out := []; out.resize(Mesh.ARRAY_MAX); var new_number := {}; var order: Array[int] = []; var list := PackedInt32Array()
	for i in best:
		if not new_number.has(i): new_number[i] = order.size(); order.append(i)
		list.append(new_number[i])
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1]:
		var size: int = a[k].size() / a[Mesh.ARRAY_VERTEX].size(); var short: Variant = a[k].slice(0, 0)
		for i in order: short.append_array(a[k].slice(i * size, i * size + size))
		out[k] = short
	out[Mesh.ARRAY_INDEX] = list; return out


## Two materials for each part: with a skeleton, and for the crowd.
func _material(look: String, part: String) -> Array[ShaderMaterial]:
	var both: Array[ShaderMaterial] = []
	for crowd in [false, true]:
		var m := ShaderMaterial.new(); m.shader = load("res://people/human_hair.gdshader" if part == "opacity" else "res://people/human.gdshader")
		m.set_shader_parameter("color", load(OUT + look + "/" + part + "_color.webp")); m.set_shader_parameter("crowd", crowd); m.set_shader_parameter("clothes", part == "body")
		if part != "opacity": m.set_shader_parameter("bumps", load(OUT + look + "/" + part + "_normal.webp"))
		both.append(m)
	return both
