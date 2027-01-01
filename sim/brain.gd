class_name Brain
extends RefCounted
## The computer players. Looks at the game, hands back what each one would press. Only the host runs this in online games.
## Everything is worked out "as if attacking +x" using each team's direction, so both ends play the same.

static var GOAL := 27.0:
	get: return Rink.GOAL_X

var skill: Array[Dictionary] = [{}, {}]
var rng := RandomNumberGenerator.new()
var fun: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/celebrations.json"))
var ways: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tactics.json"))
var plans: Array[Dictionary] = []
var out: Array[SimInput] = []
var everyone := false                  # tests: also play for the people

# worked out once a tick
var _path: Array[Vector3] = []         # where the ball will be, every 0.15 s
var _first: Array[int] = [-1, -1]      # who gets to a loose ball first on each team
var _when: Array[float] = [9.0, 9.0]
var _net: Array[int] = [-1, -1]          # who's in front of the other team's net
var _meet: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _as: Array[int] = []                 # whose place each player is filling right now: a job, usually their own
var _man: Array[int] = []                # man on man: who each player has, or -1
var _had := -1                           # who has the ball, and for how long
var _had_t := 0.0
var _way := {}                         # who is going round somebody, which way (1, -1) and until when: so they do not keep changing their mind
var _stood := 0.0                       # how long the one with the ball has been standing around
var _camp: Array[Dictionary] = [{"who": -1, "by": -1, "until": 0, "on": false, "near": false}, {"who": -1, "by": -1, "until": 0, "on": false, "near": false}]      # who's waiting in front of that team's net, and who goes at them
var _step: Array[Dictionary] = [{"who": -1, "cover": -1, "at": Vector2.ZERO, "until": 0, "next": 0}, {"who": -1, "cover": -1, "at": Vector2.ZERO, "until": 0, "next": 0}]      # the defender stepping up to keep it in, and who covers
var _join: Array[int] = [-1, -1]         # the defender who has come in to help the attack
var _ask: Array[bool] = [false, false]   # they've made up their mind about that, this time in
var _back: Array[int] = [-1, -1]         # the forward who comes all the way back, because we're short in front of our net
var _fore: Array[Dictionary] = [{"one": -1, "two": -1, "on": false, "had": -1}, {"one": -1, "two": -1, "on": false, "had": -1}]      # lost it in their end: who goes at the ball, and who helps
var _set: Array[bool] = [false, false]   # that team is set up in the other end: it's been in deep, and they still have it


var _mood: Array = []                  # going at the one with the ball or giving room, one for everybody: {on, till, go}
var _wall_who := -1
var _wall_t := 0
var _wall_yes := false


func _init(home: Dictionary, away: Dictionary, seed_value := 1) -> void:
	for n in 12:
		_mood.append({"on": -1, "till": 0, "go": true})
	skill = [home, away]
	rng.seed = seed_value


static func load_skills() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/ai.json"))


func think(w: Sim) -> Array[SimInput]:
	while plans.size() < w.runners.size():
		plans.append({"to": Vector2.ZERO, "sprint": false, "shield": false, "wait": 0, "act": "", "wind": 0.0, "point": Vector3.ZERO, "side": 1.0, "held": 0.0, "burst": false, "must": false, "off": Vector2.ZERO, "until": 0, "brisk": false, "rest": 0, "mv": Vector2.ZERO})
		_man.append(-1)
		_as.append(w.runners[_as.size()].job)
		out.append(SimInput.new())
	if w.m.phase != Match.Ph.PLAY:
		for p: Runner in w.runners:
			out[p.idx] = SimInput.new()
			plans[p.idx].act = ""
			plans[p.idx].mv = Vector2.ZERO
			plans[p.idx].wind = 0.0
			if w.m.fight.on:
				_at_fight(w, p, out[p.idx])
			elif w.m.phase == Match.Ph.STOP and w.m.why == "goal" and not p.out and (everyone or not w.person(p.idx)):
				_party(w, p, out[p.idx])
			elif w.m.phase == Match.Ph.STOP and w.m.may_pay(p) and p.idx in _angry(w, 2):
				_square_up(w, p, out[p.idx])
		return out
	if w.tick % 3 == 0 or _path.is_empty():
		_read_ball(w)
		for t in 2:
			_swap_places(w, t)
			_who_camps(w, t)
			_who_steps(w, t)
			_who_joins(w, t)
			_who_presses(w, t)
			_back[t] = _short_back(w, t)
			if style(w, t) == "man":
				_pair_up(w, t)
	if w.carrier >= 0 and w.carrier != _had:                 # somebody's just got it: their teammates notice
		for q: Runner in w.runners:
			if q.team == w.runners[w.carrier].team and q.idx != w.carrier:
				plans[q.idx].wait = mini(plans[q.idx].wait, 6)
			elif q.team != w.runners[w.carrier].team and (_had < 0 or w.runners[_had].team == q.team):      # just lost it: so does everybody else, the first strides count
				plans[q.idx].wait = mini(plans[q.idx].wait, int(float(ways.hustle.notice) * 60.0))
				plans[q.idx].rest = 0
	_stood = _stood + Sim.DT if w.carrier >= 0 and w.carrier == _had and w.runners[w.carrier].vel.length() < float(ways.person.still) else 0.0
	_had_t = _had_t + Sim.DT if w.carrier == _had else 0.0
	_had = w.carrier
	for t in 2:
		var far := w.bpos.x * w.m.att[t]
		_set[t] = w.last_team == t and far > 0.0 and (_set[t] or far > float(ways.zone.set_up))
	for p: Runner in w.runners:
		var i := SimInput.new()
		out[p.idx] = i
		if p.out or not everyone and w.person(p.idx):
			plans[p.idx].wind = 0.0
			continue
		var plan := plans[p.idx]
		plan.wait -= 1
		plan.held = plan.held + Sim.DT if p.has_ball else 0.0
		if p.has_ball or p.dive_hold:
			_with_ball(w, p, plan, i)
		else:
			plan.wind = 0.0
			if plan.wait <= 0:
				plan.wait = int(skill[p.team].think * 60.0 * rng.randf_range(0.6, 1.2)) + 1
				_place(w, p, plan)
				_wander(w, p, plan)
			_near_ball(w, p, plan, i)
			if w.m.mad_at >= 0 and w.m.may_pay(p) and p.idx in _angry(w, 1):
				_pay_back(w, p, plan, i)
		_go(w, p, plan, i)
	return out


## Whoever hit their goalie has these after them: the nearest computer players on that team.
func _angry(w: Sim, most: int) -> Array:
	var bad: Runner = w.runners[w.m.mad_at]
	var near := []
	for q: Runner in w.runners:
		if q.team != bad.team and not q.out and not q.has_ball and q.st == Sim.St.RUN and (everyone or not w.person(q.idx)) and q.pos.distance_to(bad.pos) < float(w.m.r.mad_far):
			near.append([q.pos.distance_to(bad.pos), q.idx])
	near.sort()
	return near.slice(0, most).map(func(x: Array) -> int: return x[1])


## In a fight: a punch now and then, and once in a while out of the way of one. Everybody else keeps their distance and watches.
func _at_fight(w: Sim, p: Runner, i: SimInput) -> void:
	var f := w.m.fight
	var k := f.side_of(p.idx)
	if k < 0:
		var off := p.pos - f.mid
		i.aim = -off.normalized()
		var way := Vector2.from_angle(f.look)
		if off.length() < 4.0:
			i.move = off.normalized() * 0.5 if off.length() > 0.1 else Vector2.RIGHT
		elif off.length() < 7.0 and absf(way.angle_to(off)) < 0.9:      # and out of the picture
			i.move = way.orthogonal() * (-1.0 if way.angle_to(off) > 0.0 else 1.0) * 0.7
		return
	if f.ko >= 0:
		return
	if w.person(p.idx) and not everyone or not f.ready(w.m.r):
		plans[p.idx].wait = 12
		return
	var how: Dictionary = skill[p.team].fight
	var foe := f.sides[1 - k]
	if foe.do == Fight.Do.PUNCH and foe.do_t < Sim.DT * 0.5 and f.sides[k].do == Fight.Do.GUARD and rng.randf() < float(how.dodge):
		plans[p.idx].duck = 14 if rng.randf() < 0.5 else 0
		i.poke = plans[p.idx].duck == 0
		plans[p.idx].wait = mini(plans[p.idx].wait, 20)
	plans[p.idx].duck = maxi(int(plans[p.idx].get("duck", 0)) - 1, 0)
	i.shield = plans[p.idx].duck > 0
	plans[p.idx].wait -= 1
	if plans[p.idx].wait <= 0 and not i.shield:
		i.wrist = true
		plans[p.idx].wait = int(60.0 * rng.randf_range(how.wait[0], how.wait[1]))


## The whistle has gone: right up to them.
func _square_up(w: Sim, p: Runner, i: SimInput) -> void:
	var to := w.runners[w.m.mad_at].pos - p.pos
	i.aim = to.normalized()
	i.move = i.aim if to.length() > 1.6 else (i.aim * 0.35 if to.length() > 0.75 else Vector2.ZERO)
	i.sprint = to.length() > 4.0


## And during play: a good hard one, whether they have the ball or not.
func _pay_back(w: Sim, p: Runner, plan: Dictionary, i: SimInput) -> void:
	var bad: Runner = w.runners[w.m.mad_at]
	var to := bad.pos + bad.vel * 0.2 - p.pos
	plan.to = bad.pos + bad.vel * 0.35
	plan.must = true
	plan.sprint = true
	i.poke = false
	if p.hit_cool <= 0.0 and to.length() < 2.0 and p.vel.length() > 3.0 and w.contact != "none":
		i.wrist = true
		i.has_point = true
		i.point = Vector3(bad.pos.x + bad.vel.x * 0.15, 0.1, bad.pos.y + bad.vel.y * 0.15)


## After a goal: the scorer runs to the boards, teammates run to the scorer, and the others drift back.
func _party(w: Sim, p: Runner, i: SimInput) -> void:
	var on := 1.0 - w.dead_t / float(w.m.r.goal_wait)
	var gone := on * float(w.m.r.goal_wait)
	if w.m.hero < 0 or p.team != w.m.won_by:
		if gone > 0.7:
			i.move = (Vector2(-3.0 * p.att, p.pos.y * 0.6) - p.pos).limit_length(1.0) * 0.32
		return
	var star := w.runners[w.m.hero]
	if p == star:
		if gone < float(fun.run):
			i.move = Vector2(fun.run_to[0] * p.att, fun.run_to[1] * (1.0 if p.pos.y >= 0.0 else -1.0)) - p.pos
			i.move = i.move.normalized() if i.move.length() > 1.0 else Vector2.ZERO
			i.sprint = gone > 0.2
		elif gone < float(fun.run) + 0.4:                       # turn round to the others and the camera
			i.move = Vector2(p.att, -1.0 if p.pos.y >= 0.0 else 1.0).normalized() * 0.2
		return
	if star.out:
		return
	var behind := Vector2(-p.att, 0.5 if star.pos.y >= 0.0 else -0.5).angle()                 # not between the scorer and the camera
	var round := star.pos + Vector2.from_angle(behind + (p.job - 2) * 0.75) * float(fun.ring)
	var to := round + star.vel * 0.2 - p.pos
	i.move = (to * 0.9).limit_length(1.0) if to.length() > 0.35 else Vector2.ZERO
	i.sprint = to.length() > 5.0


# ---------------------------------------------------------------- reading the ball
func _read_ball(w: Sim) -> void:
	_path.clear()
	var b := w.bpos
	var v := w.bvel
	for k in 18:
		_path.append(b)
		for s in 3:
			v -= v * v.length() * w.n("ball_drag") * 0.05
			if b.y > 0.09 or v.y > 0.5:
				v.y -= w.n("gravity") * 0.05
			else:
				v *= 1.0 - 0.035 / maxf(v.length(), 0.7)
			b += v * 0.05
			if b.y < 0.073:
				b.y = 0.073
				v.y = -v.y * 0.5 if v.y < -1.0 else 0.0
			var e := Rink.edge(Vector2(b.x, b.z))
			if e > -0.07:
				var nn := Rink.edge_normal(Vector2(b.x, b.z))
				var vn := Vector2(v.x, v.z).dot(nn)
				if vn > 0.0:
					v.x -= nn.x * vn * 1.6
					v.z -= nn.y * vn * 1.6
				b.x -= nn.x * (e + 0.07)
				b.z -= nn.y * (e + 0.07)
	for team in 2:
		_first[team] = -1
		_when[team] = 9.0
		var man := -1                                       # the person on this team who'd get there soonest
		var man_t := 9.0
		var man_at := Vector2.ZERO
		var mean := -1                                      # and whoever a pass is on its way to
		if w.carrier < 0 and w.pass_for >= 0 and w.runners[w.pass_for].team == team:
			mean = w.pass_for
		var mean_t := 9.0
		var mean_at := Vector2.ZERO
		for p: Runner in w.runners:
			if p.team != team or p.out:
				continue
			for k in _path.size():
				var at := Vector2(_path[k].x, _path[k].z)
				if _path[k].y > 1.9:
					continue
				var need := eta(w, p, at)
				if need <= k * 0.15 + 0.05 or k == _path.size() - 1:
					var time := maxf(need, k * 0.15)
					if time < _when[team]:
						_when[team] = time
						_first[team] = p.idx
						_meet[team] = at
					if w.person(p.idx) and time < man_t:
						man = p.idx
						man_t = time
						man_at = at
					if p.idx == mean:
						mean_t = time
						mean_at = at
					break
		if mean >= 0 and mean_t < _when[team] + w.n("pass_meet"):      # it's theirs: the others leave it
			_first[team] = mean
			_meet[team] = mean_at
		elif man >= 0 and man_t < _when[team] + float(ways.person.first):
			_first[team] = man
			_meet[team] = man_at


## How long until they could have the broom on something there. Getting going takes time, so whoever is already moving that way wins.
func eta(w: Sim, p: Runner, at: Vector2) -> float:
	var to := at - p.pos
	var d := to.length() - 0.9
	var late := p.st_t + (w.n("dive_lie") + w.n("up_dive") if p.st == Sim.St.DIVE else 0.0) if p.lying() else 0.0
	if d <= 0.0:
		return late
	var dir := to.normalized()
	var v := p.vel.dot(dir)
	late += absf(p.vel.cross(dir)) / w.n("side_grip") * 0.5           # turning toward it
	if v < 0.0:                                                        # going the wrong way: stop first
		var hold := Runner.grip_at(w, -v * 0.6)
		late -= v / hold
		d += v * v / hold * 0.5
		v = 0.0
	var top := w.n("jog_speed") if p.winded or p.stamina < 0.15 else w.n("sprint_speed") * 0.95
	var acc := w.n("accel") * p.gear("accel") * (1.0 - 0.6 * w.n("accel_falloff"))
	v = minf(v, top)
	var ramp := (top * top - v * v) / (2.0 * acc)
	if d < ramp:
		return late + (sqrt(v * v + 2.0 * acc * d) - v) / acc
	return late + (top - v) / acc + (d - ramp) / top


func _open(w: Sim, p: Runner, at: Vector2) -> float:      # how far the nearest opponent is
	var best := 20.0
	for q: Runner in w.runners:
		if q.team != p.team and not q.out and not q.lying():
			best = minf(best, q.pos.distance_to(at))
	return best


func _lane(w: Sim, p: Runner, a: Vector2, b: Vector2) -> float:   # how clear the line from a to b is
	var best := 5.0
	for q: Runner in w.runners:
		if q.team == p.team or q.out:
			continue
		var c := Geometry2D.get_closest_point_to_segment(q.pos + q.vel * 0.2, a, b)
		if c.distance_to(a) < 0.5:
			continue
		best = minf(best, c.distance_to(q.pos + q.vel * 0.2))
	return best


## Would a pass from a to b get past everyone? Metres to spare: the longer the ball travels, the more time they have to step in.
func _pass_room(w: Sim, p: Runner, a: Vector2, b: Vector2) -> float:
	var best := 5.0
	var line := b - a
	var far := line.length()
	for q: Runner in w.runners:
		if q.team == p.team or q.out or q.lying():
			continue
		for k in 6:
			var along := k / 5.0 * 0.95 + 0.7 / maxf(far, 1.0)
			var time := far * along / w.n("pass_flies")
			var at := q.pos + q.vel * minf(time, 0.6)
			best = minf(best, at.distance_to(a + line * along) - 0.9 - maxf(time - 0.35, 0.0) * 2.2)
	return best


# ---------------------------------------------------------------- without the ball: where to be
func _place(w: Sim, p: Runner, plan: Dictionary) -> void:
	var a := p.att
	var t := p.team
	var b := w.ball2()
	var bx := b.x * a                                   # + is toward the net we attack
	var mine := w.carrier >= 0 and w.runners[w.carrier].team == t
	var theirs := w.carrier >= 0 and not mine
	if w.carrier < 0:
		mine = _when[t] < _when[1 - t] - 0.15 or w.last_team == t and _when[t] < _when[1 - t] + 0.1
	if w.carrier < 0 and bx > BLUE and w.last_team == t:     # loose in their end after our shot or pass: stay in there
		mine = true
	plan.shield = false
	plan.sprint = false
	plan.must = false
	plan.brisk = false
	var job := _as[p.idx]
	var hold: bool = w.m.offs[t]
	# offside comes first: over the line with the ball outside, on its way out, or a delayed call on us = straight back out, flat out
	var px := p.pos.x * a
	var turning := w.carrier >= 0 and mine and w.runners[w.carrier].vel.x * a < -1.2 and bx + w.runners[w.carrier].vel.x * a * (float(ways.person.turning) + maxf(px, 0.0) * float(ways.person.turning_far)) < 0.2      # it really is about to come back over
	if px > -0.5 and (hold or mine and (bx < 0.2 or turning)):
		plan.to = Vector2(-1.6 * a, p.pos.y + clampf(p.vel.y, -2.0, 2.0) * 0.3)
		plan.sprint = px > 1.0
		plan.must = true
		return
	# time to get off: when the ball is a long way from our net, or we have it
	if w.m.leaving(w, p) and p.idx != _first[t] and not (p.idx == _net[t] and bx > BLUE) and (bx > 1.0 if p.back() else bx > -5.0 or mine and bx > -14.0):
		var door := Match.door(t)
		if door.x * a > 0.0 and bx < 1.0:                    # the bench is past centre and the ball isn't: change from just this side of the line
			door.x = -0.8 * a
		plan.to = door
		plan.sprint = true
		plan.must = true
		return
	# keeping it in at the red line: all the way, or not at all
	var up := _step[t]
	if p.idx == up.who:
		plan.to = up.at
		plan.sprint = p.pos.distance_to(up.at) > 1.2
		plan.must = true
		return
	# somebody goes to the ball
	var chaser := _first[t]
	if w.carrier < 0 and p.idx == chaser and not (hold and bx > 0.0):
		plan.to = _meet[t]
		plan.sprint = _when[1 - t] < _when[t] + 0.7            # only a race is worth the legs
		plan.must = plan.sprint
		return
	var how := style(w, t)
	if theirs:
		var c: Runner = w.runners[w.carrier]
		chaser = _closest(w, t, c.pos + c.vel * 0.3)
		for h: int in w.ctrl:                         # a person already on them: that's their job, the others cover
			if h >= 0 and chaser >= 0 and w.runners[h].team == t and not w.runners[h].out and w.runners[h].pos.distance_to(c.pos) < minf(float(ways.person.press), w.runners[chaser].pos.distance_to(c.pos) + 2.0):
				chaser = h
		if how == "man" and bx < 2.0 and chaser >= 0:             # the ball carrier's own man, unless somebody else is a lot nearer
			for q: Runner in w.runners:
				if q.team == t and not q.out and not q.lying() and _man[q.idx] == c.idx and q.pos.distance_to(c.pos) < w.runners[chaser].pos.distance_to(c.pos) + float(ways.man.help):
					chaser = q.idx
					break
		var fore := _fore[t]
		if fore.on:                                   # in their own end: one straight at the ball, one to help. The rest stay behind them
			chaser = fore.one
			if p.idx == fore.one or p.idx == fore.two:
				_press(w, p, plan, c, a, p.idx == fore.one)
				return
		if p.idx == chaser and how == "house" and bx < float(ways.house.from):
			var net := Vector2(-GOAL * a, 0)
			if c.pos.distance_to(net) > float(ways.house.chase):      # not out there: wait for them at the edge of the house
				plan.to = net + (c.pos + c.vel * 0.4 - net).limit_length(float(ways.house.chase) - 1.0)
				plan.sprint = p.pos.distance_to(plan.to) > 6.0
				return
		if p.idx == chaser and (bx < 13.0 or _stood > float(ways.person.gap_stays) or skill[t].press > rng.randf()):
			# come at them from our own net's side
			var goal := Vector2(-GOAL * a, 0)
			var gap := p.pos.distance_to(c.pos)
			var home := (goal - c.pos).normalized()
			var coming := c.vel.dot(home)                        # how fast they're heading for our net
			var ahead := (p.pos - c.pos).dot(home)               # + means we're between them and it
			var lead := c.pos + c.vel * clampf(gap / 8.0, 0.0, 0.9)
			plan.to = lead + (goal - lead).normalized() * 0.7
			if coming > 2.0 and ahead > 0.8 and gap < 9.0:
				# nobody catches a runner from standing: give ground and match their speed before they get here
				var keep := clampf(coming * 0.42 * s_gap(t) - (gap - 2.0) * 0.25, 0.9, 3.2)
				plan.to = c.pos + c.vel * 0.75 + home * keep
				plan.sprint = p.vel.dot(home) < coming - 1.2 and ahead < 2.5
			else:
				plan.sprint = ahead < 0.5 and (coming > 3.0 or gap > 5.0) or gap > 9.0
			plan.must = plan.sprint and ahead < 0.8 and coming > 3.0        # they're past us
			var gap_more := maxf(float(skill[t].gap), _room(w, p, c)) * clampf(float(ways.person.gap_stays) - _stood, 0.0, 1.0)                             # easy ones give you room
			if gap_more > 0.0 and gap < 6.0:
				plan.to = c.pos + c.vel * 0.4 + home * (0.7 + gap_more)
			elif _stood > float(ways.person.gap_stays):                     # they've had their time: right at the ball
				plan.to = b
			return
	if p.idx == _camp[t].by and p.idx != chaser and (not mine or w.carrier < 0):                 # out of there
		var q: Runner = w.runners[_camp[t].who]
		plan.to = q.pos + q.vel * 0.3 + (b - q.pos).limit_length(0.45 if _camp[t].on else float(ways.clear.off))
		plan.sprint = p.pos.distance_to(plan.to) > 2.5
		plan.must = true
		return
	var want := _attack_spot(w, p, job, b, bx, a) if mine else _defend_spot(w, p, job, b, bx, a, chaser)
	if mine and w.carrier >= 0:
		want = _free_ice(w, p, plan, want, b, bx, a)
	want = _spread(w, p, want, mine)
	# stay onside: nobody waits past centre before the ball does
	if (hold or bx < 0.4) and mine or hold:
		want.x = minf(want.x * a, -0.9) * a
	plan.to = want
	var far := p.pos.distance_to(want)
	var leaving := bx < float(ways.front.safe) and (w.runners[w.carrier].vel.x if w.carrier >= 0 else w.bvel.x) * a < 1.0      # it may be coming back out, and then they'd be offside
	# run back hard when they're going the other way and we're caught up ice; join a rush now and then; otherwise jog
	var behind := (b.x - p.pos.x) * a                      # + means the ball is further up the ice than we are
	if not mine:
		var h: Dictionary = ways.hustle
		var home := px < float(h.deep)                     # already back in our end: only for something far off
		var past := behind < (-3.0 if home else float(h.past)) and far > (5.0 if home else float(h.far))      # the ball is nearer our net than we are, or about to be
		plan.sprint = past and (theirs or bx < 0.0)
		plan.must = plan.sprint and (bx < float(h.all_out) or theirs and w.runners[w.carrier].vel.x * a < -2.0)
		if past and not home and px > bx + 2.0:                         # back through the middle, not down the boards behind them
			plan.to = Vector2(want.x, want.y * float(h.middle))
	elif p.idx == _net[t] and bx > float(ways.front.drive) and far > 4.0 and not leaving:      # driving to the net
		plan.sprint = p.stamina > 0.25
		plan.must = plan.sprint
	elif job < 3 and bx > float(ways.front.second) and not leaving and want.x * a > float(ways.front.slot[0]) - 1.0 and absf(want.y) < 5.0 and far > 4.0:      # and the second one after them
		plan.sprint = p.stamina > 0.45
	elif w.carrier >= 0 and w.runners[w.carrier].vel.x * a > 4.0:
		plan.sprint = job < 3 and far > 7.0 and p.stamina > 0.7
	elif job in [3, 4] and bx > float(ways.zone.up_from[0]) and want.x * a > px + float(ways.zone.late):      # the defence comes up behind the play, it doesn't stroll in
		plan.sprint = p.stamina > float(ways.zone.legs)
	elif plan.brisk:                                       # a cut is a burst
		plan.sprint = far > 3.0 and p.stamina > 0.75


func human_near(w: Sim, team: int) -> bool:
	return w.ctrl.any(func(h: int) -> bool: return h >= 0 and w.runners[h].team == team and not w.runners[h].out)


func s_gap(team: int) -> float:          # better players read the rush earlier
	return 0.6 + 0.4 * float(skill[team].read)


func _closest(w: Sim, team: int, at: Vector2) -> int:
	var best := 1e9
	var who := -1
	for q: Runner in w.runners:
		if q.team == team and not q.out:
			var d := q.pos.distance_to(at) + (5.0 if q.lying() else 0.0)
			var ax := at.x * w.m.att[team]
			if q.job in [1, 2] and ax < -16.0 or q.back() and ax > BLUE:     # stay near your own job if someone else can go
				d += 3.0
			if d < best:
				best = d
				who = q.idx
	return who


static var BLUE := 9.0:
	get: return Rink.BLUE

## The forward whose job is the front of the net: whoever's handiest, but it doesn't keep swapping. Never a person, never the carrier.
func _net_man(w: Sim, team: int) -> int:
	var net := Vector2(GOAL * w.m.att[team], 0)
	var best := 1e9
	var who := -1
	for h: int in w.ctrl:                             # a person standing there is the one: nobody comes to stand on them
		if h >= 0 and w.runners[h].team == team and not w.runners[h].out and w.runners[h].pos.distance_to(net) < float(ways.person.net):
			_net[team] = h
			return h
	for k in 5:
		var q: Runner = w.runners[team * 5 + k]
		if _as[q.idx] > 2 or q.out or q.idx == w.carrier or w.person(q.idx) or w.carrier < 0 and q.idx == _first[team]:      # the first one goes to the ball, the next one to the net (R48)
			continue
		var d := q.pos.distance_to(net) - (4.0 if _net[team] == q.idx else 0.0)
		if d < best:
			best = d
			who = q.idx
	_net[team] = who
	return who


## In front of the net. Beside the line of the shot with the broom in it (tips and screens), or open at the far post when the ball is low (one-timers).
func _net_spot(b: Vector2, bx: float) -> Vector2:
	var near := signf(b.y) if absf(b.y) > 0.5 else 1.0
	if bx > 21.0:
		return Vector2(24.4, -near * 1.3)
	var net := Vector2(GOAL, 0)
	var line := (Vector2(bx, b.y) - net).normalized()
	return net + line * 2.7 + Vector2(-line.y, line.x) * (0.6 if b.y * line.x > 0.0 else -0.6)


func _attack_spot(w: Sim, p: Runner, job: int, b: Vector2, bx: float, a: float) -> Vector2:
	var near := signf(b.y) if absf(b.y) > 0.5 else 1.0
	var my_side := (-1.0 if job in [1, 3] else 1.0) * a
	var at := Vector2.ZERO
	var room := 2.4                                      # how far to slide off a defender
	if bx < 0.0:                                         # bringing it out
		match job:
			0: at = Vector2(bx + 5.5, -near * 1.5)
			5: at = Vector2(minf(bx + 9.0, -0.8), near * 3.0)
			1, 2: at = Vector2(minf(bx + 11.0, -0.8), my_side * float(ways.wall.wide))
			_: at = Vector2(maxf(bx - 2.5, -24.0), my_side * 4.5) if signf(my_side) != near or bx < -20.0 else Vector2(bx + 2.0, my_side * 6.0)
	elif job == 5 and bx >= BLUE:                        # the extra player waits on the far side, by the post
		at = Vector2(clampf(bx + 1.0, 18.0, 23.0), -near * 4.2)
	elif job in [3, 4]:                                  # defence: follow it in, up when it's deep and back toward the red line when it isn't
		var e: Dictionary = ways.join
		if p.idx == _join[p.team]:
			at = Vector2(clampf(bx - float(e.behind), float(ways.zone.pinch), float(e.deep)), my_side * float(e.wide))
		elif _join[p.team] >= 0:                         # the other one has the whole top of it
			at = Vector2(minf(_point(bx, true), float(e.stay)), my_side * float(e.middle))
		else:
			at = Vector2(_point(bx, my_side == near), my_side * 5.0)
		if bx > float(ways.zone.up_from[0]):             # not far past their highest one, or he's gone. He keeps to our defence, so only a step
			var past: float = ways.zone.past[0 if my_side == near else 1]
			at.x = maxf(minf(at.x, _highest(w, p.team, a) + past) - (float(ways.zone.lead) if _careful(w, p.team) else 0.0), float(ways.zone.line))
	elif p.idx == _net_man(w, p.team):
		at = _net_spot(b, maxf(bx, 12.0))
		room = 0.9
	elif bx < BLUE:                                      # over centre: one goes ahead of the ball, the other stays level with it as somebody to pass across to
		var ahead := my_side != near if job > 0 else true
		at = Vector2(bx + (float(ways.zone.ahead) if ahead else float(ways.zone.level)), my_side * float(ways.wall.over) if job > 0 else -near * 3.5)
	else:                                                # two forwards work the ball: one close by, one in the slot
		var c: Runner = w.runners[w.carrier] if w.carrier >= 0 else null
		var other := -1
		for k in 5:
			var q := p.team * 5 + k
			if _as[q] < 3 and q != p.idx and q != _net[p.team] and not w.runners[q].out:
				other = q
		var slot := Vector2(clampf(bx, float(ways.front.slot[0]), float(ways.front.slot[1])), -near * float(ways.front.wide))
		var wall := Vector2(clampf(bx + (-4.5 if bx > 20.0 else 6.5), 14.0, 24.0), near * float(ways.wall.low))
		if c and c.idx == other or other < 0 or p.pos.distance_to(Vector2(slot.x * a, slot.y)) < w.runners[other].pos.distance_to(Vector2(slot.x * a, slot.y)):
			at = slot
		else:
			at = wall if _had_t < float(ways.zone.high_after) else Vector2(clampf(bx - float(ways.zone.high_back), 4.0, 14.0), near * 3.0)      # nothing there yet: come up high and show for it
	var world := Vector2(at.x * a, at.y)
	# slide off a defender to get open
	for q: Runner in w.runners:
		if q.team != p.team and not q.out:
			var d := world - q.pos
			if d.length() < room:
				world += (d.normalized() if d.length() > 0.1 else Vector2(0, 1)) * (room - d.length()) * 0.9
	if job < 3 and bx > BLUE:
		world.x = maxf(world.x * a, float(ways.zone.line)) * a
	return world


## Getting open: from their place in the line-up they look around for ice nobody's on where a pass would reach them, go there, and before
## long cut somewhere else. The nearest one comes to help somebody who's been stuck with the ball for a while.
func _free_ice(w: Sim, p: Runner, plan: Dictionary, home: Vector2, b: Vector2, bx: float, a: float) -> Vector2:
	var o: Dictionary = ways.open
	var at_net := p.idx == _net[p.team] and bx >= 0.0
	var back := _as[p.idx] in [3, 4]
	var reach: float = o.reach[2 if at_net else (1 if back else 0)]
	if not back and not at_net and bx > 15.0 and home.x * a >= float(ways.front.slot[0]) and absf(home.y) < 4.0:      # the second one in front
		reach = float(ways.front.reach)
	var busy := at_net or p.pos.distance_to(b) < float(ways.calm.cuts)
	var alone := back and _join[p.team] >= 0 and p.idx != _join[p.team]      # the other one has gone in: this one stays behind
	if not at_net and not alone and _had_t > float(o.help_after) and p.idx == _helper(w, p.team):
		var off := home - b
		home = b + off.normalized() * minf(off.length(), float(o.help_far))
		if back and bx > BLUE:
			home.x = minf(home.x * a, BLUE + 5.0) * a
	var line := float(ways.zone.line) if bx > BLUE else -99.0    # once it's in there, stay on that side of the red line
	if back and _set[p.team] and bx > float(ways.zone.set_up):
		line = maxf(line, home.x * a - float(ways.zone.drop))      # and the defence up where they can be found
	var now: Vector2 = home + plan.off
	var there := p.pos.distance_to(now) < 1.0
	if w.tick < plan.until and not (there and w.tick > plan.until - 40) and (at_net or _pass_room(w, p, b, now) > -0.2):
		plan.brisk = busy
		now.x = maxf(now.x * a, line) * a
		return now
	var best := -99.0
	var pick := Vector2.ZERO
	var turn := rng.randf() * TAU
	for k in 17:
		var off := Vector2.ZERO if k == 0 else Vector2.from_angle(turn + TAU * k / 8.0) * reach * (0.55 if k < 9 else 1.0)
		var at := home + off
		if Rink.edge(at) > -0.9 or at.x * a < line or at.x * a > (float(ways.join.stay) + 1.0 if alone else 25.5) or bx < 0.4 and at.x * a > -0.9 and k > 0:
			continue
		if at.distance_to(Vector2(-GOAL * a, 0)) < 3.5 or Rink.in_crease(at):
			continue
		var good := clampf(_open(w, p, at) - 0.8, 0.0, 3.5) * float(o.free) + clampf(_pass_room(w, p, b, at), -1.0, 1.2) * float(o.lane)
		good += _worth(at, a) * float(o.worth) - off.length() * float(o.home)
		if p.pos.distance_to(at) < 1.6:
			good -= float(o.still)
		for q: Runner in w.runners:
			if q.team == p.team and q != p and not q.out:
				if q.idx == w.carrier or w.person(q.idx):      # where they'll be: well clear of that
					good -= clampf(float(o.clear) - (q.pos + q.vel * 0.5).distance_to(at), 0.0, 9.0) * float(o.apart) * 1.6
				else:
					good -= clampf(4.5 - (plans[q.idx].to as Vector2).distance_to(at), 0.0, 4.5) * float(o.apart)
		good += rng.randf() * 0.15
		if good > best:
			best = good
			pick = off
	plan.off = pick
	plan.until = w.tick + int(rng.randf_range(o.stay[0], o.stay[1]) * 60.0 * (1.0 if busy else float(ways.calm.stay)))
	plan.brisk = busy
	return home + pick


## When somebody with the ball, or a person, is up or down the ice in a teammate's place, that teammate fills theirs. A forward back at the
## blue line sends the defender up; a defender in deep keeps a forward back. Only in the attack: in our own end everyone's in their own place.
func _swap_places(w: Sim, team: int) -> void:
	var a := w.m.att[team]
	var bx := w.bpos.x * a
	var home := team * 5
	if bx < float(ways.swap.until):
		for k in 5:
			_as[home + k] = w.runners[home + k].job
		return
	var mine := w.carrier >= 0 and w.runners[w.carrier].team == team
	if not mine or bx < 0.5:
		return
	for idx: int in w.ctrl + ([w.carrier] as Array[int]):
		if idx < home or idx >= home + 5 or w.runners[idx].out:
			continue
		var p := w.runners[idx]
		var here := Vector2(p.pos.x * a, p.pos.y * a)
		var least := here.distance_to(_station(_as[idx], bx, here.x, _set[team])) - float(ways.swap.closer)
		var with := -1
		for k in 5:
			var q := w.runners[home + k]
			if q.idx == idx or q.out or w.person(q.idx):
				continue
			var d := here.distance_to(_station(_as[q.idx], bx, here.x, _set[team]))
			if d < least:
				least = d
				with = q.idx
		if with >= 0:
			var was := _as[idx]
			_as[idx] = _as[with]
			_as[with] = was
			plans[with].wait = 0
			plans[with].until = 0


## How far in the defence stands in the attack. The whole end is theirs, from the red line: the one on the ball's side a bit further in.
## With the ball in deep they come up to the blue line and past it, where the one with the ball can see them (playtest, R35).
func _point(bx: float, near: bool) -> float:
	var z: Dictionary = ways.zone
	var k := 0 if near else 1
	var least := lerpf(float(z.line), float(z.top[k]), smoothstep(float(z.up_from[0]), float(z.up_from[1]), bx))
	return clampf(bx - float(z.behind) - (0.0 if near else float(z.stagger)), least, float(z.top_in[k]))


## Roughly where each job belongs while attacking. x toward their net, y to the right when facing it.
## Set up in there, the defence has the whole top of it, from the red line to just past the blue one: anywhere along that is their place.
func _station(job: int, bx: float, x: float, set_up: bool) -> Vector2:
	var side := -1.0 if job in [1, 3] else 1.0
	if job in [3, 4]:
		return Vector2(clampf(x, float(ways.zone.line), float(ways.zone.pinch) + 2.0) if set_up or bx >= BLUE else _point(bx, true), side * 5.0)
	return Vector2(minf(bx + 5.0, 20.0), side * 6.0 if job in [1, 2] else 0.0)


## Nobody goes and stands on the one with the ball, on a person, or on another teammate's spot.
func _spread(w: Sim, p: Runner, at: Vector2, mine: bool) -> Vector2:
	var e: Dictionary = ways.person
	for q: Runner in w.runners:
		if q.team != p.team or q == p or q.out:
			continue
		var star := q.idx == w.carrier or w.person(q.idx)
		if not star and (not mine or q.idx > p.idx):              # between two others, one of them moves
			continue
		var room: float = float(e.room if mine else e.room_back) if star else float(e.mates)
		if p.idx == _net[p.team] or q.idx == _net[p.team] and not star:
			room = minf(room, 2.5)
		var there: Vector2 = q.pos + q.vel * 0.4 if star else plans[q.idx].to
		var off := at - there
		if off.length() >= room:
			continue
		if off.length() < 0.3:
			off = p.pos - there
		if off.length() < 0.05:
			off = Vector2(0, 1)
		off = off.normalized()
		var new := there + off * room
		for k in 6:                                               # no room that way: round to one side
			if Rink.edge(new) < -0.8:
				break
			new = there + off.rotated((k / 2 + 1) * 0.6 * (1.0 if k % 2 == 0 else -1.0)) * room
		if Rink.edge(new) < -0.4:
			at = new
	return at


## The one nearest the ball who isn't in front of the net or a person.
func _helper(w: Sim, team: int) -> int:
	var best := 1e9
	var who := -1
	for q: Runner in w.runners:
		if q.team == team and not q.out and not q.lying() and q.idx != w.carrier and q.idx != _net[team] and not w.person(q.idx):
			var d := q.pos.distance_squared_to(w.ball2())
			if d < best:
				best = d
				who = q.idx
	return who


# ---------------------------------------------------------------- defending: man on man, the house, or some of both
## With somebody in the box everyone plays the house.
func style(w: Sim, team: int) -> String:
	return "house" if w.m.shorthanded(w, team) else w.m.defence(team)


## Man on man: my wing has their defence, my defence has their wing, centre has centre. They trade when somebody else is clearly closer.
func _pair_up(w: Sim, team: int) -> void:
	var all: Array = []
	for p: Runner in w.runners:
		if p.team != team:
			continue
		if p.out:
			_man[p.idx] = -1
			continue
		for q: Runner in w.runners:
			if q.team != team and not q.out:
				var d := p.pos.distance_to(q.pos + q.vel * 0.3) + (4.0 if p.lying() else 0.0)
				if q.job != [0, 4, 3, 2, 1, 5][p.job] and not w.person(p.idx):
					d += float(ways.man.swap)
				if _man[p.idx] == q.idx:
					d -= float(ways.man.keep)
				all.append([d, p.idx, q.idx])
	all.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var done := {}
	var got := {}
	for k: Array in all:
		if not done.has(k[1]) and not got.has(k[2]):
			done[k[1]] = k[2]
			got[k[2]] = true
	for p: Runner in w.runners:
		if p.team == team:
			_man[p.idx] = done.get(p.idx, -1)


func _on_my_man(w: Sim, p: Runner, b: Vector2, goal: Vector2) -> Vector2:
	var q: Runner = w.runners[_man[p.idx]]
	var spot := q.pos + q.vel * 0.4
	var close := lerpf(float(ways.man.near), float(ways.man.far), clampf((q.pos.distance_to(goal) - 7.0) / 9.0, 0.0, 1.0)) + float(skill[p.team].loose)
	return spot + (goal - spot).normalized() * close + (b - spot).normalized() * 0.4


## The house: four corners in front of the net that slide across with the ball. With fewer people the far corners join up.
func _in_the_house(w: Sim, p: Runner, b: Vector2, goal: Vector2, a: float, chaser: int) -> Vector2:
	var h: Dictionary = ways.house
	var mates: Array[Runner] = []
	for q: Runner in w.runners:
		if q.team == p.team and not q.out and q.idx != chaser:
			mates.append(q)
	var across := clampf(b.y * float(h.shift), -2.0, 2.0)
	var spots: Array[Vector2] = []
	for sd: float in [-1.0, 1.0]:
		spots.append(goal + Vector2(float(h.low[0]) * a, sd * float(h.low[1]) + across))
	if mates.size() == 3:
		spots.append(goal + Vector2(float(h.high[0]) * 0.9 * a, across * 1.6))
	elif mates.size() > 3:
		for sd: float in [-1.0, 1.0]:
			spots.append(goal + Vector2(float(h.high[0]) * a, sd * float(h.high[1]) + across * 1.4))
	if mates.size() > 4:
		spots.append(goal + (b - goal).normalized() * 6.0)
	var all: Array = []
	for n in mates.size():
		for k in spots.size():
			all.append([mates[n].pos.distance_to(spots[k]) + (2.0 if mates[n].back() != (k < 2) else 0.0), n, k])
	all.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var done := {}
	var got := {}
	for k: Array in all:
		if not done.has(k[1]) and not got.has(k[2]):
			done[k[1]] = k[2]
			got[k[2]] = true
			if mates[k[1]] == p:
				var mine := spots[k[2]]
				var who: Runner = null
				var near := float(h.hold)
				for q: Runner in w.runners:
					if q.team != p.team and not q.out and q.idx != w.carrier and q.pos.distance_to(mine) < near:
						near = q.pos.distance_to(mine)
						who = q
				if who:
					var spot := who.pos + who.vel * 0.3
					mine = mine.lerp(spot + (goal - spot).normalized() * 0.9 + (b - spot).normalized() * 0.4, float(h.pull))
				return mine
	return goal + (b - goal).normalized() * 4.0


## Whoever has to leave their job to stand between the ball and our net, because nobody else is. -1 if somebody's there already.
func _stopper(w: Sim, team: int, b: Vector2, goal: Vector2, chaser: int) -> int:
	var slot := _slot(b, goal)
	var best := 1e9
	var who := -1
	for q: Runner in w.runners:
		if q.team != team or q.out or q.lying():
			continue
		var on := Geometry2D.get_closest_point_to_segment(q.pos, goal, b)
		if q.idx == chaser:
			if on.distance_to(q.pos) < 1.0 and q.pos.distance_to(goal) < b.distance_to(goal) - 0.6:      # the one on the ball is doing it
				return -1
			continue
		var d := q.pos.distance_to(slot)
		if d < best:
			best = d
			who = q.idx
	return who


func _slot(b: Vector2, goal: Vector2) -> Vector2:
	var d := b.distance_to(goal)
	return goal + (b - goal).normalized() * (clampf(d * 0.4, 2.3, 6.0) + clampf(d - float(ways.line.slot_from), 0.0, 20.0) * float(ways.line.slot_out))


func _defend_spot(w: Sim, p: Runner, job: int, b: Vector2, bx: float, a: float, chaser: int) -> Vector2:
	var goal := Vector2(-GOAL * a, 0)
	var how := style(w, p.team)
	if how != "mixed" and bx < 0.0 and p.idx == _stopper(w, p.team, b, goal, chaser):
		return _slot(b, goal)
	if how == "house" and bx < float(ways.house.from):
		return _in_the_house(w, p, b, goal, a, chaser)
	if p.idx == _step[p.team].cover:                     # a teammate has stepped up: behind them, in the middle
		var u: Vector2 = _step[p.team].at
		return Vector2((u.x * a - float(ways.line.cover)) * a, u.y * 0.35)
	if bx > float(ways.front.stay) and p.idx == _net[p.team] and not _careful(w, p.team):      # they're digging it out behind their net: he stays in front, in case it comes loose
		return Vector2(float(ways.front.waits) * a, b.y * float(ways.front.slides))
	if bx > 2.0:                                         # they have it deep in their own end: fall back in layers
		match job:
			0, 5: return Vector2(clampf(bx - 5.0, 1.0, 17.0) * a, b.y * 0.4)
			1, 2: return Vector2(clampf(bx - 7.0, -1.0, BLUE + 3.0) * a, (-5.5 if job == 1 else 5.5) * a)
			_: return _line_spot(w, p, job, b, bx, a)
	if how == "man" and _man[p.idx] >= 0:
		return _on_my_man(w, p, b, goal)
	# wingers stay up near our blue line on their points, ready to go the other way
	if bx < -BLUE and job in [1, 2] and b.distance_to(goal) > 5.0 and p.idx != _back[p.team]:
		var side := (-1.0 if job == 1 else 1.0) * a
		var spot := Vector2(-BLUE - 2.5, side * 4.5)
		for q: Runner in w.runners:
			if q.team != p.team and not q.out and q.idx != w.carrier and q.pos.x * a > -16.0 and q.pos.y * side > -1.5:
				spot = Vector2(clampf(q.pos.x * a - 2.0, -15.0, -BLUE + 0.5), q.pos.y * 0.8)
		return Vector2(spot.x * a, spot.y)
	# in front of our net first, then mark whoever is most dangerous
	var guards: Array[Runner] = []
	for q: Runner in w.runners:
		if q.team == p.team and not q.out and q.idx != chaser and not q.lying() and not (bx < -BLUE and q.job in [1, 2] and b.distance_to(goal) > 5.0 and q.idx != _back[p.team]):
			guards.append(q)
	guards.sort_custom(func(x: Runner, y: Runner) -> bool: return x.pos.distance_squared_to(goal) < y.pos.distance_squared_to(goal))
	var slot := _slot(b, goal)
	if guards.is_empty() or guards[0] == p:
		return slot
	var threats: Array[Runner] = []
	for q: Runner in w.runners:
		if q.team != p.team and not q.out and q.idx != w.carrier:
			threats.append(q)
	var f: Dictionary = ways.front                       # a second one right in front of the net when it's deep, unless somebody there needs covering
	if bx < float(f.from) and guards.size() > 1 and guards[1] == p and not threats.any(func(q: Runner) -> bool: return q.pos.distance_to(goal) < float(f.busy)):
		return Vector2((-GOAL + float(f.out)) * a, -signf(b.y) * float(f.side))
	threats.sort_custom(func(x: Runner, y: Runner) -> bool: return x.pos.distance_squared_to(goal) < y.pos.distance_squared_to(goal))
	var taken := {}
	for k in range(1, guards.size()):                    # nearest free guard takes each one, most dangerous first
		if k - 1 >= threats.size():
			break
		var q := threats[k - 1]
		var best := 1e9
		var who := -1
		for j in range(1, guards.size()):
			if not taken.has(j):
				var d := guards[j].pos.distance_squared_to(q.pos)
				if d < best:
					best = d
					who = j
		taken[who] = true
		if guards[who] == p:
			var spot := q.pos + q.vel * 0.5
			var tight := 1.0 if q.pos.distance_to(goal) < 12.0 else 2.6
			tight += float(skill[p.team].loose)
			return spot + (goal - spot).normalized() * tight + (b - spot).normalized() * 0.5
	return slot


# ---------------------------------------------------------------- the red line, joining in and getting back (R34, research/POSITIONING.md)
## Protecting a lead: two goals up, or one late in the game. Nobody gambles then.
func _careful(w: Sim, team: int) -> bool:
	var up := w.m.score[team] - w.m.score[1 - team]
	return up >= int(ways.line.lead) or up > 0 and w.m.half >= 2 and w.m.clock < float(ways.line.late)


## Where the defence stands while they have it in their own end: at the red line, as long as nobody of theirs is behind them and the ball isn't
## coming too fast. The one on the ball's side is up, the other is further back and in the middle.
func _line_spot(w: Sim, p: Runner, job: int, b: Vector2, bx: float, a: float) -> Vector2:
	var l: Dictionary = ways.line
	var side := (-1.0 if job == 3 else 1.0) * a
	var near := side * b.y >= 0.0
	var coming := 0.0
	if w.carrier >= 0:
		coming = maxf(-w.runners[w.carrier].vel.x * a, 0.0)
	var x := minf(bx - float(l.gap) - coming * float(l.coming), float(l.stand))
	if _careful(w, p.team):
		x -= float(l.careful)
	for q: Runner in w.runners:                          # their highest one sets it, not the line
		if q.team != p.team and not q.out and q.idx != w.carrier:
			x = minf(x, q.pos.x * a + q.vel.x * a * 0.4 - float(l.goal_side))
	x -= float(skill[p.team].loose)
	if near and _holds(w, p, bx, a):                     # stands up on the line instead of backing off (playtest, R46)
		return Vector2(clampf(maxf(x, float(l.hold)), -12.0, float(l.stand)) * a, clampf(b.y + (w.runners[w.carrier].vel.y * 0.35 if w.carrier >= 0 else 0.0), -float(l.hold_wide), float(l.hold_wide)))
	if not near:
		x -= float(l.stagger)
	return Vector2(clampf(x, -12.0, float(l.stand)) * a, side * (float(l.wide) if near else float(l.middle)))


## May the one on the ball's side stay on the line? Only with a teammate behind him for everybody of theirs who's up there, and while the ball is still in.
func _holds(w: Sim, p: Runner, bx: float, a: float) -> bool:
	var l: Dictionary = ways.line
	if w.carrier < 0 or bx < float(l.still_in) or bx > float(l.hold_from) or p.pos.x * a > bx or w.m.offs[p.team] or w.m.shorthanded(w, p.team) or _careful(w, p.team):
		return false
	var behind := 0
	var ahead := 0
	for q: Runner in w.runners:
		if q.out or q.lying() or q == p or q.idx == w.carrier:
			continue
		var x := q.pos.x * a
		if q.team == p.team:
			behind += int(x < float(l.hold) - 0.5)
		elif x + q.vel.x * a * 0.4 < float(l.hold):
			ahead += 1
	return behind >= maxi(1, ahead)


## Who steps up to keep it in: a defender who gets there when the ball does, while it's still in, on somebody by the boards, slow or crowded,
## and only with a teammate behind them for everybody of theirs who's already up there.
func _who_steps(w: Sim, team: int) -> void:
	var s := _step[team]
	var l: Dictionary = ways.line
	var a := w.m.att[team]
	var c: Runner = w.runners[w.carrier] if w.carrier >= 0 else null
	var on: bool = c != null and c.team != team and c.pos.x * a > float(l.still_in) and c.pos.x * a < float(l.reach) and not w.m.offs[team] and not w.held() and not w.m.shorthanded(w, team)
	if not on:
		s.who = -1
		s.cover = -1
		return
	if s.who >= 0:                                       # on the way: follow the ball, until they're past or it has taken too long
		var p: Runner = w.runners[s.who]
		if p.out or p.lying() or w.tick > s.until or p.pos.x * a > c.pos.x * a + 1.0 and c.vel.x * a < -1.0:
			s.who = -1
			s.cover = -1
			s.next = w.tick + int(float(l.again) * 60.0)
			return
		s.at = c.pos + c.vel * clampf(p.pos.distance_to(c.pos) / 9.0, 0.05, 0.6)
		return
	if w.tick < s.next:
		return
	var best := 9.0
	for q: Runner in w.runners:
		if q.team != team or not q.back() or q.out or q.lying() or w.person(q.idx) or q.pos.x * a > c.pos.x * a:
			continue
		for k in range(1, 9):
			var t := k * 0.15
			var at := c.pos + c.vel * t
			if at.x * a < float(l.still_in) or Rink.edge(at) > -0.3:
				break
			if eta(w, q, at) > t + float(l.slack):
				continue
			if absf(at.y) < float(l.boards) and c.vel.length() > float(l.slow) and _open_from(w, team, c.pos, q) > float(l.crowded):
				break                                    # open ice, at speed, with nobody on them: no
			if t < best:
				best = t
				s.who = q.idx
				s.at = at
			break
	if s.who < 0:
		return
	var line: float = (s.at as Vector2).x * a
	var ahead := 0                                       # theirs who are already up there, or flying up the middle
	var behind := 0
	var close := 1e9
	for q: Runner in w.runners:
		if q.out or q.lying() or q.idx == s.who or q == c:
			continue
		var x := q.pos.x * a
		if q.team == team:
			if x < line + 1.0:
				behind += 1
				var d := q.pos.distance_to(Vector2((line - float(l.cover)) * a, (s.at as Vector2).y * 0.35)) - (2.0 if q.back() else 0.0)
				if d < close and not w.person(q.idx):
					close = d
					s.cover = q.idx
		elif x + q.vel.x * a * 0.5 < line - 1.0:
			ahead += 1
	var need := maxi(1, ahead) + (1 if _careful(w, team) else 0)
	if behind < need or rng.randf() > float(skill[team].step):
		s.who = -1
		s.cover = -1
		s.next = w.tick + int(float(l.again) * 60.0)
		return
	s.until = w.tick + int(float(l.most) * 60.0)
	plans[s.who].wait = 0
	if s.cover >= 0:
		plans[s.cover].wait = 0


func _open_from(w: Sim, team: int, at: Vector2, but: Runner) -> float:
	var best := 20.0
	for q: Runner in w.runners:
		if q.team == team and q != but and not q.out and not q.lying():
			best = minf(best, q.pos.distance_to(at))
	return best


## Who comes in from the defence: the one away from the ball, once we've had it in deep for a bit, if the other one is behind everybody of theirs.
func _who_joins(w: Sim, team: int) -> void:
	var e: Dictionary = ways.join
	var a := w.m.att[team]
	var bx := w.bpos.x * a
	var ours := w.carrier >= 0 and w.runners[w.carrier].team == team
	if not _set[team] or bx < 0.5 or w.carrier >= 0 and not ours:
		_join[team] = -1
		_ask[team] = false
		return
	var who := -1
	var stay := -1
	for k in 5:
		var q: Runner = w.runners[team * 5 + k]
		if q.out or q.lying() or not _as[q.idx] in [3, 4]:
			continue
		var side := (-1.0 if _as[q.idx] == 3 else 1.0) * a
		if side * w.bpos.z < 0.0 and _join[team] < 0 or q.idx == _join[team]:
			who = q.idx
		else:
			stay = q.idx
	var safe := who >= 0 and stay >= 0 and not w.person(who) and not _careful(w, team)
	if safe:
		for q: Runner in w.runners:                      # somebody of theirs waiting up there: no
			if q.team != team and not q.out and q.pos.x * a < minf(w.runners[stay].pos.x * a, float(e.stay)) - float(e.cherry):
				safe = false
	if not safe:
		_join[team] = -1
		return
	if _join[team] < 0 and not _ask[team] and ours and bx > float(e.from) and _had_t > float(e.after):
		_ask[team] = true
		if rng.randf() < float(skill[team].join):
			_join[team] = who
			plans[who].wait = 0
			plans[who].until = 0
			plans[stay].wait = 0
			plans[stay].until = 0


## They're in our end with more people than we have back: the wing nearest our net comes all the way, the other one stays higher up. -1 = enough of us.
func _short_back(w: Sim, team: int) -> int:
	var a := w.m.att[team]
	if w.bpos.x * a > -2.0 or w.last_team == team and w.carrier < 0 or w.carrier >= 0 and w.runners[w.carrier].team == team:
		return -1
	if w.carrier < 0:                                    # a loose ball: whoever is already on his way keeps going, but nobody new
		return _back[team]
	var goal := Vector2(-GOAL * a, 0)
	var them := 0
	var us := 0
	var best := 1e9
	var who := -1
	for q: Runner in w.runners:
		if q.out or q.lying():
			continue
		var d := q.pos.distance_to(goal)
		if q.team != team:
			them += int(q.pos.x * a < minf(float(ways.hustle.deep), w.bpos.x * a + float(ways.hustle.level)))      # not the ones waiting at the top: once it has settled he goes back up to those
		elif q.job in [1, 2]:
			if d - (3.0 if q.idx == _back[team] else 0.0) < best and not w.person(q.idx):
				best = d - (3.0 if q.idx == _back[team] else 0.0)
				who = q.idx
		else:
			us += int(q.pos.x * a < w.bpos.x * a + 2.0)
	return who if them > us else -1


## How far up the ice their highest one is, seen from us (or on his way to be).
func _highest(w: Sim, team: int, a: float) -> float:
	var x := 99.0
	for q: Runner in w.runners:
		if q.team != team and not q.out and not q.lying() and q.idx != w.carrier:
			x = minf(x, q.pos.x * a + minf(q.vel.x * a, 0.0) * 0.4)
	return x


## They have the ball in their own end. The nearest of us goes straight at it and the next forward helps, as long as enough of us are behind them
## (playtest, R35). With a person on the ball the others don't leave them to it. Made up once each time they get it.
func _who_presses(w: Sim, team: int) -> void:
	var f := _fore[team]
	var e: Dictionary = ways.fore
	var a := w.m.att[team]
	var c: Runner = w.runners[w.carrier] if w.carrier >= 0 else null
	if c == null or c.team == team or w.bpos.x * a < float(e.until if f.on else e.from) or w.m.offs[team] or w.held():
		if c != null or w.held():
			f.had = -1
		f.on = false
		f.one = -1
		f.two = -1
		return
	if f.had != c.idx:
		if f.had < 0:
			f.go = rng.randf() < float(skill[team].fore)
			f.help = rng.randf() < float(skill[team].fore)
		f.had = c.idx
	if not f.go:
		return
	var at := c.pos + c.vel * 0.3
	var up: int = _step[team].who
	var was_one: int = f.one
	var was_two: int = f.two
	var best := 1e9
	f.one = -1
	f.two = -1
	for q: Runner in w.runners:
		if q.team != team or q.out or q.lying() or q.idx == up:
			continue
		if _too_late(q, c, a) or q.back() and q.pos.distance_to(c.pos) > float(e.defence):      # the defence has the red line
			continue
		var d := q.pos.distance_to(at) - (float(e.keep) if q.idx == was_one else 0.0) + (float(e.net) if q.idx == _net[team] else 0.0)      # the one in front of their net only goes if nobody else can (R48)
		if w.person(q.idx) and q.pos.distance_to(c.pos) > float(e.person):      # a person only counts when they're really on them
			continue
		if d < best:
			best = d
			f.one = q.idx
	f.on = f.one >= 0
	if not f.on or not f.help or w.m.shorthanded(w, team) or _careful(w, team):
		return
	best = float(e.far)
	for q: Runner in w.runners:
		if q.team == team and not q.out and not q.lying() and not q.back() and q.idx != f.one and q.idx != up and not w.person(q.idx) and not _too_late(q, c, a):
			var d := q.pos.distance_to(at) - (float(e.keep) if q.idx == was_two else 0.0) + (float(e.net) if q.idx == _net[team] else 0.0)
			if d < best:
				best = d
				f.two = q.idx
	if f.two < 0:
		return
	var behind := 0                                      # everybody of theirs who's further up needs one of us behind him, and one to spare
	var ahead := 0
	for q: Runner in w.runners:
		if q.out or q.lying() or q == c or q.idx in [f.one, f.two]:
			continue
		if q.team == team:
			behind += int(q.pos.x * a < w.bpos.x * a - 1.0)
		else:
			ahead += int(q.pos.x * a < w.bpos.x * a - float(e.gone))
	if behind < maxi(int(e.behind), ahead):
		f.two = -1


## They're off with it and already past him: he runs back like everybody else, and it's up to whoever is in front of them.
func _too_late(q: Runner, c: Runner, a: float) -> bool:
	return -c.vel.x * a > float(ways.fore.leaving) and (q.pos.x - c.pos.x) * a > 1.0 and q.pos.distance_to(c.pos) > float(ways.fore.reach)


## At the one with the ball. The first cuts them off and goes through them, from our net's side if there's time. The second comes in on the side they'd
## get away to, close enough for a poke.
func _press(w: Sim, p: Runner, plan: Dictionary, c: Runner, a: float, first: bool) -> void:
	var e: Dictionary = ways.fore
	var gap := p.pos.distance_to(c.pos)
	var lead := c.pos + c.vel * clampf(gap / 8.5, 0.0, float(e.lead))
	var home := (Vector2(-GOAL * a, 0) - lead).normalized()
	var room := _room(w, p, c) if first else 0.0
	if room > 0.0 and gap < 7.0:                         # keeps them in front, and doesn't go in
		plan.to = c.pos + c.vel * 0.4 + home * room
	elif first:
		plan.to = lead + home * minf(gap * 0.12, 0.6)
	else:
		var out := Vector2(-a, -signf(lead.y) * 0.6 if absf(lead.y) > 2.0 else 0.0).normalized()      # up the ice and to the middle
		plan.to = lead + out * float(e.side)
	plan.sprint = p.pos.distance_to(plan.to) > float(e.sprint)
	plan.must = plan.sprint
	plan.wait = mini(int(plan.wait), int(e.look))


## How much room this one gives whoever has the ball: 0 = goes right at it. By how tired they are, and nobody knows for sure (playtest, R40).
func _room(w: Sim, p: Runner, c: Runner) -> float:
	var e: Dictionary = ways.room
	var m: Dictionary = _mood[p.idx]
	var legs := smoothstep(float(e.tired), float(e.fresh), p.energy * 0.65 + p.stamina * 0.35)
	if m.on != c.idx or w.tick >= int(m.till):
		m.on = c.idx
		m.till = w.tick + int(rng.randf_range(e.again[0], e.again[1]) * 60.0)
		m.go = rng.randf() < lerpf(e.go[0], e.go[1], legs) + (float(skill[p.team].press) - 0.7) * 0.4
	if m.go or c.pos.distance_to(Vector2(-GOAL * p.att, 0)) < float(e.net):
		return 0.0
	return lerpf(e.give[0], e.give[1], legs)


## Somebody waiting for rebounds in front of our net, and who goes and does something about it (playtest, R30).
func _who_camps(w: Sim, team: int) -> void:
	var c: Dictionary = ways.clear
	var camp := _camp[team]
	var goal := Vector2(-GOAL * w.m.att[team], 0)
	var b := w.ball2()
	var was: int = camp.who
	camp.who = -1
	camp.by = -1
	if b.distance_to(goal) > float(c.ball) or w.held() or w.carrier >= 0 and w.runners[w.carrier].team == team:
		return
	var best := float(c.camp)
	for q: Runner in w.runners:
		if q.team != team and not q.out and not q.lying() and q.idx != w.carrier:
			var d := q.pos.distance_to(goal) + minf(q.pos.distance_to(b), 4.0) * 0.3 - (1.0 if q.idx == was else 0.0)
			if q.pos.distance_to(goal) < float(c.camp) and d < best + 1.0:
				best = d - 1.0
				camp.who = q.idx
	if camp.who < 0:
		return
	if camp.who != was or w.tick >= camp.until:
		var luck := rng.randf()
		camp.on = luck < float(skill[team].clear)
		camp.near = luck < float(skill[team].clear) * float(c.near)      # not at them, but with them (R48)
		camp.until = w.tick + int(float(c.again) * 60.0)
	if not camp.near or not camp.on and style(w, team) == "man":      # man on man: he has somebody on him already
		return
	best = 9.0
	for p: Runner in w.runners:
		if p.team == team and not p.out and not p.lying() and (everyone or not w.person(p.idx)) and not (w.carrier < 0 and p.idx == _first[team]):
			var d := p.pos.distance_to(w.runners[camp.who].pos) + (0.0 if p.back() else float(c.defence))
			if d < best:
				best = d
				camp.by = p.idx


## In front of our own net: the ball away from there, their broom out of the way, or a shoulder into them.
func _clear_out(w: Sim, p: Runner, i: SimInput) -> bool:
	var camp := _camp[p.team]
	if w.carrier >= 0 or w.held() or camp.who < 0 or not camp.on:
		return false
	var s := skill[p.team]
	var b := w.ball2()
	var q: Runner = w.runners[camp.who]
	var goal := Vector2(-GOAL * p.att, 0)
	if b.distance_to(goal) < float(ways.clear.camp) + 1.0 and p.in_reach(w, 0.3) and w.bpos.y < 1.0:
		if w.tick % 3 == 0 and rng.randf() < float(s.clear) * 0.5:      # anywhere but here: out to the boards on the near side
			i.wrist = true
			i.has_point = true
			i.point = Vector3(goal.x + 9.0 * p.att, 0.3, (signf(b.y) if absf(b.y) > 0.3 else signf(p.pos.y + 0.01)) * (Rink.HALF_WID - 0.5))
			i.aim = (Vector2(i.point.x, i.point.z) - p.pos).normalized()
		return true
	if p.idx != camp.by:
		return false
	var to := q.pos + q.vel * 0.12 - p.pos
	if to.length() > 2.2:
		return false
	i.aim = to.normalized()
	if q.pos.distance_to(b) > w.n("stick_ball") - 0.2 or w.tick % 4 != 0:      # not before the ball is there: that's a penalty
		return true
	if w.contact != "none" and p.hit_cool <= 0.0 and to.length() > 0.8 and p.vel.length() > 2.0 and q.fwd().dot(to.normalized()) < 0.5 and rng.randf() < float(s.hit) * w.n("hit_more") * 0.4:
		i.wrist = true
		i.has_point = true
		i.point = Vector3(q.pos.x, 0.1, q.pos.y)
	elif p.poke_cool <= 0.0 and to.length() < 1.7 and rng.randf() < float(s.poke) * 0.5:
		i.poke = true
	return true


# ---------------------------------------------------------------- without the ball: poking, hitting, high balls
## Now and then somebody forgets their job for a moment and drifts over to the ball (playtest, R44). Only while the other team has it, never the one who's going
## for it, and not twice in a row.
func _wander(w: Sim, p: Runner, plan: Dictionary) -> void:
	var often := float(skill[p.team].slips.lost) * 60.0
	if not plan.has("lost_from"):
		plan.lost_from = w.tick + int(rng.randf_range(0.2, 1.8) * often)
		plan.lost_to = 0
	if w.carrier < 0 or w.runners[w.carrier].team == p.team or plan.must or p.pos.distance_to(w.ball2()) < float(ways.slips.lost_far) or p.idx in [_first[p.team], _step[p.team].who, _fore[p.team].one, _fore[p.team].two]:
		return
	if w.tick >= int(plan.lost_from):
		plan.lost_to = w.tick + int(rng.randf_range(ways.slips.lost_for[0], ways.slips.lost_for[1]) * 60.0)
		plan.lost_from = int(plan.lost_to) + int(rng.randf_range(0.4, 1.6) * often)
	if w.tick < int(plan.lost_to):
		plan.to = (plan.to as Vector2).lerp(w.ball2(), float(ways.slips.lost_pull))
		plan.sprint = false


## A high ball knocked to a teammate by hand. In their own half that's allowed, past centre it's a hand pass.
func _bat(w: Sim, p: Runner, plan: Dictionary, i: SimInput) -> void:
	var near := float(ways.slips.bat[1])
	for q: Runner in w.runners:
		var d := q.pos.distance_to(p.pos)
		if q.team == p.team and q != p and not q.out and not q.lying() and not w.person(q.idx) and d > float(ways.slips.bat[0]) and d < near and w.bpos.x * p.att > 0.5:
			near = d
			plan.bat = w.tick + 16
			plan.bat_to = Vector3(q.pos.x + q.vel.x * 0.4, 0.1, q.pos.y + q.vel.y * 0.4)
			i.has_point = true
			i.point = plan.bat_to


func _near_ball(w: Sim, p: Runner, plan: Dictionary, i: SimInput) -> void:
	if p.st != Sim.St.RUN or w.dead_t > 0.0:
		return
	if _clear_out(w, p, i):
		return
	var s := skill[p.team]
	var b := w.ball2()
	var d := p.pos.distance_to(b)
	if d > 5.0:
		return
	if w.bpos.y > 0.9 and w.carrier < 0 and w.last_by != p.idx:      # a lifted ball: reach or jump
		if w.tick < int(plan.get("bat", -1)):               # batting it over to somebody
			i.has_point = true
			i.point = plan.bat_to
		elif d < 1.3 and w.bpos.y > w.n("shoulder") and w.bpos.y < w.n("high_broom_top") and w.tick % 5 == 0 and rng.randf() < float(s.slips.high):
			i.wrist = true                                   # a swing where the hand should have gone
		elif d < 2.2 and w.tick % 5 == 0 and rng.randf() < 0.3 * s.read:
			i.kick = true
			if rng.randf() < float(s.slips.hand):
				_bat(w, p, plan, i)
		return
	if w.carrier < 0 and p.idx == _first[p.team] and d > 1.9 and d < 3.4 and w.bpos.y < 0.5 and w.tick % 6 == 0:
		# a loose ball they'd lose by half a step: dive for it, mostly near a net
		var lose := _when[p.team] - _when[1 - p.team]
		var near_net := absf(b.x) > GOAL - 12.0
		if lose > -0.1 and lose < 0.5 and _lane(w, p, p.pos, b + (b - p.pos).normalized() * 1.2) > 0.9 and rng.randf() < float(s.dive) * (0.5 if near_net else 0.12):
			i.dive = true
			i.move = (b + w.ballv2() * 0.2 - p.pos).normalized()
			i.aim = i.move
			plans[p.idx].to = p.pos + i.move * 4.0
			return
	if w.held():                                # the goalie has it: no swinging at that
		return
	if w.carrier < 0:
		var goal := Vector2(GOAL * p.att, 0)
		var fast := w.bvel.length() > 5.0 and w.last_team == p.team and w.last_by != p.idx and not w.shot_live
		if d < (2.0 if fast else 1.4) and w.bpos.y < 0.7 and p.pos.distance_to(goal) < 11.0 and p.pos.x * p.att < GOAL - 1.0 and (fast or _open(w, p, p.pos) < 1.8):
			if w.tick % 4 == 0 and rng.randf() < 0.5 * s.shoot:      # rebounds and one-timers
				_aim_at_net(w, p, i)
				i.wrist = true
		elif d < 1.5 and w.tick % 8 == 0 and rng.randf() < s.poke * 0.5 and _open(w, p, b) < 1.5:
			i.poke = true
		return
	var c: Runner = w.runners[w.carrier]
	if c.team == p.team:
		return
	if p.poke_cool <= 0.0 and p.in_reach(w, 0.35) and w.tick % 4 == 0 and rng.randf() < s.poke * p.skill("defend", 0.12) * 0.08:
		i.poke = true
	var fore := _fore[p.team]
	var all_in := float(ways.line.commit) if p.idx == _step[p.team].who else float(ways.fore.commit) if fore.on and p.idx in [fore.one, fore.two] else 1.0
	if all_in > 1.0 and p.poke_cool <= 0.0 and p.in_reach(w, 0.35) and w.tick % 4 == 0 and rng.randf() < s.poke * all_in * 0.08:
		i.poke = true
	var to := c.pos + c.vel * 0.15 - p.pos
	var stuck := _stood > float(ways.person.shove) and to.length() < 1.3 and w.tick % 20 == 0 and c.fwd().dot(to.normalized()) < 0.8
	if stuck and p.in_reach(w) and not p._shielded(w):      # wedged in behind them, no room for a shoulder: knock it loose (R48)
		i.poke = true
	elif stuck and w.contact != "none" and p.hit_cool <= 0.0:
		i.wrist = true
		i.has_point = true
		i.point = Vector3(p.pos.x + to.x, 0.1, p.pos.y + to.y)
	elif w.contact != "none" and p.hit_cool <= 0.0 and to.length() < 2.2 and to.length() > 0.9 and p.vel.length() > 3.0:
		var behind := c.fwd().dot(to.normalized()) > 0.6
		if w.tick % 6 == 0 and rng.randf() < float(s.hit) * w.n("hit_more") * (float(s.slips.behind) if behind else p.skill("check", 0.15) * 0.3 * all_in):
			i.wrist = true
			i.has_point = true
			i.point = Vector3(p.pos.x + to.x, 0.1, p.pos.y + to.y)


# ---------------------------------------------------------------- with the ball
func _with_ball(w: Sim, p: Runner, plan: Dictionary, i: SimInput) -> void:
	i.side = plan.side
	if plan.wind > 0.0:                                  # part-way through a big swing
		plan.wind -= Sim.DT
		i.has_point = true
		i.point = plan.point
		if plan.wind <= 0.0:
			i.release_shot = true
		else:
			i.windup = true
		if _open(w, p, p.pos) < 0.95 and plan.wind > 0.12:   # too close: get it away now
			plan.wind = 0.0
			i.windup = false
			i.wrist = true
		return
	if w.m.ps >= 0:
		_solo(w, p, plan, i)
		return
	if w.m.call_t > 0.0 and human_near(w, p.team):
		plan.wait = mini(plan.wait, 8)
	if plan.wait > 0 and not (p.fed_t > 0.0 and w.tick % 5 == 0):
		return
	plan.wait = int(skill[p.team].think * 60.0 * rng.randf_range(0.7, 1.3)) + 2
	var s := skill[p.team]
	var a := p.att
	var goal := Vector2(GOAL * a, 0)
	var bx := as_big(p.pos.x * a)
	var d := p.pos.distance_to(goal)
	var open := _open(w, p, p.pos + p.vel * 0.3)
	var human_mate := w.human_team.has(p.team)
	# --- just been passed to near their net: hit it first time
	if p.fed_t > 0.0 and d < 11.0 and bx < 26.0 and rng.randf() < 0.6 * s.shoot:
		_aim_at_net(w, p, i)
		i.wrist = true
		return
	# --- nobody in their net
	if w.m.empty_net(w, 1 - p.team) and bx > -10.0 and bx < 26.0:
		var way_in := _lane(w, p, w.ball2(), goal)
		if way_in > (0.7 if bx > 0.0 else 1.3) and rng.randf() < 0.5:
			i.has_point = true
			i.point = Vector3(goal.x, 0.25, rng.randfn() * 0.35 + rng.randfn() * float(s.aim) * 0.5)
			if open > 2.2 and d > 9.0 and w.n("full_now") <= 0.0:
				plan.wind = w.n("full_windup_time") + 0.05
				plan.point = i.point
				i.windup = true
			else:
				i.wrist = true
			return
	# --- shoot?
	if bx > 8.0 and bx < 26.0:
		var clear := _lane(w, p, w.ball2(), goal)
		var angle := absf(atan2(p.pos.y, 27.0 - bx))
		var want := pow(clampf(1.12 - d / 14.0, 0.0, 1.0), 1.6) * clampf(1.5 - angle, 0.1, 1.0) * clampf(clear * 0.8, 0.15, 1.0)
		if human_mate:
			want *= 0.6
		var man := _net[p.team]
		if d > 9.0 and d < 19.0 and man >= 0 and man != p.idx and w.runners[man].pos.distance_to(goal) < 4.5 and clear > 0.7 and open > 1.6:
			want = maxf(want, 0.12)                          # someone's in front: get it on net
		if p.back() and d > 8.0 and d < 20.0 and open > 1.7 and clear > 0.3:
			want = maxf(want, 0.45 * p.skill("shot", 0.35))      # defence winding up from the point
		if rng.randf() < want * s.shoot * p.skill("shot", 0.1):
			_shoot(w, p, plan, i, d, open)
			return
	# --- pass?
	var best := -1.0
	var mate: Runner = null
	var here := _worth(p.pos, a) + clampf(open - 1.5, -1.5, 2.5) * 0.16
	for q: Runner in w.runners:
		if q.team != p.team or q == p or q.out or q.lying():
			continue
		var qx := q.pos.x * a
		if bx < 0.2 and qx > 0.2 and w.m.r.get("offside", true):                        # that would be offside
			continue
		var far := q.pos.distance_to(p.pos)
		if far < 3.0 or far > 22.0:
			continue
		var at := q.pos + q.vel * 0.5
		if bx < -14.0 and _by_our_net(w.ball2(), at, a) or p.at_ours(w, at - w.ball2(), w.n("own_net_far")):      # never across our own net, or straight at it if they miss it
			continue
		var room := _pass_room(w, p, w.ball2(), at)
		var good := _worth(at, a) + clampf(_open(w, p, at) - 1.5, -1.5, 2.5) * 0.16
		good -= clampf(0.5 - room, 0.0, 1.5) * 0.9
		if as_big(at.x * a) < -20.0 and absf(at.y) < 4.0:         # not across our own net
			good -= 0.6
		if w.person(q.idx):
			good += 0.12 if w.m.call_t <= 0.0 else 0.75          # they're calling for it
		if q.idx == _net[p.team] and bx > 12.0 and q.pos.distance_to(goal) < 4.5 and room > 0.2:
			good += 0.3                                      # one-timer
		if _set[p.team] and d > float(ways.zone.close) and bx > at.x * a + 3.0 and room > 0.2:      # jammed up in there: back out to somebody with room starts it over
			good += float(ways.zone.reset) * clampf((2.4 - open) / 1.2, 0.0, 1.0) * clampf(_open(w, p, at) - 1.5, 0.0, 1.0)
		good -= far * 0.012
		if good - here > best:
			best = good - here
			mate = q
	var press := open < 1.6
	# have a look first: the longer they've had it, the smaller the gain they'll settle for
	var need := lerpf(0.55, 0.22, clampf(plan.held / 2.5, 0.0, 1.0))
	if press:
		need = 0.05 if plan.held > 0.35 else 0.3
	if mate and best > need and rng.randf() < 0.6:
		var at := mate.pos + mate.vel * 0.45
		var miss: Vector2 = Vector2(rng.randfn(), rng.randfn()) * float(s.aim) * p.skill("aim", -0.1) * 0.9
		i.has_point = true
		i.point = Vector3(at.x + miss.x, 0.08, at.y + miss.y)
		i.pass_power = 0.0
		return
	# --- in trouble in our own end: scoop it out, but not so far that it's icing
	if press and bx < 4.0 and p.job != 0 or press and bx < -14.0:
		var way := signf(p.pos.y) if absf(p.pos.y) > (0.3 if bx < -20.0 else 2.0) else (1.0 if rng.randf() > 0.5 else -1.0)
		if rng.randf() < 0.25 and not _by_our_net(w.ball2(), Vector2(p.pos.x + a * 14.0, way * (Rink.HALF_WID - 3.0)), a):
			i.has_point = true
			i.point = Vector3(p.pos.x + a * 14.0, 0.1, way * (Rink.HALF_WID - 3.0))
			i.flip_power = clampf((-bx - 4.0) / 26.0, 0.0, 0.55)
			if rng.randf() < s.too_high:                # in a panic: up into the roof
				i.flip_power = 1.25
			return
	# --- carry it
	_carry(w, p, plan, a, bx, open)


## Would a ball from here to there go past the front of our own net, or into the back of it?
func _by_our_net(from: Vector2, to: Vector2, a: float) -> bool:
	var net := Vector2(-(GOAL + 0.4) * a, 0)
	var start := from + (to - from).limit_length(0.8)
	return Geometry2D.get_closest_point_to_segment(net, start, to).distance_to(net) < minf(float(ways.own_net), from.distance_to(net) - 0.1)


## A penalty shot: come in, drift across to get the goalie moving, then put it back the other way.
func _solo(w: Sim, p: Runner, plan: Dictionary, i: SimInput) -> void:
	var a := p.att
	var d := p.pos.distance_to(Vector2(GOAL * a, 0))
	if plan.held < 0.05 or not plan.has("drift"):
		plan.drift = (1.0 if rng.randf() > 0.5 else -1.0) * rng.randf_range(0.2, 1.0)
		plan.near = rng.randf_range(4.2, 6.0)
	plan.side = signf(plan.drift) * a
	plan.to = Vector2(minf(p.pos.x * a + 5.0, GOAL - 2.5) * a, float(plan.drift) * (1.0 if d < 12.5 else -0.8))
	plan.sprint = d > 13.0
	plan.must = true
	if d < plan.near:
		_aim_at_net(w, p, i)
		var g := w.goalies[1 - p.team]
		if rng.randf() < 0.75:                                  # behind the way they're going
			i.point.z = -signf(g.vel.y if absf(g.vel.y) > 0.4 else plan.drift) * 0.84 + rng.randfn() * float(skill[p.team].aim) * 0.35
		i.point.y = (1.12 if rng.randf() < 0.7 else 0.12) + rng.randfn() * float(skill[p.team].aim) * 0.3
		i.wrist = true


## How far up the ice that is, as if the rink was full size: on a small one the nets are just closer together (the same as it was on a full one).
func as_big(x: float) -> float:
	return x + signf(x) * Rink.cut()


## How good a place is to have the ball: closer to their net and nearer the middle.
func _worth(at: Vector2, a: float) -> float:
	var x := as_big(at.x * a)
	var v := x / 27.0 * 0.55
	if x > 10.0 and x < 26.0:
		v += clampf(1.0 - Vector2(27.0 - x, at.y).length() / 14.0, 0.0, 1.0) * 0.8
	return v


## Does this one take it along the boards this time? The same answer for as long as they have it.
func _hugs(w: Sim, p: Runner) -> bool:
	if _wall_who != p.idx or w.tick - _wall_t > 30:
		_wall_yes = rng.randf() < float(ways.wall.carry)
	_wall_who = p.idx
	_wall_t = w.tick
	return _wall_yes


func _carry(w: Sim, p: Runner, plan: Dictionary, a: float, bx: float, open: float) -> void:
	var goal := Vector2(((23.5 if bx < 22.0 else 25.0) - Rink.cut()) * a, 0)
	if bx > 21.5 and absf(p.pos.y) > (4.0 if not Rink.small() else 2.6):                # deep in the corner: come back out for an angle
		goal = Vector2((18.0 - Rink.cut()) * a, signf(p.pos.y) * 2.5)
	elif not Rink.small() and _set[p.team] and p.back() and bx < float(ways.zone.pinch) + 2.0:      # defence at the top: along the line to the middle, looking for a shot or a pass
		goal = Vector2(float(ways.zone.walk) * a, 0)
	elif not Rink.small() and not p.back() and bx < float(ways.wall.until) and absf(p.pos.y) > float(ways.wall.from) and _hugs(w, p):      # out wide already: up along the boards
		goal = Vector2(minf(p.pos.x * a + 9.0, 23.5) * a, signf(p.pos.y) * float(ways.wall.along))
	var best := -99.0
	var pick := Vector2(a, 0)
	for k in 12:
		var dir := Vector2.from_angle(TAU * k / 12.0)
		var at := p.pos + dir * 3.2
		if Rink.edge(at) > -1.0:
			continue
		var good := (p.pos.distance_to(goal) - at.distance_to(goal)) * 0.32
		if bx < -20.0 and _by_our_net(p.pos, at, a):     # not through our own crease
			good -= 4.0
		for q: Runner in w.runners:
			if q.team != p.team and not q.out and not q.lying():
				var c := Geometry2D.get_closest_point_to_segment(q.pos + q.vel * 0.3, p.pos, at)
				good -= clampf(2.6 - c.distance_to(q.pos + q.vel * 0.3), 0.0, 2.6) * 0.75
		if p.vel.length() > 2.0:
			good += dir.dot(p.vel.normalized()) * 0.35
		if good > best:
			best = good
			pick = dir
	plan.to = p.pos + pick * 4.0
	plan.shield = open < 1.4 and best < -0.4
	# open ice in front, or someone right on their heels
	var chased := false
	for q: Runner in w.runners:
		if q.team != p.team and not q.out and not q.lying() and q.pos.distance_to(p.pos) < 3.5 and (q.pos.x - p.pos.x) * a < 0.0:
			chased = true
	plan.sprint = bx > -20.0 and bx < 18.0 and p.vel.x * a > 1.5 and _lane(w, p, p.pos, p.pos + pick * 7.0) > (1.2 if chased else 2.4) and (chased or bx > -6.0)
	plan.must = plan.sprint and chased
	# keep the ball on the side away from the nearest opponent, otherwise on the forehand
	plan.side = p.hand
	for q: Runner in w.runners:
		if q.team != p.team and not q.out and q.pos.distance_to(p.pos) < 3.0:
			plan.side = -1.0 if (q.pos - p.pos).dot(p.right()) > 0.0 else 1.0


func _aim_at_net(w: Sim, p: Runner, i: SimInput) -> void:
	var s := skill[p.team]
	var g: Goalie = null
	for o: Goalie in w.goalies:
		if o.team != p.team:
			g = o
	var away := -signf(g.pos.y - p.pos.y * 0.04) if absf(g.pos.y) > 0.12 else (1.0 if rng.randf() > 0.5 else -1.0)
	if rng.randf() > s.read:
		away = 1.0 if rng.randf() > 0.5 else -1.0
	i.has_point = true
	i.point = Vector3(GOAL * p.att, clampf((1.15 if rng.randf() > 0.45 else 0.2) + rng.randfn() * s.aim * 0.5, 0.1, 1.6),
		away * 0.78 + rng.randfn() * s.aim * p.skill("aim", -0.1))


func _shoot(w: Sim, p: Runner, plan: Dictionary, i: SimInput, d: float, open: float) -> void:
	_aim_at_net(w, p, i)
	if d < 5.5 and rng.randf() < 0.18:                   # lift it over the goalie
		i.aim = Vector2(p.att, i.point.z * 0.8)
		i.flip_power = 0.0
	elif d < 8.0 and d > 4.0 and open > 2.2 and rng.randf() < 0.12:
		plan.wait = 40
		i.knee = true
	elif d > 7.0 and open > (1.7 if p.back() else 2.0) and w.n("full_now") <= 0.0:
		plan.wind = w.n("golf_windup_time") + 0.05 if p.golf_style and open > 3.4 else w.n("full_windup_time") + 0.05
		plan.point = i.point
		i.windup = true
	else:
		i.wrist = true


# ---------------------------------------------------------------- getting there
## They stand there with their back to us and the ball in front of them: round them to the ball, not into their back.
func _round_to_ball(w: Sim, p: Runner, c: Runner) -> Vector2:
	var out := (p.pos - c.pos).normalized()
	var b := w.ball2() - c.pos
	var turn := signf(out.cross(b))
	if turn == 0.0:
		turn = 1.0
	var was: Dictionary = _way.get(p.idx, {})
	if not was.is_empty() and was.c == c.idx and w.tick < was.until:
		turn = was.turn
	else:                                                # the short way, or the other one if the boards or a net are in it
		if _in_the_way(c.pos, out, b, turn) > _in_the_way(c.pos, out, b, -turn):
			turn = -turn
		_way[p.idx] = {"c": c.idx, "turn": turn, "until": w.tick + 90}
	return (out.orthogonal() * -turn + out * (1.0 - p.pos.distance_to(c.pos)) * 1.5).limit_length(1.0)


## Going round somebody at c from `out` until the ball is in reach: how much of the way is boards or net.
func _in_the_way(c: Vector2, out: Vector2, b: Vector2, turn: float) -> int:
	var n := 0
	for k in 12:
		var dir := out.rotated(turn * 0.4 * (k + 1))
		if absf(dir.angle_to(b)) < 0.9:
			break
		var at := c + dir
		n += int(Rink.edge(at) > -0.35 or absf(absf(at.x) - GOAL - 0.5) < 0.9 and absf(at.y) < 1.3)
	return n


func _go(w: Sim, p: Runner, plan: Dictionary, i: SimInput) -> void:
	var to: Vector2 = plan.to
	# not into their crease before the ball
	var net := Vector2(GOAL * p.att, 0)
	if to.distance_to(net) < 2.2 and not Rink.in_crease(w.ball2()) and not p.has_ball:
		to = net + (to - net).normalized() * 2.2 if to.distance_to(net) > 0.1 else net - Vector2(p.att, 0) * 2.2
	# round the nets, not through them
	for sd: float in [-1.0, 1.0]:
		var behind := to.x * sd > GOAL - 0.2
		var am := p.pos.x * sd > GOAL - 0.2
		if behind and am and signf(to.y) != signf(p.pos.y):      # both behind it: back to the boards, then across
			if absf(p.pos.y) < 2.6 or absf(to.y) < 2.6:
				to = Vector2(sd * (GOAL + 2.1), to.y if p.pos.x * sd > GOAL + 1.55 else p.pos.y)
		elif (behind != am or behind and signf(to.y) != signf(p.pos.y)) and absf(p.pos.y) < 2.0 and absf(p.pos.x * sd - GOAL) < 2.2:
			to = Vector2(sd * (GOAL + (1.4 if am else -0.4)), (signf(p.pos.y) if absf(p.pos.y) > 0.2 else 1.0) * 2.3)
	var go := to - p.pos
	var d := go.length()
	# hurry for the ball and the ball carrier, otherwise ease into place
	var hurry: bool = p.has_ball or plan.must or p.idx == _first[p.team] and w.carrier < 0 or w.carrier >= 0 and w.runners[w.carrier].team != p.team and w.runners[w.carrier].pos.distance_to(p.pos) < 5.0
	var star: Runner = w.runners[w.carrier] if w.carrier >= 0 else null
	var crowd := star != null and star.team == p.team and star != p and star.pos.distance_to(p.pos) < float(ways.person.room) and star.pos.distance_to(to) > star.pos.distance_to(p.pos)
	if crowd:                                            # clear out of the way of the one with the ball
		hurry = true
		plan.sprint = plan.sprint or p.stamina > 0.6 and star.pos.distance_to(p.pos) < float(ways.person.elbow)
	var mv := go.normalized() * clampf(d / (1.2 if hurry else (1.8 if plan.brisk else 3.4)), 0.0, 1.0) if d > 0.25 else Vector2.ZERO
	var calm: Dictionary = ways.calm                     # far from the play and nothing to hurry for: walk there, and stand once they're there
	if not hurry and not plan.sprint and not plan.brisk and not w.m.offs[p.team] and w.ball2().distance_to(p.pos) > float(calm.far):
		var off := clampf((w.ball2().distance_to(p.pos) - float(calm.far)) / 12.0, 0.0, 1.0)      # the further away, the less it matters where exactly
		var ok: Array = calm.leave if plan.get("stands", false) else calm.near
		plan.stands = d < lerpf(ok[0], ok[1], off)
		mv = Vector2.ZERO if plan.stands else mv.limit_length(float(calm.pace) if d < 6.0 else 1.0)
	else:
		plan.stands = false
	if star != null and star.team == p.team and star != p and mv.length() > 0.2:      # on the way past the one with the ball: round them, not through
		var ahead := mv.normalized()
		var off := star.pos + star.vel * 0.3 - p.pos
		var on := off.dot(ahead)
		var by := ahead.cross(off)
		var wide := float(ways.person.elbow)
		if on > 0.0 and on < minf(5.0, d) and absf(by) < wide:
			var way := -signf(by) if absf(by) > 0.1 else 1.0
			mv = (mv + Vector2(-ahead.y, ahead.x) * way * (1.0 - absf(by) / wide) * 1.6).normalized() * maxf(mv.length(), 0.6)
	if p.idx != _first[p.team]:
		for q: Runner in w.runners:                      # give teammates room
			if q.team == p.team and q != p and not q.out:
				var off := p.pos - q.pos
				var room := float(ways.person.elbow) if w.person(q.idx) or q.idx == w.carrier else 1.6
				if off.length() < room and off.length() > 0.01:
					mv += off.normalized() * (room - off.length()) * 0.6
	if not p.has_ball and mv.length() > 0.3:             # somebody standing in the way: go round them, don't push
		var ahead := mv.normalized()
		for q: Runner in w.runners:
			if q == p or q.out or q.team == p.team or q.idx == w.carrier or to.distance_to(q.pos) < 1.3:
				continue
			var off := q.pos - p.pos
			var on := off.dot(ahead)
			var by := ahead.cross(off)
			if on > 0.0 and on < 1.7 and absf(by) < 0.75 and q.vel.dot(ahead) < 2.0:
				var way := -signf(by) if absf(by) > 0.08 else (1.0 if (p.pos.y * ahead.x) < 0.0 else -1.0)      # the side they're not on, or the middle of the ice
				mv = (mv + Vector2(-ahead.y, ahead.x) * way * (1.0 - on / 2.4) * 1.3).limit_length(1.0)
				break
	if star != null and star.team != p.team and star.vel.length() < float(ways.person.still) and star.pos.distance_to(p.pos) < float(ways.person.round) and p._shielded(w):
		mv = _round_to_ball(w, p, star)
	# coming up to centre ahead of the ball: ease off in time, nobody stops on a dime
	var px := p.pos.x * p.att
	var bx := w.ball2().x * p.att
	var wait: bool = not p.has_ball and w.m.r.get("offside", true) and (w.last_team == p.team and bx < 0.3 or w.m.offs[p.team])
	if p.has_ball and bx < 0.3 and px > -7.0 and w.m.r.get("offside", true):             # carrying it up with a teammate still over the line: hold it there until they're out
		for q: Runner in w.runners:
			wait = wait or q.team == p.team and q != p and not q.out and q.pos.x * p.att > 0.2
	if wait and px < 0.3:
		var most := sqrt(maxf((-1.6 if p.has_ball else -0.6) - px, 0.0) * Runner.grip_at(w, w.n("jog_speed") * 0.8) * 1.1) / w.n("jog_speed")      # the fastest they can go and still stop
		if mv.x * p.att > most or p.vel.x * p.att > most * w.n("jog_speed"):
			var over := smoothstep(0.0, 1.0, p.vel.x * p.att - most * w.n("jog_speed"))      # the more too fast, the harder they brake. All or nothing had them shaking on the spot
			mv.x = lerpf(minf(mv.x * p.att, most), -0.6, over) * p.att
			plan.sprint = false
	plan.mv = (plan.mv as Vector2).lerp(mv.limit_length(1.0), w.n("ai_smooth"))      # nobody changes their mind sixty times a second
	i.move = plan.mv * float(skill[p.team].pace)
	if i.aim == Vector2.ZERO:
		i.aim = i.move
	# a sprint is a burst: start with some in the tank, stop before it's empty
	if not plan.sprint or p.stamina < (0.06 if plan.must else 0.3):
		plan.burst = false
	elif p.stamina > (0.2 if plan.must else 0.6) and not plan.burst and w.tick >= plan.rest:
		var back := w.carrier >= 0 and w.runners[w.carrier].team != p.team
		plan.burst = rng.randf() < float(skill[p.team].hustle if back else skill[p.team].sprint)
		if not plan.burst:                                 # can't be bothered: have another think in a bit
			plan.rest = w.tick + 75
	i.sprint = plan.burst and plan.wind <= 0.0 and mv.length() > 0.6
	i.shield = plan.shield
