extends SceneTree
## The broom in a won face-off (R47): three ways the ball can go, eight moments each, from beside the dot. tests/g.sh draw_won.gd [right] [front] saves shots/draw_won.png. Without a window it checks that the broom goes along with the ball, for both hands
var main: Node3D
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func _go() -> void:
	main.save_settings = false; main.opt.scenes = false; main.opt.replay = false
	for k in 5: await process_frame
	var bad := 0; var seen := DisplayServer.get_name() != "headless"; var front := "front" in OS.get_cmdline_user_args(); var at := [-3, 1, 3, 5, 8, 12, 18, 28]; var z := 400
	var ways := {"back": Vector2(-1, 0.02), "right": Vector2(-0.5, 0.85), "left": Vector2(-0.3, -0.9)}; var sheet := Image.create(z * at.size(), z * ways.size(), false, Image.FORMAT_RGB8); var row := 0
	for hand: float in ([1.0 if "right" in OS.get_cmdline_user_args() else -1.0] if seen else [-1.0, 1.0]): for nm: String in ways:
		var press := {"on": false, "aim": ways[nm]}
		main.scripted = func(_g: Sim) -> SimInput:
			var i := SimInput.new(); i.aim = press.aim
			if press.on: i.pass_power = 0.0
			return i
		main.begin(main.rules.duplicate(), main.teams[1], main.teams[2], [0], "medium", 5)
		for k in 30: await physics_frame
		var g: Sim = main.sim; g.m.drop_t = 0.4; main.hud.visible = false; var c := Camera3D.new(); c.fov = 32; main.add_child(c)
		c.look_at_from_position(Vector3(0.1, 1.6, 4.4) if not front else Vector3(3.4, 2.6, 2.4), Vector3(-0.35, 0.65, 0)); var p: Runner = g.m.centre(g, 0)
		var a: Actor = main.actors[p.idx]; p.hand = hand; a.fig.person.shoots = "L" if hand < 0.0 else "R"; a.fig._m = hand; a.fig.start_over()
		var won := -99; var from := Vector2.ZERO; var way := Vector2.ZERO; var far := 0.0; var up := 0.0
		for k in 120:
			press.on = g.m.phase == Match.Ph.PLAY and g.m.won_by < 0
			if won == -99 and g.m.phase == Match.Ph.DRAW and g.m.drop_t < 0.05 and seen: await _snap(c, sheet, 0, row, z)
			await physics_frame
			if won == -99 and g.m.won_by >= 0: won = k; from = g.m.spot; way = g.ballv2().normalized()
			if won != -99 and k - won < 26:
				await process_frame; var h: Vector3 = a.fig._head.global_position; var along := (Vector2(h.x, h.z) - from).dot(way)
				if along > far: far = along; up = h.y
			if won != -99 and k - won in at and seen: await _snap(c, sheet, at.find(k - won), row, z)
		var ok := won != -99 and far > 0.38 and up < 0.32; bad += int(not ok)      # the middle of the head is about 0.2 up when it lies on the ice
		print("%s  %s-handed, ball goes %s: the broom goes %.2f m along with it, %.2f up" % ["ok  " if ok else "FAIL", "left" if hand < 0.0 else "right", nm, far, up]); c.queue_free(); row += 1
	if seen: sheet.save_png("res://shots/draw_won.png")
	print("DRAW WON: %s" % ("ALL PASSED" if bad == 0 else "%d FAILED" % bad)); quit(bad)
func _snap(c: Camera3D, sheet: Image, col: int, row: int, z: int) -> void:
	c.make_current(); await process_frame; await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); var h := im.get_height(); im = im.get_region(Rect2i(im.get_width() / 2 - h / 2, 0, h, h)); im.resize(z, z); sheet.blit_rect(im, Rect2i(0, 0, z, z), Vector2i(col * z, row * z))
