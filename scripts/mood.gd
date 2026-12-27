class_name Mood
extends Resource
## One kind of weather: all the colours and amounts that make its atmosphere.
## Open weather/sunset.tres or weather/neon_night.tres to change them.

@export_group("Sky")
@export var top := Color(0.3, 0.3, 0.5)
@export var middle := Color(0.75, 0.5, 0.5)
@export var horizon := Color(1.0, 0.7, 0.45)
@export var sun_glow := Color(1.0, 0.6, 0.25)
@export var clouds := Color(1.0, 0.6, 0.5)
@export_range(0.0, 1.0) var cloud_amount := 0.7

@export_group("Sun or moon")
@export var light := Color(1.0, 0.65, 0.35)
@export_range(0.0, 5.0) var light_energy := 2.0
## How high it stands, in degrees. Low = long shadows.
@export_range(2.0, 90.0) var light_height := 11.0

@export_group("Air")
@export var shade := Color(0.5, 0.45, 0.65) ## The colour of everything in the shade.
@export_range(0.0, 3.0) var shade_energy := 0.5
@export var haze := Color(0.9, 0.6, 0.5)
@export_range(0.0, 0.01, 0.0001) var haze_amount := 0.0012
## Mist that lamps shine through. Costs some speed.
@export_range(0.0, 0.1, 0.001) var mist := 0.0

@export_group("Weather")
@export_range(0.0, 1.0) var wetness := 0.7
@export_range(0.0, 1.0) var rain := 0.0
## 0 = lamps and neon barely visible, 1 = they light the street.
@export_range(0.0, 1.0) var lamps := 0.3

@export_group("Picture")
@export_range(0.5, 2.0) var exposure := 1.0
@export_range(0.0, 2.0) var glow := 0.5
@export_range(0.0, 2.0) var saturation := 1.0
@export_range(0.5, 1.5) var contrast := 1.05
