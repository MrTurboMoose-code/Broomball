extends SceneTree
## Watches a whole game as it's drawn, for things that look wrong: the ball hit by a broom that isn't there, knees and feet bending the wrong way,
## people in each other, in the boards or the nets, and hands that aren't on the broom. No window needed:
## X="--fixed-fps 60" tests/h.sh polish.gd [seconds=45] [seed=1] [show=30]
## With a window, pictures of the worst of one kind: X="--fixed-fps 60" tests/g.sh polish.gd seed=1 pics=ball,knee
var main: Node3D
var secs := 45.0
var sd := 1
var show := 24
var pics: PackedStringArray = []
var only := ""
var n := 0
var count := {}                # what -> how often
var most := {}                 # what -> how bad
var when := {}                 # what -> the frame of the worst
var seen := 0
var past: Array[Dictionary] = []      # the last few pictures: ball and brooms
var due: Array = []
var touches := {}              # how it was touched -> gaps
var knees := {}
var shots: Array[Image] = []
var _ball_v := Vector2.ZERO
var last_pic := {}
const LIMITS := {"ball": 11.0, "knee": 0.10, "foot": 0.10, "legs": 0.90, "body": 1.20, "wall": 0.10, "net": 0.25, "grip": 0.70, "wrist": 0.60, "broom": 0.40, "in ball": 0.60, "own arm": 0.60}      # % of moments (ball: % of touches)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seconds="): secs = float(a.substr(8))
		if a.begins_with("seed="): sd = int(a.substr(5))
		if a.begins_with("show="): show = int(a.substr(5))
		if a.begins_with("pics="): pics = a.substr(5).split(",")
		if a.begins_with("only="): only = a.substr(5)
	main = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_go.call_deferred()


func _go() -> void:
	await process_frame
	seed(sd)
	main.opt.replay = false
	main.begin(main.rules.duplicate(), main.teams[sd % 8], main.teams[(sd + 1) % 8], [], "medium", sd)
	main.mode = "demo"
	var had: int = main.sim.touches
	while n < secs * 60.0:
		await process_frame
		n += 1
		var g: Sim = main.sim
		_remember_picture()
		if g.touches == had: _ball_v = g.ballv2()
		if g.touches != had:
			had = g.touches
			if g.last_by >= 0 and g.last_touch in ["broom", "kick"] and g.m.live():
				var p := g.runners[g.last_by]
				var ac: Actor = main.actors[g.last_by]
				var how := "dive" if p.lying() else "knees" if p.st == Sim.St.KNEES else "swing " + ac.swing if ac.swing != "" and ac.age < ac.last.get("delay", 0.1) + 0.05 else "carrying" if p.has_ball and ac.last.get("has", false) else "taking it" if p.has_ball else "poke or tip"
				var rel := (Vector2(g.bpos.x, g.bpos.z) - p.pos)
				due.append([n + 2, g.last_by, how, g.last_touch, "ball %.2f m off, %.0f deg, %.2f up; before that it went %.0f m/s past them; %s" % [rel.length(), rad_to_deg(absf(p.fwd().angle_to(rel))), g.bpos.y, (_ball_v - p.vel).length(), st_of(ac)]])
		while not due.is_empty() and due[0][0] <= n: _contact(due.pop_front())
		for a: Actor in main.actors + main.keepers + main.officials.people:
			if a.visible and a.seen and not a.last.is_empty(): _look(a)
		if n % 3 == 0: _pairs()
		if pics.size() > 0 and shots.size() >= 24: break
	_report()


func who(a: Actor) -> String: return "goalie" if a.fig.is_goalie else a.fig.role
func st_of(a: Actor) -> String:
	var l := a.last
	var s: String = ["run", "stumble", "down", "dive", "knees", "flung", "boards"][l.st] if not a.fig.is_goalie else "keeper %d" % l.keep.get("st", 0)
	if l.st == 0 and not a.fig.is_goalie: s = "swing " + l.swing if l.swing != "" else "windup" if l.windup > 0.0 else "stand" if (l.vel as Vector2).length() < 1.0 else "run"
	return s + (" getting up" if l.rise else "") + (" vault" if l.has("vault") else "") + (" cheer" if a.fig._cheer > 0.05 else "") + (" slack" if a.fig._slack > 0.5 else "") + (" skid" if a.fig._skid > 0.3 else "")


func tell(kind: String, what: String, by: float, a: Actor) -> void:
	var k := kind + ": " + what
	count[k] = count.get(k, 0) + 1
	if by >= most.get(k, 0.0): most[k] = by; when[k] = n
	if kind in pics and (only == "" or only in what) and n - last_pic.get(a, -99) > 30:
		last_pic[a] = n
		_snap(a, "%s %.2f" % [k, by])


func at(f: Figure, b: String) -> Vector3: return f.transform * (f._now[f._id[b]] as Transform3D).origin


func _remember_picture() -> void:
	var brooms := []
	var boots := []
	for a: Actor in main.actors:
		var f := a.fig
		var h := f.transform * f._head.transform
		brooms.append([h * Vector3(0, 0.10, 0), h * Vector3(0, -0.07, 0)])
		boots.append(at(f, "foot_r"))
	past.append({"ball": main.ball.position, "brooms": brooms, "boots": boots})
	if past.size() > 5: past.pop_front()


func _contact(d: Array) -> void:
	var a: Actor = main.actors[d[1]]
	if not a.seen or not a.visible: return
	var gap := 9.0
	for k in past.size() - 1:
		for t: float in [0.0, 0.25, 0.5, 0.75]:              # and in between: at 90 km/h the ball goes 40 cm from one picture to the next
			var ball: Vector3 = (past[k].ball as Vector3).lerp(past[k + 1].ball, t)
			var one: Array = past[k].brooms[d[1]]; var two: Array = past[k + 1].brooms[d[1]]
			var c := (one[0] as Vector3).lerp(two[0], t); var e := (one[1] as Vector3).lerp(two[1], t)
			var g := ball.distance_to(Geometry3D.get_closest_point_to_segment(ball, c, e)) - 0.08 - 0.05
			if d[3] == "kick": g = minf(g, ball.distance_to((past[k].boots[d[1]] as Vector3).lerp(past[k + 1].boots[d[1]], t)) - 0.20)
			gap = minf(gap, g)
	var how: String = d[2]
	if not touches.has(how): touches[how] = []
	touches[how].append(gap)
	if gap > 0.10 and "say" in OS.get_cmdline_user_args(): print("   miss %.2f  frame %d no %d %s: %s; just before: %s" % [gap, n, d[1], how, d[4], _why(a, d[1])])
	if gap > 0.10: tell("ball", "%s, off the ice %s" % [how, main.sim.bpos.y > 0.35], gap, a)


## How the broom was doing: the gap in each of the last pictures, and whether it knew about the ball.
func _why(a: Actor, no: int) -> String:
	var out := ""
	for k in past.size():
		var b: Array = past[k].brooms[no]
		out += "%.0f " % ((past[k].ball as Vector3).distance_to(Geometry3D.get_closest_point_to_segment(past[k].ball, b[0], b[1])) * 100.0 - 13.0)
	return out + "cm, hold %d" % a.fig._way


func _look(a: Actor) -> void:
	seen += 1
	var f := a.fig
	var st := "%s %s" % [who(a), st_of(a)]
	var hipw := f._spin("pelvis")
	var up: bool = a.last.st in [0, 1] and f._fall <= 0.01 and f._down < 0.1 and f._knees < 0.1 and absf(f._dive) < 0.1 and not a.last.has("vault") and f._sat < 0.1
	for s: String in ["l", "r"]:
		var hip: Vector3 = f._now[f._id["thigh_" + s]].origin
		var knee: Vector3 = f._now[f._id["calf_" + s]].origin
		var foot: Vector3 = f._now[f._id["foot_" + s]].origin
		var line := (foot - hip).normalized()
		var bent := knee - hip - line * (knee - hip).dot(line)
		var turned := f._spin("foot_" + s)
		if up and bent.length() > 0.05:
			var fwd := bent.normalized().dot(hipw.x)
			if fwd < 0.2: tell("knee", "bends %s, %s" % ["backward" if fwd < -0.3 else "sideways", st], bent.length(), a)
		var shin := (knee - foot).normalized()                # a foot points along with its knee, and an ankle only goes so far
		var ankle := rad_to_deg(turned.y.angle_to(shin))
		if ankle > 78.0: tell("foot", "ankle bent, %s" % st, ankle, a)
		var key := str(a.get_instance_id()) + s
		if knees.has(key) and knees[key][1] == n - 1 and (knees[key][2] as Vector2).distance_to(a.last.pos) < 0.5:
			var j: float = f.transform.basis.get_scale().x * knee.distance_to(knees[key][0])
			if j > 0.20: tell("knee", "jumps, %s" % st, j, a)
		knees[key] = [knee, n, a.last.pos]
	# legs in each other
	var ll := [f._now[f._id["thigh_l"]].origin, f._now[f._id["calf_l"]].origin, f._now[f._id["foot_l"]].origin, f._now[f._id["ball_l"]].origin]
	var rr := [f._now[f._id["thigh_r"]].origin, f._now[f._id["calf_r"]].origin, f._now[f._id["foot_r"]].origin, f._now[f._id["ball_r"]].origin]
	for i in range(1, 3):
		for j in range(1, 3):
			var c := Geometry3D.get_closest_points_between_segments(ll[i], ll[i + 1], rr[j], rr[j + 1])
			var d := c[0].distance_to(c[1])
			var least: float = [0, 0.10, 0.075][maxi(i, j)]
			if d < least: tell("legs", "%s in %s, %s" % [["", "shin", "foot"][i], ["", "shin", "foot"][j], st], least - d, a)
	# hands on the broom, wrists
	if f._shaft and f._shaft.visible:
		var t := f._shaft.transform
		var p := t.origin - t.basis.y * 0.5; var q := t.origin + t.basis.y * 0.5
		var through := Figure.through(f.solids(), p, q, -0.02)
		if through[0] > 0.02: tell("broom", "through their %s, %s" % [through[3], st], through[0], a)
		for k in 2:
			var s := "l" if k == 0 else "r"
			var real := s if f._m > 0.0 else ("r" if k == 0 else "l")
			var hold: Dictionary = f._hold[real]
			var h: Transform3D = f._now[f._id["hand_" + real]]
			var turned := h.basis * (f._rest[f._id["hand_" + real]] as Transform3D).basis.inverse()
			var arm: Vector3 = (h.origin - (f._now[f._id["lowerarm_" + real]] as Transform3D).origin).normalized()
			var wr := rad_to_deg(arm.angle_to(turned * (hold.along as Vector3)))
			if wr > 80.0: tell("wrist", "%s hand%s, %s" % ["top" if k == 0 else "low", "" if f._on[k] >= 1.0 else " off the broom", st], wr, a)
			if f._on[k] >= 1.0:
				var palm := h.origin + turned * ((hold.along as Vector3) * (float(hold.grip) * 0.86) + (hold.palm as Vector3) * 0.028)
				var off := palm.distance_to(Geometry3D.get_closest_point_to_segment(palm, p, q))
				if off > 0.06: tell("grip", "%s hand not on the broom, %s" % ["top" if k == 0 else "low", st], off, a)
			else:                                             # a loose arm and their own broom
				var el: Vector3 = f._now[f._id["lowerarm_" + real]].origin
				var c := Geometry3D.get_closest_points_between_segments(el, h.origin, p, q)
				if c[0].distance_to(c[1]) < 0.035: tell("own arm", "broom through the %s arm, %s" % ["top" if k == 0 else "low", st], 0.035 - c[0].distance_to(c[1]), a)
	if a.last.has("vault") or a.last.get("gate", false) or who(a) == "coach" or main.sim.m.frozen(): return
	# boards and nets
	for b: String in ["head", "spine_03", "pelvis", "calf_l", "calf_r", "foot_l", "foot_r", "ball_l", "ball_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r"]:
		var w := at(f, b)
		var e := Rink.edge(Vector2(w.x, w.z))
		if e > 0.0 and e < 1.2: tell("wall", "%s in the boards, %s" % [b.get_slice("_", 0), st], e, a)
	if f._shaft and f._shaft.visible:
		var t := f.transform * f._shaft.transform
		var ends := [t.origin - t.basis.y * 0.5, f.transform * (f._head.transform * Vector3(0, -0.07, 0))]
		for k in 2:
			var e := Rink.edge(Vector2(ends[k].x, ends[k].z))
			if e > 0.03 and e < 1.2: tell("wall", "broom's %s in the boards, %s" % [["end", "head"][k], st], e, a)
		if absf(ends[0].x) > 25.0: _net("broom", ends[0], ends[1], 0.015, st, a)
	if absf(f.position.x) > 25.0:
		for s: String in ["l", "r"]:
			for m: Array in [["thigh_", "calf_", 0.075], ["calf_", "foot_", 0.06], ["lowerarm_", "hand_", 0.045], ["upperarm_", "lowerarm_", 0.05]]:
				_net((m[0] as String).left(-1), at(f, m[0] + s), at(f, m[1] + s), m[2], st, a)
		_net("body", at(f, "pelvis"), at(f, "head"), 0.13, st, a)


## Through the netting, or a post?
func _net(what: String, p: Vector3, q: Vector3, thick: float, st: String, a: Actor) -> void:
	var s := signf(p.x)
	var in_net := func(v: Vector3) -> bool: return Rink._in_goal(v)
	var was: bool = in_net.call(p); var from := p
	for k in range(1, 13):
		var v := p.lerp(q, k / 12.0)
		var now: bool = in_net.call(v)
		if now != was and Rink.through_net(from, v):
			tell("net", "%s through the netting, %s" % [what, st], 1.0 - k / 12.0 if now else k / 12.0, a); return
		was = now; from = v
	for z: float in [-Rink.GOAL_HALF, Rink.GOAL_HALF]:
		var c := Geometry3D.get_closest_points_between_segments(p, q, Vector3(s * Rink.GOAL_X, 0, z), Vector3(s * Rink.GOAL_X, Rink.GOAL_H, z))
		var into := Rink.POST_R + thick - c[0].distance_to(c[1])
		if into > 0.035: tell("net", "%s through a post, %s" % [what, st], into, a); return


## Legs, arms and bodies in somebody else. And the ball in somebody's legs.
func _pairs() -> void:
	var all: Array = (main.actors + main.keepers + main.officials.people).filter(func(a: Actor) -> bool: return a.visible and a.seen and not a.last.is_empty())
	var ball: Vector3 = main.ball.position
	for i in all.size():
		var f: Figure = all[i].fig
		if main.ball.visible and f.position.distance_to(ball) < 1.8 and not f.is_goalie and f.role == "player":
			var at_ball := f.transform.affine_inverse() * ball
			var h := Figure.through(f.solids(), at_ball, at_ball + Vector3(0, 0.001, 0), 0.02)
			if h[0] > 0.0: tell("in ball", "ball in the %s, %s" % [h[3], st_of(all[i])], h[0], all[i])
		for k in range(i + 1, all.size()):
			var o: Figure = all[k].fig
			if f.position.distance_to(o.position) > 2.2: continue
			var into := f.global_transform.affine_inverse() * o.global_transform
			var mine := f.solids()
			var worst := [0.0, "", ""]
			for b: Array in [["thigh_l", "calf_l", 0.075], ["thigh_r", "calf_r", 0.075], ["calf_l", "foot_l", 0.06], ["calf_r", "foot_r", 0.06], ["pelvis", "spine_03", 0.13], ["spine_03", "head", 0.09], ["lowerarm_l", "hand_l", 0.035], ["lowerarm_r", "hand_r", 0.035], ["upperarm_l", "lowerarm_l", 0.045], ["upperarm_r", "lowerarm_r", 0.045]]:
				var h := Figure.through(mine, into * (o._now[o._id[b[0]]] as Transform3D).origin, into * (o._now[o._id[b[1]]] as Transform3D).origin, b[2])
				if h[0] > worst[0]: worst = [h[0], (b[0] as String).get_slice("_", 0), h[3]]
			if worst[0] > 0.05: tell("body", "%s in a %s, %s %s and %s %s" % [worst[1], worst[2], who(all[k]), st_of(all[k]), who(all[i]), st_of(all[i])], worst[0], all[i])


## Everything stands still for one picture from close by.
var _busy := false
func _snap(a: Actor, what: String) -> void:
	if _busy: return
	_busy = true
	var keep: Transform3D = main.cam.global_transform; var fov: float = main.cam.fov
	main.cam.fov = 34.0
	var f := a.fig
	var mid := f.position + Vector3(0, 0.75, 0)
	var side := Vector3(-sin(-f.rotation.y), 0, cos(-f.rotation.y)) * (1.0 if f.position.z < 0.0 else -1.0)
	paused = true
	for v in 2:
		main.cam.look_at_from_position(mid + (side * 3.6 if v == 0 else side.rotated(Vector3.UP, 1.3) * 3.6) + Vector3(0, 0.9, 0), mid)
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
		var s := im.get_height(); im = im.get_region(Rect2i((im.get_width() - s) / 2, 0, s, s)); im.resize(480, 480, Image.INTERPOLATE_LANCZOS)
		shots.append(im)
	print("   picture %d: frame %d  %s" % [shots.size() / 2, n, what])
	main.cam.global_transform = keep; main.cam.fov = fov
	paused = false
	_busy = false


func _report() -> void:
	if shots.size() > 0:
		var sheet := Image.create_empty(480 * 4, 480 * ceili(shots.size() / 4.0), false, Image.FORMAT_RGB8)
		for k in shots.size(): sheet.blit_rect(shots[k], Rect2i(0, 0, 480, 480), Vector2i(k % 4 * 480, k / 4 * 480))
		sheet.save_png("res://shots/polish_%s_%d.png" % ["_".join(pics), sd]); quit(); return
	var ks := count.keys(); ks.sort_custom(func(x: String, y: String) -> bool: return count[x] > count[y])
	for k: String in ks.slice(0, show): print("   %5d  up to %6.2f (frame %d)  %s" % [count[k], most[k], when[k], k])
	for how: String in touches:
		var v: Array = touches[how]; v.sort()
		print("TOUCH %-12s %3d times, middle gap %3.0f cm, one in ten over %3.0f, most %3.0f" % [how, v.size(), v[v.size() / 2] * 100, v[v.size() * 9 / 10] * 100, v[-1] * 100])
	var bad := 0
	var all_touches := 0
	for how: String in touches: all_touches += touches[how].size()
	for kind: String in LIMITS:
		var c := 0
		for k: String in count:
			if k.begins_with(kind + ":"): c += count[k]
		var part := c * 100.0 / maxf(all_touches if kind == "ball" else seen, 1.0) * (3.0 if kind in ["body", "in ball"] else 1.0)
		var ok: bool = part <= LIMITS[kind]
		bad += int(not ok)
		print("%s  %-8s %.2f%%  (%d)" % ["ok  " if ok else "OVER", kind, part, c])
	print("POLISH: ", "ALL PASSED" if bad == 0 else "%d OVER THE LIMIT" % bad); quit(int(bad > 0))
