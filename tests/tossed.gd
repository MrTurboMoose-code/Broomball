extends SceneTree
## Pictures of somebody being thrown out for hitting a referee, for both teams: tests/g.sh tossed.gd   -> shots/tossed.png
var main: Node3D
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func _go() -> void:
	main.save_settings = false; main.opt.scenes = false; seed(3)
	for k in 5: await process_frame
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	for who: int in [1, 6]:
		main.start_game()
		while not main.sim.m.live(): await physics_frame
		main.menu.close(); main.sim.m.ref_hits[who / 5] = who / 5; main.sim.m.hit_ref(main.sim, main.sim.runners[who])
		for k in 60: await physics_frame
		main.opt.scenes = true; main.open_scene("call", {"kind": "ref_hit", "who": who, "hurt": -1, "shot": false}); main.set_process(false)
		var s: Cutscene = main.scene; var n := 0
		for at: Array in [[0, 0.7], [1, 0.15], [1, 0.8]]:
			while s.shot < at[0] or s.t < float(s.shots[at[0]][1]) * at[1]:
				await process_frame; s.step(1 / 60.0)
			await RenderingServer.frame_post_draw
			var i := root.get_texture().get_image(); i.convert(Image.FORMAT_RGB8); i.resize(640, 360, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(i, Rect2i(0, 0, 640, 360), Vector2i(n * 640, 540 * (who / 5))); n += 1
		main.set_process(true); main.end_scene()
	sheet.save_png("res://shots/tossed.png"); print("TOSSED: ALL PASSED"); quit()
