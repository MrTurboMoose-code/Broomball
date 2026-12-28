extends SceneTree
## Running at somebody with the ball and pressing Shoot: always a hit, never a shot, whatever happens to the ball just before (playtest, R43).
## tests/h.sh hit_press.gd [show]
var bad := 0
var teams: Array
var bal: Dictionary
var rules: Dictionary
var skills: Dictionary


func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)


## You are 5 m from somebody with the ball, everybody else is far away.
func game(seed_: int, contact := "big") -> Sim:
	var r := rules.duplicate(true); r.contact = contact
	var w := Match.create(bal, r, teams[seed_ % 8], teams[(seed_ + 3) % 8], seed_ * 31 + 7)
	w.human_team = [0]; w.set_ctrl(0, 0)
	w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.m.since_drop = 5.0; w.dead_t = 0.0
	for p: Runner in w.runners:
		if not p.out: p.pos = Vector2(-14.0 * w.m.att[0] + p.idx if p.team == 0 else 10.0 * w.m.att[0] + p.idx - 7, -10.0 if p.team == 0 else 10.0); p.vel = Vector2.ZERO
	var a := w.m.att[0]
	w.runners[0].pos = Vector2(-2.5 * a, 0); w.runners[0].face = 0.0 if a > 0.0 else PI
	var q := w.runners[5]
	q.pos = Vector2(2.5 * a, 0.35 * (seed_ % 3 - 1)); q.face = PI if a > 0.0 else 0.0
	w.last_team = 1; w.bpos = Vector3(q.pos.x - 0.8 * a, 0.073, q.pos.y); w.bvel = Vector3.ZERO
	q.has_ball = true; w.carrier = 5; w.touch(q, "broom")
	return w


## held = how long the button is down (s), let go at `gap` metres apart. loose = the ball comes off their broom that long before, mine = and it's yours at once.
func go(seed_: int, held: float, gap: float, loose := -1.0, mine := false, contact := "big", easy := false) -> Dictionary:
	var w := game(seed_, contact); var a := w.m.att[0]; var p := w.runners[0]; var q := w.runners[5]
	var out := {"hit": false, "shot": false, "landed": false, "slow": 9.0}
	var c := Controls.new(); var help := Easy.new() if easy else null
	var down := -1.0; var freed := false; var done := false; var after := 0
	for k in 150:
		var i := SimInput.new(); i.move = (q.pos - p.pos).normalized(); i.aim = i.move; i.sprint = true
		var d := q.pos.distance_to(p.pos); var closing := maxf((p.vel - q.vel).dot(i.move), 1.0)
		var left := (d - gap) / closing                       # seconds until they let go
		if not done:
			if down < 0.0 and left <= held: down = 0.0
			if loose >= 0.0 and not freed and left <= loose and w.carrier == 5:
				freed = true; w.free_ball(null); q.lost_t = 0.6; w.bvel = Vector3.ZERO; w.bpos = Vector3(p.pos.x + a * 0.8, 0.073, p.pos.y)
				if mine: p._gain(w, "broom")
			if down >= 0.0:
				down += Sim.DT
				if left <= 0.0:
					if down > 0.13 + Sim.DT: i.release_shot = true
					else: i.wrist = true
					done = true
				elif down > 0.13: i.windup = true
		else: after += 1
		if help:
			help.hands_full = down >= 0.0 and not done
			help.help(i, w, 0, Sim.DT, true)
			i.swap = false
		var ai: Array[SimInput] = []
		for x: Runner in w.runners:
			var j := SimInput.new()
			if x.idx == 5 and not freed: j.move = Vector2(-a, 0) * 0.5; j.aim = j.move
			ai.append(j)
		w.step([i], ai)
		if down >= 0.0: out.slow = minf(out.slow, p.vel.length())
		for e: Dictionary in w.events:
			if e.type == "hit_go": out.hit = true
			if e.type == "hit" and e.who == 0: out.landed = true
			if e.type == "shot_speed" and e.who == 0: out.shot = true
		if after > 30: break
	out.has = p.has_ball
	return out


func many(what: String, need_hit: bool, held: float, gap: float, loose := -1.0, mine := false, contact := "big", easy := false) -> void:
	var hits := 0; var shots := 0; var landed := 0
	for s in 24:
		var o := go(s, held, gap, loose, mine, contact, easy)
		hits += int(o.hit); shots += int(o.shot); landed += int(o.landed)
	check(what, shots == 0 and (hits >= 22 if need_hit else hits == 0), "%d hits, %d shots, %d landed, of 24" % [hits, shots, landed])


func _init() -> void:
	bal = Sim.load_balance(); rules = Match.load_rules(); skills = Brain.load_skills(); teams = Teams.load_all()
	many("a tap", true, 0.08, 1.8)
	many("held a bit long", true, 0.3, 1.8)
	many("held for ages", true, 0.8, 1.8)
	many("close up", true, 0.2, 1.1)
	many("a tap, the ball comes loose just before", true, 0.08, 1.8, 0.1)
	many("held, the ball comes loose just before", true, 0.3, 1.8, 0.1)
	many("a tap, and suddenly you have it", true, 0.08, 1.8, 0.1, true)
	many("held, and suddenly you have it", true, 0.3, 1.8, 0.15, true)
	many("simple controls, a tap", true, 0.08, 1.5, -1.0, false, "big", true)
	many("simple controls, held", true, 0.3, 1.5, -1.0, false, "big", true)
	many("no hitting: held", false, 0.3, 1.5, -1.0, false, "none")
	many("no hitting: suddenly yours", false, 0.08, 1.8, 0.1, true, "none")
	# and shooting still works: the ball's been yours for half a second, with them right there
	var shot := 0
	for s in 24:
		var w := game(s); var p := w.runners[0]; var a := w.m.att[0]
		w.free_ball(null); w.runners[5].since_ball = 0.0; w.bpos = Vector3(p.pos.x + a * 0.8, 0.073, 0.0); p._gain(w, "broom"); w.runners[5].lost_t = 3.0
		w.runners[5].pos = p.pos + Vector2(a * 2.0, 1.2)
		var ai: Array[SimInput] = []
		for x: Runner in w.runners: ai.append(SimInput.new())
		for k in 70:
			var i := SimInput.new(); i.aim = Vector2(a, 0)
			i.windup = k > 25 and k < 58; i.release_shot = k == 58
			w.step([i], ai)
			for e: Dictionary in w.events: shot += int(e.type == "shot_speed" and e.who == 0)
	check("yours for a while: Shoot shoots", shot == 24, "%d of 24" % shot)
	print("HIT PRESS: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
