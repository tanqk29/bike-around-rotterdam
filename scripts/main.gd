extends Node3D
## Connects everything: puts the bike at the start, gets you going again after a
## fall, and lets you swap bikes.

## Below this height the bike must have gone into the water.
const WATER_HEIGHT := -1.0
## How long you stay on the ground after a fall, in seconds.
const FALL_SECONDS := 2.2

## The bikes you can choose from. Press Tab to swap.
@export var bikes: Array[BikeStats]

var _bike_number := 0
var _fallen_for := 0.0

@onready var _bike: Bike = $Bike
@onready var _camera_rig: Node3D = $ChaseCamera
@onready var _loop: Path3D = $World/LoopPath
@onready var _hud: Hud = $HUD


func _ready() -> void:
	_bike.change_bike(bikes[_bike_number])
	_place_bike_on_road(0.0)


func _physics_process(delta: float) -> void:
	_fallen_for = _fallen_for + delta if _bike.is_crashed else 0.0
	var fell_in_water := _bike.global_position.y < WATER_HEIGHT
	if Input.is_action_just_pressed("reset_bike") or fell_in_water or _fallen_for > FALL_SECONDS:
		var bike_on_path := _loop.to_local(_bike.global_position)
		_place_bike_on_road(_loop.curve.get_closest_offset(bike_on_path))

	if Input.is_action_just_pressed("change_bike") and not _bike.is_crashed:
		if absf(_bike.speed) < 1.0:
			_bike_number = (_bike_number + 1) % bikes.size()
			_bike.change_bike(bikes[_bike_number])
		else:
			_hud.show_message("Stop first to swap bikes")


func _process(_delta: float) -> void:
	_hud.show_speed(_bike.speed, _bike.stats.display_name)


## "distance" is how far along the loop to place the bike, in metres.
func _place_bike_on_road(distance: float) -> void:
	_fallen_for = 0.0
	var curve := _loop.curve
	var here := _loop.to_global(curve.sample_baked(distance))
	var next_distance := fmod(distance + 1.0, curve.get_baked_length())
	var ahead := _loop.to_global(curve.sample_baked(next_distance))
	_bike.place_at(here + Vector3.UP * 0.1, here.direction_to(ahead))
	_camera_rig.snap_to_bike()
