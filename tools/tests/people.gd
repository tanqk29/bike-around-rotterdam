extends SceneTree
# Are people at the height of the ground, out of buildings, and not jumping?
func _initialize(): change_scene_to_file("res://scenes/main.tscn"); run()
func run():
	while current_scene == null: await process_frame
	var m = current_scene
	while not m.get_node("Menu").visible: await process_frame
	m.get_node("Menu").close(); var c = m.find_children("*", "Crowd", true, false)[0]; var city = m.get_node("City"); var space = m.get_node("Bike").get_world_3d().direct_space_state
	var places := {Willemsbrug = Vector3(790, 0, -460), Erasmusbrug = Vector3(60, 0, 325), Quay = Vector3(-97, 0, 258)}
	places.merge({Binnenrotte = Vector3(176, 0, -975), Schouwburgplein = Vector3(-738, 0, -962), Leuvehaven = Vector3(-101, 0, -560), Pier = Vector3(60, 0, 884), Tramstop = Vector3(470, 0, 527), Rijnhaven = Vector3(606, 0, 812), Quays = Vector3(284, 0, 232), Blaak = Vector3(322, 0, -806)}); var ball := SphereShape3D.new(); ball.radius = 0.12; var stuck_at := {}
	for s in city.shops: places["Shop " + s.street] = Vector3(s.x + s.nx * 5, 0, s.z + s.nz * 5)
	for k in places:
		m.go_to(places[k]); for i in 30: await process_frame
		var seen := 0; var wrong := 0; var jump := 0.0; var at_counter := 0; var before := {}
		for f in 150:
			await process_frame
			for g in c._people: for p in g:
				if not p.place.is_finite(): continue
				if before.has(p) and before[p].distance_to(p.place) < 20.0: jump = maxf(jump, before[p].distance_to(p.place))
				before[p] = p.place
		for g in c._people: for p in g:
			if not p.place.is_finite(): continue
			seen += 1; var y: float = city.bridge_height(p.place); var from := Vector3(p.place.x, y + 1.0, p.place.y); var hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 12.0, 1))
			if hit.is_empty() or absf(hit.position.y - y) > 0.35: wrong += 1
			var look := PhysicsShapeQueryParameters3D.new(); look.shape = ball; look.collision_mask = 1; look.transform.origin = Vector3(p.place.x, y + 0.7, p.place.y)
			if not space.intersect_shape(look, 1).is_empty(): stuck_at[p.place.snapped(Vector2.ONE)] = "post" if p.post >= 0 else "walking"
			for s in city.shops: var d: Vector2 = p.place - Vector2(s.x, s.z); var o := Vector2(s.nx, s.nz); if absf(d.dot(o.orthogonal())) < 3.0 and d.dot(o) > -0.5 and d.dot(o) < 3.0: at_counter += 1
		print("%s: %d people, %d at a wrong height, biggest step %.2f m, at a counter %d, at a post %d, inside something %s" % [k, seen, wrong, jump, at_counter, c._post_taken.size(), stuck_at]); stuck_at.clear()
		if k == "Willemsbrug": await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg("C:/project lime/tools/_work/shots/people_w.jpg")
	quit()
