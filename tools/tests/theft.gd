extends SceneTree
# 40 thefts at every shop: how far away is the new bike, and can you see it from the old place?
func _initialize(): change_scene_to_file("res://scenes/main.tscn"); run()
func run():
	while current_scene == null: await process_frame
	var m = current_scene
	while not m.get_node("Menu").visible: await process_frame
	m.get_node("Menu").close(); var bike = m.get_node("Bike"); var p = m.find_child("Parking"); var city = m.get_node("City"); p.shady_person_here = true; var w = m.get_node("Walker"); var d = m.get_node("Delivery")
	for shop in city.shops:
		var n := 0; var bad := 0; var far := 0.0; var tries := 0
		while n < 40 and tries < 2000:
			tries += 1; var spot = city.nearest_spot(Vector3(shop.x + shop.nx * 5, 0, shop.z + shop.nz * 5)); p.shop_here = null; bike.place_at(spot.position + Vector3.UP * 0.1, Vector3.FORWARD.rotated(Vector3.UP, spot.yaw)); bike.set_ridden(false); p.is_locked = false; w.global_position = Vector3(shop.x + shop.nx * 1.6, 0.05, shop.z + shop.nz * 1.6); p.shop_here = d._shops[city.shops.find(shop)]
			var before: Vector3 = bike.global_position; await physics_frame
			if not p.try_to_steal(): continue
			n += 1; far = maxf(far, w.global_position.distance_to(bike.global_position)); if not p._can_see(w.global_position, bike.global_position): bad += 1; print('  bad at ', bike.global_position)
		print("shop ", shop.street, ": thefts ", n, " behind a wall ", bad, " furthest ", snappedf(far, 0.1))
	quit()
