class_name StreetLights
extends Node3D
## The city has almost 2,000 lamps and neon signs, far too many for a graphics card.
## So there are only a few real lights, and they always hop to the lamps closest to
## you. Lamps further away only look bright.

@export var weather: Weather
@export var city: City
## More = more lamps that really light up the street, but slower.
@export_range(4, 40, 1) var how_many := 14
## This many of them, the closest ones, make people and cars throw shadows. Costs speed.
@export_range(0, 8, 1) var with_shadows := 3
@export_range(0.0, 20.0, 0.5) var brightness := 5.5
## Lamps around a point this far in front of you get the real lights, in metres.
@export_range(0.0, 40.0, 1.0) var look_ahead := 14.0

const CELL := 40.0

var _near := {} # Map square -> the lamps in it.
var _lights: Array[OmniLight3D] = []
var _lamps: Array = [] # Which lamp each light stands in for, or null.
var _wait := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # Also behind the menu.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for lamp: Array in city.lights:
		_near.get_or_add(Vector2i(floori(lamp[0] / CELL), floori(lamp[2] / CELL)), []).append(lamp)
	for i in how_many:
		var light := OmniLight3D.new()
		light.light_energy = 0.0
		light.light_specular = 0.0 # Otherwise every puddle and window shows a blinding white ball.
		light.light_volumetric_fog_energy = 1.5
		add_child(light)
		_lights.append(light)
		_lamps.append(null)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait < 0.0:
		_wait = 0.2
		_choose_lamps()
	var here := get_viewport().get_camera_3d().global_position
	var order := range(how_many)
	order.sort_custom(func(a: int, b: int) -> bool: return _lights[a].position.distance_squared_to(here) < _lights[b].position.distance_squared_to(here))
	var shadowed := order.slice(0, with_shadows)
	for i in how_many:
		var light := _lights[i]
		# A light that has to move fades out first, so you never see it jump.
		var stays: bool = _lamps[i] != null and light.position.distance_to(Vector3(_lamps[i][0], _lamps[i][1], _lamps[i][2])) < 0.1
		var goal := brightness * weather.lamps if stays else 0.0
		light.light_energy = move_toward(light.light_energy, goal, delta * brightness * 3.0)
		light.visible = light.light_energy > 0.01
		light.shadow_enabled = i in shadowed
		if not stays and light.light_energy <= 0.01 and _lamps[i] != null:
			var lamp: Array = _lamps[i]
			light.position = Vector3(lamp[0], lamp[1], lamp[2])
			light.light_color = Color(lamp[3], lamp[4], lamp[5])
			light.omni_range = lamp[6]


func _choose_lamps() -> void:
	var camera := get_viewport().get_camera_3d()
	# Look for lamps around a point a bit in front of you: those matter most.
	var here := camera.global_position - camera.global_basis.z * look_ahead
	var square := Vector2i(floori(here.x / CELL), floori(here.z / CELL))
	var found: Array = []
	for x in range(-1, 2):
		for y in range(-1, 2):
			found.append_array(_near.get(square + Vector2i(x, y), []))
	found.sort_custom(func(a: Array, b: Array) -> bool: return _distance(a, here) < _distance(b, here))
	found = found.slice(0, how_many)
	var free: Array[int] = []
	for i in how_many:
		if _lamps[i] in found:
			found.erase(_lamps[i])
		else:
			free.append(i)
	for i in free:
		_lamps[i] = found.pop_back() if not found.is_empty() else null


func _distance(lamp: Array, place: Vector3) -> float:
	return Vector2(lamp[0] - place.x, lamp[2] - place.z).length_squared()
