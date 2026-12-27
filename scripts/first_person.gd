class_name FirstPerson
extends Camera3D
## You look through this camera, on the bike and on foot. The mouse or the right
## stick looks around. While riding, your eyes drift back to the road by themselves.

@export var bike: Bike
@export var rider: Rider
@export var walker: Walker
## Higher = the view turns faster when you move the mouse.
@export_range(0.05, 1.0, 0.01) var mouse_speed := 0.25
## How quickly you look back at the road. 0 = never.
@export_range(0.0, 5.0, 0.1) var look_back_speed := 1.6
## How much your head leans along in corners. 0 = stays level.
@export_range(0.0, 1.0, 0.05) var lean_along := 0.45
## You look down a little while riding, so you can see the handlebars. In degrees.
@export_range(-10.0, 40.0, 1.0) var look_down := 17.0

## Moves your eyes back a little, so your hands are in the picture. In metres.
@export_range(0.0, 0.4, 0.01) var eyes_back := 0.17
## Your eyes are in front of your neck, so looking sideways moves them over your shoulder. In metres.
@export_range(0.0, 0.3, 0.01) var eyes_aside := 0.15

## Where you look, compared to straight ahead: x = sideways, y = up and down.
var look := Vector2.ZERO
var _rested := 0.0
var _bob := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_turn_head(-event.screen_relative * mouse_speed * 0.01)


func _process(delta: float) -> void:
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if stick != Vector2.ZERO:
		_turn_head(-stick * 2.5 * delta)
	_rested += delta
	if bike.is_ridden:
		_ride(delta)
	else:
		_walk(delta)


## The direction your feet go when you walk.
func walking_yaw() -> float:
	return look.x


func _turn_head(turn: Vector2) -> void:
	look += turn
	look.y = clampf(look.y, -1.3, 1.3)
	if bike.is_ridden:
		look.x = clampf(look.x, -3.0, 3.0)
		look.y = maxf(look.y, -0.7) # Far enough to see your knees.
	_rested = 0.0


func _ride(delta: float) -> void:
	if _rested > 1.0 and absf(bike.speed) > 1.0:
		look = look.lerp(Vector2.ZERO, 1.0 - exp(-look_back_speed * delta))
	var body := bike.leaning_part().get_global_transform_interpolated()
	var heading := bike.get_global_transform_interpolated().basis.get_euler().y
	var bent := clampf(-look.y / 0.7, 0.0, 1.0) * 0.24 # Your head comes forward when you look down.
	global_position = body * (rider.eye_position() + Vector3(-sin(look.x) * eyes_aside, 0, eyes_back - bent))
	basis = Basis(Vector3.UP, heading + look.x) \
			* Basis(Vector3.RIGHT, clampf(look.y - deg_to_rad(look_down), -1.4, 1.3)) \
			* Basis(Vector3.BACK, -bike.lean * lean_along * cos(look.x))


func _walk(delta: float) -> void:
	var pace := Vector2(walker.velocity.x, walker.velocity.z).length()
	_bob = fmod(_bob + pace * delta * 2.1, TAU)
	var eyes := Vector3(0, 1.66 + sin(_bob * 2.0) * 0.022 * minf(pace, 2.0), 0)
	global_position = walker.get_global_transform_interpolated().origin + eyes
	basis = Basis(Vector3.UP, look.x) * Basis(Vector3.RIGHT, look.y)
