class_name Menu
extends CanvasLayer
## The menu (Esc): city map, finds, bikes and settings. The game waits meanwhile.

@export var main: Main
@export var city: City
@export var finds: Finds
@export var delivery: Delivery
@export var sounds: Sounds
@export var eyes: FirstPerson
@export var hud: Hud
@export var weather: Weather

const CONTROLS := "W\tPedal, or walk\nS\tBrake, or walk back\nA D\tSteer, or choose an answer\nMouse\tLook around\nE\tGet off, get on, order, answer\nShift\tWalk faster\nB\tBell (people like it)\nV\tLook from behind the bike\nTab\tOther bike (when standing still)\nR\tBack to the road\nP\tTake a photo\nEsc\tMenu"
const CREDITS := "Streets, trees and lamps: © OpenStreetMap contributors (ODbL)\nBuildings: 3D BAG by TU Delft and 3DGI (CC BY 4.0), simplified\nPeople: Microsoft Rocketbox (MIT)  ·  Photos of surfaces and sky: Poly Haven (CC0)\nInspired by BikeNYC"

@onready var _pages: Control = $Pages
@onready var _map: TextureRect = $Pages/Map/Picture


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	$Pages/Start/Buttons/Ride.pressed.connect(close)
	$Pages/Start/Buttons/Map.pressed.connect(_show_page.bind("Map"))
	$Pages/Start/Buttons/Finds.pressed.connect(_show_page.bind("Finds"))
	$Pages/Start/Buttons/Bike.pressed.connect(func() -> void:
		main.swap_bike()
		_update_text())
	$Pages/Start/Buttons/Settings.pressed.connect(_show_page.bind("Settings"))
	$Pages/Start/Buttons/Controls.pressed.connect(_show_page.bind("Controls"))
	$Pages/Start/Buttons/Quit.pressed.connect(func() -> void: get_tree().quit())
	$Back.pressed.connect(_show_page.bind("Start"))
	$Pages/Controls/Text.tab_stops = PackedFloat32Array([110.0])
	$Pages/Controls/Text.text = CONTROLS
	$Credits.text = CREDITS
	_map.gui_input.connect(_on_map_input)
	_map.draw.connect(_draw_map_dots)
	_connect_slider("Music", sounds.music_volume, func(v: float) -> void: sounds.music_volume = v; SaveGame.write("music_volume", v))
	_connect_slider("Sound", sounds.effects_volume, func(v: float) -> void: sounds.effects_volume = v; SaveGame.write("effects_volume", v))
	_connect_slider("Mouse", SaveGame.read("mouse_speed", eyes.mouse_speed), func(v: float) -> void: eyes.mouse_speed = v; SaveGame.write("mouse_speed", v))
	_connect_slider("Sharpness", SaveGame.read("sharpness_3d", 0.67), func(v: float) -> void: get_viewport().scaling_3d_scale = v; SaveGame.write("sharpness_3d", v))
	$Pages/Settings/Weather/Choice.select(weather.choice)
	$Pages/Settings/Weather/Choice.item_selected.connect(func(choice: int) -> void:
		weather.choose(choice)
		SaveGame.write("weather", choice))
	visible = false
	for i in 3: # Let the game put everything in place first.
		await get_tree().physics_frame
	for i in 2: # And let the camera look at it.
		await get_tree().process_frame
	open()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		if not visible:
			open()
		elif $Pages/Start.visible:
			close()
		else:
			_show_page("Start")
	# Clicking on the game catches the mouse again, for example after Alt+Tab.
	if event is InputEventMouseButton and event.pressed and not visible:
		catch_mouse()


func open() -> void:
	visible = true
	hud.visible = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_page("Start")


func close() -> void:
	visible = false
	hud.visible = true
	get_tree().paused = false
	catch_mouse()


func catch_mouse() -> void:
	if get_window().has_focus():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _show_page(page: String) -> void:
	for other: Control in _pages.get_children():
		other.visible = other.name == page
	$Back.visible = page != "Start"
	$Credits.visible = page == "Start"
	$Shade.modulate.a = 1.0 if page == "Start" else 1.45 # Darker, so you can read.
	_update_text()
	if page == "Start":
		$Pages/Start/Buttons/Ride.grab_focus()
	else:
		$Back.grab_focus()
	sounds.play("menu")


func _update_text() -> void:
	$Pages/Start/Buttons/Bike.text = "Bike: " + main.bike_name()
	$Pages/Start/Buttons/Finds.text = "Finds   %d of %d" % [finds.found.size(), Finds.PLACES.size()]
	var lines: Array[String] = []
	for place: Array in Finds.PLACES:
		var street := city.nearest_spot(Vector3(place[1], 0, place[2])).street
		lines.append(place[0] if place[0] in finds.found else "? ? ?   near " + street)
	$Pages/Finds/Left.text = "\n".join(lines.slice(0, 15))
	$Pages/Finds/Right.text = "\n".join(lines.slice(15))


func _connect_slider(slider_name: String, value: float, change: Callable) -> void:
	var slider: HSlider = get_node("Pages/Settings/%s/Slider" % slider_name)
	slider.value = value
	change.call(value)
	slider.value_changed.connect(change)


## Click anywhere on the map to start riding there.
func _on_map_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var part: Vector2 = event.position / _map.size
		main.go_to(Vector3(lerpf(city.bounds[0], city.bounds[1], part.x), 0, lerpf(city.bounds[2], city.bounds[3], part.y)))
		close()


func _draw_map_dots() -> void:
	for shop: Dictionary in city.shops:
		_map.draw_circle(_on_map(Vector3(shop.x, 0, shop.z)), 5.0, RoundMap.AMBER)
	for place in finds.open_spots():
		_map.draw_circle(_on_map(place), 3.5, RoundMap.FIND)
	if delivery.food:
		_map.draw_circle(_on_map(delivery.target), 6.0, RoundMap.TARGET)
	_map.draw_circle(_on_map(main.player_position()), 7.0, Color(0.1, 0.07, 0.03))
	_map.draw_circle(_on_map(main.player_position()), 5.0, Color.WHITE)


func _on_map(place: Vector3) -> Vector2:
	return Vector2(inverse_lerp(city.bounds[0], city.bounds[1], place.x), inverse_lerp(city.bounds[2], city.bounds[3], place.z)) * _map.size
