class_name Rider
extends Person
## Sits on the bike: hands on the grips, feet on the pedals, and a foot on the
## ground when stopped. It works for any bike, because it looks up those spots in
## the bike's model.

@export var bike: Bike
## You never fly off faster than this, in metres per second.
@export_range(1.0, 10.0, 0.5) var fall_speed := 3.5
## Where the wrist is, compared to the middle of the grip.
@export var wrist_on_grip := Vector3(0, 0.045, 0.085)

var _seat: Node3D
var _grip_left: Node3D
var _grip_right: Node3D
var _pedal_left: Node3D
var _pedal_right: Node3D
## How far the back bends forward, so the hands can comfortably reach the grips.
var _back_angle := 0.0
var _eye_height := 1.6
var _eye_forward := 0.0


func _ready() -> void:
	super()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	curl_fingers(1.0)
	bike.bike_changed.connect(_find_bike_parts)
	bike.crashed.connect(func() -> void:
		hide_head(false)
		fall_over((bike.velocity * 0.9).limit_length(fall_speed) + Vector3.UP * 1.2))


func _process(delta: float) -> void:
	visible = bike.is_ridden
	if bike.is_crashed or not visible:
		super(delta)
		return
	stand_up()

	# Riders keep their upper body more upright than the bike in a corner.
	var hips := _at(_seat) + Vector3(-bike.lean * 0.05, 0.1, 0)
	var back := Vector3(-bike.lean * 0.35, cos(_back_angle), -sin(_back_angle)).normalized()

	# The ball of the foot presses the pedal, so the ankle sits behind and above it.
	var on_pedal := Vector3(0, 0.115, 0.1)
	var left_foot := _at(_pedal_left) + on_pedal
	var right_foot := _at(_pedal_right) + on_pedal
	var on_ground := Vector3(-0.27, 0.1, hips.z - 0.12)
	left_foot = left_foot.lerp(on_ground, bike.foot_down)

	var left := _hold(_grip_left, "Left")
	var right := _hold(_grip_right, "Right")
	pose(hips, hips + back * torso, left, right, left_foot, right_foot)


## Through your own eyes you see your arms and legs, but not the inside of your head.
func show_as_first_person(first_person: bool) -> void:
	hide_head(first_person)
	close_collar(0.09 if first_person else 0.0)


## Where the eyes are, compared to the leaning part of the bike.
func eye_position() -> Vector3:
	return Vector3(_parts["Torso"].position.x, _eye_height, _eye_forward)


## The place of a bike part, seen from the rider, smooth between two physics steps.
func _at(part: Node3D) -> Vector3:
	return get_global_transform_interpolated().affine_inverse() * part.get_global_transform_interpolated().origin


## Lays a hand over a grip. Returns where the wrist is.
func _hold(grip: Node3D, end: String) -> Vector3:
	var hold := _grip_angle()
	var wrist := _at(grip) + hold * wrist_on_grip
	var inwards := Vector3.LEFT if end == "Right" else Vector3.RIGHT
	var fingers := Vector3(0, -0.3, -0.95).normalized()
	var palm := inwards.cross(fingers) if end == "Right" else fingers.cross(inwards)
	var axes := _hand_axes(end[0])
	var turn := hold * Basis(fingers, inwards, palm) * (_bones.basis * Basis(axes[0], axes[1], axes[2])).inverse()
	_hands[end] = Transform3D(turn * _rest("Bip01 %s Hand" % end[0]).basis, wrist)
	return wrist


## The hands turn with the handlebars, and point a little down.
func _grip_angle() -> Basis:
	var x := (_at(_grip_right) - _at(_grip_left)).normalized()
	var z := x.cross(Vector3.UP).normalized()
	return Basis(x, z.cross(x), z) * Basis(Vector3.RIGHT, 0.25)


## You, while you carry food on foot: the same body, hanging under your eyes.
func add_carrying_body(eyes: Node3D, food_at: Vector3) -> Person:
	var body := Person.new()
	body.look = look
	eyes.add_child(body)
	body.position = Vector3(0, -(thigh + shin + 0.1 + torso + 0.17), 0.13)
	body.hide_head(true)
	body.close_collar(0.09)
	body.curl_fingers(0.45)
	var dish := food_at - body.position
	for end: String in ["Left", "Right"]: # Palms up, under the edge of the dish.
		var side := -1.0 if end == "Left" else 1.0
		var fingers := Vector3(-side * 0.35, 0.05, -0.9).normalized()
		var thumb := (Vector3(side, 0.35, 0) - fingers * Vector3(side, 0.35, 0).dot(fingers)).normalized()
		var axes := body._hand_axes(end[0])
		var palm := thumb.cross(fingers) if end == "Right" else fingers.cross(thumb)
		body._hands[end] = Transform3D(Basis(fingers, thumb, palm) * (body._bones.basis * Basis(axes[0], axes[1], axes[2])).inverse() * body._rest("Bip01 %s Hand" % end[0]).basis, dish + Vector3(side * 0.125, -0.045, 0.12))
	var hips := Vector3(0, body.thigh + body.shin + 0.1, 0)
	body.pose(hips, hips + Vector3(0, body.torso, 0), body._hands.Left.origin, body._hands.Right.origin, Vector3(-0.12, 0.1, 0), Vector3(0.12, 0.1, 0))
	return body


func _find_bike_parts() -> void:
	_seat = bike.model.get_node("SeatPoint")
	_grip_left = bike.model.get_node("Steering/GripLeft")
	_grip_right = bike.model.get_node("Steering/GripRight")
	_pedal_left = bike.model.get_node("Crank/PedalLeft")
	_pedal_right = bike.model.get_node("Crank/PedalRight")

	# Bend the back step by step until the grips are within easy reach.
	var hips := to_local(_seat.global_position) + Vector3(0, 0.1, 0)
	var grip := to_local(_grip_right.global_position)
	for degrees in range(4, 50, 2):
		_back_angle = deg_to_rad(degrees)
		var body := _between(hips, hips + Vector3(0, cos(_back_angle), -sin(_back_angle)) * torso, Vector3.FORWARD)
		if (body * _joints["ShoulderRight"]).distance_to(grip) < (upper_arm + forearm) * 1.02:
			break
	var eyes := hips + Vector3(0, cos(_back_angle), -sin(_back_angle)) * torso + Vector3(0, 0.17, -0.1)
	_eye_height = eyes.y
	_eye_forward = eyes.z
