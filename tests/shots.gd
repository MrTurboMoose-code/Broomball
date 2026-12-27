extends SceneTree
## Pictures of the real game: menu, face-off, play, goal, replay, benches, building. tests/g.sh shots.gd [q=high|medium|low] [only=play]
var main: Node3D
var k := 0
var q := "high"
var only := ""
var free := false
var jobs: Array = []
var fps: Array[float] = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("q="): q = a.substr(2)
		if a.begins_with("only="): only = a.substr(5)
	DirAccess.make_dir_absolute("res://shots")
	main = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_go.call_deferred()


func snap(nm: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/s_%s%s.png" % [nm, "" if q == "high" else "_" + q])


func wait(n: int) -> void:
	for i in n: await physics_frame


func look(nm: String, from: Vector3, to: Vector3, fov := 50.0) -> void:
	main.set_process(false)
	main.cam.fov = fov
	main.cam.look_at_from_position(from, to)
	await wait(4)
	await snap(nm)
	main.set_process(true)


func want(part: String) -> bool:
	return only == "" or only == part


func _go() -> void:
	seed(5)
	main.set_quality(q)
	await wait(100)
	if want("menu"):
		await wait(200)
		await snap("menu")
		for pg: String in ["quick", "settings"]:
			main.menu.open(pg)
			await wait(20)
			await snap("menu_" + pg)
		main.menu.open("home")
	var r: Dictionary = main.rules.duplicate()
	r.real_minutes_per_half = 5
	main.scripted = func(g: Sim) -> SimInput:
		var i := SimInput.new()
		var at: int = main.my_ctrl()
		if at >= 0: i.move = (g.ball2() - g.runners[at].pos).limit_length(1.0)
		return i
	main.begin(r, main.teams[5], main.teams[6], [0], "medium", 11)
	await wait(50)
	if want("play"): await snap("draw")
	if only == "box":
		var g: Sim = main.sim
		await wait(130)
		g.m.pens.append({"who": 3, "t": 118.0}); g.m.pens.append({"who": 7, "t": 64.0})
		g.m._fill(g)
		main.benches.refresh(g)
		main.officials.call_it("arm", 0.0, 9.0)
		await wait(40)
		await look("box", Vector3(2.5, 2.4, -6.5), Vector3(0.5, 1.2, -13.0), 50)
		await look("ref", main.officials.people[0].fig.position + Vector3(-2.6, 1.7, -3.0), main.officials.people[0].fig.position + Vector3(0, 1.2, 0), 40)
		main.hud.toggle_pause()
		await process_frame
		await process_frame
		await snap("pause")
		paused = false
		quit()
		return
	if only == "calls":                       # a tag, a foul with its replay, a broken ball and a goal, all through the game's own code
		var g: Sim = main.sim
		var live := func() -> void:
			while not g.m.live() or g.dead_t > 0.0: await wait(3)
			await wait(150)
			while not g.m.live() or g.dead_t > 0.0: await wait(3)
		var tell := func(what: Callable) -> void:       # done between ticks, so hand the news to the screen here
			g.events.clear()
			what.call()
			for e: Dictionary in g.events.duplicate(): main._react(e.type, e.power, e.who)
			g.events.clear()
		await live.call()
		tell.call(func() -> void: g.m._whistle(g, "icing", Vector2(20, 7))); await wait(25); await snap("c_tag")
		await live.call()
		var bad: Runner = g.runners[6 if g.last_team == 0 else 1]
		g.last_team = 1 - bad.team
		tell.call(func() -> void: g.m.foul(g, bad, "tripping")); await wait(20); await snap("c_coming")
		await wait(70)
		if g.m.foul_who >= 0 and g.m.live(): tell.call(func() -> void: g.m._whistle(g, "tripping", g.m._pen_spot(bad)))
		await wait(40); await snap("c_penalty")
		while main._replay < 0.0 and g.dead_t > 0.0: await wait(1)
		print("penalty replay: ", main._replay >= 0.0, "  ticks kept ", main._tape.size())
		while main._replay >= 0.0 and main._replay < 80.0: await wait(1)
		await snap("c_replay")
		await live.call()
		g.bpos = Vector3(g.bpos.x, 0.4, g.bpos.z); g.bvel = Vector3(18, 3, 4)
		tell.call(func() -> void: g.m._whistle(g, "ball_broke", g.m._nearest_spot(g.ball2())))
		await wait(9); await snap("c_broke")
		await look("c_broke_near", main.broken._bits[0].position + Vector3(-1.3, 0.7, 0.8), main.broken._bits[0].position, 40)
		main.set_process(true)
		while main._replay < 0.0 and g.dead_t > 0.0: await wait(1)
		print("ball replay: ", main._replay >= 0.0, "  camera ", main._replay_cam, "  whole ball showing at the start: ", main._tape.size() > 0 and (main._tape[0].k as Array).is_empty())
		while main._replay >= 0.0 and main._replay < 74.0: await wait(1)
		await snap("c_ball_before")
		while main._replay >= 0.0 and main._replay < 96.0: await wait(1)
		print("pieces showing: ", main.broken.visible, "  whole ball hidden: ", not main.ball.visible); await snap("c_ball_after")
		await live.call()
		g.last_team = 0; g.last_by = 2; g.shot_by = 2; g.last_touch = "wrist"; g.bpos = Vector3(g.m.att[0] * 27.4, 0.4, 0)
		for p: Runner in g.runners: p.crease_early = false
		g.m.offs[0] = false
		tell.call(func() -> void: g.m.in_net(g, g.m.att[0])); await wait(70); await snap("c_goal")
		while main._replay < 0.0 and g.dead_t > 0.0: await wait(1)
		await wait(120); await snap("c_goal_replay")
		quit()
		return
	if only == "boards":                      # somebody is put into the boards: the glass before, during and after
		var g: Sim = main.sim
		while not g.m.live() or g.dead_t > 0.0: await wait(3)
		await wait(60)
		var a: Runner = g.runners[1]; var b: Runner = g.runners[6]
		var frames := []
		for k in 40:
			if k == 0:
				b.pos = Vector2(4, 12.55); b.vel = Vector2(1, 0); b.st = Sim.St.RUN; a.pos = Vector2(4, 11.85); a.vel = Vector2(0, 6.0); a.hit_dir = Vector2(0, 1); a.hit_t = 0.2; a.st = Sim.St.RUN
				g.events.clear(); g._hit(a, b)
				print("boards: ", g.events.map(func(e: Dictionary) -> String: return e.type), "  down: ", b.st == Sim.St.DOWN)
				for e: Dictionary in g.events.duplicate(): main._react(e.type, e.power, e.who)
				g.events.clear()
			await process_frame
			if k in [1, 3, 5, 12, 30]:
				RenderingServer.frame_pre_draw.connect(func() -> void: main.cam.fov = 50; main.cam.look_at_from_position(Vector3(b.pos.x - 3.4, 1.9, 8.2), Vector3(b.pos.x, 1.0, 13.0)), CONNECT_ONE_SHOT)
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://shots/s_boards_%d.png" % k)
		# the glass itself, from a still camera
		await wait(90); main.set_process(false); main.set_physics_process(false); main.arena.fill(0.0)
		main.cam.fov = 45; main.cam.look_at_from_position(Vector3(15, 2.0, 8.0), Vector3(17, 1.9, 13.0)); await wait(4)
		var grab := func() -> Image: await RenderingServer.frame_post_draw; return root.get_texture().get_image()
		var still: Image = await grab.call(); var again: Image = await grab.call()
		main.arena.rattle(Vector2(17, 12.6), 1.0); await process_frame
		var moved: Image = await grab.call(); moved.save_png("res://shots/s_glass.png")
		var differ := func(x: Image, y: Image) -> int:
			var c := 0
			for px in range(0, x.get_width(), 4): for py in range(0, x.get_height(), 4): c += int(absf(x.get_pixel(px, py).v - y.get_pixel(px, py).v) > 0.03)
			return c
		print("glass: spots that changed standing still ", differ.call(still, again), ", when it rattles ", differ.call(still, moved))
		quit()
		return
	if only == "tone":
		main.set_process(false)
		main.cam.fov = 45
		main.cam.look_at_from_position(Vector3(4.5, 2.2, 6.0), Vector3(0, 0.9, 0))
		var n := 0
		for t: Array in [[4, 1.0, 1.08, 1.12, 6.0], [4, 1.35, 1.25, 1.3, 6.0], [2, 0.9, 1.05, 1.05, 3.0], [3, 0.62, 1.0, 1.05, 6.0]]:
			main.env.tonemap_mode = t[0]; main.env.tonemap_exposure = t[1]; main.env.adjustment_contrast = t[2]; main.env.adjustment_saturation = t[3]; main.env.tonemap_white = t[4]
			await wait(6)
			await snap("tone%d" % n)
			n += 1
		quit()
		return
	if only == "close":
		main.hud.visible = false
		main.set_process(false)
		var at: Vector3 = main.actors[0].fig.position
		var spots := [[Vector3(2.6, 1.5, 1.9), Vector3(0, 1.05, 0), 38], [Vector3(-2.4, 1.6, 1.6), Vector3(0, 1.1, 0), 38], [Vector3(-1.0, 2.1, 0.8), Vector3(0.12, 1.42, 0), 26], [Vector3(3.5, 2.2, 7.0), Vector3(1.0, 0.9, 0), 42]]
		for n in 4:
			main.cam.fov = spots[n][2]
			main.cam.look_at_from_position(at + spots[n][0], at + spots[n][1])
			await wait(6)
			await snap("tone%d" % n)
		quit()
		return
	if only == "shade":
		main.set_process(false)
		main.cam.fov = 45
		main.cam.look_at_from_position(Vector3(4.5, 2.2, 6.0), Vector3(0, 0.9, 0))
		var ice: ShaderMaterial = main.arena.ice
		main.sun.light_angular_distance = 0.0; main.sun2.light_angular_distance = 0.0
		var sh: MeshInstance3D = main.actors[0]._shadow
		print(sh.global_position, sh.visible, sh.is_visible_in_tree(), sh.mesh, sh.get_aabb(), sh.material_override.get_shader_parameter("dark"))
		for n in 4:
			match n:
				1: for a in main.actors: a._shadow.material_override.set_shader_parameter("dark", 3.0)
				2: for a in main.actors: a._shadow.position.y = 0.05
				3: main.sun.shadow_blur = 3.0; main.sun2.shadow_blur = 3.0; ice.set_shader_parameter("share", 0.36)
			await wait(8)
			await snap("tone%d" % n)
		quit()
		return
	if only == "speed":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		var vp := root.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(vp, true)
		for test: String in ["high", "high no benches", "high no crowd", "high no ssr", "high no ssao", "high 1 shadow", "medium", "low"]:
			main.set_quality(test.get_slice(" ", 0))
			if "benches" in test: main.benches.visible = false
			if "crowd" in test: main.arena.fill(0.0)
			if "ssr" in test: main.env.ssr_enabled = false
			if "ssao" in test: main.env.ssao_enabled = false
			if "1 shadow" in test: main.sun2.shadow_enabled = false
			await wait(40)
			var n := 0; var t0 := Time.get_ticks_usec(); var gpu := 0.0; var cpu := 0.0; var worst := 0.0; var proc := 0.0
			while Time.get_ticks_usec() - t0 < 2500000:
				await process_frame
				n += 1; gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp); cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
				proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			print("%-16s %5.1f fps  gpu %.1f ms  cpu %.1f ms  script %.1f ms  tris %dk" % [test, n / 2.5, gpu / n, cpu / n, proc / n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
		quit()
		return
	if want("hall"):
		await look("draw_side", Vector3(1.5, 1.7, 5.5), Vector3(0, 1.1, 0), 40)
		await look("hall", Vector3(-24, 6.5, 6), Vector3(12, 1.0, -3), 62)
		await look("bench", Vector3(-3.0, 2.6, 6.5), Vector3(-7.5, 1.1, 13.2), 45)
		await look("stands", Vector3(8, 3.0, 2), Vector3(3, 2.0, -16), 50)
		await look("net", Vector3(21.5, 1.7, 3.6), Vector3(27.2, 0.8, 0), 45)
	await wait(130)
	if want("play"):
		for n in 4:
			await wait(75)
			await snap("play%d" % n)
			fps.append(Engine.get_frames_per_second())
	if want("goal"):
		var g: Sim = main.sim
		while g.dead_t > 0.0 or g.m.phase != Match.Ph.PLAY: await wait(5)
		await wait(140)
		g.m.score[0] += 1
		g.dead_t = 3.5
		g.m.phase = Match.Ph.STOP
		main._react("goal", 1.0, 1)
		main.officials.call_it("goal", g.bpos.x, 3.0)
		await wait(80)
		await snap("goal")
		await look("cheer", Vector3(0, 4, -3), Vector3(6, 2.5, 16), 55)
		main._goal_who = 1
		main._start_replay(maxf(main._tape.size() - 280.0, 0.0), 0)
		await wait(150)
		await snap("replay")
		main._stop_replay()
		main.hud.game_over(g, 0)
		await wait(10)
		await snap("over")
	print("fps ", fps, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
