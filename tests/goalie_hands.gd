extends SceneTree
## A goalie's blocker and glove close up, from eight sides (playtest, R46). Needs a window: R=1280x720 T=60 tests/g.sh goalie_hands.gd team=3  -> shots/goalie_hands_3.png
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	var main: Node3D = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); main.save_settings = false; main.opt.scenes = false; main.opt.auto = false; seed(5)
	for k in 5: await process_frame
	var t := 0
	for x in OS.get_cmdline_user_args(): if x.begins_with("team="): t = int(x.substr(5))
	main.set_quality("high"); main.begin(main.rules.duplicate(), main.teams[(t + 1) % main.teams.size()], main.teams[t], [0], "medium", 11); main.menu.close()
	for k in 60: await physics_frame
	main.hud.visible = false; main.set_physics_process(false); main.set_process(false)
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 28.0; cam.near = 0.02; var n := 0; var sheet := Image.create(2560, 1440, false, Image.FORMAT_RGB8)
	var f: Figure = main.keepers[1].fig
	for s: String in ["hand_r", "hand_l"]:
		var at: Vector3 = f.global_transform * ((f._now[f._id[s]] as Transform3D).origin)
		for a: float in [0.0, 1.0, 2.2, -1.0]:
			var way := Vector3(cos(a), 0.25, sin(a)).rotated(Vector3.UP, f.rotation.y)
			cam.look_at_from_position(at + way * 1.35, at); cam.current = true
			for k in 4: await process_frame
			await RenderingServer.frame_post_draw; var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(1280, 720, Image.INTERPOLATE_LANCZOS); sheet.blit_rect(im, Rect2i(320, 0, 640, 720), Vector2i(n % 4 * 640, n / 4 * 720)); n += 1
	sheet.save_png("res://shots/goalie_hands_%d.png" % t); quit()
