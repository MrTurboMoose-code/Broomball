extends SceneTree
## You switch to a teammate who is about to hit whoever has the ball, and do nothing: the hit still happens (playtest, R44). And not when it wasn't sure, came from behind, or you do something else.
## tests/h.sh taken_over.gd
var bad := 0
var teams: Array; var bal: Dictionary; var rules: Dictionary

func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)

## You are player 0, far off. Teammate 1 is running at 5, who has the ball. off = how far beside them he's going, back = 5 is running away from him.
func go(s: int, far: float, speed: float, off: float, back: bool, how: String, contact := "big") -> Dictionary:
	var r := rules.duplicate(true); r.contact = contact
	var w := Match.create(bal, r, teams[s % 8], teams[(s + 3) % 8], s * 31 + 7); w.human_team = [0]; w.set_ctrl(0, 0)
	w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.m.since_drop = 5.0; w.dead_t = 0.0
	for p: Runner in w.runners: if not p.out: p.pos = Vector2(-14.0 + p.idx, -10.0 if p.team == 0 else 10.0); p.vel = Vector2.ZERO
	var a := w.m.att[0]; var p := w.runners[1]; var q := w.runners[5]
	q.pos = Vector2(-4.0 * a, 0.0); q.face = (0.0 if a > 0.0 else PI) if back else (PI if a > 0.0 else 0.0); q.back_face = q.face; q.vel = q.fwd() * 2.5
	p.pos = q.pos - Vector2(far * a, off); p.vel = Vector2(speed * a, 0); p.face = 0.0 if a > 0.0 else PI; p.back_face = p.face
	w.m._zone = -a; w.last_team = 1; w.bpos = Vector3(q.pos.x + q.fwd().x * 0.8, 0.073, q.pos.y); q.has_ball = true; w.carrier = 5; w.touch(q, "broom")
	var out := {"hit": false, "landed": false, "foul": false}
	for k in 60:
		var i := SimInput.new()
		if k == 0: i.swap = true
		if how == "away" : i.move = Vector2(-a, 0); i.aim = i.move
		if how == "old stick": i.move = Vector2(0, 1) if k < 12 else Vector2.ZERO; i.aim = i.move
		if how == "pass" and k == 2: i.pass_power = 0.5
		var ai: Array[SimInput] = []
		for x: Runner in w.runners:
			var j := SimInput.new()
			if x.idx == 5: j.move = q.fwd() * 0.5; j.aim = j.move
			ai.append(j)
		w.step([i], ai)
		if k == 0 and w.ctrl_of(0) != 1: out.wrong = true
		for e: Dictionary in w.events:
			if e.type == "hit_go" and e.who == 1: out.hit = true
			if e.type == "hit" and e.who == 1: out.landed = true
			if e.type == "foul_seen": out.foul = true
	return out

func many(what: String, want: bool, far: float, speed: float, off := 0.0, back := false, how := "", contact := "big") -> void:
	var hit := 0; var landed := 0; var fouls := 0; var wrong := 0
	for s in 16:
		var o := go(s, far, speed, off * (1.0 if s % 2 else -1.0), back, how, contact); hit += int(o.hit); landed += int(o.landed); fouls += int(o.foul); wrong += int(o.has("wrong"))
	check(what, wrong == 0 and fouls == 0 and (landed >= 14 if want else hit == 0), "%d hits, %d landed, %d fouls, %d switched to somebody else, of 16" % [hit, landed, fouls, wrong])

func _init() -> void:
	bal = Sim.load_balance(); rules = Match.load_rules(); teams = Teams.load_all()
	many("2 m away, hands off", true, 2.0, 5.0)
	many("3 m away, hands off", true, 3.0, 5.5)
	many("a bit off the line", true, 2.5, 5.0, 0.5)
	many("stick still held for the last player", true, 2.5, 5.0, 0.0, false, "old stick")
	many("going past them", false, 2.5, 5.0, 1.8)
	many("only strolling up", false, 2.5, 1.5)
	many("still far away", false, 5.5, 5.5)
	many("from behind", false, 2.0, 6.0, 0.0, true)
	many("you pass instead", false, 3.0, 5.0, 0.0, false, "pass")
	many("no hitting in this game", false, 2.0, 5.0, 0.0, false, "", "none")
	print("TAKEN OVER: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
