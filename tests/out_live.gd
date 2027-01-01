extends SceneTree
## Whole games with a person on the home team who lifts every ball they get in their own half at the boards. For each ball that goes out: the call, and why.
## tests/h.sh out_live.gd games=3 place=lake show
func _init() -> void:
	var o := {"games": "2", "seed": "1", "skill": "easy", "place": "arena"}
	for a in OS.get_cmdline_user_args(): o[a.get_slice("=", 0)] = a.get_slice("=", 1) if "=" in a else "yes"
	var sum := {}; var teams := Teams.load_all(); var skills := Brain.load_skills()
	for n in int(o.games):
		var sd := int(o.seed) + n; var rng := RandomNumberGenerator.new(); rng.seed = sd
		var rules := Match.load_rules(); rules.place = o.place; rules.real_minutes_per_half = 5; rules.injuries = false; rules.fights = false
		var w := Match.create(Sim.load_balance(), rules, teams[sd % 8], teams[(sd + 3) % 8], sd * 7919); var br := Brain.new(skills[o.skill], skills[o.skill], sd); br.everyone = true
		var ang := 0.0; var from := Vector3.ZERO; var who := -1; var off := ""; var was := -1; var wait := 0
		while w.m.phase != Match.Ph.OVER and w.tick < 60 * 60 * 25:
			var out := br.think(w); var i: SimInput = out[w.ctrl0] if w.ctrl0 >= 0 else SimInput.new(); wait -= 1
			if w.ctrl0 >= 0 and w.carrier == w.ctrl0 and wait < 0 and w.m.phase == Match.Ph.PLAY:
				var p: Runner = w.runners[w.ctrl0]
				if w.bpos.x * p.att < -4.0:
					i = SimInput.new(); ang = rng.randf_range(0.3, 2.0) * (1.0 if rng.randf() < 0.5 else -1.0); var d := Vector2(cos(ang) * p.att, sin(ang))
					i.aim = d; i.has_point = true; i.point = Vector3(p.pos.x + d.x * 9.0, 0.1, p.pos.y + d.y * 9.0); i.flip_power = rng.randf_range(0.5, 1.25); wait = 40
			w.step([i], out)
			if w.sent_by >= 0 and was < 0: from = Vector3(w.sent_x, 0, w.bpos.z); who = w.sent_by; off = ""
			elif w.sent_by < 0 and was >= 0: off = "%s, %s at %s" % [w.last_touch, "own team" if w.last_team == 0 else "them", w.bpos.snapped(Vector3.ONE * 0.1)]
			was = w.sent_by
			for e: Dictionary in w.events:
				if e.type in ["out", "delay_out"]:
					var a: float = w.att(0); var mine := who >= 0 and w.runners[who].team == 0
					if not mine: continue
					var fx := from.x * a; var tx := w.bpos.x * a
					var zone := func(x: float) -> String: return "own end" if x <= -9.0 else ("between blue and red" if x < 0.0 else "their half")
					var k := "%s -> %s%s%s" % [zone.call(fx), zone.call(tx), ", at the benches" if w.bpos.z > 0 and absf(tx) < 14.2 else "", ", touched on the way" if w.sent_by < 0 else ""]
					var key := "%-75s %s" % [k, "PENALTY" if w.m.why == "delay_out" else "no penalty (%s)" % w.m.why]; sum[key] = sum.get(key, 0) + 1
					if "show" in o: print(key, " from ", snappedf(fx, 0.1), " out ", w.bpos.snapped(Vector3.ONE * 0.1), " ", off, " half ", w.m.half)
	var ks := sum.keys(); ks.sort()
	for k in ks: print("%4d  %s" % [sum[k], k])
	quit()
