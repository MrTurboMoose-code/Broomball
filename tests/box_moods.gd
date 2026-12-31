extends SceneTree
## The walk to the penalty box: calm, mad, chirping, and smacking the boards (playtest, R46). Pictures: tests/g.sh box_moods.gd --scenes  -> shots/box_moods.png, a row for each
## Without a window: the extra two minutes, how often each comes up, and that nothing of the old stoppage shows after the scene (tests/h.sh box_moods.gd --scenes with X="--fixed-fps 60")
var main: Node3D
var bad := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func live() -> Sim:
	var k := 0
	while (not main.sim.m.live() or main.scene) and k < 2500: k += 1; await physics_frame
	for n in 30: await physics_frame
	return main.sim
func _go() -> void:
	for k in 5: await process_frame
	main.save_settings = false; main.opt.scenes = true; main.opt.replay = false; main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
	var r: Dictionary = main.rules.duplicate(true); r.injuries = false; r.penalty_shots = false; r.fights = false; r.moods = {"mad": 0.0, "chirp": 0.0, "smack": 0.0}
	main.begin(r, main.teams[1], main.teams[2], [0], "medium", 8)
	if DisplayServer.get_name() != "headless": await _pictures()
	else: await _test()
	print("BOX MOODS: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
func penalty(g: Sim, mood: int, who := 6) -> void:
	for n in 3: g.m.r.moods[Match.MOODS[n + 1]] = 1.0 if mood == n + 1 else 0.0
	g.free_ball(null); g.touch(g.runners[who], "broom"); g.m.foul(g, g.runners[who], "tripping", g.runners[1])
func _test() -> void:
	for mood in 4:
		var g := await live(); penalty(g, mood); var k := 0
		check("%s: that's how they'll take it" % Match.MOODS[mood], g.m.mood == mood and g.m.phase == Match.Ph.STOP)
		while not main.scene and k < 400: k += 1; await process_frame
		check("the scene comes", main.scene != null)
		var late := 0; k = 0
		while main.scene and k < 900: k += 1; await process_frame
		for n in 20:
			late += int(g.m.phase == Match.Ph.STOP); await process_frame
		check("and then straight to the line-up", late == 0 and g.m.phase == Match.Ph.DRAW, "%d pictures of the old stoppage" % late)
		var t: float = g.m.pens[-1].t if g.m.pens else 0.0
		check("minutes", absf(t - (240.0 if mood == 3 else 120.0)) < 1.0, "%.0f s" % t)
		g.m.pens.clear(); g.m._fill(g)
	var g: Sim = main.sim; g.m.r.moods = main.rules.moods; var n := [0, 0, 0, 0]
	for k in 10000: g.tick = k * 13; g.m.foul_who = k % 10; n[g.m._mood(g)] += 1
	g.m.foul_who = -1; check("how often", absf(n[1] / 10000.0 - 0.30) < 0.02 and absf(n[2] / 10000.0 - 0.28) < 0.02 and absf(n[3] / 10000.0 - 0.03) < 0.01, str(n))
func _pictures() -> void:
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	var close := "close" in OS.get_cmdline_user_args()
	for row in 4:
		await live(); var who: int = [6, 1, 7, 3][row]
		main.open_scene("call", {"kind": "tripping", "who": who, "hurt": -1, "shot": false, "mood": row}); var s: Cutscene = main.scene; var c := 0
		while main.scene and s.shot < 1: await process_frame; main._look_round(); s.step(1.0 / 60.0)
		for k in 300:
			await process_frame; main._look_round(); if s.step(1.0 / 60.0) or s.shot > 1: break
			main.hud.update(main, 1.0 / 60.0)
			var at: Array = [0.5, 0.9, 1.4, 2.2, 2.9, 3.3] if row < 3 else [0.9, 1.45, 1.70, 2.0, 2.9, 4.2]
			if c < 6 and s.t >= at[c]:
				await RenderingServer.frame_post_draw; var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); var h := im.get_height(); im = im.get_region(_cut(im, s, close)); im.resize(320, 270, Image.INTERPOLATE_LANCZOS); sheet.blit_rect(im, Rect2i(0, 0, 320, 270), Vector2i(c * 320, row * 270)); c += 1
		main.drop_scene()
	sheet.save_png("res://shots/box_moods.png")
func _cut(im: Image, s: Cutscene, close: bool) -> Rect2i:
	var h := im.get_height(); var on: Vector2 = main.cam.unproject_position(s._bad.fig.global_position + Vector3(0, 1.1, 0)) * (float(im.get_width()) / root.get_visible_rect().size.x)
	return Rect2i(int(on.x) - h * 8 / 27, int(on.y) - h / 4, h * 16 / 27, h / 2) if close else Rect2i(im.get_width() / 2 - h * 16 / 27, 0, h * 32 / 27, h)
