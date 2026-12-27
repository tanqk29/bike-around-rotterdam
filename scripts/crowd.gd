class_name Crowd
extends Node3D
## The people on the pavements. They only exist close to you: whoever is far away
## quietly comes back somewhere else nearby. Every look is drawn in one go (a
## MultiMesh), which is why so many people cost so little.

@export var city: City
## How many people of each of the 6 looks.
@export_range(0, 60, 1) var people_per_look := 20
## They appear and disappear this far away, in metres.
@export_range(30.0, 200.0, 5.0) var reach := 95.0

const CELL := 40.0
## Hair style, long coat, woman: see body_shapes.gd.
const LOOKS := [[0, false, false], [1, false, true], [2, false, false], [0, true, false], [3, true, true], [1, true, true]]
const JACKETS: Array[Color] = [Color(0.12, 0.13, 0.15), Color(0.2, 0.24, 0.18), Color(0.3, 0.1, 0.09), Color(0.16, 0.2, 0.3),
		Color(0.42, 0.37, 0.29), Color(0.33, 0.34, 0.34), Color(0.5, 0.36, 0.14), Color(0.24, 0.18, 0.15)]

class Someone:
	var path: PackedVector2Array
	var next := 1 ## Which point of the pavement they walk to.
	var way := 1 ## 1 = along the pavement, -1 = back.
	var place := Vector2.INF
	var pace := 1.3 ## 0 = standing still.
	var yaw := 0.0
	var step := 0.0
	var side := 0.0 ## How far from the middle of the pavement.
	var size := 1.0

var _people: Array[Array] = []
var _drawings: Array[MultiMesh] = []
var _paths_near := {} # Map square -> [path number, point number] pairs.


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for number in city.sidewalks.size():
		var path := city.sidewalks[number]
		if path[0].distance_to(path[-1]) < 20.0:
			continue # Too short for a walk.
		for i in range(1, path.size()):
			var square := Vector2i((path[i] / CELL).floor())
			_paths_near.get_or_add(square, []).append(Vector2i(number, i))
	var material := ShaderMaterial.new()
	material.shader = preload("res://people/person.gdshader")
	material.set_shader_parameter("picture", preload("res://people/people.png"))
	material.set_shader_parameter("crowd", true)
	for look: Array in LOOKS:
		var drawing := MultiMesh.new()
		drawing.transform_format = MultiMesh.TRANSFORM_3D
		drawing.use_colors = true
		drawing.use_custom_data = true
		drawing.mesh = BodyShapes.whole_person(look[0], look[1], look[2])
		drawing.instance_count = people_per_look
		drawing.custom_aabb = AABB(Vector3(-3000, -5, -3000), Vector3(6000, 20, 6000))
		var node := MultiMeshInstance3D.new()
		node.multimesh = drawing
		node.material_override = material
		add_child(node)
		_drawings.append(drawing)
		var group: Array[Someone] = []
		for i in people_per_look:
			group.append(Someone.new())
		_people.append(group)


func _process(delta: float) -> void:
	var eye := get_viewport().get_camera_3d().global_position
	var here := Vector2(eye.x, eye.z)
	for look in _people.size():
		for i in _people[look].size():
			var someone: Someone = _people[look][i]
			var distance := someone.place.distance_to(here) if someone.place.is_finite() else INF
			if distance > reach + 10.0:
				if not _appear(someone, here, distance == INF):
					_drawings[look].set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3.DOWN * 50))
					continue
				_drawings[look].set_instance_color(i, _color(someone, look, i))
			_walk(someone, here, distance, delta)
			var turned := Basis(Vector3.UP, someone.yaw).scaled(Vector3.ONE * someone.size)
			_drawings[look].set_instance_transform(i, Transform3D(turned, Vector3(someone.place.x, 0.0, someone.place.y)))
			_drawings[look].set_instance_custom_data(i, Color(someone.step, fposmod(i * 0.37 + look * 0.21, 1.0), fposmod(i * 0.61 + look * 0.13, 1.0), 0.0))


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
func _appear(someone: Someone, here: Vector2, first_time: bool) -> bool:
	for attempt in 6:
		var far := sqrt(randf()) * reach if first_time else randf_range(reach * 0.75, reach)
		var square := Vector2i(((here + Vector2.from_angle(randf() * TAU) * far) / CELL).floor())
		var choices: Array = _paths_near.get(square, [])
		if choices.is_empty():
			continue
		var choice: Vector2i = choices.pick_random()
		someone.path = city.sidewalks[choice.x]
		someone.next = choice.y
		someone.way = 1
		if randf() < 0.5:
			someone.way = -1
			someone.next = choice.y - 1
		someone.place = someone.path[choice.y - 1].lerp(someone.path[choice.y], randf())
		someone.pace = 0.0 if randf() < 0.18 else randf_range(1.05, 1.6)
		someone.side = randf_range(-0.7, 0.7)
		someone.size = randf_range(0.93, 1.05)
		someone.yaw = randf() * TAU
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
	if distance < 1.3: # Everybody politely steps aside for you.
		var aside := here.direction_to(someone.place)
		someone.place += aside * (1.3 - distance) * 6.0 * delta


## The jacket colour. The see-through part (alpha) tells the shader to walk or stand.
func _color(someone: Someone, look: int, number: int) -> Color:
	var color := JACKETS[(number * 5 + look * 3) % JACKETS.size()].srgb_to_linear()
	color.a = 1.0 if someone.pace > 0.0 else 0.0
	return color
