extends SceneTree
# No pictures: long rides on autopilot at 5x speed, water, map edge, and 1000 stops of theft and tips.
var m; var bike
func _initialize(): change_scene_to_file("res://scenes/main.tscn"); run()
func path(from: Vector3, to: Vector3) -> Array:
	var c = m.get_node("City"); var all := []; for q in c._spots.values(): all.append_array(q)
	var a := AStar3D.new(); var cell := {}
	for i in all.size(): a.add_point(i, all[i].position); var k := Vector2i(floori(all[i].position.x / 10), floori(all[i].position.z / 10)); cell[k] = cell.get(k, []) + [i]
	for i in all.size():
		var k := Vector2i(floori(all[i].position.x / 10), floori(all[i].position.z / 10))
		for x in range(-1, 2):
			for y in range(-1, 2):
				for j in cell.get(k + Vector2i(x, y), []):
					if j > i and all[i].position.distance_to(all[j].position) < 9.0: a.connect_points(i, j)
	return a.get_point_path(a.get_closest_point(from), a.get_closest_point(to))
func ride(n: String, bike_no: int, from: Vector3, to: Vector3):
	bike.change_bike(m.bikes[bike_no]); var p := path(from, to); if p.size() < 3: print(n, ": no road found ", p.size()); return
	var long := 0.0; for i in range(1, p.size()): long += p[i].distance_to(p[i - 1])
	bike.place_at(p[0] + Vector3.UP * 0.1, p[3] - p[0]); var i := 1; var falls := 0; var t := 0.0; var stuck := 0; var bumps := [0]; var top := 0.0; var high := 0.0; var was := false; var still := 0.0
	var f := func(_s): bumps[0] += 1
	bike.bumped.connect(f); var where := []
	while i < p.size() and t < long / 3.0 + 40:
		while i < p.size() and Vector2(p[i].x - bike.position.x, p[i].z - bike.position.z).length() < 5.5: i += 1
		if i >= p.size(): break
		var d: Vector3 = bike.global_basis.inverse() * (p[i] - bike.global_position); var an := atan2(d.x, -d.z); var s := clampf(an * 1.6, -1, 1)
		Input.action_press("steer_right", maxf(s, 0)); Input.action_press("steer_left", maxf(-s, 0)); var fast: bool = absf(an) > 0.5 and bike.speed > 3.2
		Input.action_press("brake", 0.6 if fast else 0.0); Input.action_press("pedal", 0.0 if fast else 1.0)
		if not fast: Input.action_release("brake")
		await physics_frame; t += 1.0 / 60; top = maxf(top, bike.speed); high = maxf(high, bike.position.y)
		if bike.is_crashed and not was: falls += 1; where.append(Vector2i(bike.position.x, bike.position.z))
		was = bike.is_crashed; still = still + 1.0 / 60 if absf(bike.speed) < 0.4 and not bike.is_crashed else 0.0
		if still > 5.0: stuck += 1; still = 0.0; where.append("stuck %d,%d" % [bike.position.x, bike.position.z]); bike.place_at(p[mini(i + 1, p.size() - 1)] + Vector3.UP * 0.1, p[mini(i + 3, p.size() - 1)] - p[i])
	for a in ["pedal", "brake", "steer_left", "steer_right"]: Input.action_release(a)
	bike.bumped.disconnect(f); print("%s: %d m, arrived %s in %d s, falls %d, stuck %d, bumps %d, top %.0f km/h, highest %.1f m %s" % [n, long, i >= p.size(), t, falls, stuck, bumps[0], top * 3.6, high, where])
func wait(n): for i in n: await physics_frame
func run():
	Engine.physics_ticks_per_second = 300; Engine.time_scale = 5.0; Engine.max_physics_steps_per_frame = 60
	while current_scene == null: await process_frame
	m = current_scene; await wait(40); var part: String = OS.get_cmdline_user_args()[0]
	while not m.get_node("Menu").visible: await physics_frame
	m.get_node("Menu").close(); bike = m.get_node("Bike"); await wait(5)
	var pk = m.get_node("Parking"); var d = m.get_node("Delivery")
	if part == "a": await ride("Lemon, over the Erasmusbrug to Hotel New York", 0, Vector3(-545, 0, -318), Vector3(-22, 0, 940)); quit(); return
	if part == "b": await ride("Fatbike, Markthal and Willemsbrug", 1, Vector3(-120, 0, -940), Vector3(860, 0, -360)); quit(); return
	# Theft against locking, 1000 stops each, with the game's own rules.
	seed(1)
	for b in m.bikes.size():
		var out := []
		for how in ["always lock", "never lock", "lock when shady"]:
			var sum := 0.0; var stolen := 0
			for k in 1000:
				var shady: bool = randf() < pk.shady_visits; var lock: bool = how == "always lock" or (how == "lock when shady" and shady)
				var warm := exp(-(100.0 + (5.0 if lock else 0.0)) / 200.0); sum += 4.0 + 440.0 * d.pay_per_metre + d.tip_for(warm, 0.93, lock)
				if not lock and randf() < pk.theft_risk(shady, m.bikes[b]): sum -= pk.theft_cost; stolen += 1
			out.append("%s € %.2f per stop (%d stolen)" % [how, sum / 1000, stolen])
		print(m.bikes[b].display_name, ": ", ", ".join(out))
	# Water, and the edge of the map.
	bike.place_at(Vector3(-20, 0.1, 480), Vector3.FORWARD); await wait(150); print("out of the water: y %.2f, on land: %s" % [bike.position.y, bike.position.y > -0.3])
	bike.place_at(Vector3(-900, 0.1, -500), Vector3.LEFT); await wait(30); print("back on the map: ", not m.get_node("City").is_outside(bike.position), " ", bike.position.round())
	quit()
