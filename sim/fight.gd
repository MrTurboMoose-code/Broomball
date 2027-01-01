class_name Fight
extends RefCounted
## Two players with their brooms on the ice. Light on purpose: punch, duck or dodge, and mashing punch is fine.
## Play is stopped while it's on. `wrist` = punch, `shield` = duck (held), `poke` = dodge. Numbers: "fight" in data/rules.json.

enum Do { GUARD, PUNCH, DUCK, DODGE }
const STATE := {"on": "b", "a": "i", "b": "i", "t": "f", "mid": "p", "way": "a", "look": "a", "ko": "i", "ko_t": "f", "won": "i"}

class Boxer:
	const STATE := {"left": "u", "arm": "u", "do": "i", "do_t": "f", "slow_t": "z", "hurt_t": "z", "open_t": "z", "fist": "i", "again": "b", "n": "i", "by": "i", "threw": "b"}
	var left := 1.0                    # how much fight is left in them
	var arm := 1.0                     # arms get tired: 1 = fresh
	var do: int = Do.GUARD
	var do_t := 0.0                    # how long they've been at it
	var slow_t := 0.0                  # swung at nothing, or just came up from a duck: can't do anything for this long
	var hurt_t := 0.0                  # just took one (only for the picture)
	var open_t := 0.0                  # made the other one miss: a punch now counts for more
	var fist := 0                      # which hand, they take turns
	var n := 0                         # which punch this is: they come in a few kinds (only for the picture)
	var by := 0                        # and which one hit them last
	var threw := false                 # at least one punch: only then it's a fight for them
	var again := false                 # pressed punch during the last one: the next one follows right on

var on := false
var a := -1                            # places in Sim.runners
var b := -1
var t := 0.0
var mid := Vector2.ZERO
var way := 0.0                         # from a to b. They circle a little
var look := 0.0                        # which side the camera is on: nobody stands there
var ko := -1                           # somebody's going down, and in which of the ways (data/falls.json). -1 = still at it
var ko_t := 0.0
var won := -1                          # 0 or 1 once it's decided
var sides: Array[Boxer] = [Boxer.new(), Boxer.new()]


func side_of(idx: int) -> int:         # 0, 1, or -1 when they aren't in it
	return -1 if not on else (0 if idx == a else (1 if idx == b else -1))


func threw(idx: int) -> bool:          # also right after it's over
	return sides[0].threw if idx == a else idx == b and sides[1].threw


func ready(r: Dictionary) -> bool:     # they've squared up
	return on and ko < 0 and t >= float(r.fight.square_up)


func start(w: Sim, p: Runner, q: Runner) -> void:
	on = true
	a = p.idx
	b = q.idx
	t = 0.0
	ko = -1
	ko_t = 0.0
	won = -1
	sides = [Boxer.new(), Boxer.new()]
	mid = (p.pos + q.pos) * 0.5
	way = (q.pos - p.pos).angle() if q.pos.distance_to(p.pos) > 0.05 else 0.0
	if absf(mid.x) > Rink.GOAL_X - 5.0 and absf(mid.y) < 3.5:      # not on top of a goalie
		mid.x = signf(mid.x) * (Rink.GOAL_X - 5.0)
	var over := Rink.edge(mid) + float(w.m.r.fight.room)      # somebody is going to need it
	if over > 0.0:
		mid -= Rink.edge_normal(mid) * over
	look = way + PI * 0.5
	if Rink.edge(mid + Vector2.from_angle(look) * 4.2) > Rink.edge(mid - Vector2.from_angle(look) * 4.2):
		look += PI
	look = wrapf(look, -PI, PI)
	for x: Runner in [p, q]:
		x.windup_t = 0.0
		x.swing_kind = ""
		x.hit_t = 0.0
		x.poke_t = 0.0
	w.say("fight", 1.0, p)


func at(k: int, r: Dictionary) -> Vector2:
	return mid + Vector2.from_angle(way) * float(r.fight.apart) * (-0.5 if k == 0 else 0.5)


func step(w: Sim, inp: Array[SimInput]) -> void:
	var f: Dictionary = w.m.r.fight
	t += Sim.DT
	if ko >= 0:                        # it's decided: let it be seen
		ko_t += Sim.DT
		if ko_t >= float(f.ko_time) and not w.m.quiet:
			_over(w, [w.runners[a], w.runners[b]], won)
		return
	way = wrapf(way + cos(t * 0.9) * float(f.circle) * Sim.DT, -PI, PI)
	var two := [w.runners[a], w.runners[b]]
	for k in 2:
		var s := sides[k]
		var i := inp[two[k].idx]
		s.slow_t = maxf(s.slow_t - Sim.DT, 0.0)
		s.hurt_t = maxf(s.hurt_t - Sim.DT, 0.0)
		s.open_t = maxf(s.open_t - Sim.DT, 0.0)
		s.arm = minf(s.arm + float(f.arm_back) * Sim.DT, 1.0)
		if ready(w.m.r):
			_act(w, k, two, i, f)
	if w.m.quiet:                      # a friend's copy: the host says when it's over
		return
	if sides[0].left <= 0.0 or sides[1].left <= 0.0:
		_finish(w, two, 0 if sides[1].left <= 0.0 else 1)
	elif t > float(f.most):
		_over(w, two, -1)


func _act(w: Sim, k: int, two: Array, i: SimInput, f: Dictionary) -> void:
	var s := sides[k]
	s.do_t += Sim.DT
	match s.do:
		Do.PUNCH:
			s.again = s.again or i.wrist
			if s.do_t >= float(f.lands) and s.do_t - Sim.DT < float(f.lands):
				_land(w, k, two, f)
			if s.do_t < float(f.punch):
				return
		Do.DUCK:
			if i.shield and s.do_t < float(f.duck_most) or s.do_t < float(f.duck_least):
				return
			s.slow_t = f.up
		Do.DODGE:
			if s.do_t < float(f.dodge):
				return
	s.do = Do.GUARD
	if s.slow_t > 0.0:                 # pressed a bit soon still counts
		s.again = s.again or i.wrist
		return
	if i.poke:
		s.do = Do.DODGE
	elif i.shield:
		s.do = Do.DUCK
	elif i.wrist or s.again:
		s.do = Do.PUNCH
		s.threw = true
		s.fist = 1 - s.fist
		s.n = (s.n + 1 + int(w.rnd() * 3.0)) % 100
	else:
		return
	s.do_t = 0.0
	s.again = false


func _land(w: Sim, k: int, two: Array, f: Dictionary) -> void:
	var s := sides[k]
	var o := sides[1 - k]
	var p: Runner = two[k]
	var tired := s.arm
	s.arm = maxf(s.arm - float(f.arm_cost), 0.0)
	if o.do == Do.DUCK or o.do == Do.DODGE:
		s.slow_t = f.missed
		s.again = false
		s.do = Do.GUARD
		o.open_t = f.open
		w.say("punch_miss", 1.0, p)
		return
	var hard := float(f.power) * lerpf(f.tired, 1.0, tired) * p.skill("check", 0.06) * (0.8 + 0.4 * w.rnd())
	hard *= 1.0 + maxf(t - float(f.late), 0.0) * float(f.late_more)      # nobody lasts for ever
	var good := s.open_t > 0.0
	if good:
		hard *= float(f.counter)
		s.open_t = 0.0
	o.left = maxf(o.left - hard, 0.0)
	o.hurt_t = f.hurt
	o.by = s.fist + 2 * s.n
	w.say("punch", 1.0 if good or o.left <= 0.0 else 0.6, two[1 - k])


## The last punch. Nobody can do anything any more, the loser goes down and everybody gets to see it.
func _finish(w: Sim, two: Array, who: int) -> void:
	won = who
	ko = mini(int(w.rnd() * float(w.m.r.fight.ko_ways)), int(w.m.r.fight.ko_ways) - 1)
	ko_t = 0.0
	for s in sides:
		s.do = Do.GUARD
		s.do_t = 0.0
		s.again = false
	var q: Runner = two[1 - who]
	q.st = Sim.St.DOWN
	q.dived = false
	q.dive_hold = false
	q.fell = Runner.Fell.PUNCH
	w.say("knockout", 1.0, q)


## How far into the fall they are: it stops for a moment as the punch lands, then goes slowly, then at full speed. Seconds in, seconds out.
static func slow(at: float, f: Dictionary) -> float:
	var s: Array = f.ko_slow             # [the stop, how long it stays slow, how slow, how long it takes to speed up]
	at -= float(s[0])
	if at <= 0.0:
		return 0.0
	if at < float(s[1]):
		return at * float(s[2])
	var up := minf(at - float(s[1]), float(s[3]))
	return float(s[1]) * float(s[2]) + up * float(s[2]) + (1.0 - float(s[2])) * up * up / float(s[3]) * 0.5 + maxf(at - float(s[1]) - float(s[3]), 0.0)


func _over(w: Sim, two: Array, who: int) -> void:
	on = false
	ko = -1
	w.m.fought(w, two, who)
	if who >= 0:
		var q: Runner = two[1 - who]
		q.st = Sim.St.DOWN
		q.st_t = q.up_time(w) + float(w.m.r.fight.ko_stay)


## Holds them where they belong. After everybody has moved.
func place(w: Sim) -> void:
	if ko >= 0:
		_going_down(w)
		return
	for k in 2:
		var p := w.runners[a if k == 0 else b]
		var to := at(k, w.m.r) - p.pos
		p.vel = Vector2.ZERO
		p.pos += to.limit_length(float(w.m.r.fight.walk) * Sim.DT)
		p.face = lerp_angle(p.face, way if k == 0 else way + PI, 0.2)
		p.back_face = p.face
		p.st = Sim.St.RUN


func _going_down(w: Sim) -> void:
	var f: Dictionary = w.m.r.fight
	var q := w.runners[b if won == 0 else a]
	var p := w.runners[a if won == 0 else b]
	var back := Vector2.from_angle(way) * (1.0 if won == 0 else -1.0)
	var slid := float(f.ko_slide) * (1.0 - exp(-slow(ko_t, f) * 3.0))
	q.vel = Vector2.ZERO
	q.pos = mid + back * (float(f.apart) * 0.5 + slid)
	q.st = Sim.St.DOWN
	q.st_t = 9.0
	q.fall_a = back.angle()
	q.face = wrapf(q.fall_a + PI, -PI, PI)
	q.back_face = q.face
	p.vel = Vector2.ZERO
	p.pos += (mid - back * float(f.apart) * 0.5 - p.pos).limit_length(float(f.walk) * Sim.DT)
	p.face = lerp_angle(p.face, back.angle(), 0.2)
	p.back_face = p.face
	p.st = Sim.St.RUN
