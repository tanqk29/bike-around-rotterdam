class_name Delivery
extends Node3D
## The heart of the game: pick up a kapsalon, bring it to someone, get paid, repeat.
##
## Customers are the Marker3D nodes under "Customers". Move, rename, copy or delete
## them in the editor: the game uses whatever is there, and the node's name is the
## customer's name.

enum Step { GO_TO_SHOP, GO_TO_CUSTOMER }

@export var bike: Bike
@export var hud: Hud
@export var kapsalon_scene: PackedScene

@export_group("Rules")
## How close you need to stop, in metres.
@export_range(1.0, 8.0, 0.1) var stop_distance := 3.2
## Customers closer to the shop than this do not order.
@export_range(0.0, 200.0, 5.0) var shortest_trip := 45.0

@export_group("Pay, in euros")
@export_range(0.0, 20.0, 0.5) var base_pay := 4.0
@export_range(0.0, 0.2, 0.005) var pay_per_metre := 0.02
@export_range(0.0, 20.0, 0.5) var best_tip := 5.0

var step := Step.GO_TO_SHOP
var money := 0.0
var deliveries := 0
var food: Kapsalon

var _customer: Marker3D
var _waited := 0.0
var _time := 0.0

@onready var _shop: Marker3D = $Shop
@onready var _customers: Node3D = $Customers
@onready var _target_ring: Node3D = $TargetRing
@onready var _arrow: Node3D = $Arrow
@onready var _person: Person = $CustomerPerson


func _ready() -> void:
	_person.visible = false
	_pick_customer()
	_aim_at(_shop)
	hud.show_money(money, deliveries)
	hud.show_message("Get a kapsalon from the shop")


func _physics_process(delta: float) -> void:
	_time += delta
	var target := _shop if step == Step.GO_TO_SHOP else _customer
	var to_target := target.global_position - bike.global_position
	to_target.y = 0.0
	var distance := to_target.length()

	# Stop inside the ring for a moment to hand things over.
	var stopped := distance < stop_distance and absf(bike.speed) < 1.0 and not bike.is_crashed
	_waited = _waited + delta if stopped else 0.0
	if _waited > 0.6:
		_waited = 0.0
		if step == Step.GO_TO_SHOP:
			_pick_up_food()
		else:
			_hand_over_food()
		return

	_update_arrow(to_target, distance, delta)
	_wave()
	if step == Step.GO_TO_SHOP:
		hud.show_order("Pick up at the kapsalon shop", distance)
	else:
		hud.show_order("Bring it to %s" % _customer.name, distance)
	hud.show_food(food)


func _pick_up_food() -> void:
	food = kapsalon_scene.instantiate()
	food.start_carrying(bike)
	step = Step.GO_TO_CUSTOMER
	_aim_at(_customer)
	_person.global_transform = _customer.global_transform
	_person.visible = true
	_person.reset_physics_interpolation()
	hud.show_message("One kapsalon for %s!" % _customer.name)


func _hand_over_food() -> void:
	var trip := _shop.global_position.distance_to(_customer.global_position)
	var quality := food.warmth * food.tidiness
	var pay := base_pay + trip * pay_per_metre
	var tip := best_tip * quality
	money += pay + tip
	deliveries += 1
	hud.show_money(money, deliveries)
	hud.show_message("%s\n+ € %.2f and € %.2f tip" % [_reaction(), pay, tip])

	food.queue_free()
	food = null
	hud.show_food(null)
	step = Step.GO_TO_SHOP
	_pick_customer()
	_aim_at(_shop)


func _reaction() -> String:
	if food.tidiness < 0.5:
		return "\"Did you drop this? ...Still tastes great.\""
	if food.warmth < 0.6:
		return "\"Bit cold, but thanks!\""
	if food.warmth > 0.8 and food.tidiness > 0.9:
		return "\"Lekker! Still steaming!\""
	return "\"Top, dankjewel!\""


## Chooses a random customer, but not the same one twice in a row.
func _pick_customer() -> void:
	var choices: Array[Marker3D] = []
	for marker: Marker3D in _customers.get_children():
		var far_enough := marker.global_position.distance_to(_shop.global_position) >= shortest_trip
		if far_enough and marker != _customer:
			choices.append(marker)
	_customer = choices.pick_random()


func _aim_at(target: Node3D) -> void:
	_target_ring.global_position = target.global_position
	_target_ring.reset_physics_interpolation()


## Floats above the bike and points straight at the target.
func _update_arrow(to_target: Vector3, distance: float, delta: float) -> void:
	_arrow.visible = distance > stop_distance * 2.0
	_arrow.global_position = bike.global_position + Vector3.UP * (2.45 + sin(_time * 3.0) * 0.05)
	if distance > 0.5:
		var angle := atan2(-to_target.x, -to_target.z)
		_arrow.rotation.y = lerp_angle(_arrow.rotation.y, angle, 1.0 - exp(-8.0 * delta))


func _wave() -> void:
	if step != Step.GO_TO_CUSTOMER:
		return
	var swing := sin(_time * 7.0) * 0.13
	_person.pose(Vector3(0, 0.94, 0), Vector3(0, 1.46, 0),
			Vector3(-0.26, 0.86, -0.05), Vector3(0.36 + swing, 1.86, -0.12),
			Vector3(-0.11, 0.09, 0), Vector3(0.11, 0.09, 0))
