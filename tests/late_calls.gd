extends SceneTree
## Round 39: a real icing is seen coming and a hopeless one isn't, an offside shows under a line change and off somebody's body, a penalty on the way empties the net, the crowd counts down.
## godot --headless --fixed-fps 60 --path . -s tests/late_calls.gd -- --no-settings [part=ice|off|pen|count, or ice0 to ice2, off0 to off2, pen0, pen1]
var main: Node3D
var bad := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	printerr("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func live() -> void:
	var g: Sim = main.sim; var t := 0; var on := 0      # a second of play. Not since_drop: that only counts while a face-off is fought over
	while (on < 60 or g.m.foul_who >= 0 or g.goalies.any(func(k: Goalie) -> bool: return k.hold > 0.0)) and t < 4000: t += 1; on = on + 1 if g.m.live() else 0; await physics_frame
	g.m.offs = [false, false] as Array[bool]; g.m.ice = -1; g.m.off_up = -1; g.m.foul_who = -1

var only := ""
func part(k: String) -> bool: return only == "" or only == k or only.left(-1) == k      # ice0, ice1... = just that one

func _these(all: Array, k: String) -> Array: return ([all[int(only.right(1))]] if only.right(1).is_valid_int() else all) if part(k) else []

func _go() -> void:
	for arg in OS.get_cmdline_user_args(): if arg.begins_with("part="): only = arg.substr(5)
	for k in 5: await process_frame
	main.save_settings = false; main.opt.scenes = false; main.opt.replay = false; main.scripted = func(_g: Sim) -> SimInput: return SimInput.new()
	main.begin(main.rules.duplicate(), main.teams[1], main.teams[2], [0], "medium", 5); var g: Sim = main.sim
	# icing: a hard one down an empty side, a soft one, and one with a defender waiting
	for how: String in _these(["hard", "soft", "somebody there"], "ice"):
		await live(); var a: float = g.m.att[0]; g.free_ball(null)
		for q: Runner in g.runners: if not q.out: q.pos = Vector2(-14.0 * a, -8.0 + q.idx * 1.5); q.vel = Vector2.ZERO; q.lost_t = 0.2
		if how == "somebody there": g.runners[8].pos = Vector2(20.0 * a, 8.0)
		g.bpos = Vector3(-4.0 * a, 0.1, 9.0); g.bvel = Vector3((17.0 if how != "soft" else 9.0) * a, 0, 0); g.touch(g.runners[1], "broom"); g.last_team = 0; g.last_by = 1; g.m.ice = 0; g.m._zone = -a
		var up := 0; var first := 99.0; var called := false; var t := 0
		while t < 420 and g.m.live():
			await physics_frame; t += 1
			if Officials.waiting(g) == "icing": up += 1; first = minf(first, g.bpos.x * a)
		called = g.m.why == "icing" and not g.m.live()
		if how == "hard": check("icing, hard: the arm goes up and it's called", up > 10 and called, "up %d ticks from %.0f m, %s" % [up, first, g.m.why])
		else: check("icing, %s: no arm" % how, up == 0 and not called, "up %d ticks, called %s, ball at %.0f" % [up, called, g.bpos.x * a])
	# offside
	for how: String in _these(["line change on the board", "off a body", "one comes back"], "off"):
		await live(); var a: float = g.m.att[0]; g.free_ball(null); g.carrier = -1
		for q: Runner in g.runners: if not q.out: q.pos = Vector2(-12.0 * a, -8.0 + q.idx * 1.5); q.vel = Vector2.ZERO; q.lost_t = 2.0
		g.m._zone = -a; g.m.kept = 0; g.last_team = 1 if how == "off a body" else 0; g.last_by = 6 if how == "off a body" else 1; g.last_touch = "body" if how == "off a body" else "broom"
		if how == "line change on the board": main.hud.tag("LINE 2")
		var said := 0; var all := 0; var word := ""
		for k in 50:
			g.bpos = Vector3((-1.0 + k * 0.1) * a, 0.1, 9.0); g.bvel = Vector3.ZERO
			g.runners[2].pos = Vector2(8.0 * a, 0); g.runners[3].pos = Vector2((6.0 - k * 0.2) * a, -5.0)
			await physics_frame; await process_frame
			if k > 18: all += 1; word = main.hud._board.d.get("mid", ""); said += int(word == main.text.arm_up.offside)
		check("offside, %s: it says so" % how, said >= all - 1, "%d of %d, \"%s\", live %s" % [said, all, word, g.m.live()])
	# a penalty on the way: both kinds of team
	for t: int in _these([0, 1], "pen"):
		await live(); g.free_ball(null); var a: float = g.m.att[t]; g.bpos = Vector3(5.0 * a, 0.1, 9.0); g.last_team = t; g.last_by = t * 5 + 1; g.last_touch = "broom"
		for q: Runner in g.runners: if not q.out: q.pos = Vector2(-6.0 * a, -8.0 + q.idx * 1.5); q.lost_t = 9.0
		g.m.foul(g, g.runners[(1 - t) * 5 + 1], "tripping", g.runners[t * 5 + 1]); var n := 0; var six := false
		while n < 700 and g.m.live():
			g.bpos = Vector3(5.0 * a, 0.1, 9.0); g.bvel = Vector3.ZERO; g.carrier = -1
			for q: Runner in g.runners: if q.team != t: q.pos.y = -9.0
			await physics_frame; n += 1
			if not g.runners[10 + t].out: six = true; break
		check("penalty on the way, team %d: goalie off by itself, an extra attacker on" % t, g.m.auto_off[t] and g.goalies[t].off == Goalie.OFF and six, "after %.1f s" % (n / 60.0))
		g.last_team = 1 - t; g.touch(g.runners[(1 - t) * 5 + 2], "broom"); check("  whistle when the others get it", not g.m.live(), g.m.why); n = 0
		while not g.m.live() and n < 3000: await physics_frame; n += 1
		check("  goalie back at the face-off", g.goalies[t].off == Goalie.IN and g.runners[10 + t].out and not g.m.auto_off[t])
	if part("count"): await _count(g)
	printerr("LATE CALLS: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))

func _count(g: Sim) -> void:
	await live(); g.m.clock = 6.0; main.sounds.count.clear(); var secs := 0
	while g.m.clock > 0.0 and secs < 900:
		await physics_frame; secs += 1
		if not g.m.live(): await live()
	var got: Array = []; for k in range(5, 0, -1): got.append(int(main.sounds.count.get("chant%d" % k, 0)))
	check("the crowd counts down, once each, a second apart", got == [1, 1, 1, 1, 1] and secs > 340, "%s in %.1f s" % [got, secs / 60.0])
