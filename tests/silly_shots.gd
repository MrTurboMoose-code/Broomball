extends SceneTree
## Shots and hits in the silly modes: Chaos turns a quick tap into a full swing at twice the speed and its hits send people flying, Classic keeps shots along the ice.
## Run: tests/h.sh silly_shots.gd
var bad := 0


func check(what: String, yes: bool, more := "") -> void:
	if not yes:
		bad += 1
	print("  " if yes else "FAIL ", what, " ", more)


func game(id: String, seed_value: int) -> Sim:
	var r := Match.load_rules()
	r.place = "arena"
	if id != "normal":
		Silly.rules_for(r, id)
	var all := Teams.load_all()
	var w := Match.create(Sim.load_balance(), r, all[0], all[1], seed_value)
	w.m.phase = Match.Ph.PLAY
	w.m.drawn = true
	w.dead_t = 0.0
	for p: Runner in w.runners:                      # everybody out of the way
		if not p.out:
			p.pos = Vector2(-20 - p.job, -8 + p.job * 2 + p.team)
			p.vel = Vector2.ZERO
	w.goalies[0].off = Goalie.OFF
	w.goalies[1].off = Goalie.OFF
	return w


## Shoot from the middle of their half. hold = ticks the button is down, 0 = a tap. Gives speed, and how high it got before the goal line.
func shoot(id: String, seed_value: int, hold: int) -> Array:
	var w := game(id, seed_value)
	var p: Runner = w.runners[0]
	w.set_ctrl(0, 0)
	p.pos = Vector2(8 * p.att, 1)
	p.face = 0.0 if p.att > 0.0 else PI
	p.back_face = p.face
	p.golf_style = false
	w.bpos = Vector3(p.pos.x + p.att * 0.7, w.n("ball_radius"), 1.0)
	w.bvel = Vector3.ZERO
	var i := SimInput.new()
	for k in 20:
		w.step([i])
	i.has_point = true
	i.point = Vector3(Rink.GOAL_X * p.att, 1.1, 0.5)
	for k in hold:
		i.windup = true
		w.step([i])
	i.windup = false
	i.release_shot = hold > 0
	i.wrist = hold == 0
	w.step([i])
	i.release_shot = false
	i.wrist = false
	var fast := 0.0
	var high := 0.0
	for k in 60:
		w.step([i])
		fast = maxf(fast, w.bvel.length())
		if fast > 5.0 and w.bpos.x * p.att < Rink.GOAL_X - 1.0:
			high = maxf(high, w.bpos.y)
		if w.bpos.x * p.att >= Rink.GOAL_X - 1.0 or Rink.edge(w.ball2()) > -0.5:
			break
	return [fast, high]


func _init() -> void:
	var got := {}
	for id: String in ["normal", "chaos", "classic"]:
		for hold: int in [0, 40]:
			var sum := 0.0
			var low := 0
			for s in 40:
				var a := shoot(id, s * 7 + 1, hold)
				sum += a[0]
				low += int(a[1] < 0.35)
			got[id + str(hold)] = [sum / 40.0, low / 40.0]
			print("  %s, %s: %.1f m/s, along the ice %d%%" % [id, "held" if hold else "tapped", sum / 40.0, 100 * low / 40])
	check("Chaos: a tap is as hard as a full swing", absf(got.chaos0[0] / got.chaos40[0] - 1.0) < 0.1)
	check("  and that's about twice as hard as a full swing in a normal game", got.chaos40[0] / got.normal40[0] > 1.8 and got.chaos40[0] / got.normal40[0] < 2.3, "%.2f" % (got.chaos40[0] / got.normal40[0]))
	check("Classic: shots stay mostly along the ice", minf(got.classic0[1], got.classic40[1]) >= 0.75)
	check("  and in a normal game they don't", maxf(got.normal0[1], got.normal40[1]) < 0.6)
	var far := {}
	for id: String in ["normal", "chaos"]:            # a hit at full speed in the open
		var w := game(id, 3)
		var p: Runner = w.runners[0]
		var q: Runner = w.runners[5]
		p.pos = Vector2(-1, 0)
		q.pos = Vector2(0, 0)
		q.face = PI
		q.back_face = PI
		p.vel = Vector2(w.n("sprint_speed"), 0)
		p.hit_dir = Vector2.RIGHT
		w._hit(p, q)
		for k in 90:
			w.step([])
			if k == 5:
				check("%s: a hit at full speed puts them down" % id, q.st == Sim.St.DOWN)
		far[id] = q.pos.length()
	check("Chaos: and they fly a lot further", far.chaos > far.normal * 2.0, "%.1f m against %.1f m" % [far.chaos, far.normal])
	quit(1 if bad else 0)
