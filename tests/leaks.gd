extends SceneTree
## Does the ball go through the goalie you see? Fires shots from everywhere and compares the ball's path with the goalie as drawn.
## godot --headless --fixed-fps 60 --path . -s tests/leaks.gd -- [shots=600] [seed=1] [show]
const DEEP := 0.05            # this far into somebody (m) looks like it went through them
const AIR := 0.12             # stopped this far from anything drawn looks like it hit nothing
const NAMES := ["standing", "knees", "dive", "cover", "getting up", "at the post", "feet first"]
var bad := 0


func _initialize() -> void:
	_go.call_deferred()


## Everything drawn, as shapes in the figure's own space.
static func shapes(f: Figure) -> Array:
	var out := f.solids()
	for s: String in ["_l", "_r"]:
		var sh: Vector3 = f._now[f._id["upperarm" + s]].origin; var el: Vector3 = f._now[f._id["lowerarm" + s]].origin; var ha: Vector3 = f._now[f._id["hand" + s]].origin
		out.append(["arm", Transform3D.IDENTITY, sh, el, 0.055, Basis.IDENTITY]); out.append(["arm", Transform3D.IDENTITY, el, ha + (ha - el).normalized() * 0.08, 0.055, Basis.IDENTITY])
	if f._blocker:
		var t := f._blocker.transform; var b := f._blocker.get_aabb()
		var mid := b.get_center(); var up := Vector3(0, b.size.y * 0.5 - 0.07, 0); var wide := Vector3(0, 0, maxf(b.size.z * 0.5 - 0.07, 0.0))
		for w: float in [-1.0, 0.0, 1.0]: out.append(["blocker", Transform3D.IDENTITY, t * (mid - up + wide * w), t * (mid + up + wide * w), 0.05, Basis.IDENTITY])
	out.append(["broom", Transform3D.IDENTITY, f._head_at, f._head_at - f._handle * f._long, 0.02, Basis.IDENTITY]); out.append(["broom", Transform3D.IDENTITY, f._head_at - f._handle * 0.08, f._head_at + f._handle * 0.06, 0.06, Basis.IDENTITY])
	return out


func _go() -> void:
	await process_frame
	var shots := 600; var sd := 1; var show := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="): shots = int(a.substr(6))
		if a.begins_with("seed="): sd = int(a.substr(5))
		show = show or a == "show"
	var rng := RandomNumberGenerator.new(); rng.seed = sd
	var goals := 0; var saves := 0; var through := 0; var air := 0; var how := {}; var st_goal := {}; var st_save := {}; var by := {}; var ways := {}; var deepest := 0.0
	for n in shots:
		var g := Sim.new(Sim.load_balance(), sd * 1000 + n)
		var far := rng.randf_range(2.5, 15.0); var ang := rng.randf_range(-1.1, 1.1)
		var from := Vector2(27.0 - cos(ang) * far, sin(ang) * far * 0.8)
		g.rpos = Vector2(-20, 0); g.bpos = Vector3(from.x, 0.073, from.y); g.bvel = Vector3.ZERO
		var k := Actor.new(Color.RED, Color.WHITE, 30, true); root.add_child(k)
		for t in 45: g.bpos = Vector3(from.x, 0.073, from.y); g.bvel = Vector3.ZERO; step(g, k)
		if g.goalies[0].hold > 0.0 or g.goalies[0].st == Goalie.COVER: k.free(); continue      # close in with nobody there: they already have it
		var to := Vector3(27.0, 0.08 + absf(rng.randfn(0.0, 0.55)) if rng.randf() < 0.75 else 0.08, clampf(rng.randfn(0.0, 0.6), -1.0, 1.0)); to.y = minf(to.y, 1.4)
		g.bvel = g.velocity_to(g.bpos, to, rng.randf_range(12.0, 27.0)); g.last_by = 0; g.last_team = 0; g.last_touch = "broom"; g.shot_away(g.runners[0])
		var worst := 0.0; var part := ""; var when := 0; var end := ""
		for t in 150:
			var was := g.bpos; var v := g.bvel
			var held: int = g.goalies[0].st
			step(g, k)
			var stopped := g.last_touch == "goalie"
			var now := g.bpos if not stopped else was + v / 60.0
			var back := k.fig.global_transform.affine_inverse()
			if absf(now.x - 27.0) < 3.4 and g.goals == 0:
				var a := back * was; var b := back * now
				if k.fig._m < 0.0: a.z = -a.z; b.z = -b.z
				var all := shapes(k.fig)
				if stopped:
					end = "save"
					if Figure.through(all, a, b, 0.073 + AIR)[0] <= 0.0: air += 1; end = "air"
					var hit: Array = Figure.through(all, a, b, 0.073 + 0.03); by[hit[3]] = by.get(hit[3], 0) + 1
					ways[NAMES[g.goalies[0].st]] = ways.get(NAMES[g.goalies[0].st], 0) + 1
					if end == "air":
						var at := "%s z %.1f y %.1f" % [NAMES[held], snappedf(absf(b.z), 0.2), snappedf(b.y, 0.2)]
						st_save[at] = st_save.get(at, 0) + 1
					break
				var d: Array = Figure.through(all, a, b, 0.073)
				if d[0] > worst: worst = d[0]; part = d[3]; when = held
			if g.goals > 0: end = "goal"; break
		if end == "goal":
			goals += 1; deepest = maxf(deepest, worst)
			if worst > DEEP:
				through += 1; var key := "%s, %s, %d cm" % [part, NAMES[when], worst * 100.0]; how[key] = how.get(key, 0) + 1
		elif end != "": saves += 1
		k.free()
	print("SHOTS %d   goals %d (%.0f%% of those on net)   saves %d" % [shots, goals, goals * 100.0 / maxi(goals + saves, 1), saves])
	print("goals that went through the goalie: %d (%.0f%%)  %s" % [through, through * 100.0 / maxi(goals, 1), how])
	print("saves with nothing there: %d (%.0f%%)  %s" % [air, air * 100.0 / maxi(saves, 1), st_save if show else ""])
	print("saved with: %s   while: %s" % [by, ways])
	var ok := through <= goals * 0.12 and deepest < 0.12 and air <= saves * 0.05
	print("LEAKS: ", "ALL PASSED" if ok else "FAILED"); quit(0 if ok else 1)


func step(g: Sim, k: Actor) -> void:
	k.remember_goalie(g.goalies[0])
	g.step(SimInput.new())
	k.show_goalie(g.goalies[0], g.bpos, 1.0, 1.0 / 60.0)
