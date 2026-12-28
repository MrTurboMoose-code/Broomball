extends SceneTree
## The light in every rink: a face-off, close at the boards, in front of the net, the whole rink.
## tests/g.sh light.gd [quality=high] [places=arena,old] [name=light]     Saves shots/<name>_<place>.jpg
var main: Node3D
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func _go() -> void:
	var q := "high"; var places := ["arena", "old", "stclaude", "minnedosa", "lake"]; var nm := "light"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("quality="): q = a.substr(8)
		if a.begins_with("places="): places = Array(a.substr(7).split(","))
		if a.begins_with("name="): nm = a.substr(5)
	main.save_settings = false; main.opt.scenes = false; main.opt.replay = false; main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
	for k in 5: await process_frame
	for place: String in places:
		seed(4); var r: Dictionary = main.rules.duplicate(); main.rules.place = place; r.place = place
		main.begin(r, main.teams[1], main.teams[2], [0], "medium", 8); main.set_quality(q)
		var g: Sim = main.sim; var t := 0
		while not g.m.live() and t < 3000: t += 1; await physics_frame
		for k in 150: await physics_frame
		var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
		main.hud.visible = false
		for n in 4:
			if n == 1:
				for i in 4: g.runners[i].pos = Vector2(-6.0 + i * 3.4, -12.4 + (i % 2) * 0.7); g.runners[i].vel = Vector2.ZERO
			if n > 0: main.set_process(false)
			if n == 1: await physics_frame; await physics_frame; main.set_process(true); await process_frame; await process_frame; main.set_process(false)
			if n == 1: main.cam.fov = 50; main.cam.look_at_from_position(Vector3(-1.5, 2.6, -5.2), Vector3(0.0, 0.8, -13.0))
			if n == 2: main.cam.fov = 45; main.cam.look_at_from_position(Vector3(19.5, 2.2, 5.0), Vector3(27.0, 0.6, 0.0))
			if n == 3: main.cam.fov = 65; main.cam.look_at_from_position(Vector3(-24.0, 5.2, 8.0), Vector3(6.0, 0.0, -3.0))
			await process_frame; await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(960, 540, Image.INTERPOLATE_LANCZOS); sheet.blit_rect(im, Rect2i(0, 0, 960, 540), Vector2i(n % 2 * 960, n / 2 * 540))
			main.set_process(true)
		sheet.save_jpg("res://shots/%s_%s.jpg" % [nm, place], 0.9); main.hud.visible = true; print(place, " done")
	quit()
