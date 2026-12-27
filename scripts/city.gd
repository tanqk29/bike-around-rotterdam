class_name City
extends Node3D
## Knows everything about the map: street names, brick streets, shops, and where
## to put the bike back on the road. The 3D city itself is city/city.scn, which
## the scripts in tools/city make from real map data of Rotterdam.

const CELL := 40.0
const BRICK := 6 ## Colour of brick streets in city/surface.png.
const BRIDGE := 7 ## Colour of the two big bridges.

## A place on the road. "yaw" is the direction of the street.
class Spot:
	var position: Vector3
	var yaw: float
	var street: String
	var is_calm: bool ## A good place to start: not on a bridge or a main road.

var shops: Array = []
var customers: Array = []
var sidewalks: Array[PackedVector2Array] = []
## Where people stand still, like market sellers: x, z, and which way they look.
var posts: Array = []
## Every street lamp and neon sign: x, y, z, red, green, blue, reach.
var lights: Array = []
## West, east, north and south edge, in metres.
var bounds: Array = []

var _spots := {} # Map square -> the road spots in it, so searching is quick.
var _surface: Image
var _bridges: Array = [] # Both ends, and the height of the big bridges.


func _ready() -> void:
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://city/info.json"))
	shops = info.shops
	customers = info.customers
	bounds = info.bounds
	lights = info.lights
	posts = info.posts
	for s: Array in info.spots:
		var spot := Spot.new()
		spot.position = Vector3(s[0], s[1], s[2])
		spot.yaw = s[3]
		spot.street = info.names[int(s[4])] if s[4] >= 0 else ""
		spot.is_calm = s[5] > 0
		_spots.get_or_add(_square(spot.position), []).append(spot)
	_bridges = info.bridges
	for numbers: Array in info.sidewalks:
		var path := PackedVector2Array()
		for i in range(0, numbers.size() - 1, 2):
			path.append(Vector2(numbers[i], numbers[i + 1]))
		sidewalks.append(path)
	_surface = (load("res://city/surface.png") as Texture2D).get_image()


func is_brick(place: Vector3) -> bool:
	return _surface_at(Vector2(place.x, place.z)) == BRICK


func _surface_at(place: Vector2) -> int:
	var x := int(place.x - bounds[0])
	var y := int(place.y - bounds[2])
	if x < 0 or y < 0 or x >= _surface.get_width() or y >= _surface.get_height():
		return -1
	return _surface.get_pixel(x, y).r8


## How high the pavement is. Only the two big bridges are not flat.
func bridge_height(place: Vector2) -> float:
	if _surface_at(place) != BRIDGE:
		return 0.0
	for bridge: Dictionary in _bridges:
		var from := Vector2(bridge.a[0], bridge.a[1])
		var along := Vector2(bridge.b[0], bridge.b[1]) - from
		var part := (place - from).dot(along) / along.length_squared()
		var aside := absf((place - from).cross(along.normalized()))
		if part > 0.0 and part < 1.0 and aside < 40.0: # Really on this bridge, not the other one.
			return bridge.h * pow(sin(PI * part), 2.0)
	return 0.0


func is_outside(place: Vector3) -> bool:
	return place.x < bounds[0] or place.x > bounds[1] or place.z < bounds[2] or place.z > bounds[3]


## The closest place on a road. Looks further and further away until it finds one.
func nearest_spot(place: Vector3, only_calm := false, other_than := "") -> Spot:
	var middle := _square(place)
	for reach in range(1, 40):
		var best: Spot = null
		var best_distance := reach * CELL
		for x in range(-reach, reach + 1):
			for y in range(-reach, reach + 1):
				for spot: Spot in _spots.get(middle + Vector2i(x, y), []):
					var distance := spot.position.distance_to(place)
					if distance < best_distance and (spot.is_calm or not only_calm) and spot.street != other_than:
						best = spot
						best_distance = distance
		if best:
			return best
		if other_than:
			return null # Only interested in side streets close by.
	return _spots.values()[0][0]


func _square(place: Vector3) -> Vector2i:
	return Vector2i(floori(place.x / CELL), floori(place.z / CELL))
