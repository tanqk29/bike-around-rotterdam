class_name Walker
extends CharacterBody3D
## You, on foot. Uses the same keys as riding: W S A D, and Shift to walk faster.

@export var eyes: FirstPerson
@export_range(0.5, 5.0, 0.1) var walk_speed := 2.4
@export_range(0.5, 8.0, 0.1) var fast_speed := 4.6

var is_walking := false
## True while something else has your attention, like a question on the screen.
var is_busy := false


func _physics_process(delta: float) -> void:
	if not is_walking:
		return
	var keys := Input.get_vector("steer_left", "steer_right", "pedal", "brake")
	if is_busy:
		keys = Vector2.ZERO
	var pace := fast_speed if Input.is_action_pressed("walk_fast") else walk_speed
	var wanted := Basis(Vector3.UP, eyes.walking_yaw()) * Vector3(keys.x, 0, keys.y) * pace
	velocity.x = move_toward(velocity.x, wanted.x, 16.0 * delta)
	velocity.z = move_toward(velocity.z, wanted.z, 16.0 * delta)
	velocity.y = 0.0 if is_on_floor() else velocity.y - 9.8 * delta
	move_and_slide()


func start_walking(place: Vector3) -> void:
	global_position = place
	velocity = Vector3.ZERO
	is_walking = true
	$CollisionShape3D.disabled = false
	reset_physics_interpolation()


func stop_walking() -> void:
	is_walking = false
	velocity = Vector3.ZERO
	$CollisionShape3D.disabled = true


## True if you could stand there without being inside a wall.
func fits_at(place: Vector3) -> bool:
	var question := PhysicsShapeQueryParameters3D.new()
	question.shape = $CollisionShape3D.shape
	question.transform = Transform3D(Basis.IDENTITY, place + Vector3.UP * 1.0)
	question.collision_mask = collision_mask
	return get_world_3d().direct_space_state.intersect_shape(question, 1).is_empty()
