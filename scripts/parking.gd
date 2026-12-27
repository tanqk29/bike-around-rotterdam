class_name Parking
extends Node3D
## Getting off and on, locking the bike, and the chance that it gets stolen.
##
## Bikes are only stolen at kapsalon shops, while you order. The question before
## you walk off always tells how risky it is. Anywhere else your bike is safe.

@export var bike: Bike
@export var walker: Walker
@export var eyes: FirstPerson
@export var hud: Hud
@export var sounds: Sounds
@export var city: City

@export_group("Rules")
## Chance that an unlocked bike is stolen at a calm shop. 0.05 = 5 percent.
@export_range(0.0, 1.0, 0.01) var calm_risk := 0.05
## The same, when somebody is hanging around the bikes.
@export_range(0.0, 1.0, 0.01) var shady_risk := 0.29
## How often somebody hangs around. 0.4 = 4 out of 10 visits.
@export_range(0.0, 1.0, 0.05) var shady_visits := 0.4
@export_range(0.0, 1.0, 0.01) var highest_risk := 0.35
## What a new bike costs you, in euros.
@export_range(0.0, 50.0, 0.5) var theft_cost := 5.0
@export_range(0.5, 10.0, 0.5) var lock_seconds := 2.5

var is_locked := false
## Set by delivery.gd: somebody in a hoodie is standing at this shop.
var shady_person_here := false
## Set by delivery.gd: the shop you are parked at, or null.
var shop_here: Node3D

@onready var _marker: Node3D = $BikeMarker


func _physics_process(_delta: float) -> void:
	_marker.visible = not bike.is_ridden and _distance() > 5.0
	_marker.global_position = bike.global_position + Vector3.UP * 1.9
	if hud.is_asking or bike.is_crashed or walker.is_busy:
		return
	if bike.is_ridden:
		if Input.is_action_just_pressed("interact") and absf(bike.speed) < 1.5:
			get_off()
	elif _distance() < 2.2:
		hud.show_hint("E   Get on your bike")
		if Input.is_action_just_pressed("interact"):
			get_on()


func get_off() -> void:
	var side := bike.global_basis.x
	var place := bike.global_position - side * 0.95
	for other: Vector3 in [-side, side, bike.global_basis.z * 1.5, -bike.global_basis.z * 1.5]:
		if walker.fits_at(bike.global_position + other * 0.95 + Vector3.UP * 0.1):
			place = bike.global_position + other * 0.95
			break
	bike.set_ridden(false)
	eyes.look.x += bike.rotation.y
	walker.start_walking(place + Vector3.UP * 0.1)
	is_locked = false
	if shop_here:
		walker.is_busy = true
		var answer: int = await hud.ask("PARK YOUR BIKE", describe_risk(), ["Lock it", "Leave it"])
		walker.is_busy = false
		if answer == 0:
			await _turn_key("Locking...")
			is_locked = true


func get_on() -> void:
	if is_locked:
		await _turn_key("Unlocking...")
		is_locked = false
	walker.stop_walking()
	eyes.look.x = clampf(wrapf(eyes.look.x - bike.rotation.y, -PI, PI), -0.5, 0.5)
	eyes.look.y = clampf(eyes.look.y, -0.1, 0.3)
	bike.set_ridden(true)
	hud.show_hint("")


## The chance that this bike is stolen during one visit, from 0 to 1.
func theft_risk(shady: bool, stats: BikeStats) -> float:
	return minf((shady_risk if shady else calm_risk) * stats.theft_appeal, highest_risk)


func describe_risk() -> String:
	var sign_text := "Somebody in a hoodie keeps looking at the bikes." if shady_person_here \
			else "Good light, friendly faces. Looks calm here."
	var percent := roundi(theft_risk(shady_person_here, bike.stats) * 100.0)
	return "%s\nUnlocked, it is stolen %d out of 100 times.\nLocking takes a moment, so your tip gets a bit smaller." % [sign_text, percent]


## Call this when you turn your back on the bike. Returns true if it is gone.
func try_to_steal() -> bool:
	if is_locked or bike.is_ridden or randf() >= theft_risk(shady_person_here, bike.stats):
		return false
	# A new one is waiting a little further down the same street, with nothing in between.
	var spot := city.nearest_spot(bike.global_position)
	var street := Vector3.FORWARD.rotated(Vector3.UP, spot.yaw) * (18.0 if randf() < 0.5 else -18.0)
	var spot_street := spot.street
	for far: float in [1.0, -1.0, 0.6, -0.6, 0.35, -0.35]:
		var other := city.nearest_spot(bike.global_position + street * far)
		if other.street != spot_street:
			continue
		var in_front := shop_here == null or shop_here.to_local(other.position).z > 2.5
		if in_front and _can_see(walker.global_position, other.position):
			spot = other
			break
	bike.place_at(spot.position + Vector3.UP * 0.1, Vector3.FORWARD.rotated(Vector3.UP, spot.yaw))
	bike.set_ridden(false)
	return true


## True if no wall stands between two places.
func _can_see(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 1.6, to + Vector3.UP * 1.6, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _distance() -> float:
	return walker.global_position.distance_to(bike.global_position)


func _turn_key(text: String) -> void:
	walker.is_busy = true
	sounds.play("lock")
	hud.show_hint(text)
	await get_tree().create_timer(lock_seconds).timeout
	walker.is_busy = false
	hud.show_hint("")
