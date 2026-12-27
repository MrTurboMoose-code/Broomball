extends SceneTree
## The cutscenes. Pictures of every shot: tests/g.sh scenes.gd --scenes [cup]   -> shots/scene_*.png on two sheets
## Without a window, a test that they start, end, can be skipped, and that the game-over sheet still comes:
## godot --headless --fixed-fps 60 --path . -s tests/scenes.gd -- --no-settings --scenes
var main: Node3D
var bad := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func press(e: InputEvent) -> void:
	e.set("pressed", true); main.get_viewport().push_input(e)
func over(home: int, away: int) -> void:
	var g: Match = main.sim.m; g.score[0] = home; g.score[1] = away; g.shots[0] = 21; g.shots[1] = 17; g.half = 2; g.phase = Match.Ph.PLAY; g.clock = 0.02
	for k in 900:
		if g.phase == Match.Ph.OVER: break
		await physics_frame
func _go() -> void:
	for k in 5: await process_frame
	seed(3)
	if DisplayServer.get_name() == "headless": await _test()
	else: await _pictures()
	quit(int(bad > 0))
func _pictures() -> void:
	var cup := "cup" in OS.get_cmdline_user_args()
	main.opt.team = 2; main.opt.foe = 5
	if cup: main.season = Season.start(main.teams.slice(0, 8), main.teams[2].name, 5); main.season.d.round = main.season.normal_rounds() + 1; main.season.d.rounds = main.season.d.rounds + [[], [[main.teams[2].name, main.teams[5].name]]]; main.start_season_game("season")
	else: main.start_game()
	await _sheet("start")
	main.end_scene(); main.playing = ""
	await over(4, 2)
	while main.scene == null: await process_frame
	await _sheet("end")
func _sheet(what: String) -> void:
	var sheet := Image.create(1920, 1440, false, Image.FORMAT_RGB8); var n := 0; var s: Cutscene = main.scene; main.set_process(false)
	var goes: Array = [0.12, 0.5, 0.9]
	for k in s.shots.size():
		for at: float in goes:
			while s.shot < k or s.t < float(s.shots[k][1]) * at:
				await process_frame
				main._look_round(); main._neighbours(); s.step(1.0 / 60.0); main.hud.update(main, 1.0 / 60.0)
			await process_frame; await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
			if at == 0.5: im.save_png("res://shots/scene_%s_%d.png" % [what, k])
			im.resize(640, 360, Image.INTERPOLATE_LANCZOS); sheet.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(n % 3 * 640, n / 3 * 360)); n += 1
	sheet.save_png("res://shots/scene_%s.png" % what); main.set_process(true)
func _wait(most: float) -> float:
	var t := 0.0
	while main.scene and t < most: t += 1.0 / 60.0; await process_frame
	return t
func _test() -> void:
	main.opt.scenes = true; main.opt.replay = false
	main.start_game(); check("a game opens with one", main.scene != null and main.scene.kind == "start")
	var tick: int = main.sim.tick; var clock: float = main.sim.m.clock
	for k in 200: await process_frame
	check("the game waits for it", main.sim.tick == tick and main.sim.m.clock == clock)
	var long := 200 / 60.0 + await _wait(30.0); check("it ends by itself", main.scene == null and long < 14.0 and main.mode == "game", "%.1f s" % long)
	for k in 30: await physics_frame
	check("and then the game goes", main.sim.tick > tick)
	check("the scoreboard is back", not main.hud._replaying)
	await over(3, 1); check("the sheet waits for the end one", not main.hud.over())
	for k in 200:
		if main.scene: break
		await process_frame
	check("a game ends with one", main.scene != null and main.scene.kind == "end")
	var walked := 0; long = 0.0
	while main.scene and long < 30.0:                       # the referees keep out of the handshake (playtest, R35)
		var s: Cutscene = main.scene
		if s.shots[s.shot][0] == "hands": for x: Actor in main.officials.people: walked += int(absf(s._spot[x].pos.y - 0.0) < 1.2)
		long += 1.0 / 60.0; await process_frame
	check("the referees don't walk through the handshake", walked == 0, "%d frames in there" % walked)
	check("then the game-over sheet", main.scene == null and main.hud.over() and long < 16.0, "%.1f s" % long)
	for tied: bool in [true, false]:
		main.start_game(); press(InputEventKey.new()); check("the press that started it doesn't skip it", main.scene != null)
		for k in 40: await process_frame
		press([InputEventKey.new(), InputEventScreenTouch.new()][int(tied)]); check("any press skips it", main.scene == null and main.mode == "game" and not main.hud.pause.visible)
		main.rules.ot_can_tie = true; main.sim.m.r.ot_can_tie = true; main.sim.m.won_by = -1
		if tied: main.sim.m.phase = Match.Ph.OVER; main._react("game_over", 1.0, -1)
		else: await over(0, 2)
		for k in 200:
			if main.scene: break
			await process_frame
		check("%s: it has shots to show" % ("a tie" if tied else "a loss"), main.scene != null and main.scene.shots.size() == (1 if tied else 3))
		for k in 60: await process_frame
		press(InputEventJoypadButton.new()); check("skipped to the sheet", main.scene == null and main.hud.over())
	main.start_game(); main.show_menu(); check("leaving stops it", main.scene == null and main.mode == "demo")
	main.opt.scenes = false; main.start_game(); check("and it can be turned off", main.scene == null)
	main.opt.scenes = true; main.fake_pads.assign([0]); main.start_couch(); check("two people on one PC get one too", main.scene != null); main.show_menu()
	print("SCENES: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad)
