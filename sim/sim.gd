class_name Sim
extends RefCounted
## The whole game with no graphics: same inputs and seed always give the same result.
## Kept apart from the view so it can be tested, and rewound for online play.
## Practice is one player and one goalie. A real game has a Match (`m`) that runs the rules.

const DT := 1.0 / 60.0
const SUB := 4
const REACT_BUF := 40

enum St { RUN, STUMBLE, DOWN, DIVE, KNEES, THROWN, PINNED }      # THROWN = hit, and on the way into the boards. PINNED = up against them

const STATE := {"rng_state": "I", "tick": "I", "bpos": "3", "bvel": "3v", "last_touch": "k", "last_by": "i", "last_team": "i",
	"touches": "I", "shot_live": "b", "shot_by": "i", "shot_react": "f", "shot_read": "f2", "shot_far": "u", "dead_t": "f", "tip_try": "i", "rim": "b", "last_shot_kmh": "f", "pass_for": "i", "pass_age": "u", "loose_t": "z", "net_t": "z"}

var t: Dictionary = {}                 # numbers from balance.json
var events: Array[Dictionary] = []     # what happened this tick, for sound and picture
var rng_state := 1
var net_t := 0.0                       # how long the ball has been lying on top of a net
var pass_for := -1                     # who the pass that's on its way is for, or -1
var pass_age := 0.0                    # and how long ago it was hit (counts to 1.2 seconds)
var loose_t := 0.0                     # it's only just come off somebody: nobody else has a broom on it yet
var rim := false                       # shot round the boards: it follows them until somebody gets to it
var tick := 0
var runners: Array[Runner] = []
var goalies: Array[Goalie] = []
var refs: Array[Ref] = []              # none in practice
var m: Match                           # the rules; null in practice
var drill := {}                        # practice: which level the goalie is (from ai.json), so he's the one from the games (playtest, R48)
var contact := "big"                   # big / book / none
var carrier := -1                      # who has the ball, or -1

# people at the controls: which team each is on, and which player they have
var human_team: Array[int] = [0]       # -1 = they've left
var ctrl: Array[int] = [0]             # -1 = nobody, they're watching
var ctrl0: int:                        # the first two, the short way
	get: return ctrl_of(0)
	set(v): set_ctrl(0, v)
var ctrl1: int:
	get: return ctrl_of(1)
	set(v): set_ctrl(1, v)

# ball: x along, y up, z across
var bpos := Vector3(0, 0.073, 0)
var bvel := Vector3.ZERO
var last_touch := ""
var last_by := -1
var sent_by := -1                      # who swung at it last, if it has touched nothing since but the ice, and where that was (for a ball over the boards)
var sent_x := 0.0
var tip_try := -1                      # who has already had a go at tipping this shot
var last_team := -1
var off_frame := 0                      # it came off a post or the bar, and nobody has touched it since
var last_of := [[-1, -1], [-1, -1]]    # the last on each team to touch it: [place on the ice, who]. Only for who gets the goal
var touches := 0
var last_shot_kmh := 0.0

# the shot in the air, and how well the goalie reads it
var shot_live := false
var shot_by := -1
var shot_react := 0.2
var shot_read := Vector2.ZERO
var shot_far := 0.0                    # 0 = from close in, 1 = from the other half
var seen: Array[Vector3] = []          # where the ball was over the last moments, for reaction times
var seen_v: Array[Vector3] = []

var goals := 0                         # practice only; games keep score in the Match
var shots := 0
var dead_t := 0.0
var _close: Array[Runner] = []
var open_air := false                  # on the lake: no glass along the sides, no roof
var dome := 0.0                        # a glass dome over the ice: how high above the boards' glass in the middle, 0 = none (silly.json)
var end_bounce := 1.0                  # off whatever is above the boards round the ends: glass = 1, wire and netting less
var _idle := SimInput.new()


func _init(balance: Dictionary, seed_value := 1) -> void:
	Rink.fit(Rink.FULL)
	t = balance
	rng_state = seed_value
	runners.append(Runner.new())
	goalies.append(Goalie.new())


static func load_balance(path := "res://data/balance.json") -> Dictionary:
	var out := {}
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if raw is Dictionary:
		for k: String in raw:
			if not k.begins_with("_"):
				out[k] = float(raw[k])
	return out


func n(key: String) -> float:
	return t[key]


func rnd() -> float:                   # 0..1, repeatable
	rng_state = (rng_state * 1103515245 + 12345) & 0x7fffffff
	return float(rng_state) / 2147483647.0


func spread() -> float:                # -1..1, mostly near 0
	return rnd() + rnd() - 1.0


func ball2() -> Vector2:
	return Vector2(bpos.x, bpos.z)


## How good a goalie is up close: "read", "hold" or "grab". In practice without a level nobody guesses where a shot is going.
func close_up(team: int, what: String) -> float:
	if m == null and not drill.is_empty():
		return float(drill.goalie_close.get(what, n("goalie_" + what)))
	if m == null:
		return 0.0 if what == "read" else n("goalie_" + what)
	return float((m.close[team] as Dictionary).get(what, n("goalie_" + what)))


func ballv2() -> Vector2:
	return Vector2(bvel.x, bvel.z)


func say(type: String, power := 1.0, who: Runner = null) -> void:
	events.append({"type": type, "power": power, "who": who.idx if who else -1})


func held() -> bool:                   # a goalie has it
	for g: Goalie in goalies:
		if g.hold > 0.0:
			return true
	return false


func att(team: int) -> float:          # which way a team is going
	return m.att[team] if m else (1.0 if team == 0 else -1.0)


# ---------------------------------------------------------------- one tick
## `people` is what each person pressed. `brains` is what the computer wants for every player (null in practice).
func step(people: Variant, brains: Variant = null) -> void:
	events.clear()
	tick += 1
	pass_age = minf(pass_age + DT, 1.2)
	loose_t = maxf(loose_t - DT, 0.0)
	_on_the_net()
	var hands: Array = [people] if people is SimInput else people.duplicate()
	if dead_t > 0.0 and not (m and m.fight.on):
		dead_t -= DT
		if dead_t <= 0.0:
			if m:
				m.after_stop(self)
			else:
				feed(false)
	if m:
		m.before(self, hands)
	for h in (hands.size() if not (m and m.fight.on) else 0):
		if hands[h].swap:
			if m and m.stays(self, h):
				m.call_t = 1.4                 # staying as one player: ask for the ball instead
				say("call", 1.0, runners[ctrl_of(h)])
			elif (m == null or m.ps < 0) and carrier != ctrl_of(h):
				swap_to_ball(h)
		if m and hands[h].change:
			m.change(self, human_team[h])
		if m and hands[h].tactic:
			m.set_defence(human_team[h], Match.DEFENCES[(Match.DEFENCES.find(m.defence(human_team[h])) + 1) % Match.DEFENCES.size()])
		if m and hands[h].pull:
			m.pull(self, human_team[h])
	var inp: Array[SimInput] = []
	for p: Runner in runners:
		var i: SimInput = brains[p.idx] if brains != null else _idle
		var h := ctrl.find(p.idx)
		if h >= 0 and h < hands.size():
			i = hands[h]
			if p.go_t > 0.0:
				i = p.go_on(self, i)
		if m and m.frozen():
			i = _idle
		inp.append(i)
	var two := [m.fight.a, m.fight.b] if m and m.fight.on else []
	if not two.is_empty():
		m.fight.step(self, inp)
		for k: int in two:
			inp[k] = _idle
	for p: Runner in runners:
		if not p.out:
			p.step_body(self, inp[p.idx])
	if runners.size() > 1:
		_bumps()
		_hit_others()
	if m and m.fight.on:
		m.fight.place(self)
	for p: Runner in runners:
		if not p.out:
			p.step_hands(self, inp[p.idx])
			p.step_swing(self, inp[p.idx])
	seen.push_front(bpos)
	seen_v.push_front(bvel)
	if seen.size() > REACT_BUF:
		seen.pop_back()
		seen_v.pop_back()
	for g: Goalie in goalies:
		g.step(self)
	if m:
		m.step_refs(self)
	_close.clear()
	for p: Runner in runners:
		if not p.out and ball2().distance_squared_to(p.pos) < 5.0:
			_close.append(p)
	if not held():
		for s in SUB:
			_step_ball(DT / SUB)
	for p: Runner in runners:
		if not p.out:
			p.step_crease(self)
	if m:
		m.after(self)


# ---------------------------------------------------------------- who has the ball
func touch(p: Runner, how: String) -> void:
	pass_for = -1
	rim = false
	if m:
		m.on_touch(self, p, how)
	last_touch = how
	sent_by = -1
	off_frame = 0
	loose_t = n("take_wait")
	last_by = p.idx
	last_team = p.team
	last_of[p.team] = [p.idx, p.who]
	touches += 1


## Swung at, not just touched: call it after touch().
func sent(p: Runner) -> void:
	sent_by = p.idx
	sent_x = bpos.x


func goalie_touch(g: Goalie) -> void:
	pass_for = -1
	rim = false
	last_touch = "goalie"
	sent_by = -1
	off_frame = 0
	last_by = -1
	last_team = g.team
	touches += 1
	if m:
		m.ice = -1


func free_ball(_by: Runner) -> void:
	if carrier >= 0:
		runners[carrier].has_ball = false
		carrier = -1


func shot_away(by: Runner) -> void:
	shot_live = true
	if last_by == by.idx or tip_try != by.idx:
		tip_try = by.idx
	shot_by = by.idx
	var sharp := n("goalie_sharp") * float(m.ease[1 - by.team] if m else drill.goalie) if m or not drill.is_empty() else 1.0
	sharp *= 1.0 - n("goalie_light_react") * maxf(_keeper_against(by.team), 0.0)
	shot_react = (n("goalie_react") + rnd() * n("goalie_react_vary")) * sharp
	var far := Vector2(Rink.GOAL_X, 0).distance_to(Vector2(absf(bpos.x), bpos.z))
	shot_far = smoothstep(12.0, 20.0, far)
	shot_read = Vector2(spread(), spread()) * n("goalie_misread") * sharp * lerpf(1.0, n("goalie_far_read"), clampf((far - 10.0) / 14.0, 0.0, 1.0))      # there's time to read a long one


## How light the goalie is that this team shoots at.
func _keeper_against(team: int) -> float:
	for g: Goalie in goalies:
		if g.team != team:
			return g.light
	return 0.0


## How many shots and goals that team has had: something that's different for every shot, and the same for as long as one lasts.
func shot_nr(team: int) -> int:
	return m.shots[team] + m.score[team] if m else shots + goals


func count_shot(team: int) -> void:
	if m:
		m.shots[team] += 1
	else:
		shots += 1


## Give a person the teammate who can get to the ball soonest. Nobody free, and theirs is off the ice: they watch.
func swap_to_ball(h: int) -> void:
	var now := ctrl_of(h)
	var best := 1e9
	var pick := now if now >= 0 and not runners[now].out else -1
	var b := ball2() + ballv2() * 0.4
	for p: Runner in runners:
		if h >= human_team.size() or p.team != human_team[h] or p.out or person(p.idx) or m and m.hurt_who == p.idx:
			continue
		var d := p.pos.distance_to(b) + (4.0 if p.lying() or p.on_t > 0.0 else 0.0)
		if d < best:
			best = d
			pick = p.idx
	set_ctrl(h, pick)


func set_ctrl(h: int, idx: int) -> void:
	while ctrl.size() <= h:
		ctrl.append(-1)
	var taken := idx >= 0 and idx != ctrl[h] and not person(idx)
	ctrl[h] = idx
	if taken:
		runners[idx].taken_over(self)


func ctrl_of(h: int) -> int:
	return ctrl[h] if h < ctrl.size() else -1


## Is this one being played by somebody?
func person(idx: int) -> bool:
	return idx >= 0 and idx in ctrl


## Somebody has gone: the computer has their player from here on. Their place in the list stays, so nobody else's moves.
func drop_person(h: int) -> void:
	human_team[h] = -1
	set_ctrl(h, -1)


# ---------------------------------------------------------------- players running into each other
func _bumps() -> void:
	for a in runners.size():
		var p := runners[a]
		if p.out:
			continue
		for b in range(a + 1, runners.size()):
			var q := runners[b]
			if q.out:
				continue
			var d := q.pos - p.pos
			var dist := d.length_squared()
			if dist > 1.0:
				continue
			dist = sqrt(dist)
			var nn := d / dist if dist > 0.001 else Vector2.RIGHT
			if p.team != q.team and dist < 0.78 and not (m and m.fight.on):
				if p.hit_t > 0.0 and q.st != St.DOWN and not q.flung() and q.on_t <= 0.0:      # nobody still climbing over the boards: they aren't there yet (R42)
					_hit(p, q)
				if q.hit_t > 0.0 and p.st != St.DOWN and not p.flung() and p.on_t <= 0.0:
					_hit(q, p)
				if m and p.st == St.DIVE and not q.lying():
					_trip(p, q)
				elif m and q.st == St.DIVE and not p.lying():
					_trip(q, p)
			if p.team != q.team and dist < n("nudge_near"):
				_nudge(p, q, nn)
			var gap := 0.56
			if p.lying() or q.lying():
				gap = 0.3
			if dist < gap:
				var push := nn * (gap - dist) * 0.5
				p.pos -= push
				q.pos += push
				var rel := (p.vel - q.vel).dot(nn)
				if rel > 0.0:
					p.vel -= nn * rel * 0.45
					q.vel += nn * rel * 0.45


## Two of them shoulder to shoulder with the ball about: the one leaning in shoves the other off a step. Nobody falls and it's never a penalty (playtest, R30).
func _nudge(p: Runner, q: Runner, nn: Vector2) -> void:
	if m == null or m.phase != Match.Ph.PLAY or m.fight.on or dead_t > 0.0 or held() or contact == "none":
		return
	if p.st != St.RUN or q.st != St.RUN or p.hit_t > 0.0 or q.hit_t > 0.0 or p.on_t > 0.0 or q.on_t > 0.0:
		return
	if minf(p.pos.distance_to(ball2()), q.pos.distance_to(ball2())) > n("nudge_ball"):
		return
	var a := p.lean.dot(nn) * p.skill("check", 0.15) if p.nudge_t <= 0.0 else 0.0
	var b := -q.lean.dot(nn) * q.skill("check", 0.15) if q.nudge_t <= 0.0 else 0.0
	if maxf(a, b) < 0.3 or absf(a - b) < 0.02:
		return
	var who := p if a > b else q
	var on := q if a > b else p
	var way := nn if a > b else -nn
	on.vel += way * n("nudge_power") * who.gear("hit") / on.gear("solid")
	who.nudge_t = n("nudge_every")
	on.nudge_t = maxf(on.nudge_t, n("nudge_every") * 0.5)
	say("nudge", 0.5, who)


## A shoulder hit lands. How hard depends on both speeds, the angle, size and whether the other player is ready.
func _hit(p: Runner, q: Runner) -> void:
	p.hit_t = 0.0
	var dir := (q.pos - p.pos).normalized()
	var power := maxf((p.vel - q.vel).dot(p.hit_dir), 0.0) * p.skill("check", 0.07) * p.gear("hit") / (q.skill("check", 0.05) * q.gear("solid"))
	if q.hit_t > 0.0:
		power *= 0.7                       # shoulder to shoulder
	power += (rnd() - 0.5) * 1.2
	say("hit", clampf(power / 9.0, 0.2, 1.0), p)
	if m:
		m.judge_hit(self, p, q, dir, power)
	if Rink.edge(q.pos + dir * n("boards_near")) > -Runner.EDGE:      # nowhere to go: the boards take the rest of it
		power *= n("hit_boards")
	var down := n("hit_down") * (1.35 if contact == "book" else 1.0)
	var had := carrier == q.idx
	q.struck = p.team
	q.struck_at = tick
	if power > n("hit_stumble") or had:
		if had:
			free_ball(null)
			bvel = Vector3(q.vel.x * 0.5 + dir.x * 2.0 + spread() * 2.0, 0.6, q.vel.y * 0.5 + dir.y * 2.0 + spread() * 2.0)
			touch(p, "body")
		if power > n("hit_stumble") and Rink.edge(q.pos + dir * n("boards_near" if power <= down else "boards_throw")) > -Runner.EDGE:
			q.throw_at_boards(self, dir, power, power > down)
		else:
			q.knock(self, power > down, dir * power * n("hit_fling"), n("hit_down_time") if power > down else n("stumble_time"), Runner.Fell.BIG if power > down * n("hit_big") else Runner.Fell.HIT)
		if m and power > down:
			m.may_hurt(self, q, power, p.idx)
	p.vel *= 0.35
	p.recover_t = n("hit_recover") * 0.5
	p.lost_t = 0.15


## Somebody went for a goalie or a referee, and got there.
func _hit_others() -> void:
	for p: Runner in runners:
		if p.hit_t <= 0.0 or p.hit_on <= 0 or p.out:
			continue
		var g: Goalie = goalies[p.hit_on - 1] if p.hit_on < 3 else null
		var ref: Ref = refs[p.hit_on - 3] if p.hit_on >= 3 else null
		var to := (g.pos if g else ref.pos) - p.pos
		if to.length() > 0.95:
			continue
		var dir := to.normalized() if to.length() > 0.01 else p.hit_dir
		var power := maxf((p.vel - (g.vel if g else ref.vel)).dot(p.hit_dir), 0.0) * p.skill("check", 0.07) * p.gear("hit")
		p.hit_t = 0.0
		p.vel *= 0.35
		p.recover_t = n("hit_recover") * 0.5
		p.lost_t = 0.15
		say("hit", clampf(power / 9.0, 0.35, 1.0), p)
		if g:
			g.flatten(self, dir, power)
			m.hit_goalie(self, p, g)
		else:
			ref.floor_them(self, dir, power)
			m.hit_ref(self, p)


func _trip(p: Runner, q: Runner) -> void:
	if p.vel.length() < 3.0:
		return
	if last_by == p.idx or p.dive_hold:                 # got the ball first: that's a fair dive
		if q.st == St.RUN:
			q.knock(self, false, p.vel * 0.2, n("hit_recover"), Runner.Fell.TRIP)
		return
	if p.dive_past:
		return
	q.knock(self, true, p.vel * 0.3, n("down_time"), Runner.Fell.TRIP)
	m.foul(self, p, "tripping", q)


# ---------------------------------------------------------------- working out shots
## Height reached after travelling `dist` along the ice, launched at this angle and speed.
func _height_at(dist: float, ang: float, sp: float) -> float:
	var vx := cos(ang) * sp
	var vy := sin(ang) * sp
	var x := 0.0
	var y := 0.0
	var k := n("ball_drag")
	for s in 200:
		var m := sqrt(vx * vx + vy * vy) * k
		vx -= vx * m * 0.02
		vy -= (vy * m + n("gravity")) * 0.02
		x += vx * 0.02
		y += vy * 0.02
		if x >= dist:
			break
	return y if x >= dist else -99.0


func velocity_to(from: Vector3, to: Vector3, sp: float) -> Vector3:
	var flat := Vector2(to.x - from.x, to.z - from.z)
	var dist := maxf(flat.length(), 0.3)
	var ang := atan2(to.y - from.y, dist)
	# from far out a shot stays fairly flat and drops short, it doesn't get lobbed at the net
	var most := lerpf(0.45, 0.1, clampf((dist - 8.0) / 14.0, 0.0, 1.0))
	for s in 8:
		var y := _height_at(dist, ang, sp)
		ang = clampf(ang + (to.y - from.y - y) / dist * 0.8, -0.15, most)
	var d := flat / dist
	return Vector3(d.x * cos(ang), sin(ang), d.y * cos(ang)) * sp


func speed_for(dist: float, h: float, ang: float) -> float:
	var lo := 2.0
	var hi := 45.0
	for s in 15:
		var mid := (lo + hi) * 0.5
		if _height_at(dist, ang, mid) < h:
			lo = mid
		else:
			hi = mid
	return hi


# ---------------------------------------------------------------- the ball
func _step_ball(h: float) -> void:
	var r := n("ball_radius")
	var prev := bpos
	var net0 := m.net_was if m else Transform3D.IDENTITY
	bvel -= bvel * bvel.length() * n("ball_drag") * h
	var grounded := bpos.y <= r + 0.004 and bvel.y <= 0.01
	if grounded:
		var v := ballv2().move_toward(Vector2.ZERO, n("roll_slow") * h)
		bvel.x = v.x
		bvel.z = v.y
		if n("bounce_mad") > 0.0 and carrier < 0 and v.length() > 5.0 and rnd() < n("bounce_mad") * 3.0 * h:      # Chaos: it hops all by itself
			bvel.y = 3.5 + rnd() * 4.5
	else:
		bvel.y -= n("gravity") * h
	bpos += bvel * h
	if bpos.y < r:
		bpos.y = r
		if bvel.y < -0.7:
			say("bounce", clampf(-bvel.y / 8.0, 0.05, 1.0))
			bvel.y *= -n("ice_bounce")
			bvel.x *= n("ice_bounce_slow")
			bvel.z *= n("ice_bounce_slow")
			_mad(bvel.y)
		else:
			bvel.y = 0.0
	_ball_roof(r)
	_ball_boards(r)
	for s: float in [-1.0, 1.0]:
		if m and m.net_off == s:
			_ball_loose_net(prev, s, r)
		else:
			_ball_net(prev, s, r)
	for p: Runner in _close:
		_ball_runner(p, r)
	for g: Goalie in goalies:
		g.ball(self, prev)
	if m and m.net_off != 0.0 and signf(bpos.x) == m.net_off:      # a net that's sliding takes the ball along
		prev = m.net_was * net0.affine_inverse() * prev
	if through_net(prev, bpos):               # somebody's body pushed it there
		bpos = prev


## From a to b: is that through the netting? Also when the net isn't where it belongs.
func through_net(a: Vector3, b: Vector3) -> bool:
	if m and m.net_off != 0.0 and signf(b.x) == m.net_off:
		var back := m.net_was.affine_inverse()
		return Rink.through_net(back * a, back * b)
	return Rink.through_net(a, b)


## Off the beams or the lamps: the whistle goes (Art. 69).
func _ball_roof(r: float) -> void:
	var top := n("roof_height") - n("roof_slope") * absf(bpos.z) - r
	if dome > 0.0:
		_ball_dome(r)
		return
	if open_air or bpos.y < top or bvel.y <= 0.0:
		return
	bpos.y = top
	sent_by = -1
	say("beam", clampf(bvel.y / 10.0, 0.25, 1.0))
	bvel = Vector3(bvel.x * 0.7, -bvel.y * n("roof_bounce"), bvel.z * 0.7)
	if dead_t <= 0.0:
		stop("roof", 1.2)


## How high the dome is this far in from the boards: straight up at the edge, round over the top.
func dome_top(inside: float) -> float:
	var out := 1.0 - clampf(inside / Rink.HALF_WID, 0.0, 1.0)
	return Rink.GLASS_TOP + dome * sqrt(maxf(1.0 - out * out, 0.0))


## Off the glass overhead, and back down. No whistle: that's what it's for.
func _ball_dome(r: float) -> void:
	var p := ball2()
	var inside := maxf(-Rink.edge(p), 0.02)
	var over := bpos.y + r - dome_top(inside)
	if over <= 0.0:
		return
	var steep := (dome_top(inside + 0.05) - dome_top(maxf(inside - 0.05, 0.0))) / 0.1
	var side := Rink.edge_normal(p) * minf(steep, 20.0)
	var nn := Vector3(side.x, 1.0, side.y).normalized()
	bpos -= nn * over * nn.y
	var vn := bvel.dot(nn)
	if vn > 0.0:
		bvel -= nn * vn * (1.0 + n("board_bounce"))
		sent_by = -1
		if vn > 1.0:
			say("glass", clampf(vn / 18.0, 0.08, 1.0))
		_mad(vn)


## Chaos: nobody knows where it's going next, and it never goes faster than mad_top.
func _mad(hard: float) -> void:
	var mad := n("bounce_mad")
	if mad <= 0.0 or hard < 2.0:
		return
	var v := ballv2().rotated(spread() * mad)
	bvel = Vector3(v.x, bvel.y + rnd() * hard * mad * 0.8, v.y).limit_length(n("mad_top"))


## Nothing but the boards to stop somebody: in front of the benches everywhere, and all along the sides on the lake. As in tools/blender/arena.py.
func no_glass(p: Vector2) -> bool:
	if dome > 0.0 or Rink.small():
		return false
	return absf(p.x) < 13.6 and p.y > 0.0 or open_air and absf(p.x) < 20.0 and not Rink.at_end(p)


## How high whatever is round the ice goes here.
func wall_top(p: Vector2) -> float:
	if dome > 0.0:
		return 1000.0
	return Rink.BOARD_H if open_air and not Rink.at_end(p) else Rink.GLASS_TOP


func _ball_boards(r: float) -> void:
	var p := ball2()
	var e := Rink.edge(p)
	var top := wall_top(p)
	if bpos.y > top or e >= 0.4:                   # over the glass, or already down behind it
		if (e > 0.5 or bpos.y <= top) and dead_t <= 0.0:
			stop("out", 1.2)
		return
	if e > -r and e < 0.4:
		sent_by = -1
		var nrm := Rink.edge_normal(p)
		p -= nrm * (e + r)
		bpos.x = p.x
		bpos.z = p.y
		var v := ballv2()
		var vn := v.dot(nrm)
		if rim and v.length() < 3.0:
			rim = false
		if rim:                                    # along them, round the corner
			var on := v - nrm * vn
			on = on.normalized() * v.length()
			bvel.x = on.x
			bvel.z = on.y
			if vn > 1.5:
				say("board", clampf(vn / 18.0, 0.08, 0.6))
		elif vn > 0.0:
			var wire := end_bounce < 1.0 and bpos.y > Rink.BOARD_H and Rink.at_end(p)
			v = (v - nrm * vn) * (0.94 if not wire else 0.75) - nrm * vn * n("board_bounce") * (end_bounce if wire else 1.0)
			bvel.x = v.x
			bvel.z = v.y
			if vn > 0.8:
				# off the bottom of the boards the ball tends to pop up
				if bpos.y < 0.3 and vn > 6.0:
					bvel.y += vn * 0.16
				say("board" if bpos.y < Rink.BOARD_H else ("net" if wire else "glass"), clampf(vn / 18.0, 0.08, 1.0))
				_mad(vn)


## A net that's off its pegs: the same thing, but where the net is now. For where the ball was, it's where the net was then, or a net sliding over a ball would be a goal.
func _ball_loose_net(prev: Vector3, s: float, r: float) -> void:
	var now := m.net_place()
	var was := m.net_was
	m.net_was = now
	var at := now.affine_inverse() * bpos
	bvel = now.basis.inverse() * bvel
	bpos = at
	_ball_net(was.affine_inverse() * prev, s, r)
	bpos = now * bpos
	bvel = now.basis * bvel


func _ball_net(prev: Vector3, s: float, r: float) -> void:
	var lx := s * bpos.x - Rink.GOAL_X            # 0 on the goal line, + behind it
	if lx < -0.5 or absf(bpos.z) > 1.6 or bpos.y > 2.0:
		return
	var plx := s * prev.x - Rink.GOAL_X
	var w := Rink.GOAL_HALF + Rink.POST_R
	var top := Rink.GOAL_H + Rink.POST_R
	# posts and crossbar
	var hit := r + Rink.POST_R
	for c: Vector3 in [
			Vector3(0, minf(bpos.y, top), -w), Vector3(0, minf(bpos.y, top), w),
			Vector3(0, top, clampf(bpos.z, -w, w))]:
		var d := Vector3(lx, bpos.y, bpos.z) - c
		if d.length() < hit and d.length() > 0.0001:
			var nn := d.normalized()
			var lp := c + nn * hit
			bpos = Vector3(s * (lp.x + Rink.GOAL_X), lp.y, lp.z)
			var wn := Vector3(nn.x * s, nn.y, nn.z)
			var vn := bvel.dot(wn)
			if vn < 0.0:
				bvel -= wn * vn * 1.6
				off_frame = 1
				sent_by = -1
				if vn < -2.0:
					say("post", clampf(-vn / 20.0, 0.1, 1.0))
			return
	# netting: never let the ball change sides of a panel
	if absf(bpos.z) < w and bpos.y < top and lx > 0.0:
		lx = _soft(0, Rink.net_depth(bpos.y), plx, lx, s, r, Rink.net_depth(prev.y))
		bpos.x = s * (lx + Rink.GOAL_X)
	var deep := Rink.net_depth(bpos.y) + r
	if lx > 0.0 and lx < deep and bpos.y < top:
		bpos.z = _soft(2, w, prev.z, bpos.z, 1.0, r)
		bpos.z = _soft(2, -w, prev.z, bpos.z, 1.0, r)
	if lx > 0.0 and lx < deep and absf(bpos.z) < w:
		bpos.y = _soft(1, top, prev.y, bpos.y, 1.0, r)
	if dead_t <= 0.0 and lx > r and lx < Rink.net_depth(bpos.y) and absf(bpos.z) < Rink.GOAL_HALF and bpos.y < Rink.GOAL_H:
		_in_net(s)


## Lying on top of the net: it counts as frozen by the goalie, so the whistle goes (the rule book, article 55 e; playtest, R42).
func on_net() -> bool:
	var top := Rink.GOAL_H + Rink.POST_R
	return carrier < 0 and bpos.y > top and bpos.y < top + 0.16 and absf(bpos.z) < Rink.GOAL_HALF + 0.12 \
		and absf(bpos.x) > Rink.GOAL_X - 0.08 and absf(bpos.x) < Rink.GOAL_X + Rink.net_depth(top) + 0.10


func _on_the_net() -> void:
	net_t = net_t + DT if dead_t <= 0.0 and on_net() and bvel.length() < 1.5 else 0.0
	if net_t > n("net_wait"):
		net_t = 0.0
		stop("frozen", 1.2)


## Netting: soft, and the ball can never change sides of it. plane_was: where it was at the ball's old height, for the sloping back.
func _soft(axis: int, plane: float, was: float, now: float, flip: float, r: float, plane_was := plane) -> float:
	var sd := 1.0 if was >= plane_was else -1.0
	if (now - plane) * sd >= r:
		return now
	var vel_n := bvel[axis] * flip
	if vel_n * sd < 0.0:
		sent_by = -1
		if absf(vel_n) > 2.0:
			say("net", clampf(absf(vel_n) / 20.0, 0.1, 1.0))
		bvel *= 0.45
		bvel[axis] = -bvel[axis] * 0.15
	return plane + sd * r


func _in_net(s: float) -> void:
	free_ball(null)
	if m:
		m.in_net(self, s)
		return
	if s < 0.0:
		stop("own_goal", 1.8)
	elif last_touch == "kick" or last_touch == "hand":
		stop("no_goal_kick", 2.2)
	elif runners[0].crease_early:
		stop("no_goal_crease", 2.4)
	else:
		goals += 1
		shots += 1
		say("goal")
		dead_t = 2.4


## The whistle goes.
func stop(why: String, wait: float) -> void:
	if m and not m.on_stop(self, why):
		return
	say("whistle")
	say(why)
	dead_t = wait
	free_ball(null)


func high_broom(p: Runner) -> void:
	if m:
		m.high_broom(self, p)
	else:
		stop("high_broom", 1.6)


func _ball_runner(p: Runner, r: float) -> void:
	if p.has_ball or p.lost_t > 0.0 or p.dive_hold:
		return
	if (p.st == St.DIVE or p.st == St.KNEES) and last_by == p.idx:      # their own ball
		return
	var near := 2.0 if p.st == St.DOWN or p.st == St.DIVE or p.st == St.KNEES else 0.6
	if ball2().distance_squared_to(p.pos) > near * near:
		return
	var vn := bounce_off(p.parts(), p.vel, r)
	if vn >= 0.0:
		return
	if carrier < 0 or runners[carrier] == p:
		touch(p, "body")
	if vn < -2.0:
		say("body", clampf(-vn / 15.0, 0.1, 1.0), p)
		if vn < -9.0:
			say("blocked", 1.0, p)


## Keeps the ball out of a body and bounces it off, whichever part it hits. Gives back how fast it came in (below 0 = it hit).
func bounce_off(body: Array, vel: Vector2, r: float) -> float:
	var hardest := 0.0
	for c: Array in body:
		var on := Geometry3D.get_closest_point_to_segment(bpos, c[0], c[1])
		var d := bpos - on
		var gap: float = c[2] + r
		if d.length_squared() >= gap * gap:
			continue
		var nn := d.normalized() if d.length() > 0.001 else Vector3.UP
		bpos = on + nn * gap
		if bpos.y < r:                               # pinned between a body and the ice: squirts out sideways
			bpos.y = r
			nn = Vector3(nn.x, 0, nn.z).normalized() if Vector2(nn.x, nn.z).length() > 0.01 else Vector3.RIGHT
		var with := Vector3(vel.x, 0, vel.y)
		var rel := bvel - with
		var vn := rel.dot(nn)
		if vn < 0.0:
			bvel = (rel - nn * vn) * 0.7 - nn * vn * n("body_bounce") + with
			hardest = minf(hardest, vn)
	return hardest


# ---------------------------------------------------------------- practice helpers
func goalie_outlet(g: Goalie) -> Vector2:
	if m:
		return m.outlet(self, g)
	var to := runners[0].pos
	if to.distance_to(g.pos) < 6.0 or to.x > 24.0:
		to = Vector2(17.0, 8.0 if runners[0].pos.y <= 0.0 else -8.0)
	return to


## Sends a new ball to the player: rolling, or high in the air.
func feed(high: bool) -> void:
	var p := runners[0]
	dead_t = 0.0
	goalies[0].hold = 0.0
	free_ball(null)
	shot_live = false
	last_touch = ""
	p.lost_t = 0.0
	p.crease_early = false
	p.was_in_crease = Rink.in_crease(p.pos)
	var toward := Vector2(1, 0) if p.pos.x < 8.0 else Vector2(-1, 0)
	var from := p.pos + toward * (13.0 if high else 9.0)
	from.y = clampf(from.y, -9.0, 9.0) * 0.6
	var d := p.pos + p.vel * 0.5 - from
	if high:
		var dist := maxf(d.length() - 0.5, 3.0)
		var sp := speed_for(dist, 0.9, 0.95)
		var dir := d.normalized()
		bpos = Vector3(from.x, 0.3, from.y)
		bvel = Vector3(dir.x * cos(0.95), sin(0.95), dir.y * cos(0.95)) * sp
	else:
		var dir := d.normalized() * 7.5
		bpos = Vector3(from.x, n("ball_radius"), from.y)
		bvel = Vector3(dir.x, 0, dir.y)
	say("new_ball")


## Where a ball in the air will come down.
func landing() -> Vector2:
	var p := bpos
	var v := bvel
	for s in 240:
		v -= v * v.length() * n("ball_drag") * 0.02
		v.y -= n("gravity") * 0.02
		p += v * 0.02
		if p.y <= n("ball_radius"):
			break
	return Vector2(p.x, p.z)


## Everything that matters, for checking that two runs match.
func fingerprint() -> String:
	var o := "%s|%s|%s|%s|%s" % [bpos, bvel, rng_state, goals, dead_t]
	for p: Runner in runners:
		o += "|%s|%s|%s|%s" % [p.pos, p.vel, p.st, p.stamina]
	for g: Goalie in goalies:
		o += "|%s|%s|%s" % [g.pos, g.hold, g.st]
	if m:
		o += "|%s|%s|%s" % [m.score, m.clock, m.phase]
	return o


# ---------------------------------------------------------------- shortcuts to the practice player
var rpos: Vector2:
	get: return runners[0].pos
	set(v): runners[0].pos = v
var rvel: Vector2:
	get: return runners[0].vel
	set(v): runners[0].vel = v
var gpos: Vector2:
	get: return goalies[0].pos
	set(v): goalies[0].pos = v
var has_ball: bool:
	get: return runners[0].has_ball
	set(v):
		free_ball(null)
		runners[0].has_ball = v
		carrier = 0 if v else -1
var face: float:
	get: return runners[0].face
	set(v): runners[0].face = v
var stamina: float:
	get: return runners[0].stamina
	set(v): runners[0].stamina = v
var st: int:
	get: return runners[0].st
	set(v): runners[0].st = v
var side: float:
	get: return runners[0].side
	set(v): runners[0].side = v
var windup_t: float:
	get: return runners[0].windup_t
	set(v): runners[0].windup_t = v
var swing_kind: String:
	get: return runners[0].swing_kind
	set(v): runners[0].swing_kind = v
var lost_t: float:
	get: return runners[0].lost_t
	set(v): runners[0].lost_t = v
var golf_style: bool:
	get: return runners[0].golf_style
	set(v): runners[0].golf_style = v
var shooter: Dictionary:
	get: return runners[0].shooter
	set(v): runners[0].shooter = v
var dive_hold: bool:
	get: return runners[0].dive_hold
	set(v): runners[0].dive_hold = v
var knee_struck: bool:
	get: return runners[0].knee_struck
	set(v): runners[0].knee_struck = v
