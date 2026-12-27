class_name Rider
extends Person
## Sits on the bike: hands on the grips, feet on the pedals, and a foot on the
## ground when stopped. It works for any bike, because it looks up those spots in
## the bike's model.

@export var bike: Bike
## You never fly off faster than this, in metres per second.
@export_range(1.0, 10.0, 0.5) var fall_speed := 3.5

var _seat: Node3D
var _grip_left: Node3D
var _grip_right: Node3D
var _pedal_left: Node3D
var _pedal_right: Node3D
## How far the back bends forward, so the hands can comfortably reach the grips.
var _back_angle := 0.0
var _gloves: Array[MeshInstance3D] = []
var _eye_height := 1.6
var _eye_forward := 0.0
var _own_torso: MeshInstance3D ## The same jacket, but leaning back, for first person.


func _ready() -> void:
	open_hands = false
	super()
	_add_gloves()
	var shapes := BodyShapes.new()
	shapes.torso(Transform3D.IDENTITY, outfit, woman, {no_neck = true})
	_own_torso = MeshInstance3D.new()
	_own_torso.mesh = shapes.finish()
	_own_torso.material_override = (_parts["Torso"].get_child(0) as MeshInstance3D).material_override
	_parts["Torso"].add_child(_own_torso)
	bike.bike_changed.connect(_find_bike_parts)
	bike.crashed.connect(func() -> void:
		for glove in _gloves:
			glove.visible = false
		show_as_first_person(false) # So the falling body has a neck and a head.
		fall_over((bike.velocity * 0.9).limit_length(fall_speed) + Vector3.UP * 1.2)
		for i in 2: # The hands fall along with the arms.
			var hand := _gloves[i].duplicate()
			_falling["Forearm" + ["Left", "Right"][i]].add_child(hand)
			hand.global_transform = _gloves[i].global_transform
			hand.visible = true)


func _physics_process(_delta: float) -> void:
	visible = bike.is_ridden
	if bike.is_crashed or not visible:
		return
	if _ragdoll:
		stand_up()

	# Riders keep their upper body more upright than the bike in a corner.
	var hips := to_local(_seat.global_position) + Vector3(-bike.lean * 0.05, 0.09, 0)
	var back := Vector3(-bike.lean * 0.35, cos(_back_angle), -sin(_back_angle)).normalized()

	# The ball of the foot presses the pedal, so the ankle sits behind and above it.
	var on_pedal := Vector3(0, 0.095, 0.09)
	var left_foot := to_local(_pedal_left.global_position) + on_pedal
	var right_foot := to_local(_pedal_right.global_position) + on_pedal
	var on_ground := Vector3(-0.27, 0.1, hips.z - 0.12)
	left_foot = left_foot.lerp(on_ground, bike.foot_down)

	# The gloves are attached to the grips. The sleeves end at the wrists behind them.
	var grips: Array[Node3D] = [_grip_left, _grip_right]
	var wrists: Array[Vector3] = []
	for i in 2:
		var hold := Transform3D(_grip_angle(), to_local(grips[i].global_position))
		_gloves[i].transform = hold
		_gloves[i].visible = true
		wrists.append(hold * Vector3(0, 0.03, 0.1))
	pose(hips, hips + back * TORSO, wrists[0], wrists[1], left_foot, right_foot)


## First-person view hides the head and the neck, but keeps the rest of you.
func show_as_first_person(first_person: bool) -> void:
	_parts["Head"].visible = not first_person
	_parts["Torso"].get_child(0).visible = not first_person
	_own_torso.visible = first_person


## Where the eyes are, compared to the leaning part of the bike.
func eye_position() -> Vector3:
	return Vector3(_parts["Torso"].position.x, _eye_height, _eye_forward)


## The gloves turn with the handlebars, and point a little down.
func _grip_angle() -> Basis:
	var across := to_local(_grip_right.global_position) - to_local(_grip_left.global_position)
	var x := across.normalized()
	var z := x.cross(Vector3.UP).normalized()
	return Basis(x, z.cross(x), z) * Basis(Vector3.RIGHT, 0.25)


func _add_gloves() -> void:
	for side: float in [-1.0, 1.0]:
		var shapes := BodyShapes.new()
		shapes.fist(side)
		var glove := MeshInstance3D.new()
		glove.mesh = shapes.finish()
		var material: ShaderMaterial = (_parts["Torso"].get_child(0) as MeshInstance3D).material_override.duplicate()
		material.set_shader_parameter("shoes", Color(0.2, 0.165, 0.135)) # Leather gloves
		material.set_shader_parameter("accent", Color(0.07, 0.07, 0.075)) # with a dark strap.
		glove.material_override = material
		add_child(glove)
		_gloves.append(glove)


## Your arms while you carry food on foot. "holder" is where the food hangs.
func add_carrying_arms(holder: Node3D) -> MeshInstance3D:
	var shapes := BodyShapes.new()
	for side: float in [-1.0, 1.0]:
		var elbow := Vector3(side * 0.24, -0.16, 0.34)
		var wrist := Vector3(side * 0.135, 0.0, 0.1)
		var turn := Basis(Quaternion(Vector3.FORWARD, elbow.direction_to(wrist))) * Basis(Vector3.RIGHT, -PI / 2.0)
		shapes.forearm(Transform3D(turn, wrist - elbow.direction_to(wrist) * 0.12), 0, true, outfit, side)
	var arms := MeshInstance3D.new()
	arms.mesh = shapes.finish()
	arms.material_override = (_parts["Torso"].get_child(0) as MeshInstance3D).material_override
	holder.add_child(arms)
	return arms


func _find_bike_parts() -> void:
	_seat = bike.model.get_node("SeatPoint")
	_grip_left = bike.model.get_node("Steering/GripLeft")
	_grip_right = bike.model.get_node("Steering/GripRight")
	_pedal_left = bike.model.get_node("Crank/PedalLeft")
	_pedal_right = bike.model.get_node("Crank/PedalRight")

	# Bend the back step by step until the grips are within easy reach.
	var hips := to_local(_seat.global_position) + Vector3(0, 0.09, 0)
	var grip := to_local(_grip_right.global_position)
	for degrees in range(4, 50, 2):
		_back_angle = deg_to_rad(degrees)
		var neck := hips + Vector3(0, cos(_back_angle), -sin(_back_angle)) * TORSO
		var shoulder := neck + Vector3(SHOULDER_WIDTH, -0.05, 0)
		if shoulder.distance_to(grip) < (UPPER_ARM + FOREARM) * 1.1:
			break
	var eyes := hips + Vector3(0, cos(_back_angle), -sin(_back_angle)) * (TORSO + 0.04) + Vector3(0, 0.13, -0.1)
	_eye_height = eyes.y
	_eye_forward = eyes.z
