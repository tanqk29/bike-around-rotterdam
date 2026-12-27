class_name BikeStats
extends Resource
## Everything that makes one bike different from another.
##
## This holds only numbers, no behaviour: bike.gd reads them. To make a new bike,
## duplicate a file in the "bikes" folder and change its values in the Inspector.

@export var display_name := "Bike"
## The 3D model. It needs the same named parts as lemon.tscn (Steering, Crank...).
@export var model: PackedScene

@export_group("Speed")
## Speed where the motor stops helping, in m/s (7 m/s is about 25 km/h).
@export_range(3.0, 15.0, 0.1) var max_speed := 7.0
## Motor plus legs, in watts. Decides how fast it gains speed and climbs.
@export_range(100.0, 1500.0, 10.0) var power := 450.0
## Weight of the bike alone, in kilograms. Heavier = slower to speed up.
@export_range(10.0, 80.0, 1.0) var weight := 33.0
## Hardest pull-away from a standstill, in m/s².
@export_range(0.5, 5.0, 0.1) var launch := 1.9
## Full braking, in m/s². A real upright bike tips over its front wheel at about 5.
@export_range(1.0, 6.0, 0.1) var braking := 4.2

@export_group("Steering")
## Tightest turn at low speed, in metres.
@export_range(1.0, 6.0, 0.1) var min_turn_radius := 2.4
## How hard the rider dares to corner, in m/s². Higher = more lean.
@export_range(2.0, 7.0, 0.1) var cornering := 4.6
## How quickly the rider reacts to your input.
@export_range(1.0, 10.0, 0.1) var steer_response := 4.0

@export_group("Balance and grip")
## How quickly the bike tips into a lean. Lower = heavier, lazier bike.
@export_range(2.0, 8.0, 0.1) var tip_speed := 6.0
## How much it wobbles at low speed.
@export_range(0.0, 3.0, 0.05) var wobble := 1.0
## 1 = normal tyres. Higher = more grip before it skids.
@export_range(0.5, 1.5, 0.05) var tire_grip := 1.0

@export_group("Food")
## How much the food gets shaken: 1 = normal, lower = gentler ride.
@export_range(0.0, 2.0, 0.05) var food_shake := 1.0

@export_group("Parking")
## How much thieves like it: 1 = average, higher = stolen more often.
@export_range(0.0, 3.0, 0.05) var theft_appeal := 1.0

@export_group("Size")
## Distance between the wheel centres, in metres.
@export_range(0.7, 1.6, 0.01) var wheelbase := 1.13
@export_range(0.2, 0.5, 0.005) var wheel_radius := 0.335
## Where the little speed screen sits, compared to the middle between the grips.
@export var screen_offset := Vector3(0, 0.03, -0.09)
