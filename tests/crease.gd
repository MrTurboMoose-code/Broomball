extends SceneTree
## Who gets a goal called off for being in the crease, and why. godot --headless --path . -s tests/crease.gd -- [games] [first seed]
## The home side has a stand-in for an eager person: runs at the net with the ball, shoots, and keeps going for the rebound.
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var games := int(a[0]) if a.size() > 0 else 3; var s0 := int(a[1]) if a.size() > 1 else 1
	var teams := Teams.load_all(); var goals := 0; var off := 0; var kinds := {}
	for g in games:
		var w := Match.create(Sim.load_balance(), Match.load_rules(), teams[(s0 + g) % 8], teams[(s0 + g + 3) % 8], (s0 + g) * 131)
		var br := Brain.new(Brain.load_skills().medium, Brain.load_skills().easy, s0 + g); var rng := RandomNumberGenerator.new(); rng.seed = s0 + g
		w.human_team = [0]; w.ctrl0 = 0
		var info := {}; var was := {}; var shot_at := 6.0; var hit_when := {}
		while w.m.phase != Match.Ph.OVER and w.tick < 60 * 60 * 16:
			var i := SimInput.new()
			if w.ctrl0 >= 0:
				var p: Runner = w.runners[w.ctrl0]; var net := Vector2(27.0 * p.att, 0)
				i.move = ((net if p.has_ball else w.ball2()) - p.pos).limit_length(1.0); i.sprint = p.stamina > 0.4
				if p.has_ball and p.pos.distance_to(net) < shot_at and p.windup_t <= 0.0: i.wrist = true; shot_at = rng.randf_range(1.5, 8.0)
			var had := w.carrier
			w.step([i], br.think(w))
			for e: Dictionary in w.events:
				if e.type in ["hit", "push", "body_board", "stumble", "fall"]: hit_when[e.who] = w.tick
				if e.type == "goal": goals += 1
				if e.type == "no_goal_crease":
					off += 1
					for p: Runner in w.runners:
						if p.crease_early and p.was_in_crease and p.att * w.bpos.x > 0.0:
							var d: Dictionary = info.get(p.idx, {}); var k := "%s, %s, %s" % ["person" if p.idx == w.ctrl0 else "computer", "had the ball going in" if d.get("carry") else ("ball %d m away going in" % int(d.get("ball", 0))), "shoved in" if w.tick - int(hit_when.get(p.idx, -999)) < 60 else "on their own"]
							kinds[k] = kinds.get(k, 0) + 1
			for p: Runner in w.runners:
				if p.crease_early and not was.get(p.idx, false): info[p.idx] = {"carry": had == p.idx, "ball": p.pos.distance_to(w.ball2()), "t": w.tick}
				was[p.idx] = p.crease_early
	print("CREASE goals %d, called off %d" % [goals, off]); for k: String in kinds: print("CREASE   %d  %s" % [kinds[k], k])
	quit()
