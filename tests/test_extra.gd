extends SceneTree
## Line changes, the goalie coming off, penalty shots and staying as one player.
## godot --headless --path . -s tests/test_extra.gd -- [mash=6] [part=a|b]
var fails := 0
var teams := Teams.load_all()
var bal := Sim.load_balance()
var skills: Dictionary = Brain.load_skills()


func check(what: String, ok: bool, more := "") -> void:
	if not ok: fails += 1
	print("%s  %s%s" % ["ok  " if ok else "FAIL", what, "" if more == "" else "   (" + more + ")"])


func game(sd: int, humans: Array, extra := {}) -> Array:
	var r := Match.load_rules(); r.merge(extra, true)
	var w := Match.create(bal, r, teams[sd % 8], teams[(sd + 3) % 8], sd)
	w.human_team.assign(humans); w.ctrl0 = 0 if humans.size() > 0 else -1; w.ctrl1 = -1
	w.m._setup_draw(w, Vector2.ZERO)
	var b := Brain.new(skills.medium, skills.medium, sd); b.everyone = true
	return [w, b]


func on(w: Sim, team: int) -> int:
	return w.runners.filter(func(p: Runner) -> bool: return p.team == team and not p.out).size()


## The person's hands do what the computer would, plus one extra press.
func tick(w: Sim, b: Brain, press := "") -> void:
	var ai := b.think(w)
	var i := ai[w.ctrl0].copy() if w.ctrl0 >= 0 else SimInput.new()
	if press != "": i.set(press, true)
	w.step([i], ai)


func ok_state(w: Sim) -> String:
	for team in 2:
		var who := {}
		for p: Runner in w.runners:
			if p.team == team and not p.out:
				if who.has(p.who): return "same person twice on team %d" % team
				who[p.who] = true
		if on(w, team) > 6: return "too many on"
		var g := w.goalies[team]
		var x := w.runners[10 + team]
		if w.m.ps < 0 and (g.off in [Goalie.OFF, Goalie.WANTED]) == x.out: return "goalie %d but extra out %s" % [g.off, x.out]
		if g.off == Goalie.IN and absf(g.pos.x) < 20.0: return "goalie in, but at %s" % g.pos
	return ""


func _init() -> void:
	var mash := 6
	var part := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("mash="): mash = int(a.substr(5))
		if a.begins_with("part="): part = a.substr(5)
	if part != "b": _bench_and_shots()
	if part != "a": _stay_and_mash(mash)
	print("EXTRA: ", "ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	quit(int(fails > 0))


func _bench_and_shots() -> void:
	# --- line change
	var took := []
	for sd in 4:
		var gb := game(sd + 1, [0]); var w: Sim = gb[0]; var b: Brain = gb[1]
		for k in 300: tick(w, b)
		var from := w.m.line[0]
		tick(w, b, "change")
		var t := 0; var subs := 0; var whistle := false
		while t < 3600 and w.runners.slice(0, 5).any(func(p: Runner) -> bool: return p.who != w.m._wanted(w, p)):
			t += 1; tick(w, b)
			for e in w.events:
				if e.type == "sub" and e.who < 5: subs += 1
				if e.type == "lineup": whistle = true
		took.append("%.0f s, %d at the bench%s" % [t / 60.0, subs, ", rest at the whistle" if whistle else ""])
		check("a line change gets everyone on", w.m.line[0] != from and t < 3600)
	print("      ", took)
	# --- goalie off and back
	var gb := game(3, [0]); var w: Sim = gb[0]; var b: Brain = gb[1]
	while not w.m.live(): tick(w, b)
	for k in 60: tick(w, b)
	tick(w, b, "pull"); var t := 0
	while on(w, 0) < 6 and t < 900: t += 1; tick(w, b)
	check("goalie off, sixth player on", on(w, 0) == 6 and w.goalies[0].off == Goalie.OFF, "%.1f s" % (t / 60.0))
	for k in 240: tick(w, b)
	if w.goalies[0].off == Goalie.OFF: tick(w, b, "pull")
	t = 0
	while w.goalies[0].off != Goalie.IN and t < 3600: t += 1; tick(w, b)
	check("and back in net again", on(w, 0) == 5 - range(w.m.pens.size()).filter(func(k: int) -> bool: return w.runners[w.m.pens[k].who].team == 0 and w.m._serving(k)).size() and w.runners[10].out and w.goalies[0].off == Goalie.IN, "%.1f s" % (t / 60.0))
	# --- a computer team does it when it's behind late
	var pulled := 0; var en := 0
	for sd in 6:
		gb = game(20 + sd, []); w = gb[0]; b = gb[1]
		w.m.half = 2; w.m.clock = 110.0; w.m.score = [2, 3] as Array[int]
		var was := false
		while w.m.phase != Match.Ph.OVER and w.m.half == 2 and w.tick < 12000:
			tick(w, b)
			if w.goalies[0].off == Goalie.OFF:
				if not was: pulled += 1
				was = true
				for e in w.events: if e.type == "goal": en += 1
	check("computer teams pull their goalie when they're behind late", pulled >= 4, "%d of 6 games, %d goals with the net empty" % [pulled, en])
	# --- penalty shots
	var goals := 0; var ended := 0; var longest := 0.0; var bad := ""
	for sd in 80:
		gb = game(sd, []); w = gb[0]; b = gb[1]
		w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.m.since_drop = 5.0; w.m._zone = 1.0
		for p: Runner in w.runners:
			if not p.out: p.pos = Vector2(-6.0 + p.idx % 3, -8.0 + p.job * 4.0)
		var q := w.runners[1]; var p := w.runners[5]
		q.pos = Vector2(12, 0); p.pos = Vector2(11, 0); w.bpos = Vector3(12.8, 0.073, 0); q._gain(w, "broom"); q.since_ball = 0.0; w.events.clear()
		w.m.foul(w, p, "tripping", q)
		if w.m.next != "shot": bad = "no shot given"; break
		t = 0
		while w.m.ps < 0 and t < 600: t += 1; tick(w, b)
		if on(w, 0) != 1 or on(w, 1) != 0 or w.m.ps != 0: bad = "wrong people on: %d %d" % [on(w, 0), on(w, 1)]
		var clock := w.m.clock; t = 0
		while w.m.ps >= 0 and w.m.phase == Match.Ph.PLAY and t < 2000: t += 1; tick(w, b)
		longest = maxf(longest, t / 60.0)
		if w.m.clock != clock: bad = "the clock ran"
		goals += w.m.score[0]
		t = 0
		while w.m.phase != Match.Ph.DRAW and t < 900: t += 1; tick(w, b)
		if on(w, 0) == 5 and on(w, 1) == 5 and w.m.pens.is_empty(): ended += 1
	check("penalty shots: one shooter, clock stopped, everyone back after, no two minutes", bad == "" and ended == 80, "%s %d of 80 clean, longest %.1f s" % [bad, ended, longest])
	check("some go in and some don't", goals >= 8 and goals <= 50, "%d of 80" % goals)      # about 18 in 100 score (240 shots, R20)
	gb = game(2, []); w = gb[0]
	w.m.phase = Match.Ph.PLAY; w.m.drawn = true
	var q2 := w.runners[1]; q2.pos = Vector2(12, 0); w.runners[5].pos = Vector2(11, 0); w.runners[6].pos = Vector2(20, 1); w.bpos = Vector3(12.8, 0.073, 0); q2._gain(w, "broom"); q2.since_ball = 0.0
	w.m.foul(w, w.runners[5], "tripping", q2)
	check("with a defender still back it's an ordinary penalty", w.m.next != "shot" and w.m.foul_who == 5)


func _stay_and_mash(mash: int) -> void:
	# --- staying as one player
	var gb := game(4, [0], {"stay": 3}); var w: Sim = gb[0]; var b: Brain = gb[1]
	var t := 0
	var strayed := 0; var called := 0; var fed := 0
	for k in 5400:
		tick(w, b, "swap" if k % 200 == 0 else "")
		if w.m.ps < 0 and w.ctrl0 != 3 and not w.runners[3].out: strayed += 1
		for e in w.events:
			if e.type == "call": called += 1
	check("staying as the left defence, whoever has the ball", strayed == 0, "%d ticks as someone else, called for it %d times" % [strayed, called])
	w.m.pens.clear(); w.m.phase = Match.Ph.PLAY; w.m.ps = -1; w.dead_t = 0.0; w.m.half = 1; w.m.foul_who = -1
	w.m.pens.append({"who": 3, "t": 30.0}); w.m._fill(w)
	var other := w.ctrl0
	w.m._back_on(w, 0)
	check("someone else while they're in the box, then back to them", other != 3 and w.ctrl0 == 3)
	# --- mashing the buttons
	var why := ""; var stuck := 0; var saw := {}
	for sd in mash:
		gb = game(50 + sd, [0]); w = gb[0]; b = gb[1]
		var rng := RandomNumberGenerator.new(); rng.seed = sd
		var wanting := 0
		while w.m.phase != Match.Ph.OVER and w.tick < 9000 and why == "":
			var x := rng.randf()
			tick(w, b, "pull" if x < 0.004 else "change" if x < 0.008 else "swap" if x < 0.02 else "")
			why = ok_state(w)
			if why != "": why += " (game %d tick %d phase %d)" % [sd, w.tick, w.m.phase]
			for e in w.events: saw[e.type] = saw.get(e.type, 0) + 1
			if w.goalies[0].off != Goalie.WANTED or not w.m.live(): wanting = 0
			elif w.bpos.x * w.m.att[0] > 1.0: wanting += 1            # with the ball in their own end they stay and help, that isn't being stuck
			stuck = maxi(stuck, wanting)
	check("pressing everything at random never breaks it", why == "", why)
	check("nobody gets stuck on the way to the bench", stuck < 1500, "longest %.1f s" % (stuck / 60.0))
	print("      subs %d  goalie off %d  back %d  penalty shots %d  goals %d" % [saw.get("sub", 0), saw.get("goalie_off", 0), saw.get("goalie_back", 0), saw.get("penalty_shot", 0), saw.get("goal", 0)])
