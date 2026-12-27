extends SceneTree
# Rides head-on into walls, and measures whether the falling body stays in one piece.
func _initialize(): change_scene_to_file("res://scenes/main.tscn"); run()
func run():
	while current_scene == null: await process_frame
	var m = current_scene
	while not m.get_node("Menu").visible: await process_frame
	m.get_node("Menu").close(); var bike = m.get_node("Bike"); var r = m.get_node("Bike/Visual/Rider"); var space = bike.get_world_3d().direct_space_state; var city = m.get_node("City"); var falls := 0; var worst := 0.0; var bad := 0
	for shop in city.customers:
		if falls >= 24: break
		var n := Vector3(shop.nx, 0, shop.nz); var from := Vector3(shop.x, 0.1, shop.z) + n * 5.0
		var hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3.UP, from - n * 8 + Vector3.UP, 1)); if hit.is_empty(): continue
		bike.place_at(from, -n); m._look_from_behind = falls % 2 == 0; bike.velocity = -n * 7.0; bike.set("speed", 7.0); Input.action_press("pedal")
		for i in 50: await physics_frame; if bike.is_crashed: break
		Input.action_release("pedal"); if not bike.is_crashed: continue
		falls += 1; for i in 60: await physics_frame
		if r._falling.is_empty(): continue
		var t: Vector3 = r._falling["Torso"].global_position; var h: Vector3 = r._falling["Head"].global_position; worst = maxf(worst, t.distance_to(h)); if t.distance_to(h) > 0.55 or (h - hit.position).dot(hit.normal) < 0: bad += 1
		if falls in [1, 6]: await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg("C:/project lime/tools/_work/shots/crash%d.jpg" % falls)
	print("falls ", falls, " head lost ", bad, " furthest head ", snappedf(worst, 0.01), " m"); quit()
