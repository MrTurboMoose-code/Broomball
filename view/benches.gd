class_name Benches
extends Node3D
## Everyone who isn't on the ice: the spare line and a coach on each bench, and whoever is in the penalty box.

const BENCH_Z := 13.62
const STAND_Z := 13.02
var _seats: Array[Dictionary] = []        # {fig, team, home (Vector2), sit, who}
var _box: Array = [[], []]
var _coaches: Array[Dictionary] = []
var _turn := 0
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


func fill(sim: Sim, looks: Array) -> void:
	for team in 2:
		var side := -1.0 if team == 0 else 1.0
		var spare: int = (sim.m.teams[team].players as Array).size() - 5
		for k in spare:
			var up := k % 5 == 1 or k % 5 == 3            # two of them stand at the boards
			_seats.append(_person("bench", looks[team], sim.m.teams[team].short, team, Vector2(side * (3.1 + k * 1.5), STAND_Z if up else BENCH_Z), not up, 0.16, -PI * 0.5))
		var c := _person("coach", [Color(sim.m.teams[team].shirt as String).darkened(0.35), Color(sim.m.teams[team].trim as String)], "", team, Vector2(side * (3.4 + spare * 1.5), STAND_Z + 0.25), false, 0.16, -PI * 0.5)
		c.fig.called = "Coach"
		c.fig.number = team + 3
		_coaches.append(c)
		for k in 2:                                       # both seats are past the door, so it can swing open
			var b := _person("bench", looks[team], sim.m.teams[team].short, team, Vector2(side * (4.2 + k * 0.85), -BENCH_Z), true, 0.0, PI * 0.5)
			b.merge({"idx": -1, "who": -1, "doing": "", "t": 0.0, "sure": false, "pos": b.home, "vel": Vector2.ZERO, "down": 0.0})
			b.hold.visible = false
			_box[team].append(b)
	var clock := _person("coach", [Color(0.08, 0.09, 0.12), Color(0.8, 0.82, 0.85)], "", 0, Vector2(0.0, -BENCH_Z), true, 0.16, PI * 0.5)      # keeps the time
	for team in 2:
		var g := _person("player", looks[team], sim.m.teams[team].short, team, Vector2(0, 11), false, 0.0, PI * 0.5)
		g.t = 0.0
		g.hold.visible = false
		_leaving.append(g)
	clock.fig.called = "Timekeeper"
	clock.fig.number = 7
	_coaches.append(clock)
	refresh(sim)


func _person(role: String, look: Array, short: String, team: int, at: Vector2, sit: bool, y: float, face: float) -> Dictionary:
	var hold := Node3D.new()
	hold.position.y = y
	(self if at.y < 0.0 else _spare).add_child(hold)      # the box and the clock are on the far side
	var f := Figure.new()
	f.shirt = look[0]
	f.trim = look[1]
	f.role = role
	f.team_short = short
	var d := {"fig": f, "hold": hold, "team": team, "home": at, "sit": sit, "face": face}
	return d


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
		var list: Array = sim.m.teams[team].players
		var spare: Array[int] = []
		for k in list.size():
			if not on.has(k) and not sim.m.gone(team, k):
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
var gates: Array[BoxGate] = []            # from the arena


## Which seat is free. The far one first, so the next one in doesn't have to get past anybody. The near one if neither is.
func free_seat(team: int) -> int:
	return 1 if _box[team][1].idx < 0 else 0


func box_seat(team: int, k: int) -> Vector2:
	return _box[team][k].home


## In through the door. at: where they are now.
func go_in(sim: Sim, idx: int, at: Vector2, vel := Vector2.ZERO) -> void:
	var p := sim.runners[idx]
	for old: Dictionary in _box[p.team]:
		if old.idx == idx:
			return
	var s: Dictionary = _box[p.team][free_seat(p.team)]
	s.merge({"idx": idx, "who": p.who, "doing": "in" if at.y > LANE + 0.1 else "along", "t": 0.0, "sure": false, "pos": at, "vel": vel, "down": 0.0, "face": -PI * 0.5}, true)
	_wear(s, sim.m.teams[p.team].players[p.who], sim.m.teams[p.team])


## Every frame: who has to go in or come out, and whatever they're doing in there. Only this moves them, so nothing else pulls at them.
## scene: a cutscene is on, the game stands still.
func tend_box(sim: Sim, bp: Vector3, dt: float, scene: bool) -> void:
	var num: Dictionary = Cutscene.num.box
	for team in 2:
		if not scene:
			for k in sim.m.pens.size():
				var idx := int(sim.m.pens[k].who)
				if sim.m._team_of(idx) == team and idx < sim.runners.size() and sim.runners[idx].out and sim.m._serving(k):
					go_in(sim, idx, Vector2(_side(team) * Rink.BOX_DOOR, -10.9))
		for s: Dictionary in _box[team]:
			if s.idx < 0:
				continue
			s.t += dt
			if not scene and not _still_in(sim, s):
				s.idx = -1
				s.hold.visible = false
				continue
			_in_box(s, bp, dt, num, INF if scene or not s.sure else _time_left(sim, s.idx))


## Sitting there already, though the game only takes them off the ice at the next face-off?
func early(idx: int) -> bool:
	return idx < 10 and _box[idx / 5].any(func(s: Dictionary) -> bool: return s.idx == idx and not s.sure)


func _side(team: int) -> float:
	return -1.0 if team == 0 else 1.0


func _time_left(sim: Sim, idx: int) -> float:
	for o: Dictionary in sim.m.pens:
		if int(o.who) == idx:
			return float(o.t) / maxf(sim.m.clock_rate, 0.1)      # the clock may run faster than real time
	return 0.0


## After the cutscene it takes until the face-off before the game has them in the box too.
func _still_in(sim: Sim, s: Dictionary) -> bool:
	var p := sim.runners[s.idx]
	if p.out and sim.m.pens.any(func(o: Dictionary) -> bool: return int(o.who) == s.idx):
		s.sure = true
		return p.who == s.who
	return not s.sure and s.t < 12.0


func _in_box(s: Dictionary, bp: Vector3, dt: float, num: Dictionary, left: float) -> void:
	var side := _side(s.team)
	var gate: Vector2 = Vector2(side * Rink.BOX_DOOR, LANE)
	var stand: Vector2 = s.home + Vector2(0, STAND)
	var other: Dictionary = _box[s.team][0] if is_same(s, _box[s.team][1]) else _box[s.team][1]
	var with: bool = other.idx >= 0 and other.hold.visible
	var coming: bool = with and other.doing in ["in", "along", "turn", "down"]
	var close: bool = with and absf(s.pos.x - other.pos.x) < 0.85      # getting past somebody: sideways
	var lane := PAST if with else LANE
	if left < float(num.up_before) and s.doing in ["sit", "down"]:
		s.doing = "up"
	match s.doing:
		"in":
			if _walk(s, gate, s.face, num, dt, 0.07):
				s.doing = "along"
		"along":
			if _walk(s, Vector2(stand.x, lane), s.face, num, dt, 0.15, close):
				s.doing = "turn"
		"turn":
			if _walk(s, stand, PI * 0.5, num, dt, 0.04) and absf(angle_difference(s.face, PI * 0.5)) < 0.12:
				s.doing = "down"
		"down", "sit":
			s.down = move_toward(s.down, 1.0, dt / float(num.sit))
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
			if coming:                                 # let them by first
				_walk(s, stand + Vector2(0, -0.12), PI * 0.5, num, dt, 0.0, true)
			elif _walk(s, Vector2(stand.x, lane), PI * 0.5, num, dt, 0.10):
				s.doing = "wait"
		"wait":
			if coming and absf(other.pos.x) < absf(s.home.x) + 0.6:
				_walk(s, stand + Vector2(0, -0.12) if absf(s.pos.x - stand.x) < 0.25 else Vector2(stand.x, lane), PI * 0.5, num, dt, 0.0, close)
			else:
				_walk(s, Vector2(side * WAIT_X, lane), PI * 0.5, num, dt, 0.0, close)
	if s.doing == "in" or s.doing == "along" and absf(s.pos.x) < 3.9 or s.doing == "wait" and left < 0.4:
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
	d.hands = [Vector3(0.10, 0.86, -0.27), Vector3(0.10, 0.86, 0.27)]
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
func update(sim: Sim, bp: Vector3, dt: float, shows := Callable(), scene := false) -> void:
	tend_box(sim, bp, dt, scene)
	_cheer_t -= dt
	_climb(dt)
	if not _todo.is_empty():
		(_todo.pop_front() as Callable).call()
	var all := _all()
	for k in all.size():
		if (k + _turn) % 4 == 0 and all[k].hold.is_visible_in_tree() and (not shows.is_valid() or shows.call(Vector3(all[k].home.x, 0.0, all[k].home.y))):
			_pose(all[k], bp, dt * 4.0)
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
