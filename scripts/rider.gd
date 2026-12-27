class_name Rider
extends Person
## Sits on the bike: hands on the grips, feet on the pedals, and a foot on the
## ground when stopped. It works for any bike, because it looks up those spots in
## the bike's model.

@export var bike: Bike

var _seat: Node3D
var _grip_left: Node3D
var _grip_right: Node3D
var _pedal_left: Node3D
var _pedal_right: Node3D
## How far the back bends forward, so the hands can comfortably reach the grips.
var _back_angle := 0.0


func _ready() -> void:
	super()
	bike.bike_changed.connect(_find_bike_parts)
	bike.crashed.connect(func() -> void:
		fall_over(bike.velocity * 0.9 + Vector3.UP * 1.5))


func _physics_process(_delta: float) -> void:
	if bike.is_crashed:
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

	pose(hips, hips + back * TORSO,
			to_local(_grip_left.global_position), to_local(_grip_right.global_position),
			left_foot, right_foot)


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
		if shoulder.distance_to(grip) < (UPPER_ARM + FOREARM) * 0.93:
			break
