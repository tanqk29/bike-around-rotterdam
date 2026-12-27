class_name Weather
extends Node3D
## Changes the weather between two moods: sunset after rain, and rainy neon night.
## Everything in between is a mix of the two, so the change is slow and soft.

enum Choice { CHANGING, SUNSET, NIGHT }

@export var sunset: Mood
@export var night: Mood
@export var world: WorldEnvironment
@export var sun: DirectionalLight3D
@export var headlight: SpotLight3D
@export var hud: Hud
@export var sounds: Sounds
## How long each kind of weather stays, in minutes.
@export_range(0.5, 30.0, 0.5) var minutes_each := 6.0
## How long the change takes, in seconds.
@export_range(1.0, 180.0, 1.0) var change_seconds := 50.0
## Where the sun goes down, in degrees around you.
@export var sun_side := -112.0
@export_range(0.0, 60.0, 0.5) var headlight_strength := 3.5
## How sharp the shadows of the sun are. Half of this is faster and blurrier.
@export_enum("2048:2048", "4096:4096") var shadow_size := 4096

var choice := Choice.CHANGING
## 0 = sunset after rain, 1 = rainy neon night.
var now := 0.0
## How hard it rains and how bright the lamps are right now, 0 to 1.
var rain := 0.0
var lamps := 0.0

var _goal := 0.0
var _time_left := 0.0
var _shown := -1.0

@onready var _rain: GPUParticles3D = $Rain


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_time_left = minutes_each * 60.0
	RenderingServer.directional_shadow_atlas_set_size(shadow_size, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	choose(SaveGame.read("weather", Choice.CHANGING))
	now = _goal
	_show()


func _process(delta: float) -> void:
	_rain.global_position = get_viewport().get_camera_3d().global_position + Vector3.UP * 5.0
	if choice == Choice.CHANGING:
		_time_left -= delta
		if _time_left < 0.0:
			_time_left = minutes_each * 60.0 + change_seconds
			_goal = 1.0 - _goal
	now = move_toward(now, _goal, delta / change_seconds)
	if absf(now - _shown) > 0.0005:
		_show()


## Used by the menu. Changes at once, so you can see what you pick.
func choose(new_choice: Choice) -> void:
	choice = new_choice
	if choice != Choice.CHANGING:
		_goal = 1.0 if choice == Choice.NIGHT else 0.0
		now = _goal
		_show()


func _show() -> void:
	_shown = now
	var air := world.environment
	var sky: ShaderMaterial = air.sky.sky_material
	for part: String in ["top", "middle", "horizon"]:
		sky.set_shader_parameter(part, _mix(part))
	sky.set_shader_parameter("dark", smoothstep(0.0, 1.0, now))
	sky.set_shader_parameter("cloud_color", _mix("clouds"))
	sky.set_shader_parameter("cloud_amount", _mix("cloud_amount"))

	# Halfway, the sun is gone and the moon takes over. Nobody sees it move.
	var mood := sunset if now < 0.5 else night
	sun.rotation_degrees = Vector3(-mood.light_height, sun_side, 0)
	sun.light_color = mood.light
	sun.light_energy = mood.light_energy * absf(1.0 - 2.0 * now)
	sky.set_shader_parameter("sun_direction", sun.basis.z)
	sky.set_shader_parameter("sun_glow", mood.sun_glow * absf(1.0 - 2.0 * now))

	air.ambient_light_color = _mix("shade")
	air.ambient_light_energy = _mix("shade_energy")
	air.fog_light_color = _mix("haze")
	air.fog_density = _mix("haze_amount")
	air.volumetric_fog_density = _mix("mist")
	air.volumetric_fog_enabled = air.volumetric_fog_density > 0.0001
	air.tonemap_exposure = _mix("exposure")
	air.glow_intensity = _mix("glow")
	air.adjustment_saturation = _mix("saturation")
	air.adjustment_contrast = _mix("contrast")

	lamps = _mix("lamps")
	rain = _mix("rain")
	RenderingServer.global_shader_parameter_set("night", lamps)
	RenderingServer.global_shader_parameter_set("rain", rain)
	RenderingServer.global_shader_parameter_set("wetness", _mix("wetness"))
	headlight.light_energy = lamps * headlight_strength
	for glow: Light3D in headlight.get_children(): # A little light on your hands.
		glow.light_energy = lamps * 0.06
	if _rain.emitting != (rain > 0.05):
		_rain.emitting = not _rain.emitting
		if choice == Choice.CHANGING and Time.get_ticks_msec() > 5000:
			hud.show_message("It starts to rain." if _rain.emitting else "It is dry again.")
	_rain.amount_ratio = clampf(rain, 0.05, 1.0)
	sounds.rain = rain


func _mix(part: String) -> Variant:
	return lerp(sunset.get(part), night.get(part), smoothstep(0.0, 1.0, now))
