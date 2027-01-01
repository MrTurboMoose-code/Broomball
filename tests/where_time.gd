extends SceneTree
## Where the processor's time goes in a frame, by hand. R=1920x1080 tests/g.sh where_time.gd [q=ultra]
var main: Node3D
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func _go() -> void:
	main.save_settings = false; seed(4); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
	for k in 5: await process_frame
	main.begin(main.rules.duplicate(), main.teams[0], main.teams[2], [0], "medium", 12); main.brain.everyone = true; main.opt.replay = false; main.opt.auto = false
	var q := "high"
	for a in OS.get_cmdline_user_args(): if a.begins_with("q="): q = a.substr(2)
	main.set_quality(q)
	for k in 300: await process_frame
	var t0 := Time.get_ticks_usec()
	for k in 600: await process_frame
	print("%s, as it is: %.0f fps (debug build %s)" % [q, 600e6 / (Time.get_ticks_usec() - t0), OS.is_debug_build()])
	main.set_process(false); main.set_physics_process(false)
	var pr := 0; var ph := 0; var n := 0; var ticks := 0; var owed := 0.0; var last := Time.get_ticks_usec()
	t0 = last
	while n < 600:
		await process_frame
		var now := Time.get_ticks_usec(); var dt := (now - last) / 1e6; last = now; owed += dt
		while owed > 1.0 / 60.0:
			var a := Time.get_ticks_usec(); main._physics_process(1.0 / 60.0); ph += Time.get_ticks_usec() - a; ticks += 1; owed -= 1.0 / 60.0
		main.between = owed * 60.0
		var b := Time.get_ticks_usec(); main._process(dt); pr += Time.get_ticks_usec() - b; n += 1
	main.between = -1.0
	var all := Time.get_ticks_usec() - t0
	print("frame %.2f ms = main._process %.2f + game ticks %.2f (%.2f each) + the rest %.2f" % [all / 600e3, pr / 600e3, ph / 600e3, ph / 1e3 / ticks, (all - pr - ph) / 600e3])
	for k in 60: await process_frame
	t0 = Time.get_ticks_usec()
	for k in 300: await process_frame
	print("nothing of ours running: %.2f ms a frame" % ((Time.get_ticks_usec() - t0) / 300e3))
	quit()
