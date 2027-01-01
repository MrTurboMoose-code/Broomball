class_name Benches
extends Node3D
## Everyone who isn't on the ice: the spare line and a coach on each bench, and whoever is in the penalty box.

const BENCH_Z := 13.62
const STAND_Z := 13.02
var _seats: Array[Dictionary] = []        # {fig, team, home (Vector2), sit, who}
var _box: Array = [[], []]                # {.., idx = whose spot on the ice is empty for it, who = place on the team list}
var _looks: Array
var _coaches: Array[Dictionary] = []
var _turn := 0
var _far: Node3D                          # the box and the clock, on the other side
var _spare: Node3D                        # everybody by the benches. Slow PCs leave them out, but not whoever is in the box
var few := false:
	set(v):
		few = v
		_spare.visible = not v
var _leaving: Array[Dictionary] = []      # {fig, hold, t, from}: one a side, climbing back over the boards
const CLIMB := 0.85
const WALK := 4.0                         # how fast they go the last bit to the boards
var _cheer_team := -1
var _cheer_t := 0.0


func _init() -> void:
	_spare = Node3D.new()
	add_child(_spare)
	_far = Node3D.new()
	add_child(_far)
	_spare.position.z = Rink.HALF_WID - 12.5            # Mini: everything here is counted from the boards
	_far.position.z = -_spare.position.z


func fill(sim: Sim, looks: Array) -> void:
	_looks = looks
	for team in 2:
		var side := -1.0 if team == 0 else 1.0
		var spare: int = (sim.m.teams[team].players as Array).size() - 5
		for k in spare:
			if Rink.small() and k > 2 and k % 2 == 1:      # no room for all of them
				continue
			var up := k % 5 == 1 or k % 5 == 3            # two of them stand at the boards
			_seats.append(_person("bench", looks[team], sim.m.teams[team].short, team, Vector2(side * _along(3.1 + k * 1.5), STAND_Z if up else BENCH_Z), not up, 0.16, -PI * 0.5))
		var c := _person("coach", [Color(sim.m.teams[team].shirt as String).darkened(0.35), Color(sim.m.teams[team].trim as String)], "", team, Vector2(side * _along(3.4 + spare * 1.5), STAND_Z + 0.25), false, 0.16, -PI * 0.5)
		c.fig.called = "Coach"
		c.fig.number = team + 3
		_coaches.append(c)
		for k in 2:                                       # the other places only when they're needed
			_place(sim, team)
	var clock := _person("coach", [Color(0.08, 0.09, 0.12), Color(0.8, 0.82, 0.85)], "", 0, Vector2(0.0, -BENCH_Z), true, 0.16, PI * 0.5)      # keeps the time
	for team in 2:
		var g := _person("player", looks[team], sim.m.teams[team].short, team, Vector2(0, 11), false, 0.0, PI * 0.5)
		g.t = 0.0
		g.hold.visible = false
		g.hold.reparent(self, false)            # this one starts out on the ice
		_leaving.append(g)
	clock.fig.called = "Timekeeper"
	clock.fig.number = 7
	_coaches.append(clock)
	refresh(sim)


func _along(x: float) -> float:
	return Arena.along(x) if Rink.small() else x


func _person(role: String, look: Array, short: String, team: int, at: Vector2, sit: bool, y: float, face: float) -> Dictionary:
	var hold := Node3D.new()
	hold.position.y = y
	(_far if at.y < 0.0 else _spare).add_child(hold)      # the box and the clock are on the far side
	var f := Figure.new()
	f.shirt = look[0]
	f.trim = look[1]
	f.role = role
	f.team_short = short
	var d := {"fig": f, "hold": hold, "team": team, "home": at, "sit": sit, "face": face}
	return d


## One more place in the penalty box.
func _place(sim: Sim, team: int) -> void:
	var k: int = _box[team].size()
	var at := PLACES[k]
	var b := _person("bench", _looks[team], sim.m.teams[team].short, team, Vector2(_side(team) * at.x, at.y), k < SEATS, 0.0, PI * 0.5)
	b.merge({"idx": -1, "who": -1, "doing": "", "t": 0.0, "sure": false, "pos": b.home, "vel": Vector2.ZERO, "down": 0.0, "k": k})
	b.hold.visible = false
	_box[team].append(b)


## Lines have changed or someone's been sent off: put the right people in the right places.
## later: during play, one person a frame, so nobody sees a hitch.
var _todo: Array[Callable] = []

func refresh(sim: Sim, later := false) -> void:
	if later:
		_todo = _todo.filter(func(c: Callable) -> bool: return c.get_method() != &"_wear")      # anything still waiting is out of date
	else:
		_todo.clear()
	for team in 2:
		var on := {}
		for p: Runner in sim.runners:
			if p.team == team and not (p.job == 5 and p.out):
				on[p.who] = true
		for s: Dictionary in _box[team]:
			if s.idx >= 0:
				on[s.who] = true
		var list: Array = sim.m.teams[team].players
		var spare: Array[int] = []
		for k in list.size():
			if not on.has(k) and not sim.m.gone(team, k) and not sim.m._sits(sim, team, k):
				spare.append(k)
		var n := 0
		for s: Dictionary in _seats:
			if s.team == team:
				_soon(_wear.bind(s, list[spare[n]] if n < spare.size() else {}, sim.m.teams[team]), later)
				n += 1
	if later:
		return
	for c in _coaches:
		_wear(c, {"number": c.fig.number, "name": c.fig.called})
	for s: Dictionary in _all():
		_pose(s, sim.bpos, 0.5)


# ---------------------------------------------------------------- the penalty boxes
const LANE := -12.98                      # they walk along here, between the boards and anybody's knees
const STAND := 0.40                       # how far in front of the seat their feet are
const PAST := -12.91                      # sideways, back to the bench: past somebody's knees (R37)
const WAIT_X := 3.74                      # where they wait to come out, clear of the door as it opens
const ASIDE := 3.62                       # and where they let the door shut behind them, on their way to the corner behind it
const SEATS := 3                          # that many can sit. The seats are past the door, so it can swing open
const PLACES: Array[Vector2] = [Vector2(4.13, -BENCH_Z), Vector2(5.27, -BENCH_Z), Vector2(4.70, -BENCH_Z), Vector2(1.82, -13.60), Vector2(2.32, -13.60)]      # the last two stand in the corner behind the door
const ORDER: Array[int] = [1, 0, 2, 3, 4]      # the far one first, so the next one in doesn't have to get past anybody
var gates: Array[BoxGate] = []            # from the arena


## Which place is free, or -1.
func free_seat(team: int) -> int:
	for k in ORDER:
		if k >= _box[team].size() or _box[team][k].idx < 0:
			return k
	return -1


func box_seat(k: int, team: int) -> Vector2:
	return PLACES[maxi(k, 0)] * Vector2(_side(team), 1.0)


## In through the door. at: where they are now. who: who it is, if that isn't whoever has the spot now.
func go_in(sim: Sim, idx: int, at: Vector2, vel := Vector2.ZERO, who := -1) -> void:
	var p := sim.runners[idx]
	if who < 0:
		who = p.who
	for old: Dictionary in _box[p.team]:
		if old.idx >= 0 and old.who == who:
			return
	var k := free_seat(p.team)
	if k < 0:
		return
	while _box[p.team].size() <= k:
		_place(sim, p.team)
	var s: Dictionary = _box[p.team][k]
	s.merge({"idx": idx, "who": who, "doing": "in" if at.y > LANE + 0.1 else "along", "t": 0.0, "sure": false, "pos": at, "vel": vel, "down": 0.0, "face": -PI * 0.5}, true)
	_wear(s, sim.m.teams[p.team].players[who], sim.m.teams[p.team])


## Every frame: who has to go in or come out, and whatever they're doing in there. Only this moves them, so nothing else pulls at them.
## scene: a cutscene is on, the game stands still.
func tend_box(sim: Sim, bp: Vector3, dt: float, scene: bool) -> void:
	var num: Dictionary = Cutscene.num.box
	for team in 2:
		if not scene:
			for o: Dictionary in sim.m.pens:
				var idx := int(o.who)
				if sim.m._team_of(idx) == team and idx < sim.runners.size() and not sim.m._plays(sim, team, sim.m.man(sim, o)) \
						and not _box[team].any(func(s: Dictionary) -> bool: return s.idx >= 0 and (s.doing in ["in", "aside"] or s.k >= SEATS and s.doing == "along")):      # one at a time through the door
					go_in(sim, idx, Vector2(_side(team) * Rink.BOX_DOOR, -10.9), Vector2.ZERO, sim.m.man(sim, o))
		for s: Dictionary in _box[team]:
			if s.idx < 0:
				continue
			s.t += dt
			if not scene and not _still_in(sim, s):
				s.idx = -1
				s.hold.visible = false
				continue
			_in_box(s, bp, dt, num, INF if scene or not s.sure else _time_left(sim, s))


## Sitting there already, though the game only takes them off the ice at the next face-off?
func early(idx: int) -> bool:
	return idx < 10 and _box[idx / 5].any(func(s: Dictionary) -> bool: return s.idx == idx and not s.sure)


func _side(team: int) -> float:
	return -1.0 if team == 0 else 1.0


## Until they come out again. Not yet, if they have to wait for somebody else first or somebody else takes over from them.
func _time_left(sim: Sim, s: Dictionary) -> float:
	for k in sim.m.pens.size():
		var o := sim.m.pens[k]
		if sim.m._team_of(o.who) == s.team and sim.m.man(sim, o) == s.who:
			if not sim.m._serving(k) or sim.m.next_in_line(s.team) and not sim.m.stays_out(sim, sim.runners[o.who]):
				return INF
			return float(o.t) / maxf(sim.m.clock_rate, 0.1)      # the clock may run faster than real time
	return INF


## After the cutscene it takes until the face-off before the game has them in the box too. And whoever is done but can't come on yet waits for the next whistle.
func _still_in(sim: Sim, s: Dictionary) -> bool:
	for o: Dictionary in sim.m.pens:
		if sim.m._team_of(o.who) == s.team and sim.m.man(sim, o) == s.who and not sim.m._plays(sim, s.team, s.who):
			s.sure = true
			s.idx = int(o.who)
			return true
	if s.sure:
		return sim.m.phase == Match.Ph.PLAY and sim.dead_t <= 0.0 and not sim.m._plays(sim, s.team, s.who)
	return s.t < 12.0


func _in_box(s: Dictionary, bp: Vector3, dt: float, num: Dictionary, left: float) -> void:
	var side := _side(s.team)
	var gate: Vector2 = Vector2(side * Rink.BOX_DOOR, LANE)
	var corner: bool = s.k >= SEATS
	var stand: Vector2 = s.home if corner else s.home + Vector2(0, STAND)
	var with := false
	var coming := false
	var close := false                         # getting past somebody: sideways
	var before := false                        # somebody else is at the door already
	var far := 9.0                             # how far in whoever is coming has got
	for o: Dictionary in _box[s.team]:
		if is_same(o, s) or o.idx < 0 or not o.hold.visible:
			continue
		with = with or not corner and o.k < SEATS and not o.doing in ["in", "aside", "along"] or o.doing == "wait"
		close = close or absf(s.pos.x - o.pos.x) < 0.85 and not (corner and o.k >= SEATS)
		if o.doing in ["in", "aside", "along", "turn", "down"]:
			coming = true
			far = minf(far, absf(o.pos.x))
		before = before or o.doing == "wait"
	var lane := PAST if with else LANE
	var shut: bool = gates.is_empty() or gates[int(side > 0.0)].open <= 0.0
	if left < float(num.up_before) and s.doing in ["sit", "down"]:
		s.doing = "up"
	match s.doing:
		"in":
			if _walk(s, gate, s.face, num, dt, 0.07):
				s.doing = "aside" if corner else "along"
		"aside":
			if _walk(s, Vector2(side * ASIDE, lane), PI * 0.5, num, dt, 0.10) and shut:
				s.doing = "along"
		"along":
			if _walk(s, Vector2(stand.x, lane), s.face, num, dt, 0.15, close):
				s.doing = "turn"
		"turn":
			if _walk(s, stand, PI * 0.5, num, dt, 0.04) and absf(angle_difference(s.face, PI * 0.5)) < 0.12:
				s.doing = "down" if not corner else "sit"
				s.t = 0.0
		"down", "sit":
			s.down = 0.0 if corner else move_toward(s.down, 1.0, dt / float(num.sit))
			if s.down >= 1.0 and s.doing == "down":
				s.doing = "sit"
				s.t = 0.0
		"up":
			s.down = move_toward(s.down, 0.0, dt / float(num.sit))
			if s.down <= 0.0:
				s.pos = stand
				s.vel = Vector2.ZERO
				s.doing = "out"
		"out":
			if coming or before or corner and not shut:      # let them by first
				_walk(s, stand + Vector2(0, -0.12), PI * 0.5, num, dt, 0.0, true)
			elif _walk(s, Vector2(stand.x, lane), PI * 0.5, num, dt, 0.10):
				s.doing = "wait"
		"wait":
			if coming and far < absf(s.home.x) + 0.6 and not corner:
				_walk(s, stand + Vector2(0, -0.12) if absf(s.pos.x - stand.x) < 0.25 else Vector2(stand.x, lane), PI * 0.5, num, dt, 0.0, close)
			else:
				_walk(s, Vector2(side * WAIT_X, lane), PI * 0.5, num, dt, 0.0, close)
	if s.doing == "in" or s.doing == "along" and absf(s.pos.x) < 3.9 and not corner or s.doing == "wait" and left < 0.4:
		gates[int(side > 0.0)].hold()
	var low := smoothstep(0.0, 1.0, s.down)
	if s.down > 0.0:
		s.pos = stand.lerp(s.home, low)
		s.vel = Vector2.ZERO
		s.face = lerp_angle(s.face, PI * 0.5, 1.0 - exp(-dt * 8.0))
	var sulks: bool = not s.doing in ["up", "out", "wait"] and (s.doing != "sit" or s.t < float(num.sulk) or left == INF)
	var f: Figure = s.fig
	if not f.is_inside_tree() or not f.is_visible_in_tree():
		return
	var fw := Vector2(cos(s.face), sin(s.face))
	var rel := Vector2(bp.x, bp.z) - (s.pos as Vector2)
	var look := Vector3(1.4, 0.15, 0.25 * sin(s.t * 0.9)) if sulks else Vector3(maxf(rel.dot(fw), 0.4), bp.y - 0.16, rel.dot(Vector2(-fw.y, fw.x)))
	var d := {"pos": s.pos, "face": s.face, "vel": s.vel, "st": 0, "slack": true, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.0, "push": 0.0, "has": false, "side": 1.0, "rise": false, "hop": 0.0,
		"hit": false, "high": null, "limb": Vector2.ZERO, "look": look, "sit": low, "glum": sulks, "gate": true, "floor": step_up(s.pos.y)}
	d.hands = [Vector3(0.10, 0.86, -0.27), Vector3(0.10, 0.86, 0.27)] if not corner or not s.doing in ["sit", "out"] else [Vector3(0.20, 0.92, -0.10), Vector3(0.21, 0.92, 0.10)]
	d.lap = smoothstep(0.25, 0.9, s.down)                       # onto their legs on the way down, and off them again getting up
	f.pose(d, dt)


## How high the floor is there: the box is a step up from the ice.
static func step_up(z: float) -> float:
	return 0.16 * smoothstep(-12.38, -12.66, z)


## A walk to a spot in there. True once they're (nearly) at it. past: sideways, facing the ice, and slower.
func _walk(s: Dictionary, to: Vector2, face: float, num: Dictionary, dt: float, near: float, past := false) -> bool:
	var gap := to - (s.pos as Vector2)
	s.vel = (s.vel as Vector2).move_toward((gap * 5.0).limit_length(float(num.walk) * (0.6 if past else 1.0)) if gap.length() > 0.015 else Vector2.ZERO, dt * 9.0)
	s.pos += s.vel * dt
	s.face = lerp_angle(s.face, (s.vel as Vector2).angle() if (s.vel as Vector2).length() > 0.7 and not past else (PI * 0.5 if past else face), 1.0 - exp(-dt * 9.0))
	return gap.length() < near


func _soon(what: Callable, later: bool) -> void:
	if later:
		_todo.append(what)
	else:
		what.call()


func _wear(s: Dictionary, who: Dictionary, team := {}) -> void:
	s.hold.visible = not who.is_empty()
	if who.is_empty():
		return
	var f: Figure = s.fig
	if team.is_empty():
		f.set_number(int(who.number), who.name)
	else:
		f.wear(team, who, [f.shirt, f.trim])
	if not f.is_inside_tree():
		s.hold.add_child(f)


func _all() -> Array:
	return _seats + _coaches


## Somebody's shift is over: a copy of them goes over the boards while the next one comes out.
func climb_out(team: int, who: Dictionary, look: Array, side: Dictionary, from: Vector2) -> void:
	_leaving[team].hold.visible = false
	_todo.push_front(_send_out.bind(team, who, look, side, from))


func _send_out(team: int, who: Dictionary, look: Array, side: Dictionary, from: Vector2) -> void:
	var g := _leaving[team]
	g.fig.wear(side, who, look)
	if not g.fig.is_inside_tree():
		g.hold.add_child(g.fig)
	g.home = Vector2(from.x + (1.0 if from.x > 0.0 else -1.0), Rink.HALF_WID - Actor.BACK)      # beside whoever is coming on
	g.from = from
	g.walk = maxf(from.distance_to(g.home) / WALK, 0.01)
	g.t = CLIMB + g.walk
	g.hold.visible = true


func _climb(dt: float) -> void:
	for g in _leaving:
		if g.t <= 0.0:
			continue
		g.t -= dt
		g.hold.visible = g.t > 0.0
		var to: Vector2 = g.home - g.from
		var over := Actor.climb(g.home.x, clampf(1.0 - g.t / CLIMB, 0.0, 1.0), 1.0, g.fig._m)
		var walking: bool = g.t > CLIMB
		if walking:
			over.pos = (g.from as Vector2).lerp(g.home, 1.0 - (g.t - CLIMB) / float(g.walk))
			over.face = lerp_angle(to.angle(), PI * 0.5, clampf(1.0 - (g.t - CLIMB) / 0.15, 0.0, 1.0))
		var d := {"pos": over.pos, "face": over.face, "vel": to.normalized() * WALK if walking else Vector2.ZERO, "st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.0, "push": 0.0, "has": false,
			"side": 1.0, "rise": false, "hop": 0.0, "hit": false, "high": null, "limb": Vector2.ZERO, "look": Vector3(3, 0.6, 0)}
		if not walking:
			d.vault = over.vault
		g.fig.pose(d, dt)


func cheer(team: int, seconds: float) -> void:
	_cheer_team = team
	_cheer_t = seconds


## A few people each frame is plenty: they're only sitting and watching.
var turns := 4                          # each of them gets a new pose once in this many pictures

func update(sim: Sim, bp: Vector3, dt: float, shows := Callable(), scene := false) -> void:
	tend_box(sim, bp, dt, scene)
	_cheer_t -= dt
	_climb(dt)
	if not _todo.is_empty():
		(_todo.pop_front() as Callable).call()
	var all := _all()
	for k in all.size():
		if (k + _turn) % turns == 0 and all[k].hold.is_visible_in_tree() and (not shows.is_valid() or shows.call(Vector3(all[k].home.x, 0.0, all[k].home.y))):
			_pose(all[k], bp, dt * turns)
	_turn += 1


func _pose(s: Dictionary, bp: Vector3, dt: float, glum := false) -> void:
	var f: Figure = s.fig
	if not f.is_inside_tree():
		return
	var at: Vector2 = s.home
	var fw := Vector2(cos(s.face), sin(s.face))
	var rel := Vector2(bp.x, bp.z) - at
	var look := Vector3(maxf(rel.dot(fw), 0.4), bp.y - 0.16, rel.dot(Vector2(-fw.y, fw.x)))
	var up: bool = _cheer_t > 0.0 and _cheer_team == s.team and at.y > 0.0
	var beat := sin(Time.get_ticks_msec() * 0.012 + f.number) * 0.1
	var hands: Array
	if up:
		hands = [Vector3(0.1, 1.95 + beat, -0.35), Vector3(0.12, 1.92 - beat, 0.35)]
	elif s.sit:
		hands = [Vector3(0.40, 0.66, -0.16), Vector3(0.40, 0.66, 0.16)]                 # on their legs, see lap
	elif f.role == "coach":
		hands = [Vector3(0.24, 1.24, 0.12), Vector3(0.27, 1.17, -0.12)]                 # arms folded
	else:
		hands = [Vector3(0.40, 1.02, -0.26), Vector3(0.40, 1.02, 0.26)]                 # leaning on the boards
	f.pose({"pos": at, "face": s.face, "vel": Vector2.ZERO, "st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.0, "push": 0.0, "has": false,
		"side": 1.0, "rise": false, "hop": 0.0, "hit": false, "high": null, "limb": Vector2.ZERO, "look": look, "sit": s.sit and not up, "hands": hands, "glum": glum, "lap": float(s.sit and not up)}, dt)
