extends SceneTree
## What happens to each pass the computer makes: godot --headless --path . -s tests/passes.gd -- [seed]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var sd := int(a[0]) if a.size() > 0 else 1
	var teams := Teams.load_all(); var sk := Brain.load_skills()
	var w := Match.create(Sim.load_balance(), Match.load_rules(), teams[sd % 8], teams[(sd + 3) % 8], sd * 77)
	w.human_team = []; w.ctrl0 = -1
	var br := Brain.new(sk.medium, sk.medium, sd)
	var cur := {}
	var n := {}
	var shown := 0
	while w.tick < 60 * 240 and w.m.phase != Match.Ph.OVER:
		var had := w.carrier
		var kind: String = w.runners[had].swing_kind if had >= 0 else ""
		w.step([], br.think(w))
		for e in w.events:
			if e.type == "strike" and had >= 0 and w.carrier < 0 and kind == "pass":
				var p := w.runners[had]
				var to := Vector2(p.swing_target.x, p.swing_target.z)
				var near := 99.0; var foe := 99.0
				for q: Runner in w.runners:
					if q.out or q.idx == had: continue
					if q.team == p.team: near = minf(near, q.pos.distance_to(to))
					else: foe = minf(foe, q.pos.distance_to(p.pos))
				cur = {"by": had, "t": w.tick, "d": p.pos.distance_to(to), "v": w.ballv2().length(), "up": w.bvel.y, "mate": near, "foe": foe, "from": w.ball2(), "to": to}
				n["all"] = n.get("all", 0) + 1
		if not cur.is_empty() and w.last_by != cur.by and w.last_by >= 0:
			var q := w.runners[w.last_by]
			var end := "mate" if q.team == w.runners[cur.by].team else "foe"
			var time: float = (w.tick - cur.t) / 60.0
			var key: String = end + " " + w.last_touch + (" at once" if time < 0.25 else "")
			n[key] = n.get(key, 0) + 1
			if shown < 14 and end == "foe":
				shown += 1
				print("%s %s after %.2f s: aimed %.1f m, %.1f m/s, up %.1f, mate %.1f from the target, nearest foe to passer %.1f, off the line by %.0f deg" % [end, w.last_touch, time, cur.d, cur.v, cur.up, cur.mate, cur.foe, rad_to_deg((w.ball2() - cur.from).angle_to(cur.to - cur.from))])
			cur = {}
		if w.dead_t > 0.0: cur = {}
	print(n)
	quit()
