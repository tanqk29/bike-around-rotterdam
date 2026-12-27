extends Node3D
## Places lamp posts and centre-line dashes along the loop when the game starts.
##
## Objects rushing past are what make speed visible. Because they are placed from
## the path, they follow along automatically when you reshape the road.
## They have no collision, so you can ride through the posts.

@export var path: Path3D
@export_range(5.0, 60.0, 1.0) var post_spacing := 18.0
## Distance from the middle of the road to the posts, in metres.
@export_range(2.0, 8.0, 0.1) var post_offset := 3.8
@export_range(2.0, 20.0, 0.5) var dash_spacing := 6.0
@export var post_material: Material
@export var dash_material: Material


func _ready() -> void:
	var post := BoxMesh.new()
	post.size = Vector3(0.12, 4.0, 0.12)
	post.material = post_material
	_place_along_path(post, post_spacing, post_offset, 2.0)

	var dash := BoxMesh.new()
	dash.size = Vector3(0.12, 0.02, 1.5)
	dash.material = dash_material
	_place_along_path(dash, dash_spacing, 0.0, 0.045)


## A MultiMesh draws many copies of one mesh in a single go, which is very fast.
func _place_along_path(mesh: Mesh, spacing: float, side: float, height: float) -> void:
	var length := path.curve.get_baked_length()
	var count := int(length / spacing)

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = count

	for i in count:
		var distance := i * length / count
		var here := path.curve.sample_baked(distance)
		var ahead := path.curve.sample_baked(fmod(distance + 0.5, length))
		var spot := Transform3D(Basis.looking_at(ahead - here), here)
		multimesh.set_instance_transform(i, spot.translated_local(Vector3(side, height, 0.0)))

	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	add_child(instance)
