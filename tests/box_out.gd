extends SceneTree
## Every way a penalty can end: does he come out through the door of the penalty box, and where does he go from there (playtest, R35)?
## godot --headless --path . -s tests/box_out.gd
var bad := 0
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func _init() -> void:
	var teams := Teams.load_all(); var sk := Brain.load_skills()
	for way: String in ["time", "goal", "time_stop", "three", "half"]:
		for team in 2:
			var rules := Match.load_rules(); rules.injuries = false; rules.penalty_shots = false; rules.fights = false; rules.penalties = way != "time"      # no new ones meanwhile, except where the goal needs them
			var w := Match.create(Sim.load_balance(), rules, teams[0], teams[1], 7); w.human_team = []; w.ctrl0 = -1; var br := Brain.new(sk.medium, sk.medium, 7)
			while not w.m.live(): w.step([], br.think(w))
			var who := team * 5 + 1; w.m.pens.append({"who": who, "t": 999.0, "big": false})
			if way == "three": for j in [2, 3]: w.m.pens.append({"who": team * 5 + j, "t": 999.0, "big": false})
			w.m._fill(w); var p: Runner = w.runners[who]; var gone := p.out
			for k in 120: w.step([], br.think(w))
			match way:
				"time", "three": w.m.pens[0].t = 0.01
				"goal":
					while not w.m.live(): w.step([], br.think(w))
					w.last_team = 1 - team; w.last_touch = "broom"; w.m.in_net(w, w.m.att[1 - team])
				"half": w.m.pens[0].t = 0.4; w.m.clock = 0.3
				"time_stop": w.m.pens[0].t = 0.05; w.step([], br.think(w)); w.m._whistle(w, "offside", Vector2.ZERO)
			var came := Vector2.INF; var after := Vector2.ZERO; var jumped := -1.0; var phase := ""; var was := Vector2.INF
			for k in 900:
				w.step([], br.think(w))
				if p.out: continue
				if came == Vector2.INF: came = p.pos; phase = "%d door %.1f s" % [w.m.phase, p.on_t]
				if was != Vector2.INF and p.pos.distance_to(was) > 0.5 and jumped < 0.0: jumped = k / 60.0; after = p.pos
				was = p.pos
			check("%s, team %d: sat, and comes out through the door" % [way, team], gone and came.distance_to(Rink.box_door(team)) < 0.2, "at %s (phase %s), put somewhere else after %s" % [came.snappedf(0.1), phase, "%.1f s at %s" % [jumped, after.snappedf(0.1)] if jumped >= 0.0 else "never"])
	print("BOX OUT: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
