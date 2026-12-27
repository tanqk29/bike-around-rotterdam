class_name Bike
extends CharacterBody3D
## A simple arcade e-bike.
##
## The bike is really just two numbers: how fast it goes (speed) and which way it
## points (rotation.y). The lean, spinning wheels and turning handlebars are only
## for show and never affect the handling.
##
## Every @export value below is a slider: open scenes/bike.tscn, click the Bike
## node and change it in the Inspector.

const GRAVITY := 9.8
const WHEEL_RADIUS := 0.35

@export_group("Speed")
## Top speed on flat ground, in metres per second (7 m/s is about 25 km/h).
@export_range(3.0, 15.0, 0.1) var max_speed := 7.0
## How strongly the bike pulls away.
@export_range(0.5, 6.0, 0.1) var acceleration := 2.4
## How strongly the brakes work.
@export_range(1.0, 12.0, 0.1) var braking := 6.0
## How quickly the bike slows down when you let go of everything.
@export_range(0.0, 3.0, 0.05) var coast_drag := 0.6
## Backwards walking speed, for getting unstuck.
@export_range(0.5, 3.0, 0.1) var reverse_speed := 1.5
## How much slopes matter: 0 = not at all, 1 = realistic without a motor.
@export_range(0.0, 1.0, 0.05) var hill_influence := 0.5

@export_group("Steering")
## Tightest turn at low speed, in metres.
@export_range(1.0, 6.0, 0.1) var min_turn_radius := 2.5
## Grip in corners. Higher = sharper turns at high speed, and more lean.
@export_range(2.0, 10.0, 0.1) var cornering_grip := 5.0
## How quickly the steering follows your input. Lower = heavier, calmer bike.
@export_range(1.0, 10.0, 0.1) var steer_response := 3.5

@export_group("Looks")
## 1 = the physically correct lean; higher exaggerates it.
@export_range(0.0, 2.0, 0.05) var lean_amount := 1.2
@export_range(1.0, 20.0, 0.5) var lean_smoothing := 8.0

## Current speed in m/s. Negative while walking backwards.
var speed := 0.0
## Smoothed steering, from -1 (full left) to 1 (full right).
var steer := 0.0

@onready var _visual: Node3D = $Visual
@onready var _handlebars: Node3D = $Visual/Steering
@onready var _front_wheel: Node3D = $Visual/Steering/FrontWheel
@onready var _rear_wheel: Node3D = $Visual/RearWheel


func _physics_process(delta: float) -> void:
	_update_speed(delta)
	_update_steering(delta)

	# Move in the direction the bike is pointing. In Godot, forward is -Z.
	var forward := -global_basis.z
	velocity.x = forward.x * speed
	velocity.z = forward.z * speed
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()

	# After hitting a wall, keep only the speed we really have left.
	if is_on_wall():
		speed = velocity.dot(forward)

	_update_visuals(delta)


## Puts the bike somewhere else, standing still and facing "direction".
func place_at(new_position: Vector3, direction: Vector3) -> void:
	global_position = new_position
	rotation = Vector3(0.0, atan2(-direction.x, -direction.z), 0.0)
	velocity = Vector3.ZERO
	speed = 0.0
	steer = 0.0
	reset_physics_interpolation() # Jump there instead of visibly sliding there.


func _update_speed(delta: float) -> void:
	var pedal := Input.get_action_strength("pedal")
	var brake := Input.get_action_strength("brake")

	if brake > 0.0:
		var target := 0.0 if speed > 0.1 else -reverse_speed
		speed = move_toward(speed, target, braking * brake * delta)
	elif pedal > 0.0 and speed < max_speed * pedal:
		# Pull hard from a standstill, then gently near top speed.
		var pull := acceleration * lerpf(1.0, 0.35, clampf(speed / max_speed, 0.0, 1.0))
		speed = move_toward(speed, max_speed * pedal, pull * delta)
	else:
		speed = move_toward(speed, 0.0, coast_drag * delta)

	# Slopes slow you down going up and speed you up going down.
	if is_on_floor() and absf(speed) > 0.1:
		speed -= GRAVITY * sin(_slope_angle()) * hill_influence * delta


func _update_steering(delta: float) -> void:
	var steer_input := Input.get_axis("steer_left", "steer_right")
	steer = move_toward(steer, steer_input, steer_response * delta)
	rotation.y -= _turn_rate() * delta


## How fast the bike turns, in radians per second. Faster riding = wider turns.
func _turn_rate() -> float:
	var turn_radius := maxf(min_turn_radius, speed * speed / cornering_grip)
	return steer * speed / turn_radius


## Slope under the bike, in radians. Positive means uphill.
func _slope_angle() -> float:
	if not is_on_floor():
		return 0.0
	var normal := get_floor_normal()
	return atan2(normal.dot(global_basis.z), normal.y)


func _update_visuals(delta: float) -> void:
	# The faster and tighter the turn, the further a real cyclist leans.
	var lean := atan(speed * _turn_rate() / GRAVITY) * lean_amount
	# This formula smooths equally well at any frame rate.
	var blend := 1.0 - exp(-lean_smoothing * delta)
	_visual.rotation.z = lerp_angle(_visual.rotation.z, -lean, blend)
	_visual.rotation.x = lerp_angle(_visual.rotation.x, _slope_angle(), blend)

	# Handlebars turn less at speed, like on a real bike.
	var turn_radius := maxf(min_turn_radius, speed * speed / cornering_grip)
	_handlebars.rotation.y = -steer * atan(1.1 / turn_radius)

	var spin := speed / WHEEL_RADIUS * delta
	_front_wheel.rotate_x(-spin)
	_rear_wheel.rotate_x(-spin)
