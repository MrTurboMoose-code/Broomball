extends SceneTree
## Where are your teammates while YOU have the ball, and do your passes get there? Somebody human-like plays for team 0: carries it, looks for a pass, picks one, and plays every position.
## godot --headless --path . -s tests/mates.gd -- [seed]
func _init() -> void:
	var sd := int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else 1
	var teams := Teams.load_all(); var sk := Brain.load_skills(); var r := Match.load_rules(); r.real_minutes_per_half = 3; r.injuries = false
	var w := Match.create(Sim.load_balance(), r, teams[sd % 8], teams[(sd + 3) % 8], sd * 77)
	w.human_team = [0]; w.ctrl0 = 0
	var br := Brain.new(sk.mates, sk.medium, sd); var rng := RandomNumberGenerator.new(); rng.seed = sd
	var n := {}; var held := 0.0; var wait := 1.5; var pass_t := -1; var pass_to := -1; var want := 0; var side := 1.0; var got_t := 0.0; var from := Vector2.ZERO
	var plan := func(key: String, by := 1.0) -> void: n[key] = n.get(key, 0.0) + by
	while w.m.phase != Match.Ph.OVER and w.tick < 60 * 600:
		var i := SimInput.new(); var me: Runner = w.runners[w.ctrl0] if w.ctrl0 >= 0 else null
		var ai := br.think(w)
		if me and not me.out and w.m.live():
			if me.has_ball:
				held += Sim.DT
				# up the ice, round people, weaving a little, the way a person does
				var go := Vector2(1.0, side * 0.35)
				for q: Runner in w.runners:
					if q.team == 1 and not q.out and q.pos.distance_to(me.pos) < 3.5: go += Vector2((me.pos.x - q.pos.x) * me.att, me.pos.y - q.pos.y).normalized() * 0.9
				if me.pos.x * me.att > 19.0: go.x = -0.4
				if absf(me.pos.y) > 8.5: side = -signf(me.pos.y)
				if rng.randf() < 0.01: side = -side
				i.move = Vector2(go.x * me.att, go.y).limit_length(1.0); i.aim = i.move; i.side = me.hand
				var close := 0; var near := 99.0; var free := 0
				for q: Runner in w.runners:
					if q.team == 0 and q != me and not q.out:
						var d := q.pos.distance_to(me.pos); near = minf(near, d); close += int(d < 3.0)
				plan.call("have"); plan.call("near", near)
				if near < 3.0: plan.call("close")
				if held > 1.0:                               # settled with it, not just out of a scramble
					plan.call("calm"); plan.call("calm_close", float(near < 3.0)); plan.call("arm", float(near < 1.8))
				if near < 4.5: plan.call("closeish")
				if held > wait:                              # pass to whoever looks best, aimed roughly at them
					var best := -9.0; var pick: Runner = null
					for q: Runner in w.runners:
						if q.team != 0 or q == me or q.out or q.lying(): continue
						var d := q.pos.distance_to(me.pos); if d < 3.0 or d > 24.0: continue
						if me.pos.x * me.att < 0.2 and q.pos.x * me.att > 0.2: continue
						var room := 5.0
						for f: Runner in w.runners:
							if f.team == 1 and not f.out: room = minf(room, Geometry2D.get_closest_point_to_segment(f.pos, me.pos, q.pos).distance_to(f.pos))
						var good := minf(room, 2.0) + q.pos.x * me.att * 0.03
						if good > best: best = good; pick = q
					if pick and best > 0.6:
						var off := rng.randfn(0.0, 0.14)     # nobody aims perfectly: 8 degrees or so
						i.aim = (pick.pos - me.pos).normalized().rotated(off); i.pass_power = 0.0
						if rng.randf() < 0.5: i.has_point = true; i.point = Vector3(me.pos.x + i.aim.x * pick.pos.distance_to(me.pos) * 1.05, 0.0, me.pos.y + i.aim.y * pick.pos.distance_to(me.pos) * 1.05)
						want = pick.idx; pass_t = w.tick; from = me.pos; held = 0.0; wait = rng.randf_range(0.6, 2.4); plan.call("passes"); plan.call("dist", pick.pos.distance_to(me.pos))
						pass_to = me.idx
			else:
				held = 0.0
				i = ai[me.idx] if br.everyone else SimInput.new()
				var to := w.ball2() + w.ballv2() * 0.3 - me.pos      # goes for it, or stays goal-side
				if w.carrier >= 0 and w.runners[w.carrier].team == 0: to = Vector2(minf(w.bpos.x * me.att + 4.0, 20.0) * me.att, -w.bpos.z * 0.6) - me.pos
				i.move = to.limit_length(1.0); i.aim = i.move; i.sprint = to.length() > 6.0
		w.step([i], ai)
		if pass_t >= 0 and w.dead_t <= 0.0 and w.last_by >= 0 and w.last_by != pass_to:
			var t := (w.tick - pass_t) / 60.0; var q: Runner = w.runners[w.last_by]
			if q.team == 0: plan.call("mate"); plan.call("time", t); plan.call("right", float(q.idx == want))
			else: plan.call("foe")
			pass_t = -1
		elif pass_t >= 0 and (w.dead_t > 0.0 or w.tick - pass_t > 240): plan.call("lost"); pass_t = -1
	var p: float = maxf(n.get("passes", 1.0), 1.0); var h: float = maxf(n.get("have", 1.0), 1.0)
	print("MATES  nearest_mate %.1f  under_3m %.0f  under_4.5m %.0f  calm_under_3m %.1f  calm_arms_length %.1f  passes %.0f  reached_a_mate %.0f  the_one_meant %.0f  cut_off %.0f  nobody %.0f  metres %.1f  seconds %.2f  goals %d %d  offside %d" % [n.get("near", 0.0) / h, n.get("close", 0.0) * 100 / h, n.get("closeish", 0.0) * 100 / h, n.get("calm_close", 0.0) * 100 / maxf(n.get("calm", 1.0), 1.0), n.get("arm", 0.0) * 100 / maxf(n.get("calm", 1.0), 1.0), p, n.get("mate", 0.0) * 100 / p, n.get("right", 0.0) * 100 / p, n.get("foe", 0.0) * 100 / p, n.get("lost", 0.0) * 100 / p, n.get("dist", 0.0) / p, n.get("time", 0.0) / maxf(n.get("mate", 1.0), 1.0), w.m.score[0], w.m.score[1], 0])
	quit()
