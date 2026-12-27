extends SceneTree
## Close-ups of jerseys while running, stopping, turning and lying down: tests/g.sh cloth.gd. Without a window it checks they move and settle.
var main: Node3D
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func _go() -> void:
	main.save_settings = false
	for k in 5: await process_frame
	main.start_practice(); await process_frame
	var pic := DisplayServer.get_name() != "headless"; var box := {"i": SimInput.new()}; var most := 0.0; var worst := 0.0; var rest := 0.0
	main.scripted = func(_g: Sim) -> SimInput: return box.i
	var g: Sim = main.sim; g.rpos = Vector2(-12, 0); g.bpos = Vector3(-20, 0.073, 9); g.runners[0].lost_t = 99.0
	var a: Actor = main.actors[0]
	for t in 330:
		var i := SimInput.new(); box.i = i; i.move = Vector2(1, 0) if t > 30 and t < 130 else (Vector2(0, -1) if t >= 130 and t < 165 else Vector2.ZERO); i.sprint = t > 70 and t < 130; i.dive = t == 164
		await physics_frame; await process_frame
		g.bpos = Vector3(-20, 0.073, 9)
		most = maxf(most, a.fig._drape.length()); worst = maxf(worst, a.fig._drape_v.length())
		if t == 29: rest = a.fig._drape_v.length()
		if pic and t in [28, 60, 64, 110, 116, 134, 140, 180]:
			var p := a.fig.position; main.set_process(false); main.cam.fov = 34
			main.cam.look_at_from_position(p + Vector3(0.6, 1.3, -3.2), p + Vector3(0, 0.95, 0)); await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://shots/j_%d.png" % t); main.set_process(true)
	var ok := most > 0.05 and most <= 0.121 and rest < 0.02
	print("%s  the jersey swings up to %.0f cm, and hangs still when they do" % ["ok  " if ok else "FAIL", most * 100.0]); print("CLOTH: ", "ALL PASSED" if ok else "1 FAILED"); quit(int(not ok))
