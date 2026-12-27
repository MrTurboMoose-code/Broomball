extends SceneTree
## How long a frame takes in a real game, and where the time goes. Needs a window: R=1920x1080 tests/g.sh speed.gd [q=high,medium,low]
var main: Node3D
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func _go() -> void:
	main.save_settings = false; seed(4); main.hud.touch.set_up.most_fps = 0; main.hud.touch.set_up.save_fps = 0; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
	var qs := ["high", "medium", "low"]
	for a in OS.get_cmdline_user_args(): if a.begins_with("q="): qs = Array(a.substr(2).split(","))
	for k in 5: await process_frame
	main.begin(main.rules.duplicate(), main.teams[0], main.teams[2], [0], "medium", 12); main.brain.everyone = true; main.opt.replay = false
	main.scripted = func(g: Sim) -> SimInput: return main.brain.out[g.ctrl0].copy() if main.brain.out.size() > g.ctrl0 and g.ctrl0 >= 0 else SimInput.new()
	var vp := root.get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true)
	for q: String in qs:
		main.set_quality(q)
		for k in 200: await process_frame
		var t: Array[float] = []; var gpu := 0.0; var cpu := 0.0; var proc := 0.0; var phys := 0.0; var last := Time.get_ticks_usec()
		for k in 700:
			await process_frame
			var now := Time.get_ticks_usec(); t.append((now - last) / 1000.0); last = now
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp); cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
			proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0; phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		var sum := 0.0
		for x in t: sum += x
		var s := t.duplicate(); s.sort()
		print("%-7s %5.0f fps  frame %.2f ms  worst 1%% %.1f ms  worst %.1f | gpu %.2f  draw calls' cpu %.2f  scripts %.2f  game tick %.2f | draws %d  triangles %dk" % [q, 1000.0 / (sum / t.size()), sum / t.size(), s[int(s.size() * 0.99)], s[-1], gpu / t.size(), cpu / t.size(), proc / t.size(), phys / t.size(),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	# where the script time goes
	var g: Sim = main.sim; var n := 300; var a := Time.get_ticks_usec()
	for k in n:
		for p: Runner in g.runners: if not p.out: main.actors[p.idx].fig.pose(main.actors[p.idx].last, 0.016)
	print("posing the runners %.2f ms" % ((Time.get_ticks_usec() - a) / 1000.0 / n)); a = Time.get_ticks_usec()
	for k in n: main.keepers[0].fig.pose(main.keepers[0].last, 0.016)
	print("one goalie %.2f ms" % ((Time.get_ticks_usec() - a) / 1000.0 / n)); a = Time.get_ticks_usec()
	for k in n: main.benches.update(g, g.bpos, 0.016)
	print("benches %.2f ms" % ((Time.get_ticks_usec() - a) / 1000.0 / n)); a = Time.get_ticks_usec()
	for k in n: main.hud.update(main, 0.016)
	print("score bug and map %.2f ms" % ((Time.get_ticks_usec() - a) / 1000.0 / n)); a = Time.get_ticks_usec()
	for k in n: main._big_board()
	print("wall scoreboards %.2f ms" % ((Time.get_ticks_usec() - a) / 1000.0 / n)); a = Time.get_ticks_usec()
	for k in n: main._neighbours()
	print("neighbours %.2f ms" % ((Time.get_ticks_usec() - a) / 1000.0 / n)); a = Time.get_ticks_usec()
	var ai: Array[SimInput] = []
	for k in n: ai = main.brain.think(g)
	print("computer players thinking %.2f ms" % ((Time.get_ticks_usec() - a) / 1000.0 / n)); a = Time.get_ticks_usec()
	for k in n: g.step([], ai)
	print("one game tick %.2f ms" % ((Time.get_ticks_usec() - a) / 1000.0 / n)); quit()
