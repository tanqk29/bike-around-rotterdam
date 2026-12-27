class_name Hud
extends CanvasLayer
## All text and bars on the screen. Other scripts only call the show_... functions.

const MESSAGE_SECONDS := 4.0

@onready var _speed: Label = $SpeedLabel
@onready var _money: Label = $MoneyLabel
@onready var _order: Label = $OrderLabel
@onready var _message: Label = $MessageLabel
@onready var _food_panel: Control = $FoodPanel
@onready var _warmth: ProgressBar = $FoodPanel/Warmth
@onready var _tidiness: ProgressBar = $FoodPanel/Tidiness

var _message_left := 0.0


func _process(delta: float) -> void:
	_message_left -= delta
	_message.modulate.a = clampf(_message_left, 0.0, 1.0) # Fades out in the last second.


func show_speed(speed: float, bike_name: String) -> void:
	_speed.text = "%d km/h\n%s" % [roundi(absf(speed) * 3.6), bike_name] # 1 m/s = 3.6 km/h


func show_money(euros: float, deliveries: int) -> void:
	_money.text = "€ %.2f\n%d delivered" % [euros, deliveries]


func show_order(text: String, distance: float) -> void:
	_order.text = "%s  ·  %d m" % [text, roundi(distance)]


func show_message(text: String) -> void:
	_message.text = text
	_message_left = MESSAGE_SECONDS


## Pass null when no food is being carried.
func show_food(food: Kapsalon) -> void:
	_food_panel.visible = food != null
	if food:
		_warmth.value = food.warmth * 100.0
		_tidiness.value = food.tidiness * 100.0
