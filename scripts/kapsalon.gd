class_name Kapsalon
extends Node3D
## The food you carry. It slowly cools down and gets messy when shaken.
## It never becomes worthless: this is a chill game.

## Seconds until the food has lost about two thirds of its heat.
@export_range(30.0, 600.0, 5.0) var cooling_time := 200.0
## How much every kind of shaking hurts the food. 0 = indestructible.
@export_range(0.0, 3.0, 0.05) var fragility := 1.0

## 1 = straight from the oven, 0 = cold.
var warmth := 1.0
## 1 = perfect, 0 = upside down in the basket.
var tidiness := 1.0

var _bike: Bike


## Call this once, right after adding the food to the game.
func start_carrying(bike: Bike) -> void:
	_bike = bike
	_bike.bumped.connect(func(strength: float) -> void: shake(strength * 0.03))
	_bike.crashed.connect(func() -> void: shake(0.3))


## Makes the food a bit messier. 0.1 = 10 percent.
func shake(amount: float) -> void:
	tidiness = maxf(tidiness - amount * fragility * _bike.stats.food_shake, 0.0)


func _physics_process(delta: float) -> void:
	warmth *= exp(-delta / cooling_time)
	$Steam.emitting = warmth > 0.5
	if _bike == null or _bike.is_crashed or not _bike.is_ridden:
		return

	# Bricks rattle the food, more so at speed. The red road is smooth.
	if _bike.on_bricks:
		shake(0.012 * clampf(_bike.speed / 7.0, 0.0, 1.0) * delta)
	# Braking harder than 3 m/s² makes it slide around.
	shake(maxf(_bike.brake_force - 3.0, 0.0) * 0.06 * delta)


## Moves the food into your hands while you walk. Riding puts it back on the bike.
func hold_at(holder: Node3D) -> void:
	reparent(holder, false)
	transform = Transform3D.IDENTITY


func put_on_bike() -> void:
	hold_at(_bike.model.find_child("FoodPoint"))
