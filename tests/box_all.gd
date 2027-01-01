extends SceneTree
## More than two penalties on one team (playtest, R47): everybody sits, somebody from the bench plays for the third, and nobody is in two places. tests/h.sh box_all.gd [games=2] [only=rules|games] [seed=1]
var bad := 0; var said := {}
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return d
func who_plays(w: Sim, team: int) -> Array: return w.runners.filter(func(p: Runner) -> bool: return p.team == team and p.job < 5 and not p.out).map(func(p: Runner) -> int: return p.who)
func live(w: Sim, br: Brain) -> void:
	while not (w.m.live() and w.m.drawn and w.dead_t <= 0.0): w.step([], br.think(w))
func fresh_game(sd: int, stay := -1) -> Array:
	var teams := Teams.load_all(); var sk := Brain.load_skills(); var r := Match.load_rules(); r.injuries = false; r.penalty_shots = false; r.fights = false; r.stay = stay
	var w := Match.create(Sim.load_balance(), r, teams[0], teams[1], sd); w.human_team.assign([0] if stay >= 0 else []); w.ctrl0 = maxi(stay, -1); var br := Brain.new(sk.medium, sk.medium, sd); live(w, br); return [w, br]
func _init() -> void:
	if arg("only", "") != "games": _one_by_one()
	if arg("only", "") != "rules": _games()
	print("BOX ALL: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
func _one_by_one() -> void:
	for stay in [-1, 1]:
		var g := fresh_game(7, stay); var w: Sim = g[0]; var br: Brain = g[1]; var men := []; var t := "  playing one position: " if stay >= 0 else ""
		for job in ([1, 3, 0] if stay < 0 else [1, 2, 0]):
			w.m.foul_who = -1; men.append(w.runners[job].who); w.m.foul(w, w.runners[job], "tripping"); if w.dead_t <= 0.0: w.m._whistle(w, "tripping", Vector2(-18, 6))
			w.m.clock = 500.0; w.step([], br.think(w)); live(w, br)
			for o in w.m.pens: o.t = maxf(o.t, 100.0)
		var on := who_plays(w, 0)
		check(t + "three penalties: three play, and none of the three is one of them", on.size() == 3 and men.all(func(k: int) -> bool: return not k in on and w.m._sits(w, 0, k)), "penalties %s, on the ice %s" % [men, on])
		check(t + "only the first two are running", w.m._serving(0) and w.m._serving(1) and not w.m._serving(2) and w.m.pens[2].t > 100.0)
		w.m.pens[0].t = 0.001
		for k in 30: w.step([], br.think(w))
		var now := who_plays(w, 0)
		check(t + "the first one ends: still three", now.size() == 3 and w.m.pens.size() == 2 and w.m._serving(1), str(now))
		if stay < 0: check("  and the same three", now == on, "%s then %s" % [on, now])
		else: check("  and you're back", not w.runners[1].out and w.ctrl0 == 1)
		for n in 2:
			live(w, br); var next: int = w.m.pens[0].man; w.m.pens[0].t = 0.001
			for k in 30: w.step([], br.think(w))
			now = who_plays(w, 0); check(t + "  the next one ends: %d, and the one from the box is on" % (4 + n), now.size() == 4 + n and next in now, "%d in %s" % [next, now])
	# --- two for the same one
	var g2 := fresh_game(9); var w2: Sim = g2[0]; var b2: Brain = g2[1]
	w2.m.pens.append({"who": 1, "t": 50.0, "big": true}); w2.m.pens.append({"who": 1, "t": 60.0, "big": false}); w2.m._fill(w2); w2.step([], b2.think(w2))
	check("two for one player: one after the other", w2.m._serving(0) and not w2.m._serving(1) and w2.m.pens[1].t == 60.0 and who_plays(w2, 0).size() == 4)
	w2.m.pens[0].t = 0.001; w2.step([], b2.think(w2)); check("  still off for the second", w2.runners[1].out and w2.m.pens.size() == 1 and w2.m._serving(0))
func _games() -> void:
	var most := 0; var twice := 0; var both := 0; var count := 0; var short := 0; var runs := 0; var early := 0; var lost := 0; var full := [false, false]      # so many in the box that somebody has to play in their own penalty. It stays like that until the next whistle or change
	for n in int(arg("games", "2")):
		var sd := int(arg("seed", "1")) + n; var rng := RandomNumberGenerator.new(); rng.seed = sd; var teams := Teams.load_all(); var sk := Brain.load_skills()
		var r := Match.load_rules(); r.real_minutes_per_half = 2; r.contact = "big"; var w := Match.create(Sim.load_balance(), r, teams[sd % 8], teams[(sd + 3) % 8], sd * 7919); var br := Brain.new(sk.medium, sk.hard, sd); w.human_team = []; w.ctrl0 = -1
		while w.m.phase != Match.Ph.OVER and w.tick < 60 * 60 * 14:
			w.step([], br.think(w))
			if w.m.live() and w.dead_t <= 0.0 and rng.randf() < 0.0035: w.m.foul(w, w.runners[rng.randi() % 10], ["tripping", "fighting", "slashing"][rng.randi() % 3])
			if w.m.phase != Match.Ph.PLAY: full = [false, false]; continue
			for team in 2:
				var on := who_plays(w, team); var seen := {}; var k0 := team * 5
				for k: int in on: twice += int(seen.has(k)); seen[k] = true
				var mine := w.m.pens.filter(func(o: Dictionary) -> bool: return w.m._team_of(o.who) == team); most = maxi(most, mine.size())
				var men := {}; for o: Dictionary in mine: men[w.m.man(w, o)] = true
				if men.size() > w.m.teams[team].players.size() - 3: full[team] = true
				for k: int in men:
					if seen.has(k) and not full[team] and not said.has("%d both" % sd): both += 1; said["%d both" % sd] = true; print("      game %d, %.0f s: %d is in the box and plays. on %s, pens %s, team of %d" % [sd, w.tick / 60.0, k, on, mine, w.m.teams[team].players.size()])
				var want := maxi((5 if w.m.half < 3 else 3) - mini(men.size(), 2), 3 if w.m.half < 3 else 2); count += int(on.size() != want)
				for o in mine: if w.m._serving(w.m.pens.find(o)) and not w.runners[o.who].out: lost += 1
				for p: Runner in w.runners: if p.team == team and p.job < 5 and w.m.leaving(w, p) and w.m.line[team] == 0 and mine.size() > 2: runs += 1
	check("whole games: up to %d on one team" % most, most >= 4); check("  nobody is in two places", twice == 0, str(twice)); check("  nobody plays while they are in the box (unless there is nobody else left)", both == 0, str(both))
	check("  the right number on the ice", count == 0, str(count)); check("  whoever is serving is off the ice", lost == 0, str(lost))
