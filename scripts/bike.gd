class_name Bike
extends CharacterBody3D
## The bike: speed, balance, grip and crashing.
##
## Balancing works like holding a broomstick upright on your hand. Gravity keeps
## tipping the bike over, and the only way to stop it is to move the wheels back
## underneath you by steering. That is why:
##   - it wobbles when slow (steering barely moves the wheels sideways),
##   - it is steady when fast,
##   - it steers left for a moment before it turns right (countersteering).
## You only say where you want to go; the rider does the balancing for you.
##
## Numbers that differ per bike live in BikeStats (the "bikes" folder).

signal crashed
signal bike_changed
## Sent when the bike hits something. "strength" is the speed of the hit in m/s.
signal bumped(strength: float)

const GRAVITY := 9.8
const RIDER_WEIGHT := 75.0
## Height of the centre of gravity of bike and rider together, in metres.
const BALANCE_HEIGHT := 1.0
## The handlebars cannot turn further than this.
const MAX_HANDLEBAR_ANGLE := deg_to_rad(50.0)
## Standing still, the bike rests on the left foot, leaning over a little.
const RESTING_LEAN := deg_to_rad(-5.0)
## How much sideways push the tyres can give, compared to gravity.
const GRIP_ASPHALT := 0.85
const GRIP_BRICKS := 0.6

@export var stats: BikeStats

@export_group("Difficulty")
## 1 = the rider saves almost every mistake, 0 = you will fall a lot.
@export_range(0.0, 1.0, 0.05) var balance_help := 0.8
## Multiplies the low-speed wobble of every bike. 0 = none.
@export_range(0.0, 3.0, 0.05) var wobble_amount := 1.0
## How strongly the bike may steer the "wrong" way before a turn, in m/s².
## 0 = never, 6 = fully realistic but slow to respond.
@export_range(0.0, 6.0, 0.1) var countersteering := 1.2
## Leaning further than this, in degrees, means falling.
@export_range(35.0, 70.0, 1.0) var fall_angle := 50.0
## Hitting a wall faster than this, in m/s, knocks you off.
@export_range(1.0, 10.0, 0.1) var crash_speed := 4.5
## How much slopes matter: 0 = not at all, 1 = realistic.
@export_range(0.0, 1.0, 0.05) var hill_influence := 0.6
## How quickly the bike slows down when you let go of everything, in m/s².
@export_range(0.0, 3.0, 0.05) var coast_drag := 0.45

## Current speed in m/s. Negative while walking backwards.
var speed := 0.0
## Lean in radians. Positive = to the right.
var lean := 0.0
## 1 = standing with a foot on the ground, 0 = riding.
var foot_down := 1.0
var pedaling := false
var is_crashed := false
## True while the tyres are sliding.
var skidding := false
## False while you are walking: the bike then stands still on its kickstand.
var is_ridden := true
## True on brick streets, false on smooth asphalt.
var on_bricks := false
## Set by main.gd. Tells for any place whether the ground there is brick.
var brick_check := Callable()
## Braking right now, in m/s².
var brake_force := 0.0
## The 3D model in use, and its parts that the rider and the food hold on to.
var model: Node3D

var _steer := 0.0
var _lean_speed := 0.0
## How sharply the bike turns: 1 / turning radius. Positive = to the right.
var _curve := 0.0
var _time := 0.0
var _straight_ahead := 0.0
var _no_steer_time := 0.0
## Height of the ground compared to this node, in metres.
var _ground_offset := 0.0
var _fall_side := 1.0
var _wobble_noise := FastNoiseLite.new()
var _handlebars: Node3D
var _handlebars_straight: Basis
var _front_wheel: Node3D
var _rear_wheel: Node3D
var _crank: Node3D

@onready var _visual: Node3D = $Visual


func _ready() -> void:
	_wobble_noise.frequency = 0.7
	change_bike(stats)


func _physics_process(delta: float) -> void:
	_time += delta
	if not is_ridden:
		return
	if is_crashed:
		_slide_after_crash(delta)
		return
	_update_speed(delta)
	_update_balance(delta)
	_move(delta)
	_update_visuals(delta)
	if absf(lean) > deg_to_rad(fall_angle):
		crash()


## Swaps to another bike, keeping position and speed.
func change_bike(new_stats: BikeStats) -> void:
	stats = new_stats
	if model:
		_visual.remove_child(model)
		model.queue_free()
	model = stats.model.instantiate()
	_visual.add_child(model)
	_handlebars = model.get_node("Steering")
	_handlebars_straight = _handlebars.basis
	_front_wheel = model.get_node("Steering/FrontWheel")
	_rear_wheel = model.get_node("RearWheel")
	_crank = model.get_node("Crank")
	bike_changed.emit()


## Puts the bike somewhere else, upright and standing still, facing "direction".
func place_at(new_position: Vector3, direction: Vector3) -> void:
	global_position = new_position
	rotation = Vector3(0.0, atan2(-direction.x, -direction.z), 0.0)
	velocity = Vector3.ZERO
	speed = 0.0
	lean = RESTING_LEAN
	_lean_speed = 0.0
	_steer = 0.0
	_no_steer_time = 0.0
	_curve = 0.0
	brake_force = 0.0
	foot_down = 1.0
	skidding = false
	is_crashed = false
	_visual.position = Vector3.ZERO
	_visual.rotation = Vector3(0.0, 0.0, -lean)
	reset_physics_interpolation() # Jump there instead of visibly sliding there.


## Get off (false) or on (true). A parked bike leans on its kickstand.
func set_ridden(ridden: bool) -> void:
	is_ridden = ridden
	speed = 0.0
	velocity = Vector3.ZERO
	pedaling = false
	brake_force = 0.0
	lean = RESTING_LEAN
	_lean_speed = 0.0
	_steer = 0.0
	foot_down = 1.0
	_visual.rotation.z = -RESTING_LEAN


## The part that leans. The first-person camera rides along with it.
func leaning_part() -> Node3D:
	return _visual


func crash() -> void:
	if is_crashed:
		return
	is_crashed = true
	pedaling = false
	_fall_side = signf(lean) if absf(lean) > 0.05 else 1.0
	crashed.emit()


## Grip limit in m/s²: how hard the tyres can push in any direction.
func _grip() -> float:
	return (GRIP_BRICKS if on_bricks else GRIP_ASPHALT) * stats.tire_grip * GRAVITY


func _update_speed(delta: float) -> void:
	var pedal := Input.get_action_strength("pedal")
	var brake := Input.get_action_strength("brake")
	pedaling = pedal > 0.0 and brake == 0.0

	# Brake levers take a moment to squeeze.
	var wanted_brake := brake * stats.braking if speed > 0.0 else 0.0
	brake_force = move_toward(brake_force, wanted_brake, 12.0 * delta)

	if brake > 0.0:
		if speed > 0.0:
			# Tyres share one amount of grip between turning and braking. A helpful
			# rider brakes more softly in a corner, so there is grip left to turn.
			var turning := speed * speed * absf(_curve)
			var spare_grip := sqrt(maxf(_grip() * _grip() - turning * turning, 0.0))
			brake_force = lerpf(brake_force, minf(brake_force, spare_grip * 0.9), balance_help)
			speed = move_toward(speed, 0.0, brake_force * delta)
		else:
			speed = move_toward(speed, -1.2, 2.0 * delta) # Walk backwards.
	elif pedal > 0.0 and speed < stats.max_speed * pedal:
		# The same power gives less push the faster you go: push = power / speed.
		var push := stats.power / ((stats.weight + RIDER_WEIGHT) * maxf(speed, 0.5))
		speed = move_toward(speed, stats.max_speed * pedal, minf(push, stats.launch) * delta)
	else:
		speed = move_toward(speed, 0.0, coast_drag * delta)

	# Slopes slow you down going up and speed you up going down.
	if is_on_floor() and absf(speed) > 0.3:
		speed -= GRAVITY * sin(_slope_angle()) * hill_influence * delta


func _update_balance(delta: float) -> void:
	_steer = move_toward(_steer, Input.get_axis("steer_left", "steer_right"),
			stats.steer_response * delta)
	foot_down = 1.0 - smoothstep(0.6, 1.6, speed)
	var speed_squared := speed * speed

	# 1. How far should we lean for the turn the player asks for?
	var turn_radius := maxf(stats.min_turn_radius, speed_squared / stats.cornering)
	var wanted_push := speed_squared * _steer / turn_radius
	wanted_push += _keep_straight(delta)
	var wanted_lean := atan(wanted_push / GRAVITY)

	# 2. How should the lean change to get there? This works like a spring with a
	# shock absorber. At low speed the absorber is weak, so the bike sways.
	var steadiness := smoothstep(1.0, 5.0, speed)
	var absorber := lerpf(0.45, 1.0, steadiness)
	var spring := stats.tip_speed
	var wanted_change := -spring * spring * (lean - wanted_lean) \
			- 2.0 * absorber * spring * _lean_speed

	# 3. Which sideways push from the wheels would cause exactly that change?
	var push := (GRAVITY * sin(lean) - BALANCE_HEIGHT * wanted_change) / cos(lean)

	# 4. The tyres can only do so much: braking uses up grip, and at low speed
	# the handlebars cannot turn far enough.
	var grip_left := sqrt(maxf(_grip() * _grip() - brake_force * brake_force, 0.0))
	var steering_limit := speed_squared * tan(MAX_HANDLEBAR_ANGLE) / stats.wheelbase
	skidding = GRAVITY * tan(absf(lean)) > grip_left and foot_down < 0.5
	var limit := minf(grip_left, steering_limit)
	push = clampf(push, -limit, limit)
	# Pushing against the turn is countersteering. A little looks and feels right,
	# too much makes the bike slow to respond.
	if push * wanted_push < 0.0:
		push = clampf(push, -countersteering, countersteering)

	# 5. What really happens to the lean: gravity against that push. The rider
	# corrects part of what is missing by shifting their body.
	var change := (GRAVITY * sin(lean) - push * cos(lean)) / BALANCE_HEIGHT
	var body_strength := 6.0 * balance_help
	change += clampf(wanted_change - change, -body_strength, body_strength)

	# Low-speed wobble, and a foot on the ground when nearly standing still.
	var shake := _wobble_noise.get_noise_1d(_time) * 3.5 * stats.wobble * wobble_amount
	change += shake * (1.0 - steadiness) * (1.0 - foot_down)
	change += foot_down * (-60.0 * (lean - RESTING_LEAN) - 14.0 * _lean_speed)
	_lean_speed += change * delta
	lean += _lean_speed * delta

	# 6. The sideways push is also what turns the bike.
	var balance_curve := push / maxf(speed_squared, 0.25)
	var walking_curve := _steer / stats.min_turn_radius
	var new_curve := lerpf(balance_curve, walking_curve, foot_down)
	_curve = lerpf(_curve, new_curve, 1.0 - exp(-20.0 * delta))
	rotation.y -= speed * _curve * delta


## With hands off the steering keys, the rider holds the direction they were going.
## Returns the sideways push in m/s² needed to get back to it.
func _keep_straight(delta: float) -> float:
	_no_steer_time = _no_steer_time + delta if is_zero_approx(_steer) else 0.0
	if _no_steer_time < 0.5 or speed < 0.6:
		_straight_ahead = rotation.y
		return 0.0
	var off_course := angle_difference(_straight_ahead, rotation.y)
	return clampf(off_course * speed * 2.0, -1.5, 1.5)


func _move(delta: float) -> void:
	# Move in the direction the bike is pointing. In Godot, forward is -Z.
	var forward := -global_basis.z
	velocity.x = forward.x * speed
	velocity.z = forward.z * speed
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	var velocity_before := velocity
	move_and_slide()

	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		if absf(hit.get_normal().y) > 0.7:
			continue # That is the ground, not a wall.
		var hit_speed := -velocity_before.dot(hit.get_normal())
		if hit_speed > 0.8:
			bumped.emit(hit_speed)
		if hit_speed > crash_speed:
			crash()
	_check_ground()

	# After hitting a wall, keep only the speed we really have left.
	if is_on_wall():
		speed = velocity.dot(forward)


## Looks straight down to see what kind of ground the bike is on.
func _check_ground() -> void:
	var ray := PhysicsRayQueryParameters3D.create(
			global_position + Vector3.UP * 0.3, global_position + Vector3.DOWN * 0.5, 1)
	var found := get_world_3d().direct_space_state.intersect_ray(ray)
	if found:
		_ground_offset = found.position.y - global_position.y
	if brick_check.is_valid():
		on_bricks = brick_check.call(global_position)


## Slope under the bike, in radians. Positive means uphill.
func _slope_angle() -> float:
	if not is_on_floor():
		return 0.0
	var normal := get_floor_normal()
	return atan2(normal.dot(global_basis.z), normal.y)


func _slide_after_crash(delta: float) -> void:
	speed = move_toward(speed, 0.0, 5.0 * delta)
	velocity.x = -global_basis.z.x * speed
	velocity.z = -global_basis.z.z * speed
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()
	# Tip over onto its side.
	var blend := 1.0 - exp(-9.0 * delta)
	_visual.rotation.z = lerpf(_visual.rotation.z, -_fall_side * deg_to_rad(82.0), blend)
	_visual.position.y = lerpf(_visual.position.y, 0.1, blend)


func _update_visuals(delta: float) -> void:
	var blend := 1.0 - exp(-10.0 * delta)
	_visual.rotation.z = -lean
	_visual.rotation.x = lerp_angle(_visual.rotation.x, _slope_angle(), blend)
	# On a slope the collision shape rests on its uphill end, so lower the picture.
	_visual.position.y = lerpf(_visual.position.y, _ground_offset, blend)

	var handlebar_angle := clampf(atan(_curve * stats.wheelbase),
			-MAX_HANDLEBAR_ANGLE, MAX_HANDLEBAR_ANGLE)
	_handlebars.basis = _handlebars_straight * Basis(Vector3.UP, -handlebar_angle)

	# A locked rear wheel stops turning while it skids.
	var spin := speed / stats.wheel_radius * delta
	_front_wheel.rotate_object_local(Vector3.RIGHT, -spin)
	if not (skidding and brake_force > 1.0):
		_rear_wheel.rotate_object_local(Vector3.RIGHT, -spin)
	if pedaling:
		_crank.rotate_object_local(Vector3.RIGHT, -clampf(speed * 1.1, 1.5, 8.0) * delta)
