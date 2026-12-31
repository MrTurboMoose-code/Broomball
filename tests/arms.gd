extends SceneTree
## Watches every arm through a real game and counts poses a person couldn't do, and jumps. No window needed:
## godot --headless --fixed-fps 60 --path . -s tests/arms.gd -- --no-settings [seconds=40] [seed=5]
var main: Node3D
var secs := 40.0
var sd := 5
var n := 0
var was := {}
var bad := {}
var seen := {}
var worst := {}
var where := {}
var deep := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seconds="): secs = float(a.substr(8))
		if a.begins_with("seed="): sd = int(a.substr(5))
	main = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_go.call_deferred()


func _go() -> void:
	await process_frame
	main.opt.replay = false
	main.begin(main.rules.duplicate(), main.teams[sd % 8], main.teams[(sd + 1) % 8], [], "medium", sd)
	main.mode = "demo"
	while n < secs * 60.0:
		await process_frame
		n += 1
		var g: Sim = main.sim
		for a: Actor in main.actors: _look(a, "player", g.dead_t > 0.0 or not g.m.live())
		for a: Actor in main.keepers: _look(a, "goalie", g.dead_t > 0.0 or not g.m.live())
		if n % 3 == 0:
			for a: Actor in main.actors: _broom(a, "player"); _ice(a, "player")
			for a: Actor in main.keepers: _broom(a, "goalie"); _ice(a, "goalie")
		for a: Actor in main.officials.people: _look(a, "ref", g.dead_t > 0.0 or not g.m.live())
	var fails := 0
	for who: String in ["player", "goalie", "ref"]:
		var t: float = seen.get(who, 1)
		var line := "%-7s" % who
		for k: String in ["elbow_back", "hand_back", "elbow_up", "elbow_jump", "hand_jump", "stretched", "in_body", "broom", "others", "ice"]:
			var part: float = bad.get(who + k, 0) * (600.0 if k in ["broom", "others", "ice"] else 100.0) / t
			var most: float = {"elbow_jump": 0.25, "hand_jump": 0.15, "stretched": 1.5, "in_body": 1.0, "broom": 0.5, "others": 0.5, "ice": 0.3}.get(k, 0.3)
			if who == "ref" and k in ["elbow_jump", "hand_jump"]: most += 0.10      # every signal is a quick arm, so it goes by how many whistles that game has: 0.05 to 0.28 over eight games, with the same code
			line += "  %s %.2f%%" % [k, part]
			if part > most: fails += 1
		print(line, "   worst elbow jump %.2f m, hand %.2f m" % [worst.get(who + "e", 0.0), worst.get(who + "h", 0.0)], "  elbow furthest back %.2f" % deep.get(who + "elbow", 0.0), "   in: ", worst.get(who + "why", ""))
	var ks := where.keys(); ks.sort_custom(func(x: String, y: String) -> bool: return where[x] > where[y])
	for k: String in ks.slice(0, 16): print("      in body: %4d  %s%s" % [where[k], k, "  up to %.0f cm" % (deep[k] * 100.0) if deep.has(k) else ""])
	print("ARMS: ", "ALL PASSED" if fails == 0 else "%d OVER THE LIMIT" % fails)
	quit(1 if fails > 0 else 0)


func _look(a: Actor, who: String, _stopped: bool) -> void:
	if not a.visible or a.last.is_empty(): return
	var f := a.fig
	var chest := f._spin("spine_03")
	for s: String in ["l", "r"]:
		var sg := -1.0 if s == "l" else 1.0
		var sh: Vector3 = f._now[f._id["upperarm_" + s]].origin
		var el: Vector3 = chest.inverse() * (f._now[f._id["lowerarm_" + s]].origin - sh)
		var ha: Vector3 = chest.inverse() * (f._now[f._id["hand_" + s]].origin - sh)
		seen[who] = seen.get(who, 0) + 1
		var tell := func(k: String) -> void: bad[who + k] = bad.get(who + k, 0) + 1
		if el.x < -0.24:
			tell.call("elbow_back"); deep[who + "elbow"] = maxf(deep.get(who + "elbow", 0.0), -el.x)
		#                                   # elbow well behind the shoulder
		if ha.x < (-0.06 if f._way == 0 else -0.12) and ha.y > -0.45 and not a.last.st in [2, 3]:                     # hand behind the back
			tell.call("hand_back")
			var hb := "%s %s HAND BEHIND, %s, turned %.0f, %s%s%s, st %s" % [who, "top" if s == "l" else "low", ["both", "one hand", "reaching"][f._way], snappedf(rad_to_deg(f._open), 30.0), "has it" if a.last.has else "about to" if a.last.get("meets", false) else "no ball", " jab" if a.last.get("jab", false) else "", (" swing " + a.last.swing) if a.last.swing != "" else " windup" if a.last.windup > 0.0 else "", a.last.st]
			where[hb] = where.get(hb, 0) + 1; deep[hb] = maxf(deep.get(hb, 0.0), -ha.x)
		if el.y > 0.10 and ha.y < 0.0: tell.call("elbow_up")                         # elbow over the shoulder, hand below
		if ha.length() > (f._uarm + f._farm) * 1.02: tell.call("stretched")          # arm pulled longer than it is
		var part := _inside(f, s)                                                    # arm through the chest, belly or a thigh
		if part != "":
			tell.call("in_body")
			var how := "%s %s arm (%s) in %s, st %s, %s, ball %s" % [who, "top" if s == "l" else "low", ["both", "one hand", "reaching"][f._way], part, a.last.st, "swing " + a.last.swing if a.last.swing != "" else ("windup" if a.last.windup > 0.0 else ("run" if a.last.vel.length() > 2.0 else "stand") + (" cheering" if f._cheer > 0.05 else "") + (" bent" if f._lean.x > 0.3 else "") + (" cleared" if a.last.get("high") != null else "")), a.last.ball != null]
			where[how] = where.get(how, 0) + 1
		var key := str(a.get_instance_id()) + s
		if was.has(key) and was[key][2] == n - 1:
			var je: float = el.distance_to(was[key][0]); var jh: float = ha.distance_to(was[key][1])
			if je > 0.13:
				tell.call("elbow_jump")
				var jw := "%s %s ELBOW JUMP, st %s, %s%s%s, ball %s" % [who, "top" if s == "l" else "low", a.last.st, ("swing " + a.last.swing) if a.last.swing != "" else "windup" if a.last.windup > 0.0 else "none", " rising" if a.last.rise else "", " cleared" if a.last.get("high") != null else "", a.last.ball != null]
				where[jw] = where.get(jw, 0) + 1; deep[jw] = maxf(deep.get(jw, 0.0), je)
			if jh > 0.22: tell.call("hand_jump")
			if je > worst.get(who + "e", 0.0): worst[who + "e"] = je; worst[who + "why"] = "%s st %s windup %.2f golf %s has %s" % [a.last.swing, a.last.st, a.last.windup, a.last.golf, a.last.has]
			worst[who + "h"] = maxf(worst.get(who + "h", 0.0), jh)
		was[key] = [el, ha, n]


## Is the forearm or hand inside the clothes by more than 3 cm? The shapes are measured from the real model.
func _inside(f: Figure, s: String) -> String:
	var el: Vector3 = f._now[f._id["lowerarm_" + s]].origin
	var ha: Vector3 = f._now[f._id["hand_" + s]].origin
	return Figure.through(f.solids(), el.lerp(ha, 0.35), ha, -0.03)[3]


## The broom handle: through their own body, or through someone else's?
func _broom(a: Actor, who: String) -> void:
	var f := a.fig
	if f._shaft == null or not a.visible or a.last.is_empty(): return
	var t := f._shaft.transform
	var p := t.origin - t.basis.y * 0.5; var q := t.origin + t.basis.y * 0.5
	var hit := Figure.through(f.solids(), p, q, -0.015)
	if hit[0] > 0.0:
		bad[who + "broom"] = bad.get(who + "broom", 0) + 1
		var l := a.last
		var how := "%s broom in %s, st %s, %s, ball %s, %s end" % [who, hit[3], l.st, ("swing " + l.swing) if l.swing != "" else ("golf" if l.golf else "windup") if l.windup > 0.0 else ("run" if l.vel.length() > 2.0 else "stand"), l.ball != null, "top" if hit[2] < 0.3 else "low"]
		where[how] = where.get(how, 0) + 1; deep[how] = maxf(deep.get(how, 0.0), hit[0])
	for b: Actor in main.actors + main.keepers + main.officials.people:
		if b == a or not b.visible or b.last.is_empty() or b.fig.global_position.distance_to(f.global_position) > 2.2: continue
		var into := b.fig.global_transform.affine_inverse() * f.global_transform
		var h := Figure.through(b.fig.solids(), into * p, into * q, -0.03)
		if h[0] > 0.0:
			bad[who + "others"] = bad.get(who + "others", 0) + 1
			var how := "%s broom in SOMEONE ELSE'S %s, st %s, their st %s, ball %s" % [who, h[3], a.last.st, b.last.st, a.last.ball != null]
			where[how] = where.get(how, 0) + 1; deep[how] = maxf(deep.get(how, 0.0), h[0])


## How far does any part go under the ice?
func _ice(a: Actor, who: String) -> void:
	if not a.visible or a.last.is_empty(): return
	var low := a.fig.lowest()
	var most := 0.0; var part := ""
	for k: String in low:
		if -low[k] > most: most = -low[k]; part = k
	if most > 0.025:
		bad[who + "ice"] = bad.get(who + "ice", 0) + 1
		var how := "%s %s UNDER THE ICE, st %s%s" % [who, part, a.last.st, " getting up" if a.last.rise else ""]
		where[how] = where.get(how, 0) + 1; deep[how] = maxf(deep.get(how, 0.0), most)
