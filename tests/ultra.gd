extends SceneTree
## Ultra and the background out of focus. R=1920x1080 tests/g.sh ultra.gd [name=ultra]  -> shots/<name>_<play|replay|scene>_<high|ultra>.png; without a window (run.sh) only the checks.
var main: Node3D
var bad := 0
func check(what: String, ok: bool, more := "") -> void:
	bad += int(not ok); print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more])
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func both(shot: String) -> void:
	if DisplayServer.get_name() == "headless": return
	main.set_process(false); paused = true
	for q: String in ["high", "ultra"]:
		main.set_quality(q)
		for k in 12: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://shots/ultra_%s_%s.png" % [shot, q])
	main.set_process(true); paused = false
func _go() -> void:
	main.save_settings = false; main.opt.auto = false; seed(4);
	for k in 5: await process_frame
	main.begin(main.rules.duplicate(), main.teams[0], main.teams[2], [0], "medium", 12); main.brain.everyone = true
	check("only PCs with the full renderer get the choice", main.can_ultra() == (RenderingServer.get_current_rendering_method() == "forward_plus"))
	main.set_quality("ultra")
	check("picked, it stays picked, and the rest sees High", main.opt.quality == "ultra" and main.level() == "high")
	check("the extras are on if the PC can", (main.finish != null) == main.can_ultra() and main.env.ssil_enabled == main.can_ultra())
	for k in 300: await physics_frame
	await process_frame
	check("everything is sharp while you play", not main._lens.dof_blur_far_enabled)
	await both("play")
	main.set_quality("high"); check("back on High they're gone", main.finish == null and not main.env.ssil_enabled and root.get_viewport().screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED)
	main.opt.auto = true; main.set_quality("high"); var w: Sim = main.sim
	check("High never turns into Ultra by itself", main.opt.quality == "high"); main.opt.auto = false
	for q: String in ["ultra", "high", "medium", "low"]:
		main.set_quality(q); main.focus(5.0)
		check("out of focus on %s: %s" % [q, q in ["ultra", "high"] and main.can_ultra()], main._lens.dof_blur_far_enabled == (q in ["ultra", "high"] and main.can_ultra()))
		if main._lens.dof_blur_far_enabled: check("  and whoever it's about stays sharp", main._lens.dof_blur_far_distance >= 7.9)
	main.set_quality("high"); main.focus(20.0); check("a view from far off stays sharp", not main._lens.dof_blur_far_enabled); main.focus(0.0)
	var n := 0; main._foul_at = 6; main._foul_on = 1; main._mark = main._tape.size() - 50; main._start_replay(maxf(main._tape.size() - 120.0, 0.0), 3)
	check("a replay came", main._replay >= 0.0, "%d" % main._replay_cam)
	for k in 30: await physics_frame
	await process_frame
	if main._replay >= 0.0: check("out of focus in it", main._lens.dof_blur_far_enabled == main.can_ultra()); await both("replay")
	n = 0
	while main._replay >= 0.0 and n < 1500: n += 1; await physics_frame
	for k in 4: await process_frame
	check("sharp again after it", main.scene != null or not main._lens.dof_blur_far_enabled)
	main.opt.scenes = true; main.open_scene("start"); for k in 260: await physics_frame
	if main.scene: await both("scene")
	print("ULTRA: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
