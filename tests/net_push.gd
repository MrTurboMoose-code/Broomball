extends SceneTree
## The ball never gets through the netting, whoever is pushing it: real computer games, spent mostly around the nets, watched every step.
## godot --headless --path . -s tests/net_push.gd -- [seed=1] [secs=240]
const R := 0.073


## Where it is: 0 = nowhere near, 1 = in the net, 2 = behind, beside or on top of it, close by.
static func side(b: Vector3) -> int:
	var x := absf(b.x) - Rink.GOAL_X
	if x < 0.0 or x > 1.6 or absf(b.z) > 1.7 or b.y > 2.1: return 0
	return 1 if x < Rink.net_depth(b.y) and absf(b.z) < Rink.GOAL_HALF + Rink.POST_R and b.y < Rink.GOAL_H + Rink.POST_R else 2


static func frame(w: Sim) -> Transform3D:
	return w.m.net_was.affine_inverse() if w.m.net_off != 0.0 and signf(w.bpos.x) == w.m.net_off else Transform3D.IDENTITY


func _init() -> void:
	var sd := 1; var secs := 240
	var off := 0; var off_near := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="): sd = int(a.substr(5))
		if a.begins_with("secs="): secs = int(a.substr(5))
		if a == "loose": off = 1             # nets come off at every bump
	var teams := Teams.load_all(); var sk := Brain.load_skills(); var r := Match.load_rules(); r.mercy = 999; r.real_minutes_per_half = 60
	if off: r.net_off_chance = 99.0; r.net_off_goal = 3.0
	var w := Match.create(Sim.load_balance(), r, teams[sd % 8], teams[(sd + 3) % 8], sd * 7919); w.ctrl0 = -1; w.human_team = []
	var b := Brain.new(sk.hard, sk.hard, sd); var rng := RandomNumberGenerator.new(); rng.seed = sd
	var through := 0; var wrong := 0; var near := 0; var how := {}
	for t in secs * 60:
		if w.m.live() and t % 150 == 0 and not w.held():          # a scramble: the ball in or around the net with people going at it
			var s := 1.0 if rng.randf() < 0.5 else -1.0
			w.free_ball(null); w.shot_live = false
			w.bpos = Vector3(s * (Rink.GOAL_X + rng.randf_range(-1.2, 1.9)), R, rng.randf_range(1.2, 1.9) * (1.0 if rng.randf() < 0.5 else -1.0)); w.bvel = Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-6, 6))
			for p: Runner in w.runners:
				if not p.out and rng.randf() < 0.5: p.pos = Vector2(s * (Rink.GOAL_X + rng.randf_range(-2.0, 2.0)), rng.randf_range(1.5, 3.0) * (1.0 if rng.randf() < 0.5 else -1.0)); p.vel = (w.ball2() - p.pos).normalized() * 4.0
		var was := w.bpos; var had := w.carrier; var goals := w.m.score[0] + w.m.score[1]; var f0 := frame(w); var a := side(f0 * was)
		w.step([], b.think(w))
		var f1 := frame(w); var here := f1 * w.bpos; was = f0 * was; var c := side(here)      # measured from the net, wherever it has slid to
		if w.m.net_off != 0.0 and a > 0: off_near += 1
		if a > 0: near += 1
		var far := was.distance_to(here) > 1.5                  # put somewhere else: a new face-off
		if a == 1 and c == 2 and not far or a == 2 and c == 1 and not far:
			# from beside or behind to inside in one step can't be by the front: that's a line of sight through a panel
			var fx := absf(was.x) - Rink.GOAL_X; var tx := absf(here.x) - Rink.GOAL_X
			if minf(fx, tx) > 0.12:
				through += 1; var key := "%s carrier %d->%d last %s" % ["out" if a == 1 else "IN", int(had >= 0), int(w.carrier >= 0), w.last_touch]; how[key] = how.get(key, 0) + 1
				if w.m.score[0] + w.m.score[1] > goals: wrong += 1
	print("%s  %d steps near a net: %d times through the netting, %d of them counted as goals  %s  (%d steps with that net off its pegs)" % ["ok  " if through == 0 else "FAIL", near, through, wrong, how, off_near]); quit(int(through > 0))
