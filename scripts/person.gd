class_name Person
extends Node3D
## A human who can take any pose. Used for the rider, customers and shop owners.
##
## You only say where the hips, neck, hands and ankles are. The elbows and knees
## then find their own place: that is called inverse kinematics (IK).
## fall_over() turns the body into a ragdoll: loose parts that physics moves.

const TORSO := 0.52
const UPPER_ARM := 0.29
const FOREARM := 0.27
const THIGH := 0.44
const SHIN := 0.43
const SHOULDER_WIDTH := 0.18
const HIP_WIDTH := 0.09

@export var jacket_color := Color(0.24, 0.3, 0.26)
@export var trousers_color := Color(0.16, 0.19, 0.27)
@export var skin_color := Color(0.86, 0.66, 0.53)
@export var hair_color := Color(0.13, 0.09, 0.07)
@export var shoe_color := Color(0.16, 0.15, 0.15)
@export var accent_color := Color(0.4, 0.2, 0.15) ## Hat, scarf or bag.
@export var head_style := BodyShapes.Head.SHORT
@export var outfit := BodyShapes.Outfit.JACKET
@export var woman := false
@export_range(0, 3) var face := 0
@export var beard := false
@export var glasses := false

## Body part name -> Node3D. Limbs point along their own Y axis.
var _parts := {}
## The rider has gloved hands on the grips instead.
var open_hands := true
var _ragdoll: Node3D
var _falling := {} ## Body part name -> its loose body, while falling.


func _ready() -> void:
	_build_body()


## All positions are relative to this node.
func pose(hips: Vector3, neck: Vector3, hand_left: Vector3, hand_right: Vector3,
		ankle_left: Vector3, ankle_right: Vector3) -> void:
	var spine := (neck - hips).normalized()
	_place_between("Torso", hips, neck)
	_parts["Head"].transform = Transform3D(Basis.IDENTITY, neck + spine * 0.04 + Vector3(0, 0.12, -0.02))

	for side: float in [-1.0, 1.0]:
		var end := "Left" if side < 0.0 else "Right"
		var hand := hand_left if side < 0.0 else hand_right
		var ankle := ankle_left if side < 0.0 else ankle_right

		var shoulder := neck - spine * 0.05 + Vector3(side * SHOULDER_WIDTH, 0, 0)
		var arm := _bend(shoulder, hand, UPPER_ARM, FOREARM, Vector3(side * 0.7, -1.0, 0.35))
		_place_between("UpperArm" + end, shoulder, arm[0])
		_place_between("Forearm" + end, arm[0], arm[1])

		var hip := hips + Vector3(side * HIP_WIDTH, -0.02, 0)
		var leg := _bend(hip, ankle, THIGH, SHIN, Vector3(side * 0.12, 0.25, -1.0))
		_place_between("Thigh" + end, hip, leg[0])
		_place_between("Shin" + end, leg[0], leg[1])
		_parts["Foot" + end].position = leg[1]


## Lets go of everything and tumbles, starting with the given speed.
func fall_over(start_velocity: Vector3) -> void:
	stand_up()
	_ragdoll = Node3D.new()
	_ragdoll.top_level = true
	add_child(_ragdoll)
	_ragdoll.global_transform = Transform3D.IDENTITY

	_falling = {}
	var bodies := _falling
	for part_name: String in _parts:
		var part: Node3D = _parts[part_name]
		part.visible = false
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
		for child in part.get_children():
			body.add_child(child.duplicate())
		var collision := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = part.get_meta("radius")
		capsule.height = maxf(part.get_meta("length"), capsule.radius * 2.0)
		collision.shape = capsule
		body.add_child(collision)
		bodies[part_name] = body

	_join(bodies, "Torso", "Head", 0.5)
	for end: String in ["Left", "Right"]:
		_join(bodies, "Torso", "UpperArm" + end, -0.5)
		_join(bodies, "UpperArm" + end, "Forearm" + end, -0.5)
		_join(bodies, "Torso", "Thigh" + end, -0.5)
		_join(bodies, "Thigh" + end, "Shin" + end, -0.5)
		_join(bodies, "Shin" + end, "Foot" + end, 0.0)


## Ends the ragdoll and shows the normal body again.
func stand_up() -> void:
	if _ragdoll:
		_ragdoll.queue_free()
		_ragdoll = null
	for part: Node3D in _parts.values():
		part.visible = true


## Finds the elbow or knee. Knowing the lengths of both bones and how far away the
## hand is, there is one triangle that fits; "toward" says which way it points.
## Returns the joint position and the end position (closer if out of reach).
func _bend(start: Vector3, end: Vector3, first: float, second: float, toward: Vector3) -> Array[Vector3]:
	var direction := start.direction_to(end)
	var distance := clampf(start.distance_to(end), absf(first - second) + 0.01, first + second - 0.005)
	var along := (first * first - second * second + distance * distance) / (2.0 * distance)
	var aside := sqrt(maxf(first * first - along * along, 0.0))
	var aside_direction := (toward - direction * toward.dot(direction)).normalized()
	return [start + direction * along + aside_direction * aside, start + direction * distance]


## Puts a body part between two points, with its Y axis along the bone.
func _place_between(part_name: String, from: Vector3, to: Vector3) -> void:
	var y := from.direction_to(to)
	var z := Vector3.RIGHT.cross(y)
	z = z.normalized() if z.length() > 0.01 else Vector3.BACK
	_parts[part_name].transform = Transform3D(Basis(y.cross(z), y, z), (from + to) / 2.0)


## Connects two ragdoll parts where they meet. "end" is which end of the second
## part: -0.5 = its start, 0 = its middle, 0.5 = the end of the first part instead.
## The neck is stiffer than the rest, so the head does not fold away under the body.
func _join(bodies: Dictionary, first: String, second: String, end: float) -> void:
	var joint: Joint3D = ConeTwistJoint3D.new() if second == "Head" else PinJoint3D.new()
	if joint is ConeTwistJoint3D:
		joint.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, 0.4)
		joint.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, 0.4)
	_ragdoll.add_child(joint)
	var part: Node3D = _parts[first] if end > 0.0 else _parts[second]
	joint.global_position = part.to_global(Vector3(0, part.get_meta("length") * end, 0))
	joint.node_a = joint.get_path_to(bodies[first])
	joint.node_b = joint.get_path_to(bodies[second])


func _build_body() -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://people/person.gdshader")
	material.set_shader_parameter("picture", preload("res://people/people.png"))
	material.set_shader_parameter("jacket", jacket_color)
	material.set_shader_parameter("trousers", trousers_color)
	material.set_shader_parameter("skin", skin_color)
	material.set_shader_parameter("hair", hair_color)
	material.set_shader_parameter("shoes", shoe_color)
	material.set_shader_parameter("accent", accent_color)
	material.set_shader_parameter("face", face)
	var here := Transform3D.IDENTITY
	_add_part("Torso", TORSO, 0.13, material, func(b: BodyShapes) -> void: b.torso(here, outfit, woman))
	_add_part("Head", 0.24, 0.1, material, func(b: BodyShapes) -> void: b.head(here, head_style, woman, {beard = beard, glasses = glasses}))
	for end: String in ["Left", "Right"]:
		_add_part("UpperArm" + end, UPPER_ARM, 0.05, material, func(b: BodyShapes) -> void: b.upper_arm(here, 0, outfit))
		_add_part("Forearm" + end, FOREARM, 0.04, material, func(b: BodyShapes) -> void: b.forearm(here, 0, open_hands, outfit, -1.0 if end == "Left" else 1.0))
		_add_part("Thigh" + end, THIGH, 0.07, material, func(b: BodyShapes) -> void: b.thigh(here))
		_add_part("Shin" + end, SHIN, 0.05, material, func(b: BodyShapes) -> void: b.shin(here))
		_add_part("Foot" + end, 0.1, 0.045, material, func(b: BodyShapes) -> void: b.shoe(here))


func _add_part(part_name: String, length: float, radius: float, material: Material, draw: Callable) -> void:
	var shapes := BodyShapes.new()
	draw.call(shapes)
	var part := Node3D.new()
	part.name = part_name
	part.set_meta("length", length)
	part.set_meta("radius", radius)
	var picture := MeshInstance3D.new()
	picture.mesh = shapes.finish()
	picture.material_override = material
	part.add_child(picture)
	add_child(part)
	_parts[part_name] = part
