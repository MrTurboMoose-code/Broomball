extends SceneTree
## The announcer: every line has its sound, he never talks over himself, doesn't repeat himself, and does what the setting says. Prints what he said with "say".
## godot --headless --path . -s tests/announcer.gd -- --no-settings how=all seed=1 [league=women] [say]
var main: Node3D
var bad := 0
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func arg(k: String, other: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return other
## Silent sounds of about the right length, to try out the thinking before the real ones are made: "pretend".
class Pretend extends Announcer:
	func _has(id: String) -> bool: return not id.contains("blxq") and not id.contains("zork")
	func _sound(id: String) -> AudioStream:
		var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_8_BITS; w.mix_rate = 8000; var raw := PackedByteArray(); raw.resize(int(8000 * (0.35 + Announcer.words(id).length() / 17.0))); w.data = raw; return w
func _go() -> void:
	for k in 3: await process_frame
	if "pretend" in OS.get_cmdline_user_args():
		main.announcer.free(); main.announcer = Pretend.new(); main.announcer.main = main; main.add_child(main.announcer)
	var a: Announcer = main.announcer; var how := arg("how", "all"); var sd := int(arg("seed", "1")); var league := arg("league", "men")
	seed(sd); main.save_settings = false; main.opt.announcer = how; a.set_how(how); a.logging = true; main.opt.replay = false; main.opt.league = league
	if how == "every": _every(); return
	if how == "all" and sd == 1: _files()
	var r: Dictionary = main.rules.duplicate(); r.real_minutes_per_half = float(arg("minutes", "2")); r.league = league; r.contact = "big"; r.ot_can_tie = true      # with halves this short, overtime is seconds long and could go on forever
	main.begin(r, Teams.of_kind(main.teams[sd % 8], league), Teams.of_kind(main.teams[(sd + 3) % 8], league), [], "medium", sd)
	main.set_physics_process(false); main.set_process(false); a.set_process(false)
	var n := 0
	while (main.sim.m.phase != Match.Ph.OVER or n % 600 != 0) and n < 60 * 60 * 14:      # the game and the announcer in step, as fast as it goes
		n += 1
		var g: Sim = main.sim
		if g.m.phase != Match.Ph.OVER:                                                  # only the game: drawing the people takes much longer
			g.step([], main.brain.think(g)); main.tally.watch(g, g.events)
			for e: Dictionary in g.events: a.hear(e.type, e.power, e.who)
			a.watch(Sim.DT)
		a._process(Sim.DT)
	var talk := 0.0; var over := 0; var again := 0; var last := {}; var small := 0; var kinds := {}; var she := 0; var he := 0
	for k in a.said.size():
		var s := a.said[k]; var ends: float = s.secs
		if k + 1 < a.said.size():
			var nxt := a.said[k + 1]
			if nxt.t < s.t + s.secs - 0.02:
				ends = nxt.t - s.t
				if not s.get("cut", false) or nxt.pri < s.pri + 2: over += 1
		talk += ends
		var id: String = s.id; var what := id
		if not (id.begins_with("name") or id.begins_with("num") or id.begins_with("score") or id.begins_with("club")):
			if id.ends_with("_f"): she += 1
			elif id.ends_with("_m"): he += 1
			id = id.trim_suffix("_m").trim_suffix("_f"); what = id.rsplit("_", true, 1)[0]
			if not (kinds.has(what)): kinds[what] = []
			if last.get(what, "") == id: again += 1
			last[what] = id; (kinds[what] as Array).append(id)
			if how == "big" and not bool(Announcer.book.moments[what].big): small += 1
			if "say" in OS.get_cmdline_user_args(): print("%6.1f  half %d %4d  %d %-12s %s%s" % [s.t, s.half, s.clock, s.pri, what, Announcer.words(s.id), "  --" if s.get("cut", false) else ""])
		elif "say" in OS.get_cmdline_user_args(): print("%6.1f  half %d %4d  %d %-12s   %s%s" % [s.t, s.half, s.clock, s.pri, "", Announcer.words(s.id), "  --" if s.get("cut", false) else ""])
	var early := 0
	for what: String in kinds:                                             # nothing comes back until at least half of the others have been used
		var size: int = (Announcer.book.moments[what].lines as Array).size(); var all: Array = kinds[what]
		for k in all.size():
			if all[k] in all.slice(maxi(k - (size / 2 - 1), 0), k): early += 1
	var share := talk / a._t
	print("%d things said, talking %.0f%% of the time, %d kinds of moment, score %s" % [a.said.size(), share * 100.0, kinds.size(), main.sim.m.score])
	check("the game got to the end", main.sim.m.phase == Match.Ph.OVER)
	if how == "off": check("off: not a word", a.said.is_empty())
	else:
		check("he never talks over himself", over == 0, str(over)); check("not the same thing twice in a row", again == 0, str(again)); check("nothing comes back too soon", early == 0, str(early))
		check("hello, and the end", a.said[0].id.begins_with("welcome") and (kinds.has("final_win") or kinds.has("final_close") or kinds.has("final_big") or kinds.has("final_tie") or kinds.has("ot_goal")))
		if main.sim.m.score != [0, 0]: check("goals are called", kinds.has("goal") or kinds.has("ot_goal") or kinds.has("own_goal"))
		if league == "women": check("she, not he", he == 0 and she > 0, "%d she, %d he" % [she, he])
		else: check("he, not she", she == 0, "%d she, %d he" % [she, he])
	if how == "all": check("steady talk, with room to breathe", share > 0.25 and share < 0.65, "%.0f%%" % (share * 100.0))
	if how == "big": check("only big moments", small == 0 and share < 0.25, "%d small, %.0f%%" % [small, share * 100.0])
	print("ANNOUNCER: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
## Every line in the file has its sound (one for him and one for her where it matters), and enough of them.
func _files() -> void:
	var gone: Array[String] = []; var few: Array[String] = []; var a: Announcer = main.announcer
	for what: String in Announcer.book.moments:
		var lines: Array = Announcer.book.moments[what].lines; var have := 0
		for n in lines.size():
			var ok := true
			for x: String in (["_m", "_f"] if "{" in (lines[n] as String) else [""]):
				if not a._has("%s_%d%s" % [what, n, x]): ok = false; gone.append("%s_%d%s" % [what, n, x])
			have += int(ok)
		if have < mini(3, lines.size()): few.append(what)
	check("sounds that couldn't be made are few", gone.size() < 25, "%d: %s" % [gone.size(), ", ".join(gone)]); check("every moment has something to say", few.is_empty(), ", ".join(few))
	var quiet: Array[String] = []
	for t: Dictionary in main.teams:
		for kind: String in ["men", "women"]:
			for p: Dictionary in Teams.of_kind(t, kind).players + [Teams.of_kind(t, kind).goalie]:
				for mood: String in ["q", "g"]:
					if a._name_of(p, mood, false) == "": quiet.append(p.name)
	check("every player on the clubs has a name he can say", quiet.is_empty(), ", ".join(quiet))
	check("a made-up name becomes the number", a._name_of({"name": "Zork Blxq", "number": 17}, "g") == "num_17_g" and a._name_of({"name": "Zork Blxq", "number": 17}, "q", false) == "")
	check("accents don't matter", Announcer.slug("Côté-Émile O'Neil") == "coteemileoneil")
## Everything the game can say, one after the other: no mistakes, and every kind of moment in the file can come up.
func _every() -> void:
	var a: Announcer = main.announcer; var came := {}; var r: Dictionary = main.rules.duplicate(); main.opt.announcer = "all"; a.how = "all"
	main.begin(r, main.teams[0], main.teams[1], [], "medium", 4); main.set_physics_process(false); main.set_process(false); a.set_process(false)
	var g: Sim = main.sim; var m := g.m
	var up := func() -> void:
		for h: Dictionary in a._heard: came[h.moment] = true
		if not a._heard.is_empty(): a._choose()
		a._t += 200.0; a._until = 0.0; a._parts.clear(); a._pri = 0; a._wait = {}; a._heard.clear()
	for place: Array in [["lake", "cold"], ["old", "cold"], ["arena", "humid"]]:
		for k in 3: r.place = place[0]; r.rink = place[1]; m.r = r; a._fresh = true; a._welcome(); (func() -> void: for x: Array in (a._heard[0].more if not a._heard.is_empty() else []): came[(x[0] as String).rsplit("_", true, 1)[0]] = true).call(); up.call()
	for paid: Array in [[true, true], [true, false], [false, false]]:      # whoever never threw a punch pays nothing (playtest, R51)
		m.fight.a = 1; m.fight.b = 6; m.fight.sides[0].threw = paid[0]; m.fight.sides[1].threw = paid[1]; a.hear("fighting", 1.0, -1)
		check("a fight with %d who threw a punch" % paid.count(true), a._heard.map(func(h: Dictionary) -> String: return h.moment) == [[], ["pen_fighting_one"], ["pen_fighting"]][paid.count(true)], str(a._heard)); up.call()
	for k in 60:                                                  # each often enough to get past its chance
		for type: String in ["draw_won", "windup", "one_timer", "save", "big_save", "blocked", "poked", "dive_got", "boards_hit", "hurt_seen", "slip", "goalie_plays", "goalie_throw", "delayed_offside", "delayed_penalty",
				"icing_off", "penalty_over", "line_change", "goalie_off", "offside", "icing", "hand_pass", "frozen", "out", "roof", "net_off", "ball_broke", "shot_over", "fight", "knockout", "fight_over", "punch", "no_goal_kick", "no_goal_crease", "hurt", "fighting", "half_time",
				"too_early", "whistle", "tap", "drop", "buzzer", "nudge", "own_goal"] + Announcer.PENALTIES: a.hear(type, 1.0, 3 if type not in ["frozen", "net_off", "out", "roof", "fighting", "half_time", "icing"] else -1); up.call()
		a.hear("hit", 0.5, 2); up.call(); a.hear("hit", 1.0, 2); up.call(); a.hear("shot_speed", 120.0, 2); up.call()
		g.shot_by = 2; g.shot_live = true; a.hear("post", 1.0, -1); up.call(); a.hear("tip", 1.0, 2); up.call(); a.hear("backhand", 1.0, 2); up.call()
		for z: float in [0.0, 20.0]: a._started = true; a._half = m.half; m.spot = Vector2(z, 4); a.hear("lineup", 1.0, -1); up.call()
		for h: int in [2, 3]: a._half = h - 1; m.half = h; a.hear("lineup", 1.0, -1); up.call()
		m.half = 1; m.since_drop = 5.0
		g.shot_live = false; g.pass_for = -1; g.rim = true; a.hear("strike", 1.0, 1); up.call(); g.rim = false
		g.bvel = Vector3(14, 9, 0); a.hear("strike", 1.0, 1); up.call(); g.shot_live = true; g.shot_by = 1; a.hear("strike", 1.0, 1); up.call()
		m.phase = Match.Ph.PLAY; g.dead_t = 0.0; g.bpos = Vector3(27.5, 0.1, 4); a._shot = {"by": 1, "t": a._t}; a.watch(Sim.DT); up.call()
		for x: float in [-20.0, 0.0, 15.0]: g.bpos = Vector3(x, 0.1, 0); g.carrier = 1; g.runners[1].pos = Vector2(x, 0); a._had = 1; a._had_team = 0; a._zone = ""; a.watch(Sim.DT); up.call()
		a._had = 2; a._had_team = 0; a.watch(Sim.DT); up.call(); a._end = 1; a._end_t = 99.0; a.watch(Sim.DT); up.call()
		for q in range(5, 10): g.runners[q].pos = Vector2(-20, 0)
		g.runners[1].pos = Vector2(8, 0); g.runners[1].vel = Vector2(6, 0); a._alone = false; a.watch(Sim.DT); up.call(); g.carrier = -1; g.bvel = Vector3.ZERO; a._loose_t = 2.0; a.watch(Sim.DT); up.call()
		m.half = 2; m.clock = 50.0; a._last_minute = 0; a.watch(Sim.DT); up.call(); a._last_minute = 2
		for s: Array in [[1, 1], [2, 1]]: m.score.assign(s); m.clock = 150.0; a._late = 0; a.watch(Sim.DT); up.call()
		m.phase = Match.Ph.STOP; m.why = "offside"; a._calm_try = -9.0; a._quiet_since = -9.0; a.watch(Sim.DT); up.call(); m.phase = Match.Ph.BREAK; a.hear("overtime", 1.0, -1); up.call(); m.phase = Match.Ph.PLAY
		a.hear("over_boards", 1.0, 2); up.call(); a.smacks(2); up.call(); m.clock = 150.0
		for s: Array in [[0, 0], [1, 1], [2, 1], [6, 1], [3, 1]]: m.score.assign(s); a._chat(m); up.call()
		for s: Array in [[1, 0], [1, 1], [2, 1], [1, 2], [6, 1], [3, 1]]:
			m.score.assign(s); m.won_by = 0; a.hear("goal", 1.0, 2); for x: Array in a._heard[0].more: came[(x[0] as String).trim_suffix("_m").trim_suffix("_f").rsplit("_", true, 1)[0]] = true
			up.call()
		a.hear("goal", 1.0, -1); up.call(); m.half = 3; a.hear("goal", 1.0, 2); up.call(); m.half = 2
		m.next = "shot"; a.hear("tripping", 1.0, 2); for x: Array in a._heard[0].more: came[(x[0] as String).rsplit("_", true, 1)[0]] = true
		up.call(); m.next = "draw"; a.hear("tripping", 1.0, 2); for x: Array in a._heard[0].more: came[(x[0] as String).rsplit("_", true, 1)[0]] = true
		up.call(); a._started = false; a._fresh = false; a.watch(Sim.DT); up.call(); a._started = true
		for s: Array in [[1, 0], [1, 1], [3, 1], [7, 1]]: m.score.assign(s); a._over = false; a.hear("final", 1.0, -1); up.call()
		for v in 12: a.replay(v); up.call()
		a.best_plays(); up.call(); a.scene("end"); up.call(); m.score.assign([0, 0])
	main.tally.add(0, g.runners[2].who, "g"); main.tally.add(0, g.runners[2].who, "g"); m.score.assign([3, 1]); m.won_by = 0; a.hear("goal", 1.0, 2); came[(a._heard[0].more[1][0] as String).rsplit("_", true, 1)[0]] = true; up.call()
	main.tally.add(0, g.runners[2].who, "g"); a.hear("goal", 1.0, 2); came[(a._heard[0].more[1][0] as String).rsplit("_", true, 1)[0]] = true; up.call()
	var never: Array = Announcer.book.moments.keys().filter(func(k: String) -> bool: return not came.has(k))
	check("every kind of moment can come up", never.is_empty(), ", ".join(never)); print("ANNOUNCER: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
