extends SceneTree
## How often a person's shot goes in against a goalie on his own, by level, kind of shot and distance, set up like a real game (playtest, R48).
## godot --headless --path . -s tests/odds.gd -- [level=easy|medium|hard|own] [part=hand|near|far|cross] [n=200] [any number from balance.json=...] [check]      Many at once: tests/odds.sh
const KINDS := {"hand": [["knee", 4.0], ["knee", 5.5], ["knee", 7.5], ["wrist", 5.5]],
	"near": [["wrist", 4.0], ["wrist", 7.0], ["half", 7.0], ["full", 9.0], ["full", 13.0], ["flip", 5.0], ["wrist", 13.0]],
	"far": [["wrist", 19.0], ["half", 19.0], ["full", 19.0], ["golf", 19.0], ["full", 23.0], ["golf", 23.0], ["half", 27.0], ["full", 27.0], ["golf", 27.0], ["golf", 33.0]]}
var bal := Sim.load_balance()
var teams := Teams.load_all()
var skills := Brain.load_skills()
var bad := 0
var trace := false


func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)


func _init() -> void:
	var o := {"level": "medium", "part": "near", "n": "200", "from": "0", "fast": "0"}; var show := false; var checks := false
	for a in OS.get_cmdline_user_args():
		var k := a.get_slice("=", 0); var v := a.get_slice("=", 1)
		if bal.has(k): bal[k] = float(v)
		elif o.has(k): o[k] = v
		elif k == "show": show = true
		elif k == "check": checks = true
	var res := {}
	if o.part == "cross": cross(o.level, int(o.n), int(o.from) if not checks else -1, float(o.fast), checks); quit(int(bad > 0)); return
	if o.part == "ways": ways(o.level, int(o.n), int(o.from)); quit(); return
	for c: Array in KINDS[o.part]:
		var goals := 0; var on := 0; var how := {}
		for s in range(int(o.from), int(o.from) + int(o.n)):
			var r := one(o.level, c[0], c[1], s)
			goals += int(r.goal); on += int(r.goal or r.saved)
			if r.goal: how[r.why] = how.get(r.why, 0) + 1
		res["%s%d" % [c[0], c[1]]] = goals * 100.0 / int(o.n)
		print("ODDS %s %s %.1f  %d %d %d" % [o.level, c[0], c[1], goals, on, int(o.n)])
		if show: print("     ", how)
	if checks:
		if o.part == "far":
			var blue := 0.0; var red := 0.0; var nb := 0; var nr := 0
			for c: Array in KINDS.far:
				if c[1] < 26.0: blue += res["%s%d" % [c[0], c[1]]]; nb += 1
				else: red += res["%s%d" % [c[0], c[1]]]; nr += 1
			check("%s: from outside the blue line about 1 in 200" % o.level, blue / nb <= 1.7, "%.2f%%" % (blue / nb))
			check("%s: from the red line hardly ever" % o.level, red / nr <= 1.6, "%.2f%%" % (red / nr))
		if o.part == "hand":
			var k: float = (res.knee4 + res.knee5 + res.knee7) / 3.0
			check("%s: a hand pass scores sometimes" % o.level, k <= {"easy": 35.0, "medium": 28.0}.get(o.level, 22.0), "%.0f%%, a wrist shot %.0f%%" % [k, res.wrist5])
			var best := 0.0                                  # these four went in every time before (playtest, R48: "I seem to score almost every time")
			for y: Dictionary in [{"far": 3.5, "off": 0.0, "go": 999.0, "corner": 1.0}, {"far": 4.5, "off": 1.5, "go": -90.0, "corner": 1.0}, {"far": 2.5, "off": -1.5, "go": 90.0, "corner": 1.0}, {"far": 6.0, "off": 0.0, "go": 0.0, "corner": 1.0}]:
				var goals := 0
				for s in 40: goals += int(one(o.level, "knee", y.far, s, y).goal)
				best = maxf(best, goals * 2.5); print("      ", y, "  ", goals * 2.5, "%")
			check("%s: and not nearly always, also from the best spots" % o.level, best <= 75.0, "%.0f%%" % best)
	quit(int(bad > 0))


## Every way of doing a hand pass: how far out, how far to the broom's side, running which way, and at which corner.
func ways(level: String, n: int, part: int) -> void:
	var c := -1
	for far: float in [2.5, 3.5, 4.5, 6.0]:
		for off: float in [-1.5, 0.0, 1.5]:
			for go: float in [-90.0, -45.0, 0.0, 45.0, 90.0, 999.0]:
				c += 1
				if part >= 0 and c % 10 != part: continue
				for corner: float in [-1.0, 1.0]:
					var goals := 0
					for s in n: goals += int(one(level, "knee", far, s, {"off": off, "go": go, "corner": corner}).goal)
					print("WAYS %3.0f %s %.1f m out, %.1f m to the broom side, running %s, %s corner" % [goals * 100.0 / n, level, far, off, "nowhere" if go > 900.0 else "%.0f deg" % go, "broom side" if corner > 0.0 else "other"])


## Running across in front of the net, turning back and shooting at the side they came from (playtest, R48: "almost guaranteed goal"). Next to it: the same without turning.
func cross(level: String, n: int, part: int, fast := 0.0, checks := false) -> void:
	var c := -1; var sum := {}; var of := {}
	for how: String in ["spin", "straight", "ahead"]:      # ahead: no turning, and at the corner they are running to
		var spin := how == "spin"; var at := 1.0 if how == "ahead" else -1.0
		for far: float in [2.0, 3.0, 4.5, 6.5]:
			for turn: float in [0.0, 0.8, 1.6, 2.5]:
				for wait: int in ([6, 14, 24] if spin else [0]):
					c += 1
					if part >= 0 and c % 6 != part: continue
					var goals := 0; var st := {}; var off := 0.0; var why := {}
					for s in n:
						var r := one(level, "wrist", far, s, {"off": 0.0, "go": 90.0 if s % 2 else -90.0, "corner": at if s % 2 else -at, "turn": turn, "wait": wait, "spin": spin, "fast": fast})
						goals += int(r.goal); st[r.get("st")] = st.get(r.get("st"), 0) + 1; off += r.get("off", 0.0) / n
						if r.goal: why[r.why.get_slice(" ", 1)] = why.get(r.why.get_slice(" ", 1), 0) + 1
					var key := how + (" 3 m" if far == 3.0 else ""); sum[key] = sum.get(key, 0) + goals; of[key] = of.get(key, 0) + n
					if not checks: print("CROSS %s %.1f %.1f %d  %d %d   goalie %.2f too far over, doing %s, goals %s" % [how, far, turn, wait, goals, n, off, st, why])

	if checks:                                          # it was 50, 50 and 40 in 100 from 3 m
		var spun: float = sum["spin 3 m"] * 100.0 / of["spin 3 m"]; var past: float = sum["ahead 3 m"] * 100.0 / of["ahead 3 m"]
		check("%s: across, turning back and shooting from 3 m is no sure goal" % level, spun <= {"easy": 38.0, "medium": 27.0}.get(level, 16.0), "%.0f%%" % spun)
		check("%s: and running past isn't either" % level, past <= {"easy": 45.0, "medium": 45.0}.get(level, 28.0), "%.0f%%" % past)


func one(level: String, kind: String, far: float, s: int, way := {}) -> Dictionary:
	var rng := RandomNumberGenerator.new(); rng.seed = s * 7919 + 13
	var rules := Match.load_rules()
	var w := Match.create(bal, rules, teams[s % 8], teams[(s * 3 + 1) % 8 if (s * 3 + 1) % 8 != s % 8 else (s + 1) % 8], s * 57 + 3)
	w.human_team = [0]; w.ctrl0 = -1
	w.m.phase = Match.Ph.PLAY; w.m.drawn = true; w.m.since_drop = 5.0; w.dead_t = 0.0; w.touches = 5
	w.m.ease = [1.0, 1.0 if level == "own" else float(skills[level].goalie)]; w.m.close = [{}, {} if level == "own" else skills[level].goalie_close]
	for k in 20 + s % 9: w.rnd()
	var p: Runner = w.runners[s % 5]
	w.set_ctrl(0, p.idx)
	var side := p.att
	for q: Runner in w.runners:
		if q != p and not q.out: q.pos = Vector2(-side * (12.0 + q.idx), -9.0 if q.team == 0 else 9.0); q.vel = Vector2.ZERO
	if kind == "golf": p.golf_style = true
	elif kind == "full" or kind == "half": p.golf_style = false
	# running in or standing, straight in front or off to a side
	var runs := s % 2 == 1; var wide := rng.randf_range(-0.7, 0.7) if far < 15.0 else rng.randf_range(-0.42, 0.42)
	var at := Vector2(Rink.GOAL_X, 0) - Vector2(far, 0).rotated(wide)
	var lead := {"wrist": 0.0, "flip": 0.0, "half": 0.3, "full": 0.55, "golf": 0.85, "knee": 0.7}[kind] as float
	var fast := 5.0 if runs else 0.0
	var to_net := (Vector2(Rink.GOAL_X, 0) - at).normalized()
	p.pos = (at - to_net * fast * lead * (0.75 if kind != "knee" else 0.45)) * Vector2(side, 1.0); p.vel = Vector2(to_net.x * side, to_net.y) * fast; p.face = p.vel.angle() if runs else Vector2(to_net.x * side, to_net.y).angle()
	if not way.is_empty():                             # sides count from their broom: + is the side it's on, looking at the net
		runs = float(way.go) < 900.0
		var v := Vector2(float(way.get("fast", 0.0)) if float(way.get("fast", 0.0)) > 0.0 else 5.0, 0.0).rotated(deg_to_rad(way.go) * p.hand) if runs else Vector2.ZERO
		p.vel = v * side; to_net = Vector2(v.x, v.y * side).normalized() if runs else to_net
		p.pos = Vector2((Rink.GOAL_X - far) * side, float(way.off) * p.hand * side) - p.vel * (0.45 if not way.has("turn") else 0.7); p.face = p.vel.angle() if runs else Vector2(side, 0).angle()
	p.side = p.hand * 0.6
	var b := p.pos + p.fwd() * 0.85 + p.right() * p.hand * 0.4
	w.free_ball(null); w.bpos = Vector3(b.x, 0.073, b.y); w.bvel = Vector3(p.vel.x, 0, p.vel.y)
	w.last_team = 0; w.last_by = p.idx; p._gain(w, "broom"); w.m._zone = side
	w.seen.clear(); w.seen_v.clear()
	for k in 40: w.seen.append(w.bpos); w.seen_v.append(w.bvel)
	var g: Goalie = w.goalies[1]
	var idle: Array[SimInput] = []
	for q: Runner in w.runners: idle.append(SimInput.new())
	# he's where he would be by now
	var sp := g._angle(w, Vector2(w.bpos.x * side, w.bpos.z)); g.pos = Vector2(sp.x * side, sp.y)
	var aim := Vector3(Rink.GOAL_X * side, [0.15, 0.4, 0.9, 1.2][rng.randi() % 4], (0.82 if rng.randf() < 0.5 else -0.82) * rng.randf_range(0.6, 1.05))
	if not way.is_empty(): aim = Vector3(Rink.GOAL_X * side, rng.randf_range(0.12, 0.6), rng.randf_range(0.55, 0.95) * float(way.corner) * p.hand * side)      # nobody is exact
	var out := {"goal": false, "saved": false, "why": ""}
	var start := 12; var hold := int(lead * 60.0) if kind != "knee" else rng.randi_range(36, 56)
	var goes := signf(p.vel.y)
	if way.has("turn"): start = 999
	var st := -1; var seen_it := ""; var since := 0
	for k in 330:
		var i := SimInput.new(); i.side = p.hand; i.has_point = true; i.point = aim; i.aim = Vector2(side, aim.z)
		if runs and k < start + hold: i.move = Vector2(to_net.x * side, to_net.y)
		if way.has("turn"):
			i.sprint = float(way.fast) > 6.0 and start == 999
			if start == 999 and p.pos.y * goes >= float(way.turn): start = k + int(way.wait)      # past there: round they go
			if start < 999 and way.spin: i.move = Vector2(0, -goes)
			i.has_point = k >= start; i.aim = Vector2(side, aim.z) if k >= start else i.move
			if k == start: out.st = g.st; out.off = (g.pos.y - g._angle(w, Vector2(w.bpos.x * side, w.bpos.z)).y) * goes
		match kind:
			"wrist": i.wrist = k == start
			"flip": i.flip_power = 0.4 if k == start else -1.0
			"knee": i.knee = k >= start and k < start + hold
			_: i.windup = k >= start and k < start + hold; i.release_shot = k == start + hold
		if w.bpos.x * side < g.pos.x * side:
			st = g.st
			if trace and w.bpos.x * side > 19.0 and k % (3 if kind != "knee" else 4) == 0: seen_it += "\n   x %.1f y %.2f z %+.2f v %.0f,%.1f | st %d x %.1f z %+.2f knees %.1f limb %.2f,%.2f read %+.2f,%+.2f react %.2f" % [w.bpos.x * side, w.bpos.y, w.bpos.z, w.bvel.length(), w.bvel.y, g.st, g.pos.x * side, g.pos.y, g.knees, g.limb.x, g.limb.y, w.shot_read.x, w.shot_read.y, w.shot_react] + (" | %d x %.1f z %+.2f k %.2f %s" % [p.st, p.pos.x * side, p.pos.y, p.st_t, "struck" if p.knee_struck else ""] if kind == "knee" else "")
		w.step([i], idle)
		for e: Dictionary in w.events:
			if e.type == "goal": out.goal = true; out.why = "st %d %s %.1f high" % [st, "after a save" if out.saved else "clean", snappedf(w.bpos.y, 0.5)]
			if e.type == "save": out.saved = true
		since += int(out.saved)
		if out.goal or since > 50 or w.dead_t > 0.0 or k > start + hold + 20 and w.held(): break
	out.log = seen_it
	return out
