extends SceneTree
# Real speed at 1440p (give 1 for sunset or 2 for night): rides through busy places with the picture on, measures every frame and takes pictures.
var m; var bike
func _initialize(): DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); change_scene_to_file("res://scenes/main.tscn"); run()
func run():
	while current_scene == null: await process_frame
	m = current_scene
	while not m.get_node("Menu").visible: await process_frame
	m.get_node("Menu").close(); bike = m.get_node("Bike"); RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true); var c = m.get_node("City")
	var mood := int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args() else 1; m.get_node("Weather").choose(mood); var q0 = c.shops[0]
	for s in [["shop", Vector3(q0.x, 0, q0.z), 0], ["wdwith", Vector3(-440, 0, -300), 0], ["blaak", Vector3(260, 0, -745), 0], ["coolsingel", Vector3(-200, 0, -850), 1], ["bridge", Vector3(-30, 0, 270), 0], ["wilhelmina", Vector3(180, 0, 760), 1], ["haven", Vector3(480, 0, -640), 0]]:
		m._bike_number = s[2]; bike.change_bike(m.bikes[s[2]]); m.go_to(s[1])
		if s[0] == "bridge": bike.place_at(c.nearest_spot(s[1]).position + Vector3.UP * 0.1, Vector3(0.82, 0, 0.57))
		for i in 40: await process_frame
		var t := []; var gpu := 0.0; var cpu := 0.0; var t0 := Time.get_ticks_usec(); var last := t0; Input.action_press("pedal")
		while Time.get_ticks_usec() - t0 < 4500000:
			await process_frame; var now := Time.get_ticks_usec(); t.append(now - last); last = now; gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
			if bike.speed < 0.3 and t.size() > 200: break
		Input.action_release("pedal"); var n := t.size(); var all := 0.0; for q in t: all += q
		t.sort(); await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg("C:/project lime/tools/_work/shots/p_%s%d.jpg" % [s[0], mood], 0.88)
		print("%s: average %.0f FPS, slowest 1%% %.0f FPS, gpu %.1f ms, draws %d, vram %d MB, ram %d MB" % [s[0], n * 1e6 / all, 1e6 / t[int(n * 0.99)], gpu / n, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576, OS.get_static_memory_usage() / 1048576])
	quit()
