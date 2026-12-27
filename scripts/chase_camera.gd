extends Node3D
## Follows the bike with a slight delay, which makes turns and speed feel smooth.
##
## The SpringArm3D child works like a selfie stick: it holds the camera behind the
## bike and shortens by itself when a building is in the way.

@export var bike: Bike
## Height of the point the camera looks at, in metres.
@export_range(0.5, 3.0, 0.05) var look_height := 1.3
## How tightly the camera follows the bike's position. Lower = floatier.
@export_range(1.0, 30.0, 0.5) var follow_speed := 10.0
## How quickly the camera swings around behind the bike in turns.
@export_range(0.5, 15.0, 0.1) var turn_speed := 3.5
## How much the camera leans along in corners. 0 = stays level.
@export_range(0.0, 0.5, 0.01) var lean_along := 0.12
@export_range(40.0, 90.0, 1.0) var fov_standing := 60.0
## A wider view at top speed makes the ride feel faster.
@export_range(40.0, 100.0, 1.0) var fov_top_speed := 72.0

@onready var _spring_arm: SpringArm3D = $SpringArm3D
@onready var _camera: Camera3D = $SpringArm3D/Camera3D


func _ready() -> void:
	_spring_arm.add_excluded_object(bike.get_rid())


func _physics_process(delta: float) -> void:
	var target := bike.global_position + Vector3.UP * look_height
	global_position = global_position.lerp(target, 1.0 - exp(-follow_speed * delta))
	rotation.y = lerp_angle(rotation.y, bike.rotation.y, 1.0 - exp(-turn_speed * delta))
	rotation.z = lerpf(rotation.z, -bike.lean * lean_along, 1.0 - exp(-4.0 * delta))

	var speed_ratio := clampf(bike.speed / bike.stats.max_speed, 0.0, 1.0)
	var target_fov := lerpf(fov_standing, fov_top_speed, speed_ratio)
	_camera.fov = lerpf(_camera.fov, target_fov, 1.0 - exp(-3.0 * delta))


## Jumps straight behind the bike, without the smooth delay.
func snap_to_bike() -> void:
	global_position = bike.global_position + Vector3.UP * look_height
	rotation.y = bike.rotation.y
	reset_physics_interpolation()
