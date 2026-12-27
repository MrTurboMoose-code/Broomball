extends SceneTree
## Do people shake in a replay? Plays a goal and its replay at an uneven frame rate, the way a real screen does, and measures how jerkily heads, hips and hands move.
## Shake = how far each step is from the average of the steps around it, in millimetres. godot --headless --path . -s tests/smooth.gd -- --no-settings [set=0] [fps=90]
var main: Node3D
var bad := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func _go() -> void:
	var which := 0; var fps := 90
	for a in OS.get_cmdline_user_args():
		if a.begins_with("set="): which = int(a.substr(4))
		if a.begins_with("fps="): fps = int(a.substr(4))
	main.save_settings = false; main.opt.replay = true; seed(7)
	main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
	main.begin(main.rules.duplicate(), main.teams[5], main.teams[6], [0], "medium", 11); main.brain.everyone = true
	main.set_physics_process(false); main.set_process(false)
	var g: Sim = main.sim; var owed := 0.0; var t := 0.0; var rng := RandomNumberGenerator.new(); rng.seed = 3; var shot := false; var shot_at := 0.0; var live := {"head": [], "pelvis": [], "hand_l": [], "hand_r": []}; var play := live.duplicate(true); var frames := 0; var was := {}
	# our own clock: physics at 60, pictures at an uneven rate
	while frames < 6000:
		frames += 1
		var dt := rng.randf_range(0.75, 1.25) / fps; owed += dt; t += dt
		while owed >= Sim.DT:
			owed -= Sim.DT; main._physics_process(Sim.DT)
		if g.m.live() and g.m.since_drop > 0.0 and t > 8.0 and not shot:
			shot = true; shot_at = t; var s: float = g.m.att[0]; var p: Runner = g.runners[2]; g.free_ball(null); g.m.foul_who = -1; g.m.offs = [false, false] as Array[bool]
			for q: Runner in g.runners: q.crease_early = false
			for q: Goalie in g.goalies: if q.side == s: q.pos.y = -1.5
			g.touch(p, "broom"); g.shot_by = p.idx; g.bpos = Vector3(s * 24.5, 0.3, 1.0); g.bvel = Vector3(s * 21.0, 1.5, -1.0)
		var on: bool = main._replay >= 0.0
		if shot and not on and play.head.is_empty() and t > shot_at + 6.0: shot = false      # somebody stopped it: again
		main.between = clampf(owed / Sim.DT, 0.0, 1.0); main._process(dt)
		if shot and not on and play.head.size() > 0: break
		if not shot and t < 3.0: continue
		for a: Actor in main.actors:
			if not a.visible or a.fig.position.length() < 0.01: continue
			for b: String in live:
				var at: Vector3 = a.fig.global_transform * a.fig._now[a.fig._id[b]].origin
				var key := "%s%d" % [b, a.get_instance_id()]
				var h: Array = was.get(key, [])
				h.append([at, t, on, main._angle])
				if h.size() > 3: h.pop_front()
				was[key] = h
				if h.size() == 3 and h[0][2] == h[2][2] and h[0][3] == h[2][3]:
					var v1: Vector3 = (h[1][0] - h[0][0]) / (h[1][1] - h[0][1]); var v2: Vector3 = (h[2][0] - h[1][0]) / (h[2][1] - h[1][1])
					if v1.length() < 14.0 and v2.length() < 14.0: (play if on else live)[b].append((v2 - v1).length() * dt * 1000.0)
	var line := ""
	for b: String in live:
		line += "  %s %.1f / %.1f" % [b, _mean(live[b]), _mean(play[b])]
	var worse := _mean(play.head) / maxf(_mean(live.head), 0.01)
	print("SMOOTH  shake in play / in the replay, mm:%s   heads %.1f times as much   %d and %d looks" % [line, worse, live.head.size(), play.head.size()])
	bad = int(play.head.is_empty() or worse > 0.65)
	print("SMOOTH: ", "ALL PASSED" if bad == 0 else "FAILED"); quit(bad)
func _mean(a: Array) -> float:
	var s := 0.0
	for x: float in a: s += x
	return s / maxf(a.size(), 1)
