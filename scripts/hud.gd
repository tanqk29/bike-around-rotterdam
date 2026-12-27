class_name Hud
extends CanvasLayer
## Everything on the screen while you play. Other scripts only call the show_...
## functions, or ask() a question.

const MESSAGE_SECONDS := 5.0
const FIND_SECONDS := 7.0

## True while a question is on the screen.
var is_asking := false

var _message_left := 0.0
var _find_left := 0.0
var _choice := 0
var _answers: Array[Label] = []
var _hint_frame := 0

@onready var _street: Label = $Street
@onready var _speed: Label = $Speed
@onready var _money: Label = $Money
@onready var _order: Label = $Order
@onready var _message: Label = $Message
@onready var _hint: Label = $Hint
@onready var _food: Control = $Food
@onready var _box: Control = $Box
@onready var _find: Control = $Find


func _process(delta: float) -> void:
	_message_left -= delta
	_message.modulate.a = clampf(_message_left, 0.0, 1.0) # Fades out in the last second.
	_find_left -= delta
	_find.modulate.a = clampf(_find_left, 0.0, 1.0)
	_box.visible = is_asking
	# Hints have to be repeated every moment, or they go away.
	if Engine.get_physics_frames() > _hint_frame + 2 and not _hint.text.ends_with("..."):
		_hint.text = ""


func show_speed(speed: float, visible_now: bool) -> void:
	_speed.text = "%d km/h" % roundi(absf(speed) * 3.6) if visible_now else "" # 1 m/s = 3.6 km/h


func show_street(street: String, side_street: String) -> void:
	_street.text = street + ("\nat " + side_street if side_street else "")


func show_money(euros: float, deliveries: int) -> void:
	_money.text = "€ %.2f\n%d delivered" % [euros, deliveries] if deliveries > 0 or euros != 0.0 else ""


func show_order(text: String, distance: float) -> void:
	_order.text = "%s   %d m" % [text, roundi(distance)] if text else ""
	_order.visible = text != ""


func show_message(text: String) -> void:
	_message.text = text
	_message_left = MESSAGE_SECONDS


func show_hint(text: String) -> void:
	_hint.text = text
	_hint_frame = Engine.get_physics_frames()


func show_find(place: String, fact: String, number: int, total: int) -> void:
	$Find/Rows/Title.text = place.to_upper()
	$Find/Rows/Text.text = fact
	$Find/Rows/Count.text = "Found %d of %d" % [number, total]
	_find_left = FIND_SECONDS


## Used when you jump to another place.
func hide_find() -> void:
	_find_left = 0.0


## Pass null when no food is being carried.
func show_food(food: Kapsalon) -> void:
	_food.visible = food != null
	if food:
		$Food/Warmth.level = food.warmth
		$Food/Tidiness.level = food.tidiness


## Asks a question and waits for the answer. Use it like this:
##     var answer: int = await hud.ask("TITLE", "Some text", ["Yes", "No"])
## The answer is 0 for the first choice, 1 for the second.
func ask(title: String, text: String, answers: Array) -> int:
	$Box/Rows/Title.text = title
	$Box/Rows/Text.text = text
	for old in _answers:
		old.queue_free()
	_answers.clear()
	for answer: String in answers:
		var label := Label.new()
		$Box/Rows/Answers.add_child(label)
		label.set_meta("text", answer)
		label.add_theme_font_size_override("font_size", 24)
		_answers.append(label)
	_choice = 0
	is_asking = true
	_update_answers()
	var was_pressed := _pressed_keys() # The key that opened this does not answer it too.
	while true:
		await get_tree().process_frame
		var pressed := _pressed_keys()
		var step := int(pressed[1] and not was_pressed[1]) - int(pressed[0] and not was_pressed[0])
		var is_done: bool = pressed[2] and not was_pressed[2]
		was_pressed = pressed
		if get_tree().paused:
			continue
		if step != 0:
			_choice = posmod(_choice + step, _answers.size())
			_update_answers()
		if is_done:
			break
	is_asking = false
	await get_tree().physics_frame # And the key that answered it does nothing else.
	await get_tree().physics_frame
	return _choice


## Left, right, and "this one".
func _pressed_keys() -> Array[bool]:
	return [Input.is_action_pressed("steer_left"), Input.is_action_pressed("steer_right"),
			Input.is_action_pressed("interact") or Input.is_action_pressed("ui_accept")]


func _update_answers() -> void:
	for i in _answers.size():
		var text: String = _answers[i].get_meta("text")
		_answers[i].text = "> %s <" % text if i == _choice else "  %s  " % text
		_answers[i].modulate = Color.WHITE if i == _choice else Color(1, 1, 1, 0.5)
