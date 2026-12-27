class_name Crowd
extends Node3D
## The people on the pavements. They only exist close to you: whoever is far away
## quietly comes back somewhere else nearby. Every look is drawn in one go (a
## MultiMesh), which is why so many people cost so little.

@export var city: City
## How many people of each of the 16 looks.
@export_range(0, 30, 1) var people_per_look := 8
@export var weather: Weather
## How many of them open an umbrella when it rains.
@export_range(0.0, 1.0, 0.05) var umbrellas := 0.45
## How many of them stand still, 0 to 1.
@export_range(0.0, 1.0, 0.01) var standing := 0.1
## How many of them work at a market stall or wait for the tram, if there is one nearby.
@export_range(0.0, 1.0, 0.05) var at_posts := 0.4
## People keep this far from each other, in metres.
@export_range(0.3, 2.0, 0.05) var personal_space := 0.75
## This much room in front of a kapsalon counter stays free, in metres.
@export_range(0.0, 8.0, 0.1) var free_at_counter := 3.6
## They appear and disappear this far away, in metres.
@export_range(30.0, 200.0, 5.0) var reach := 95.0

## Closer than this you see fingers, glasses and shadows.
@export_range(5.0, 60.0, 1.0) var detail_distance := 22.0

const CELL := 40.0
## What everybody wears. See body_shapes.gd for all the choices.
const LOOKS: Array[Dictionary] = [
	{head = BodyShapes.Head.SHORT},
	{head = BodyShapes.Head.LONG, woman = true, bag = true},
	{head = BodyShapes.Head.CAP, outfit = BodyShapes.Outfit.HOODIE, backpack = true},
	{head = BodyShapes.Head.SHORT, outfit = BodyShapes.Outfit.LONG_COAT, scarf = true, glasses = true},
	{head = BodyShapes.Head.HEADSCARF, outfit = BodyShapes.Outfit.LONG_COAT, woman = true, bag = true},
	{head = BodyShapes.Head.BOB, outfit = BodyShapes.Outfit.SKIRT, woman = true},
	{head = BodyShapes.Head.BALD, outfit = BodyShapes.Outfit.PUFFER, beard = true},
	{head = BodyShapes.Head.BUN, outfit = BodyShapes.Outfit.LONG_COAT, woman = true, scarf = true},
	{head = BodyShapes.Head.CURLY, outfit = BodyShapes.Outfit.HOODIE},
	{head = BodyShapes.Head.CURLY, woman = true, backpack = true},
	{head = BodyShapes.Head.BEANIE, outfit = BodyShapes.Outfit.PUFFER, scarf = true},
	{head = BodyShapes.Head.PONYTAIL, outfit = BodyShapes.Outfit.PUFFER, woman = true},
	{head = BodyShapes.Head.HOOD, outfit = BodyShapes.Outfit.HOODIE, backpack = true},
	{head = BodyShapes.Head.SHORT, outfit = BodyShapes.Outfit.HOODIE, beard = true, bag = true},
	{head = BodyShapes.Head.BEANIE, woman = true, glasses = true, bag = true},
	{head = BodyShapes.Head.BALD, outfit = BodyShapes.Outfit.LONG_COAT, glasses = true},
]
const JACKETS: Array[Color] = [Color(0.12, 0.13, 0.15), Color(0.62, 0.55, 0.43), Color(0.45, 0.13, 0.11), Color(0.16, 0.22, 0.36),
		Color(0.24, 0.29, 0.2), Color(0.52, 0.53, 0.54), Color(0.7, 0.48, 0.14), Color(0.3, 0.2, 0.15), Color(0.13, 0.36, 0.38),
		Color(0.78, 0.74, 0.67), Color(0.36, 0.17, 0.27), Color(0.07, 0.07, 0.08), Color(0.33, 0.43, 0.56)]

class Someone:
	var path: PackedVector2Array
	var next := 1 ## Which point of the pavement they walk to.
	var way := 1 ## 1 = along the pavement, -1 = back.
	var place := Vector2.INF
	var pace := 1.3 ## 0 = standing still.
	var yaw := 0.0
	var step := 0.0
	var side := 0.0 ## How far from the middle of the pavement.
	var size := Vector3.ONE ## Some are tall and thin, some short and wide.
	var umbrella := 0.0 ## 1 = open. They do not all open at the same moment.
	var likes_rain := 0.0
	var post := -1 ## Number of the fixed place where they stand, or -1.

var _people: Array[Array] = []
var _drawings: Array[MultiMesh] = []
var _simple_drawings: Array[MultiMesh] = [] ## The same looks with less detail, for far away.
var _umbrellas := MultiMesh.new()
var _shades := MultiMesh.new() ## The soft dark spot under everybody's feet.
var _paths_near := {} # Map square -> [path number, point number] pairs.
var _posts_near := {} # Map square -> numbers of the fixed places in it.
var _post_taken := {} # Numbers of the fixed places where somebody stands.


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for number in city.sidewalks.size():
		var path := city.sidewalks[number]
		if path[0].distance_to(path[-1]) < 20.0:
			continue # Too short for a walk.
		for i in range(1, path.size()):
			var square := Vector2i((path[i] / CELL).floor())
			_paths_near.get_or_add(square, []).append(Vector2i(number, i))
	for number in city.posts.size():
		_posts_near.get_or_add(Vector2i((_post_place(number) / CELL).floor()), []).append(number)
	var material := ShaderMaterial.new()
	material.shader = preload("res://people/person.gdshader")
	material.set_shader_parameter("picture", preload("res://people/people.png"))
	material.set_shader_parameter("crowd", true)
	var short_steps: ShaderMaterial = material.duplicate()
	short_steps.set_shader_parameter("step_size", 0.6)
	for look in LOOKS:
		var clothes := short_steps if look.get("outfit", 0) in [BodyShapes.Outfit.LONG_COAT, BodyShapes.Outfit.SKIRT] else material
		var drawing := MultiMesh.new()
		_draw_many(drawing, BodyShapes.whole_person(look), people_per_look, clothes)
		var simple := MultiMesh.new()
		_draw_many(simple, BodyShapes.whole_person(look, true), people_per_look, clothes).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_simple_drawings.append(simple)
		_drawings.append(drawing)
		var group: Array[Someone] = []
		for i in people_per_look:
			group.append(Someone.new())
		_people.append(group)
	var cloth: ShaderMaterial = material.duplicate()
	cloth.set_shader_parameter("umbrella", true)
	_draw_many(_umbrellas, BodyShapes.umbrella(), people_per_look * LOOKS.size(), cloth)
	var spot := PlaneMesh.new()
	spot.size = Vector2(1.1, 1.1)
	_draw_many(_shades, spot, people_per_look * LOOKS.size(), preload("res://city/textures/mat_shade.res")).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _post_place(number: int) -> Vector2:
	return Vector2(city.posts[number][0], city.posts[number][1])


func _draw_many(drawing: MultiMesh, mesh: Mesh, how_many: int, material: Material) -> MultiMeshInstance3D:
	drawing.transform_format = MultiMesh.TRANSFORM_3D
	drawing.use_colors = true
	drawing.use_custom_data = true
	drawing.mesh = mesh
	drawing.instance_count = how_many
	drawing.custom_aabb = AABB(Vector3(-3000, -5, -3000), Vector3(6000, 20, 6000))
	var node := MultiMeshInstance3D.new()
	node.multimesh = drawing
	node.material_override = material
	add_child(node)
	return node


func _process(delta: float) -> void:
	var eye := get_viewport().get_camera_3d().global_position
	var here := Vector2(eye.x, eye.z)
	var rain := weather.rain
	var open_umbrellas := 0
	var close_by: Array[Someone] = []
	var everybody := 0
	for look in _people.size():
		var close := 0
		var far := 0
		for i in _people[look].size():
			var someone: Someone = _people[look][i]
			var distance := someone.place.distance_to(here) if someone.place.is_finite() else INF
			var wants_umbrella := 1.0 if rain > someone.likes_rain else 0.0
			if distance > reach + 10.0:
				if not _appear(someone, here, distance > reach * 2.0):
					continue
				wants_umbrella = 1.0 if rain > someone.likes_rain else 0.0
				someone.umbrella = wants_umbrella
			_walk(someone, here, distance, delta)
			someone.umbrella = move_toward(someone.umbrella, wants_umbrella, delta * 1.5)
			var place := Transform3D(Basis(Vector3.UP, someone.yaw) * Basis.from_scale(someone.size), Vector3(someone.place.x, city.bridge_height(someone.place), someone.place.y))
			_shades.set_instance_transform(everybody, Transform3D(Basis.IDENTITY, place.origin + Vector3.UP * 0.04))
			everybody += 1
			# Only draw what is needed: the detailed body close by, the simple one further away.
			var drawing := _drawings[look] if distance < detail_distance else _simple_drawings[look]
			var number := close if distance < detail_distance else far
			drawing.set_instance_transform(number, place)
			drawing.set_instance_color(number, _color(someone, look, i))
			drawing.set_instance_custom_data(number, Color(someone.step, fposmod(i * 0.377 + look * 0.213, 1.0), pow(fposmod(i * 0.61 + look * 0.29, 1.0), 1.4), someone.umbrella))
			if distance < detail_distance:
				_keep_apart(someone, close_by, delta)
				close_by.append(someone)
				close += 1
			else:
				far += 1
			if someone.umbrella > 0.05:
				_hold_umbrella(open_umbrellas, look + i * 3, someone.umbrella, place)
				open_umbrellas += 1
		_drawings[look].visible_instance_count = close
		_simple_drawings[look].visible_instance_count = far
	_umbrellas.visible_instance_count = open_umbrellas
	_shades.visible_instance_count = everybody


func _hold_umbrella(number: int, color_number: int, open: float, place: Transform3D) -> void:
	_umbrellas.set_instance_transform(number, place * Transform3D(Basis(Vector3(0.75, 0, 0.55).normalized(), 0.32) * Basis.from_scale(Vector3(open, 1, open)), Vector3(0.19, 1.28, -0.34)))
	var color := JACKETS[(color_number * 7 + 3) % JACKETS.size()].srgb_to_linear()
	_umbrellas.set_instance_color(number, Color(color.r, color.g, color.b, 0.0))


## True if somebody is close enough to talk to. They stop and look at you.
func greet(here: Vector3, distance: float) -> bool:
	var you := Vector2(here.x, here.z)
	for group in _people:
		for someone: Someone in group:
			if someone.place.is_finite() and someone.place.distance_to(you) < distance:
				var toward := someone.place.direction_to(you)
				someone.yaw = atan2(-toward.x, -toward.y)
				return true
	return false


## Finds a pavement near the edge of what you can see. Returns false if there is none.
## "everywhere" is for the start, or after a jump on the map: then the street fills at once.
func _appear(someone: Someone, here: Vector2, everywhere: bool) -> bool:
	if randf() < at_posts and _stand_at_post(someone, here, everywhere):
		return true
	for attempt in 6:
		var far := sqrt(randf()) * reach if everywhere else randf_range(reach * 0.75, reach)
		var square := Vector2i(((here + Vector2.from_angle(randf() * TAU) * far) / CELL).floor())
		var choices: Array = _paths_near.get(square, [])
		if choices.is_empty():
			continue
		var choice: Vector2i = choices.pick_random()
		var path := city.sidewalks[choice.x]
		var place := path[choice.y - 1].lerp(path[choice.y], randf())
		if (place.distance_to(here) < reach * 0.7 and not everywhere) or _is_taken(place):
			continue
		_leave_post(someone)
		someone.path = path
		someone.next = choice.y
		someone.way = 1
		if randf() < 0.5:
			someone.way = -1
			someone.next = choice.y - 1
		someone.place = place
		someone.pace = 0.0 if randf() < standing else randf_range(1.05, 1.6)
		someone.side = randf_range(-1.0, 1.0)
		_choose_size(someone)
		someone.likes_rain = randf_range(0.2, 0.8) if randf() < umbrellas else 2.0
		someone.yaw = randf() * TAU
		return true
	return false


func _choose_size(someone: Someone) -> void:
	var tall := randf_range(0.9, 1.06)
	var wide := tall * randf_range(0.92, 1.16)
	someone.size = Vector3(wide, tall, wide)


## Puts somebody behind a market stall, in front of it, or at a tram stop.
func _stand_at_post(someone: Someone, here: Vector2, everywhere: bool) -> bool:
	var free: Array[int] = []
	var middle := Vector2i((here / CELL).floor())
	for x in range(-3, 4):
		for y in range(-3, 4):
			for number: int in _posts_near.get(middle + Vector2i(x, y), []):
				var distance := _post_place(number).distance_to(here)
				if distance < reach and (distance > reach * 0.7 or everywhere) and not _post_taken.has(number):
					free.append(number)
	if free.is_empty():
		return false
	var number: int = free.pick_random()
	var place := _post_place(number)
	_leave_post(someone)
	_post_taken[number] = true
	someone.post = number
	someone.place = place
	someone.yaw = city.posts[number][2]
	someone.pace = 0.0
	someone.likes_rain = 2.0 # They stand under a roof.
	_choose_size(someone)
	return true


func _leave_post(someone: Someone) -> void:
	_post_taken.erase(someone.post)
	someone.post = -1


func _is_taken(place: Vector2) -> bool:
	for group in _people:
		for other: Someone in group:
			if other.place.distance_squared_to(place) < 1.2:
				return true
	return false


func _walk(someone: Someone, here: Vector2, distance: float, delta: float) -> void:
	if someone.pace > 0.0:
		var goal := someone.path[someone.next]
		if someone.place.distance_to(goal) < 0.8 + absf(someone.side):
			if someone.next + someone.way < 0 or someone.next + someone.way >= someone.path.size():
				someone.way = -someone.way # The end of the pavement: walk back.
			someone.next = clampi(someone.next + someone.way, 0, someone.path.size() - 1)
			goal = someone.path[someone.next]
		var forward := someone.place.direction_to(goal)
		goal += forward.orthogonal() * someone.side
		forward = someone.place.direction_to(goal)
		someone.place += forward * someone.pace * delta
		someone.yaw = lerp_angle(someone.yaw, atan2(-forward.x, -forward.y), 1.0 - exp(-5.0 * delta))
		someone.step = fmod(someone.step + someone.pace * 5.2 * delta, TAU)
	if someone.post >= 0: # Sellers go back to their stall when you are gone.
		someone.place = someone.place.move_toward(_post_place(someone.post), delta * 0.8)
		someone.yaw = lerp_angle(someone.yaw, city.posts[someone.post][2], minf(delta, 1.0))
	if distance < 1.3: # Everybody politely steps aside for you.
		var aside := here.direction_to(someone.place)
		someone.place += aside * (1.3 - distance) * 6.0 * delta


## Nobody stands inside somebody else, or in front of a kapsalon counter.
func _keep_apart(someone: Someone, others: Array[Someone], delta: float) -> void:
	for other in others:
		var gap := someone.place.distance_to(other.place)
		if gap < personal_space and gap > 0.001:
			someone.place += other.place.direction_to(someone.place) * (personal_space - gap) * minf(12.0 * delta, 1.0)
	for shop: Dictionary in city.shops:
		var out := Vector2(shop.nx, shop.nz)
		var from_shop := someone.place - Vector2(shop.x, shop.z)
		var in_front := from_shop.dot(out)
		if absf(from_shop.dot(out.orthogonal())) < 3.4 and in_front > 0.0 and in_front < free_at_counter:
			someone.place += out * (free_at_counter - in_front) * minf(3.0 * delta, 1.0)


## The jacket colour. The see-through part (alpha) tells the shader to walk or stand.
func _color(someone: Someone, look: int, number: int) -> Color:
	var color := JACKETS[(number * 5 + look * 3) % JACKETS.size()].srgb_to_linear()
	color.a = 1.0 if someone.pace > 0.0 else 0.0
	return color
