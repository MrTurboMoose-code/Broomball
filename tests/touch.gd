extends SceneTree
## Does anything go through anything? Watches a real game and measures brooms, arms, legs and bodies against the boards, the nets, their owner and everybody else.
## godot --headless --fixed-fps 60 --path . -s tests/touch.gd -- --no-settings [seconds=40] [seed=5] [show] [tight]
## tight: keeps dropping people right against the boards, the nets and each other
var main: Node3D
var secs := 40.0
var sd := 5
var seen := 0
var n := 0
var count := {}
var deep := {}
var most := {}
var how := {}
const SLACK := 0.03
## the most often each may happen, in percent of the people looked at
const LIMIT := {"broom in boards": 0.3, "broom in net": 0.3, "arm in boards": 0.3, "arm in net": 0.3, "leg in boards": 0.3, "leg in net": 0.3, "body in boards": 0.3, "arm in someone": 0.5, "leg in someone": 0.5, "body in body": 0.5, "leg in own leg": 0.5, "broom in someone": 0.5, "broom in own body": 0.5}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seconds="): secs = float(a.substr(8))
		if a.begins_with("seed="): sd = int(a.substr(5))
	main = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_go.call_deferred()


func note(what: String, by: float, a: Actor, more := "") -> void:
	if by <= SLACK: return
	count[what] = count.get(what, 0) + 1
	deep[what] = maxf(deep.get(what, 0.0), by)
	var l := a.last
	var k := "%s, %s st %s %s%s" % [what, a.fig.role, l.st, ("swing " + str(l.swing)) if l.swing != "" else "windup" if l.windup > 0.0 else "ball" if l.ball != null else "", " " + more]
	how[k] = how.get(k, 0) + 1
	most[k] = maxf(most.get(k, 0.0), by)


func at(f: Figure, b: String) -> Vector3:
	return f.global_transform * f._now[f._id[b]].origin


## [name, from, to, radius] in the world
func limbs(f: Figure) -> Array:
	var out := []
	for s: String in ["_l", "_r"]:
		out.append(["arm", at(f, "upperarm" + s), at(f, "lowerarm" + s), 0.05])
		out.append(["arm", at(f, "lowerarm" + s), at(f, "hand" + s), 0.045])
		out.append(["leg", at(f, "thigh" + s), at(f, "calf" + s), 0.08])
		out.append(["leg", at(f, "calf" + s), at(f, "foot" + s), 0.06])
	return out


## how far past the boards or the glass a point is
func out_by(p: Vector3, r: float) -> float:
	return Rink.edge(Vector2(p.x, p.z)) + r if p.y < Rink.GLASS_TOP else -1.0


## how deep something straight goes through the sides, back or top of a net: 0 if it doesn't cross any. In through the mouth is fine.
func net_by(a: Vector3, b: Vector3) -> float:
	var worst := 0.0
	for s: float in [-1.0, 1.0]:
		var p := Vector3(a.x * s - Rink.GOAL_X, a.y, a.z); var q := Vector3(b.x * s - Rink.GOAL_X, b.y, b.z)
		if maxf(p.x, q.x) < 0.0 or minf(p.x, q.x) > 1.0 or minf(absf(p.z), absf(q.z)) > 1.05 or minf(p.y, q.y) > 1.5: continue
		var d := q - p
		for wall: Array in [[2, 1.05], [2, -1.05], [0, 1.0], [1, 1.5]]:
			var ax: int = wall[0]
			if absf(d[ax]) < 0.0001: continue
			var t: float = (wall[1] - p[ax]) / d[ax]
			if t <= 0.0 or t >= 1.0: continue
			var c := p + d * t
			if c.x > 0.02 and c.x < 1.01 and absf(c.z) < 1.06 and c.y < 1.51 and c.y > 0.0:
				worst = maxf(worst, minf(t, 1.0 - t) * d.length())
	return worst


func _go() -> void:
	await process_frame
	main.opt.replay = false
	main.begin(main.rules.duplicate(), main.teams[sd % 8], main.teams[(sd + 1) % 8], [], "medium", sd)
	main.mode = "demo"
	var tight := "tight" in OS.get_cmdline_user_args()
	var rng := RandomNumberGenerator.new(); rng.seed = sd
	var since := 0
	while n < secs * 60.0:
		if tight and n % 60 == 0 and main.sim.m.live(): _squeeze(rng); since = 0
		await process_frame
		n += 1
		since += 1
		if n % 3 or (tight and since < 12): continue          # a moment to settle after being dropped somewhere
		var all: Array = []
		for a: Actor in main.actors + main.keepers + main.officials.people:
			if a.visible and not a.last.is_empty() and Rink.edge(a.last.pos) < 0.3 and (a.fig.role != "player" or a.fig.is_goalie or not main.sim.runners[main.actors.find(a)].out): all.append(a)
		for a: Actor in all: _check(a, all)
	var bad := 0
	print("%d people looked at" % seen)
	for k: String in LIMIT:
		var part: float = 100.0 * count.get(k, 0) / maxf(seen, 1)
		var most_ok: float = LIMIT[k] * (1.6 if tight else 1.0)           # squeezed in on purpose: a bit more is fair
		bad += int(part > most_ok)
		print("%s  %-18s %.2f%%   deepest %.0f cm" % ["ok  " if part <= most_ok else "FAIL", k, part, deep.get(k, 0.0) * 100.0])
	var ks := how.keys(); ks.sort_custom(func(x: String, y: String) -> bool: return how[x] > how[y])
	for k: String in ks.slice(0, 24 if "show" in OS.get_cmdline_user_args() else 5): print("      %4d  %s  up to %.0f cm" % [how[k], k, most[k] * 100.0])
	print("TOUCH: ", "ALL PASSED" if bad == 0 else "%d OVER THE LIMIT" % bad)
	quit(int(bad > 0))


func _squeeze(rng: RandomNumberGenerator) -> void:
	var g: Sim = main.sim
	for p: Runner in g.runners:
		if p.out or p.st != Sim.St.RUN: continue
		var out := Vector2.ZERO
		match p.idx % 5:
			0, 1:                                      # against the boards or in a corner
				p.pos = Vector2(rng.randf_range(-29, 29), 12.1 * (1 if rng.randf() < 0.5 else -1)); out = Rink.edge_normal(p.pos)
				if rng.randf() < 0.4: p.pos = Vector2(signf(p.pos.x) * 27.2, signf(p.pos.y) * 9.8); out = Rink.edge_normal(p.pos)
			2, 3:                                      # behind or beside a net
				var s := 1.0 if p.team == 0 else -1.0
				if rng.randf() < 0.5: p.pos = Vector2(s * 28.4, rng.randf_range(-1, 1)); out = Vector2(-s, 0)
				else: p.pos = Vector2(s * rng.randf_range(27.0, 28.0), 1.45); out = Vector2(0, -1)
			4:                                         # two of them face to face
				p.pos = Vector2(5 + p.team * 0.7, 3); out = Vector2(1 - 2 * p.team, 0)
		p.face = out.angle() + rng.randf_range(-1.2, 1.2)
		p.vel = Vector2.from_angle(p.face) * rng.randf_range(0, 3)


func _check(a: Actor, all: Array) -> void:
	seen += 1
	var f := a.fig
	var mine := limbs(f)
	var walls := {"arm": 0.0, "leg": 0.0}; var nets := {"arm": 0.0, "leg": 0.0}
	for l: Array in mine:
		walls[l[0]] = maxf(walls[l[0]], maxf(out_by(l[1], l[3]), out_by(l[2], l[3])))
		nets[l[0]] = maxf(nets[l[0]], net_by(l[1], l[2]))
	for k: String in walls: note(k + " in boards", walls[k], a); note(k + " in net", nets[k], a)
	note("body in boards", maxf(out_by(at(f, "spine_03"), 0.15), maxf(out_by(at(f, "pelvis"), 0.15), out_by(at(f, "head"), 0.1))), a)
	# one leg through the other
	var legs := mine.filter(func(l: Array) -> bool: return l[0] == "leg")
	var cross := 0.0
	for x in 2:
		for y in range(2, 4):
			var c := Geometry3D.get_closest_points_between_segments(legs[x][1].lerp(legs[x][2], 0.4), legs[x][2], legs[y][1].lerp(legs[y][2], 0.4), legs[y][2])
			cross = maxf(cross, 0.12 - c[0].distance_to(c[1]))
	note("leg in own leg", cross, a)
	var p := Vector3.ZERO; var q := Vector3.ZERO
	if f._shaft:
		var t := f._shaft.global_transform
		p = t.origin - t.basis.y * 0.5; q = t.origin + t.basis.y * 0.5
		if f._head: q = f._head.global_position
		note("broom in boards", maxf(out_by(p, 0.0), out_by(q, 0.0)), a, "butt" if out_by(p, 0.0) > out_by(q, 0.0) else "head")
		note("broom in net", net_by(p, q), a)
		var into := f.global_transform.affine_inverse()
		note("broom in own body", Figure.through(f.solids(), into * p, into * q, -0.0)[0], a)
	for b: Actor in all:
		if b == a or b.fig.global_position.distance_to(f.global_position) > 2.4: continue
		var into := b.fig.global_transform.affine_inverse()
		var them := b.fig.solids()
		var w := {"arm": [0.0, ""], "leg": [0.0, ""]}
		for l: Array in mine:
			var h := Figure.through(them, into * l[1], into * l[2], l[3] - 0.03)
			if h[0] > w[l[0]][0]: w[l[0]] = [h[0], h[3]]
		for k: String in w: note(k + " in someone", w[k][0], a, "%s, their st %s" % [w[k][1], b.last.st])
		note("body in body", Figure.through(them, into * at(f, "pelvis"), into * at(f, "spine_03"), 0.13)[0], a, "their st %s" % b.last.st)
		if f._shaft: note("broom in someone", Figure.through(them, into * p, into * q, 0.0)[0], a, "their st %s" % b.last.st)
