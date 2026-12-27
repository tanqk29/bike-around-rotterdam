extends Node3D
## Connects everything: puts the bike at the start, brings it back to the road
## when you press R or fall in the water, and shows your speed.

## Below this height the bike must have gone into the water.
const WATER_HEIGHT := -1.0

@onready var _bike: Bike = $Bike
@onready var _camera_rig: Node3D = $ChaseCamera
@onready var _loop: Path3D = $World/LoopPath
@onready var _speed_label: Label = $HUD/SpeedLabel


func _ready() -> void:
	_place_bike_on_road(0.0)


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("reset_bike") or _bike.global_position.y < WATER_HEIGHT:
		var bike_on_path := _loop.to_local(_bike.global_position)
		_place_bike_on_road(_loop.curve.get_closest_offset(bike_on_path))


func _process(_delta: float) -> void:
	var kmh := absf(_bike.speed) * 3.6 # 1 m/s = 3.6 km/h
	_speed_label.text = "%d km/h\n%d FPS" % [roundi(kmh), Engine.get_frames_per_second()]


## "distance" is how far along the loop to place the bike, in metres.
func _place_bike_on_road(distance: float) -> void:
	var curve := _loop.curve
	var here := _loop.to_global(curve.sample_baked(distance))
	var next_distance := fmod(distance + 1.0, curve.get_baked_length())
	var ahead := _loop.to_global(curve.sample_baked(next_distance))
	_bike.place_at(here + Vector3.UP * 0.1, here.direction_to(ahead))
	_camera_rig.snap_to_bike()
