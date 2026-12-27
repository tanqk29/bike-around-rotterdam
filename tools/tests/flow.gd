extends SceneTree
# Plays one whole kapsalon trip with only the keys, theft included. arg: lock | steal
var P := "C:/project lime/tools/_work/shots/"
var m; var mode := "lock"
func _initialize(): mode = OS.get_cmdline_user_args()[0]; change_scene_to_file("res://scenes/main.tscn"); run()
func snap(n): await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg(P + mode + "_" + n + ".jpg", 0.88)
func wait(s): await create_timer(s, true, false, true).timeout
func tap(a): Input.action_press(a); await physics_frame; await process_frame; await physics_frame; Input.action_release(a); await wait(0.15)
func walk_to(p: Vector3, near := 0.5):
	var w = m.get_node("Walker"); var e = m.get_node("FirstPerson"); var t := 0.0
	while Vector2(p.x - w.global_position.x, p.z - w.global_position.z).length() > near and t < 25.0:
		var d: Vector3 = p - w.global_position; e.look.x = atan2(-d.x, -d.z); Input.action_press("pedal"); await physics_frame; t += 1.0 / 60
	Input.action_release("pedal"); await wait(0.3)
	if t >= 25.0:
		print("off: stuck at ", w.global_position, " goal ", p); var sp = w.get_world_3d().direct_space_state; var q := PhysicsShapeQueryParameters3D.new(); q.shape = CapsuleShape3D.new(); q.shape.radius = 0.6; q.shape.height = 1.6; q.transform.origin = w.global_position + Vector3.UP * 0.9; q.collision_mask = 3
		for h in sp.intersect_shape(q): print("off: touching ", h.collider.name, " shape ", h.shape)
		e.look = Vector2(atan2(-(p - w.global_position).x, -(p - w.global_position).z), -0.3); await wait(0.3); await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg("C:/project lime/tools/_work/shots/stuck.jpg")
	return t < 25.0
func run():
	seed(4); await wait(1.0)
	while current_scene == null or not current_scene.get_node("Menu").visible: await process_frame
	m = current_scene; await snap("menu"); m.get_node("Menu").close(); await wait(0.5)
	var bike = m.get_node("Bike"); var d = m.get_node("Delivery"); var pk = m.get_node("Parking"); var hud = m.get_node("HUD"); var w = m.get_node("Walker")
	if mode == "steal": pk.calm_risk = 1.0; pk.shady_risk = 1.0; pk.highest_risk = 1.0
	var shop = d._shops[0]; pk.shady_person_here = true
	bike.place_at(shop.to_global(Vector3(4.5, 0.1, 4.0)), -shop.global_basis.x); await wait(0.8); await snap("arrive")
	await tap("interact"); await wait(0.3); print("off: ", not bike.is_ridden, " asking: ", hud.is_asking); m.get_node("FirstPerson").look.x = atan2(-(shop.global_position.x + 6 * shop.global_basis.x.x - w.global_position.x), -(shop.global_position.z + 6 * shop.global_basis.x.z - w.global_position.z)); await wait(0.2); await snap("ask")
	if mode == "steal": await tap("steer_right")
	await tap("interact"); await wait(3.0); print("locked: ", pk.is_locked)
	var ok = await walk_to(shop.to_global(Vector3(0.3, 0, 1.9))); m.get_node("FirstPerson").look = Vector2(atan2(shop.global_basis.z.x, shop.global_basis.z.z), 0.05); await wait(0.3); print("at counter: ", ok); await snap("counter")
	await tap("interact"); await wait(0.4); await snap("order"); print("asking: ", hud.is_asking, " ", hud.get_node("Box/Rows/Text").text.replace("\n", " "))
	await tap("interact"); await wait(0.5); print("food: ", d.food != null, " money: ", d.money, " asking (gone): ", hud.is_asking); await snap("food")
	if hud.is_asking: await tap("interact"); await wait(0.4)
	var start = w.global_position.distance_to(bike.global_position); ok = await walk_to(bike.global_position, 1.6); print("bike was ", snappedf(start, 0.1), " m away, reached: ", ok); await snap("back")
	await tap("interact"); await wait(3.2); print("riding: ", bike.is_ridden, " food on bike: ", d.food.get_parent().name); m.get_node("FirstPerson").look = Vector2(0.0, 0.0); await wait(0.2); await snap("riding")
	var to = d.target; var out = (to - d._wall).normalized(); var ball := SphereShape3D.new(); ball.radius = 0.8; var q := PhysicsShapeQueryParameters3D.new(); q.shape = ball; q.collision_mask = 1; var found := false
	for side in [1.0, -1.0]:
		for away in [3.0, 2.0, 1.2, 4.0]:
			var free := true
			for along in range(0, 11):
				q.transform.origin = to + out * away * minf(along / 5.0, 1.0) + out.cross(Vector3.UP) * along * side + Vector3.UP * 1.1; free = free and bike.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
			if free and not found: found = true; bike.place_at(to + out * away + out.cross(Vector3.UP) * 9.0 * side + Vector3.UP * 0.1, -out.cross(Vector3.UP) * side)
	print("free way to the customer: ", found); m.get_node("FirstPerson").look.x = 0.0; await wait(0.7); await snap("customer"); print("too early? ", d.food == null)
	Input.action_press("pedal"); await wait(2.1); Input.action_release("pedal"); Input.action_press("brake"); await wait(1.2); Input.action_release("brake"); await wait(0.5); await snap("paid"); print("paid: ", d.food == null, " money: ", d.money, " text: ", hud.get_node("Message").text.replace("\n", " "))
	quit()
