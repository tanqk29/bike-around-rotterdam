class_name Delivery
extends Node3D
## Kapsalon delivery, only when you feel like it. Nothing happens until you walk
## up to a kapsalon shop and say yes. There is no clock and you cannot fail.

@export var city: City
@export var bike: Bike
@export var walker: Walker
@export var eyes: FirstPerson
@export var parking: Parking
@export var hud: Hud
@export var sounds: Sounds
@export var rider: Rider
@export var kapsalon_scene: PackedScene

@export_group("Rules")
## Customers live between these distances from the shop, in metres.
@export_range(50.0, 1000.0, 10.0) var shortest_trip := 180.0
@export_range(100.0, 2000.0, 10.0) var longest_trip := 700.0
@export_range(1.0, 10.0, 0.1) var hand_over_distance := 7.0

@export_group("Pay, in euros")
@export_range(0.0, 20.0, 0.5) var base_pay := 4.0
@export_range(0.0, 0.1, 0.001) var pay_per_metre := 0.006
@export_range(0.0, 20.0, 0.5) var best_tip := 5.0
## Locking your bike keeps the customer waiting, so the tip is a bit smaller.
@export_range(0.0, 5.0, 0.05) var lock_tip_cost := 0.75

const NAMES := ["Fatima", "Daan", "Noor", "Milan", "Aylin", "Joost", "Priya", "Kevin", "Sanne", "Yusuf", "Mo", "Lotte", "Ravi", "Bo"]

var money := 0.0
var deliveries := 0
var food: Kapsalon
## Where the customer waits. Only useful while you carry food.
var target := Vector3.ZERO

var _wall := Vector3.ZERO ## The front door of the customer.
var _customer_name := ""
var _street := ""
var _trip := 0.0
var _locked_at_shop := false
var _shop: Node3D
var _shops: Array[Node3D] = []
var _time := 0.0
var _arms: MeshInstance3D ## Your arms, while you carry food.

@onready var _customer: Person = $Customer
@onready var _owner: Person = $ShopOwner
@onready var _shady: Person = $ShadyPerson
@onready var _ring: Node3D = $Ring
@onready var _hand: Node3D = eyes.get_node("Hand")


func _ready() -> void:
	money = SaveGame.read("money", 0.0)
	deliveries = SaveGame.read("deliveries", 0)
	hud.show_money(money, deliveries)
	for shop: Dictionary in city.shops:
		var out := Vector3(shop.nx, 0, shop.nz)
		var node := Node3D.new()
		add_child(node)
		node.global_transform = Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), Vector3(shop.x, 0, shop.z))
		_shops.append(node)
	bike.bike_changed.connect(func() -> void:
		if food and bike.is_ridden:
			food.put_on_bike())


func _physics_process(delta: float) -> void:
	_time += delta
	if _arms == null:
		_arms = rider.add_carrying_arms(_hand)
	_arms.visible = food != null and food.get_parent() == _hand
	_look_for_shops()
	_animate_people()
	_customer.visible = food != null
	_ring.visible = food != null or (_shop != null)
	hud.show_food(food)
	if food:
		_bring_food()
		return
	hud.show_order("", 0.0)
	if _shop == null:
		return
	var counter := _shop.to_global(Vector3(0, 0, 1.7))
	_ring.global_position = counter
	if bike.is_ridden:
		if bike.global_position.distance_to(_shop.global_position) < 11.0 and absf(bike.speed) < 1.5:
			hud.show_hint("E   Get off for a kapsalon")
	elif walker.global_position.distance_to(counter) < 3.0 and not hud.is_asking and not walker.is_busy:
		hud.show_hint("E   Order")
		if Input.is_action_just_pressed("interact"):
			_order()


## Finds the shop you are close to, and decides who is hanging around there.
func _look_for_shops() -> void:
	var here := bike.global_position if bike.is_ridden else walker.global_position
	var near: Node3D = null
	for shop in _shops:
		if here.distance_to(shop.global_position) < 70.0:
			near = shop
	if near != _shop:
		_shop = near
		parking.shady_person_here = randf() < parking.shady_visits
	var parked := _shop != null and bike.global_position.distance_to(_shop.global_position) < 20.0
	parking.shop_here = _shop if parked else null


func _order() -> void:
	_choose_customer()
	var question := "%s on the %s is hungry. That is %d metres away.\nShall we send you? No rush." % [_customer_name, _street, roundi(_trip)]
	walker.is_busy = true
	var answer: int = await hud.ask("ONE KAPSALON?", question, ["Yes", "Not now"])
	walker.is_busy = false
	if answer != 0:
		return
	food = kapsalon_scene.instantiate()
	add_child(food)
	food.start_carrying(bike)
	food.hold_at(_hand)
	_locked_at_shop = parking.is_locked
	_customer.global_position = target
	_customer.look_at(target + (target - _wall), Vector3.UP)
	_customer.reset_physics_interpolation()
	sounds.play("coin", 0.6)
	if parking.try_to_steal():
		change_money(-parking.theft_cost)
		sounds.play("lock")
		await hud.ask("YOUR BIKE IS GONE!", "\"%s\"\nThe bike shop left you another one just down the street.\nThat is € %.2f. The kapsalon is fine." % [Lines.STOLEN.pick_random(), parking.theft_cost], ["Oh well"])
	else:
		hud.show_message("One kapsalon for %s!\n\"%s\"" % [_customer_name, Lines.SHOP.pick_random()])


func _bring_food() -> void:
	if bike.is_ridden and food.get_parent() == _hand:
		food.put_on_bike()
	elif not bike.is_ridden and food.get_parent() != _hand:
		food.hold_at(_hand)
	var here := bike.global_position if bike.is_ridden else walker.global_position
	var distance := Vector2(here.x - target.x, here.z - target.z).length()
	_ring.global_position = target
	hud.show_order("%s, %s" % [_customer_name, _street], distance)
	if distance < hand_over_distance and (absf(bike.speed) < 1.2 or not bike.is_ridden) and not bike.is_crashed:
		_hand_over_food()


func _hand_over_food() -> void:
	var pay := base_pay + _trip * pay_per_metre
	var tip := tip_for(food.warmth, food.tidiness, _locked_at_shop)
	deliveries += 1
	SaveGame.write("deliveries", deliveries)
	change_money(pay + tip)
	sounds.play("coin")
	hud.show_message("%s: %s\n+ € %.2f and € %.2f tip" % [_customer_name, _reaction(), pay, tip])
	food.queue_free()
	food = null


func tip_for(warmth: float, tidiness: float, locked: bool) -> float:
	return maxf(best_tip * warmth * tidiness - (lock_tip_cost if locked else 0.0), 0.0)


func change_money(euros: float) -> void:
	money = maxf(money + euros, 0.0) # You never owe anything.
	SaveGame.write("money", money)
	hud.show_money(money, deliveries)


func _reaction() -> String:
	var choices := Lines.HAPPY
	if food.tidiness < 0.6:
		choices = Lines.MESSY
	elif food.warmth < 0.4:
		choices = Lines.COLD
	return "\"%s\"" % choices.pick_random()


func _choose_customer() -> void:
	var choices: Array[Dictionary] = []
	for customer: Dictionary in city.customers:
		var distance := Vector2(customer.x, customer.z).distance_to(Vector2(_shop.global_position.x, _shop.global_position.z))
		if distance > shortest_trip and distance < longest_trip:
			choices.append(customer)
	var chosen: Dictionary = choices.pick_random()
	_wall = Vector3(chosen.x, 0, chosen.z)
	target = _wall + Vector3(chosen.nx, 0, chosen.nz) * 1.4
	_street = chosen.street
	_customer_name = NAMES.pick_random()
	_trip = target.distance_to(_shop.global_position)


func _animate_people() -> void:
	_owner.visible = _shop != null
	_shady.visible = _shop != null and parking.shady_person_here
	if _shop:
		_owner.global_transform = _shop.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0.3, 0.12, 0.36))
		_shady.global_transform = _shop.global_transform * Transform3D(Basis(Vector3.UP, PI * 0.55), Vector3(8.6, 0, 1.3))
		var breath := sin(_time * 1.6) * 0.006
		_owner.pose(Vector3(0, 0.94, 0), Vector3(0, 1.46 + breath, 0), Vector3(-0.3, 1.04, -0.24), Vector3(0.3, 1.04, -0.24), Vector3(-0.11, 0.09, 0), Vector3(0.11, 0.09, 0))
		_shady.pose(Vector3(0, 0.92, 0.03), Vector3(sin(_time * 0.7) * 0.02, 1.43 + breath, -0.03), Vector3(-0.2, 0.95, -0.12), Vector3(0.2, 0.95, -0.12), Vector3(-0.12, 0.09, 0), Vector3(0.13, 0.09, -0.08))
	if food:
		var swing := sin(_time * 7.0) * 0.13
		_customer.pose(Vector3(0, 0.94, 0), Vector3(0, 1.46, 0), Vector3(-0.26, 0.86, -0.05), Vector3(0.36 + swing, 1.86, -0.12), Vector3(-0.11, 0.09, 0), Vector3(0.11, 0.09, 0))
