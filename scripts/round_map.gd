class_name RoundMap
extends ColorRect
## The round map in the corner, with dots for places worth going to.

@export var city: City
@export var bike: Bike
@export var walker: Walker
@export var eyes: FirstPerson
@export var delivery: Delivery
@export var finds: Finds
@export_range(50.0, 400.0, 10.0) var reach := 130.0

const AMBER := Color(1.0, 0.72, 0.2)
const FIND := Color(0.55, 0.85, 0.75)
const TARGET := Color(1.0, 0.35, 0.2)

var _here := Vector3.ZERO
var _yaw := 0.0


func _process(_delta: float) -> void:
	_here = bike.global_position if bike.is_ridden else walker.global_position
	_yaw = bike.rotation.y if bike.is_ridden else eyes.walking_yaw()
	var paint := material as ShaderMaterial
	paint.set_shader_parameter("here", Vector2(_here.x - city.bounds[0], _here.z - city.bounds[2]))
	paint.set_shader_parameter("yaw", _yaw)
	paint.set_shader_parameter("reach", reach)
	queue_redraw()


func _draw() -> void:
	for shop: Dictionary in city.shops:
		_dot(Vector3(shop.x, 0, shop.z), AMBER, 6.0, false)
	for place in finds.open_spots():
		_dot(place, FIND, 4.0, false)
	if not bike.is_ridden:
		_dot(bike.global_position, Color.WHITE, 5.0, true)
	if delivery.food:
		_dot(delivery.target, TARGET, 8.0, true)
	var c := size / 2.0
	draw_colored_polygon([c + Vector2(0, -11), c + Vector2(8, 9), c + Vector2(0, 5), c + Vector2(-8, 9)], Color(0.1, 0.07, 0.03))
	draw_colored_polygon([c + Vector2(0, -8), c + Vector2(6, 7), c + Vector2(0, 3), c + Vector2(-6, 7)], Color.WHITE)


## "stays" dots stick to the edge when they are too far away.
func _dot(place: Vector3, color: Color, radius: float, stays: bool) -> void:
	var away := Vector2(place.x - _here.x, place.z - _here.z).rotated(_yaw) / reach
	if away.length() > 0.9:
		if not stays:
			return
		away = away.normalized() * 0.9
	var at := size / 2.0 + away * size / 2.0
	draw_circle(at, radius + 2.0, Color(0.1, 0.07, 0.03))
	draw_circle(at, radius, color)
