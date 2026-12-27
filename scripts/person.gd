class_name Person
extends Node3D
## A real-looking human who can take any pose. Used for you, customers and shop owners.
##
## You only say where the hips, neck, hands and ankles are. The elbows and knees
## then find their own place: that is called inverse kinematics (IK). The invisible
## parts in _parts get that pose, and the skeleton of the body follows them.
## fall_over() turns the body into a ragdoll: loose parts that physics moves.

## One of the folders in people/looks.
@export var look := "Male_Adult_07"
## How far the collar reaches from the middle of the neck, in metres.
@export_range(0.05, 0.25, 0.01) var collar_size := 0.14

## Name of a body part -> which bone it moves.
const BONES := {Torso = "Bip01", Head = "Bip01 Head",
		UpperArmLeft = "Bip01 L UpperArm", ForearmLeft = "Bip01 L Forearm", ThighLeft = "Bip01 L Thigh", ShinLeft = "Bip01 L Calf", FootLeft = "Bip01 L Foot",
		UpperArmRight = "Bip01 R UpperArm", ForearmRight = "Bip01 R Forearm", ThighRight = "Bip01 R Thigh", ShinRight = "Bip01 R Calf", FootRight = "Bip01 R Foot"}
const HEAD_UP := Vector3(0, 0.16, -0.02) ## From the neck to the middle of the head.

## These are measured from the skeleton, in metres.
var torso := 0.62
var upper_arm := 0.29
var forearm := 0.27
var thigh := 0.4
var shin := 0.4

## Body part name -> an invisible Node3D. Limbs point along their own Y axis.
var _parts := {}
var _bones: Skeleton3D
var _open_body: ArrayMesh ## The normal body, and the same one with its collar pulled shut.
var _closed_body: ArrayMesh
var _fits := {} ## Body part name -> how its bone sits in that part.
var _joints := {} ## Where shoulders and hips are, compared to the torso.
var _hands := {} ## "Left" or "Right" -> Transform3D of a hand that holds something.
var _ragdoll: Node3D
var _falling := {} ## Body part name -> its loose body, while falling.


func _ready() -> void:
	_build_body()


## Puts on another body, for example for the next customer.
func change_look(new_look: String) -> void:
	look = new_look
	_bones.get_parent().free()
	for part: String in _parts:
		_parts[part].free()
	_parts.clear()
	_open_body = null
	_build_body()


func _process(_delta: float) -> void:
	if _ragdoll:
		_follow(func(part: String) -> Transform3D: return global_transform.affine_inverse() * (_falling[part] as Node3D).get_global_transform_interpolated())


## All positions are relative to this node.
func pose(hips: Vector3, neck: Vector3, hand_left: Vector3, hand_right: Vector3,
		ankle_left: Vector3, ankle_right: Vector3) -> void:
	_place_between("Torso", hips, neck, Vector3.FORWARD)
	_parts["Head"].transform = Transform3D(Basis.IDENTITY, neck + HEAD_UP)
	var body: Transform3D = _parts["Torso"].transform
	for end: String in ["Left", "Right"]:
		var side := -1.0 if end == "Left" else 1.0
		var hand := hand_left if side < 0.0 else hand_right
		var ankle := ankle_left if side < 0.0 else ankle_right

		var shoulder: Vector3 = body * _joints["Shoulder" + end]
		var arm := _bend(shoulder, hand, upper_arm, forearm, Vector3(side * 0.7, -1.0, 0.35))
		_place_between("UpperArm" + end, shoulder, arm[0], arm[2])
		_place_between("Forearm" + end, arm[0], arm[1], arm[2])

		var hip: Vector3 = body * _joints["Hip" + end]
		var leg := _bend(hip, ankle, thigh, shin, Vector3(side * 0.12, 0.25, -1.0))
		_place_between("Thigh" + end, hip, leg[0], leg[2])
		_place_between("Shin" + end, leg[0], leg[1], leg[2])
		_parts["Foot" + end].transform = Transform3D(Basis.IDENTITY, leg[1])
	_follow(func(part: String) -> Transform3D: return _parts[part].transform)


## Stands relaxed. "hands" are optional: left and right.
func stand(breath := 0.0, hand_left := Vector3(-0.27, 0.86, -0.06), hand_right := Vector3(0.27, 0.86, -0.06)) -> void:
	var hips := Vector3(0, thigh + shin + 0.095, 0)
	pose(hips, hips + Vector3(0, torso + breath, 0.01), hand_left, hand_right, Vector3(-0.12, 0.1, 0.01), Vector3(0.12, 0.1, 0.01))


## Lets go of everything and tumbles, starting with the given speed.
func fall_over(start_velocity: Vector3) -> void:
	stand_up()
	_hands.clear()
	_ragdoll = Node3D.new()
	_ragdoll.top_level = true
	add_child(_ragdoll)
	_ragdoll.global_transform = Transform3D.IDENTITY

	_falling = {}
	for part_name: String in _parts:
		var part: Node3D = _parts[part_name]
		var body := RigidBody3D.new()
		body.collision_layer = 4
		body.collision_mask = 1 # Hits the world, but not the bike or itself.
		body.mass = 30.0 if part_name == "Torso" else 5.0
		body.linear_damp = 0.3
		body.angular_damp = 4.0
		body.continuous_cd = true # Fast parts may not fly through a thin wall.
		_ragdoll.add_child(body)
		body.global_transform = part.global_transform.orthonormalized()
		body.linear_velocity = start_velocity
		var collision := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = part.get_meta("radius")
		capsule.height = maxf(part.get_meta("length"), capsule.radius * 2.0)
		collision.shape = capsule
		body.add_child(collision)
		_falling[part_name] = body

	_join("Torso", "Head", 0.5)
	for end: String in ["Left", "Right"]:
		_join("Torso", "UpperArm" + end, -0.5)
		_join("UpperArm" + end, "Forearm" + end, -0.5)
		_join("Torso", "Thigh" + end, -0.5)
		_join("Thigh" + end, "Shin" + end, -0.5)
		_join("Shin" + end, "Foot" + end, 0.0)


## Ends the ragdoll: from now on pose() decides again.
func stand_up() -> void:
	if _ragdoll:
		_ragdoll.queue_free()
		_ragdoll = null


## Hides the head, because your eyes are inside it. Its shadow stays.
func hide_head(hidden: bool) -> void:
	for piece: String in ["Head", "Opacity"]:
		if _bones.has_node(piece):
			(_bones.get_node(piece) as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if hidden else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## For your own body: pulls the collar shut, like a bag with a string. Without a head you would
## look into it. Also leaves out what is closer to your eyes than "distance", in metres.
## 0 = a normal body, for everybody who looks at you from outside.
func close_collar(distance: float) -> void:
	for shown: MeshInstance3D in _bones.find_children("*", "MeshInstance3D"):
		shown.set_instance_shader_parameter("cut_near", distance)
	var body := _bones.get_node("Body") as MeshInstance3D
	if _open_body == null:
		_open_body = body.mesh
		_closed_body = _with_closed_collar(body.mesh)
	body.mesh = _closed_body if distance > 0.0 else _open_body


func _with_closed_collar(open: ArrayMesh) -> ArrayMesh:
	var shape := open.surface_get_arrays(0)
	var points: PackedVector3Array = shape[Mesh.ARRAY_VERTEX]
	var neck := _bones.basis * _bones.get_bone_global_rest(_bones.find_bone("Bip01 Neck")).origin
	for i in points.size():
		var from_neck := _bones.basis * points[i] - neck
		if from_neck.y > -0.09 and Vector2(from_neck.x, from_neck.z).length() < collar_size:
			points[i] = _bones.basis.inverse() * (neck + Vector3(from_neck.x * 0.05, -0.1, from_neck.z * 0.05))
	shape[Mesh.ARRAY_VERTEX] = points
	var closed := ArrayMesh.new()
	closed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shape)
	closed.surface_set_material(0, open.surface_get_material(0))
	return closed


## Bends all fingers. 0 = straight, 1 = a fist around a handlebar.
func curl_fingers(how_much: float) -> void:
	for side: String in ["L", "R"]:
		var axes := _hand_axes(side)
		for finger in 5:
			for joint in 3:
				var number := _bones.find_bone("Bip01 %s Finger%d%s" % [side, finger, ["", "1", "2"][joint]])
				var angle: float = [1.05, 1.3, 0.7][joint] * how_much
				var axis: Vector3 = axes[0].cross(axes[2])
				if finger == 0: # The thumb goes the other way round the bar: into the palm, and forward.
					angle = [0.75, 0.5, 0.5][joint] * how_much
					axis = ((axes[2] - axes[0] * 0.8) * (1.0 if side == "R" else -1.0)).normalized()
				var parent := _bones.get_bone_global_rest(_bones.get_bone_parent(number)).basis
				_bones.set_bone_pose_rotation(number, (parent.inverse() * Basis(axis, angle) * _bones.get_bone_global_rest(number).basis).get_rotation_quaternion())


## Finds the elbow or knee. Knowing the lengths of both bones and how far away the
## hand is, there is one triangle that fits; "toward" says which way it points.
## Returns the joint, the end (closer if out of reach), and which way the joint points.
func _bend(start: Vector3, end: Vector3, first: float, second: float, toward: Vector3) -> Array[Vector3]:
	var direction := start.direction_to(end)
	var distance := clampf(start.distance_to(end), absf(first - second) + 0.01, first + second - 0.005)
	var along := (first * first - second * second + distance * distance) / (2.0 * distance)
	var aside := sqrt(maxf(first * first - along * along, 0.0))
	var aside_direction := (toward - direction * toward.dot(direction)).normalized()
	return [start + direction * along + aside_direction * aside, start + direction * distance, aside_direction]


## Puts a body part between two points, with its Y axis along the bone. "toward" is the
## way the knee or elbow points: that decides how the limb is turned around its own axis.
func _place_between(part_name: String, from: Vector3, to: Vector3, toward: Vector3) -> void:
	_parts[part_name].transform = _between(from, to, toward)


func _between(from: Vector3, to: Vector3, toward: Vector3) -> Transform3D:
	var y := from.direction_to(to)
	var x := toward.cross(y).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), (from + to) / 2.0)


## Moves the bones to the body parts. "where" gives the place of a part.
func _follow(where: Callable) -> void:
	var to_bones := _bones.transform.affine_inverse()
	for part: String in BONES: # From the middle of the body outwards.
		_bones.set_bone_global_pose(_bones.find_bone(BONES[part]), to_bones * (where.call(part) as Transform3D) * _fits[part])
	for end: String in _hands:
		var side := end[0]
		var place: Transform3D = to_bones * _hands[end]
		var hand := _bones.find_bone("Bip01 %s Hand" % side)
		# The lower arm turns half along with the hand, like in a real arm.
		var arm := _bones.find_bone("Bip01 %s Forearm" % side)
		var now := _bones.get_bone_global_pose(arm)
		var along := now.origin.direction_to(_bones.get_bone_global_pose(hand).origin)
		var turn := (place.basis * _bones.get_bone_global_pose(hand).basis.inverse()).get_rotation_quaternion()
		var twist := Quaternion(along.x * along.dot(Vector3(turn.x, turn.y, turn.z)), along.y * along.dot(Vector3(turn.x, turn.y, turn.z)), along.z * along.dot(Vector3(turn.x, turn.y, turn.z)), turn.w).normalized()
		now.basis = Basis(Quaternion.IDENTITY.slerp(twist, 0.5)) * now.basis
		_bones.set_bone_global_pose(arm, now)
		_bones.set_bone_global_pose(hand, place)


## Connects two ragdoll parts where they meet. "end" is which end of the second
## part: -0.5 = its start, 0 = its middle, 0.5 = the end of the first part instead.
## The neck is stiffer than the rest, so the head does not fold away under the body.
func _join(first: String, second: String, end: float) -> void:
	var joint: Joint3D = ConeTwistJoint3D.new() if second == "Head" else PinJoint3D.new()
	if joint is ConeTwistJoint3D:
		joint.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, 0.4)
		joint.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, 0.4)
	_ragdoll.add_child(joint)
	var part: Node3D = _parts[first] if end > 0.0 else _parts[second]
	joint.global_position = part.to_global(Vector3(0, part.get_meta("length") * end, 0))
	joint.node_a = joint.get_path_to(_falling[first])
	joint.node_b = joint.get_path_to(_falling[second])


## Where a bone is when the body stands with its arms out, seen from this node.
func _rest(bone: String) -> Transform3D:
	return _bones.transform * _bones.get_bone_global_rest(_bones.find_bone(bone))


## Three directions of a hand, seen from the skeleton: to the fingers, to the index finger, and out of the palm.
func _hand_axes(side: String) -> Array[Vector3]:
	var at := func(bone: String) -> Vector3: return _bones.get_bone_global_rest(_bones.find_bone("Bip01 %s %s" % [side, bone])).origin
	var fingers: Vector3 = (at.call("Finger2") as Vector3) - (at.call("Hand") as Vector3)
	fingers = fingers.normalized()
	var across: Vector3 = (at.call("Finger1") as Vector3) - (at.call("Finger4") as Vector3)
	across = (across - fingers * across.dot(fingers)).normalized()
	return [fingers, across, across.cross(fingers) if side == "R" else fingers.cross(across)]


func _build_body() -> void:
	var body: Node3D = (load("res://people/looks/%s/body.scn" % look) as PackedScene).instantiate()
	add_child(body)
	_bones = body.get_node("Bones")
	var hips := (_rest(BONES.ThighLeft).origin + _rest(BONES.ThighRight).origin) / 2.0
	var neck := _rest("Bip01 Neck").origin
	torso = hips.distance_to(neck)
	var middle := _between(hips, neck, Vector3.FORWARD)
	_add_part("Torso", middle, torso, 0.13)
	_add_part("Head", Transform3D(Basis.IDENTITY, neck + HEAD_UP), 0.24, 0.1)
	for end: String in ["Left", "Right"]:
		var joint := {}
		for part: String in ["UpperArm", "Forearm", "Thigh", "Shin", "Foot"]:
			joint[part] = _rest(BONES[part + end]).origin
		joint["Hand"] = _rest("Bip01 %s Hand" % end[0]).origin
		upper_arm = joint.UpperArm.distance_to(joint.Forearm)
		forearm = joint.Forearm.distance_to(joint.Hand)
		thigh = joint.Thigh.distance_to(joint.Shin)
		shin = joint.Shin.distance_to(joint.Foot)
		_joints["Shoulder" + end] = middle.affine_inverse() * joint.UpperArm
		_joints["Hip" + end] = middle.affine_inverse() * joint.Thigh
		var elbow: Vector3 = joint.Forearm - joint.UpperArm.lerp(joint.Hand, upper_arm / (upper_arm + forearm))
		_add_part("UpperArm" + end, _between(joint.UpperArm, joint.Forearm, elbow), upper_arm, 0.05)
		_add_part("Forearm" + end, _between(joint.Forearm, joint.Hand, elbow), forearm, 0.04)
		_add_part("Thigh" + end, _between(joint.Thigh, joint.Shin, Vector3.FORWARD), thigh, 0.07)
		_add_part("Shin" + end, _between(joint.Shin, joint.Foot, Vector3.FORWARD), shin, 0.05)
		_add_part("Foot" + end, Transform3D(Basis.IDENTITY, joint.Foot), 0.1, 0.045)
	curl_fingers(0.3)


func _add_part(part_name: String, place: Transform3D, length: float, radius: float) -> void:
	var part := Node3D.new()
	part.name = part_name
	part.transform = place
	part.set_meta("length", length)
	part.set_meta("radius", radius)
	add_child(part)
	_parts[part_name] = part
	_fits[part_name] = place.affine_inverse() * _rest(BONES[part_name])
