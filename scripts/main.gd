class_name Main
extends Node3D
## Connects everything: where you start, getting you back on the road after a fall
## or a swim, swapping bikes, and switching between the two cameras.

## Below this height you must have gone into the water.
const WATER_HEIGHT := -1.0
## How long you stay on the ground after a fall, in seconds.
const FALL_SECONDS := 2.2

## The bikes you can choose from. Press Tab to swap.
@export var bikes: Array[BikeStats]
## Where the game starts, in metres on the map: x = east, z = south.
@export var start_place := Vector3(-545, 0, -318)

var _bike_number := 0
var _fallen_for := 0.0
var _look_from_behind := false
var _street_wait := 0.0

@onready var _city: City = $City
@onready var _bike: Bike = $Bike
@onready var _rider: Rider = $Bike/Visual/Rider
@onready var _walker: Walker = $Walker
@onready var _eyes: FirstPerson = $FirstPerson
@onready var _chase: Node3D = $ChaseCamera
@onready var _hud: Hud = $HUD
@onready var _sounds: Sounds = $Sounds
@onready var _crowd: Crowd = $Crowd
@onready var _speedometer: Label3D = $Speedometer


func _ready() -> void:
	_bike.brick_check = _city.is_brick
	_bike.bike_changed.connect(_move_speedometer)
	_bike_number = clampi(SaveGame.read("bike", 0), 0, bikes.size() - 1)
	_bike.change_bike(bikes[_bike_number])
	_walker.stop_walking()
	go_to(start_place)


func _physics_process(delta: float) -> void:
	_fallen_for = _fallen_for + delta if _bike.is_crashed else 0.0
	var you: Node3D = _bike if _bike.is_ridden else _walker
	if you.global_position.y < WATER_HEIGHT:
		_sounds.play("splash")
		_hud.show_message("Splash! Somebody helps you out of the water.")
		_back_to_road()
	elif _city.is_outside(you.global_position):
		_hud.show_message("The city goes on, but the map ends here.")
		_back_to_road()
	elif Input.is_action_just_pressed("reset_bike") or _fallen_for > FALL_SECONDS:
		_back_to_road()

	if Input.is_action_just_pressed("change_bike") and not _hud.is_asking:
		swap_bike()
	if Input.is_action_just_pressed("bell") and _bike.is_ridden:
		_sounds.play("bell")
		if _crowd.greet(_bike.global_position, 7.0):
			_hud.show_message("\"%s\"" % Lines.STREET.pick_random())
	if Input.is_action_just_pressed("camera"):
		_look_from_behind = not _look_from_behind
	if Input.is_action_just_pressed("photo"):
		_take_photo()
	_choose_camera()


func _process(delta: float) -> void:
	_hud.show_speed(_bike.speed, _bike.is_ridden)
	_speedometer.text = "%d" % roundi(absf(_bike.speed) * 3.6)
	_street_wait -= delta
	if _street_wait < 0.0: # Looking up street names twice a second is plenty.
		_street_wait = 0.5
		var spot := _city.nearest_spot(player_position())
		var side_street := _city.nearest_spot(player_position(), false, spot.street)
		_hud.show_street(spot.street, side_street.street if side_street else "")


func player_position() -> Vector3:
	return _bike.global_position if _bike.is_ridden else _walker.global_position


func bike_name() -> String:
	return bikes[_bike_number].display_name


func swap_bike() -> void:
	if absf(_bike.speed) > 1.0 or _bike.is_crashed:
		_hud.show_message("Stop first to swap bikes")
		return
	_bike_number = (_bike_number + 1) % bikes.size()
	SaveGame.write("bike", _bike_number)
	_bike.change_bike(bikes[_bike_number])
	_hud.show_message(bike_name())


## Puts you and your bike on the road closest to "place".
func go_to(place: Vector3) -> void:
	_hud.hide_find()
	_put_on_road(_city.nearest_spot(place, true))


func _back_to_road() -> void:
	_put_on_road(_city.nearest_spot(player_position()))


func _put_on_road(spot: City.Spot) -> void:
	_fallen_for = 0.0
	var direction := Vector3.FORWARD.rotated(Vector3.UP, spot.yaw)
	if direction.dot(-_bike.global_basis.z) < 0.0:
		direction = -direction # Keep going roughly the same way.
	if not _bike.is_ridden:
		_walker.stop_walking()
		_bike.set_ridden(true)
	_bike.place_at(spot.position + Vector3.UP * 0.1, direction)
	_eyes.look = Vector2.ZERO
	_chase.snap_to_bike()


## Through your own eyes, or from behind the bike. A fall always shows from behind.
func _choose_camera() -> void:
	var behind := _bike.is_ridden and (_look_from_behind or _bike.is_crashed)
	var camera: Camera3D = _chase.get_node("SpringArm3D/Camera3D") if behind else _eyes
	if not camera.current:
		camera.make_current()
	if not _bike.is_crashed:
		_rider.show_as_first_person(not behind)


## The little screen on the handlebars.
func _move_speedometer() -> void:
	var steering := _bike.model.get_node("Steering")
	var left: Node3D = steering.get_node("GripLeft")
	var right: Node3D = steering.get_node("GripRight")
	_speedometer.reparent(steering, false)
	_speedometer.position = (left.position + right.position) / 2.0 + bikes[_bike_number].screen_offset
	_speedometer.rotation = Vector3(deg_to_rad(-38.0), 0, 0)


## Saves a picture without any text on it, in your own Pictures folder.
func _take_photo() -> void:
	_hud.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var folder := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("Rotterdam E-Bike")
	DirAccess.make_dir_recursive_absolute(folder)
	if not DirAccess.dir_exists_absolute(folder): # Windows sometimes protects Pictures.
		folder = ProjectSettings.globalize_path("user://photos")
		DirAccess.make_dir_recursive_absolute(folder)
	var file := "%s.png" % Time.get_datetime_string_from_system().replace(":", "-")
	var result := get_viewport().get_texture().get_image().save_png(folder.path_join(file))
	_hud.visible = true
	_hud.show_message("Photo saved in " + folder if result == OK else "The photo could not be saved.")
