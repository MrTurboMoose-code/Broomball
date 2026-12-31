extends SceneTree
## Twitching while they go down (playtest, R46: "lots of twitching and his legs looked like they were jumping"). Slow motion like in a fight, from bent stances. A twitch = a part that goes one way in one picture and back in the next, or turns that way.
## tests/h.sh limp_twitch.gd
const STILL := {"face": 0.0, "vel": Vector2.ZERO, "st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.1, "push": 0.0, "has": false, "side": 1.0, "rise": false,
	"hop": 0.0, "hit": false, "high": null, "limb": Vector2.ZERO, "look": Vector3(1.0, 1.55, 0)}
const PARTS := ["thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r", "pelvis", "spine_03", "head"]
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	await process_frame
	var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rules.json")).fight; var hops := {}; var turns := {}; var worst := 0.0; var worst_at := ""; var fast := 0.0; var fast_at := ""; var falls := 0
	for nm: String in ["ko_lifted", "ko_spun", "ko_timber", "ko_folds"]:
		for n in 8:
			seed(n * 17 + 5); falls += 1
			var f := Figure.new(); f.person = {"name": "A B", "number": 5 + n, "shoots": "L" if n % 2 else "R", "height": 164 + n * 4, "weight": 60 + n * 7, "body": "f" if n % 3 == 0 else "m"}; f.called = "A B"; f.number = 5 + n; f.team_short = "THR"; f.shirt = Color("c3282d"); root.add_child(f)
			var low := randf(); var sway := Vector2(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3)); var twist := randf_range(-0.6, 0.6); var at := {}; var v := {}; var q := {}; var w := {}
			for k in range(-30, 240):
				var t := k / 60.0; var pace := 1.0 if k < 0 else clampf((Fight.slow(t + 0.05, rules) - Fight.slow(t, rules)) / 0.05, 0.03, 1.0)
				var d := STILL.duplicate(); d.pos = Vector2(-1.0 * (1.0 - exp(-Fight.slow(maxf(t, 0.0), rules) * 3.0)), 0); d.fall = PI; d.spin = 1.0 if n % 4 < 2 else -1.0; d.box = 0.24 + 0.66 * low; d.sway = sway; d.twist = twist; d.hands = [Vector3(0.3, 1.35, -0.13), Vector3(0.2, 1.3, 0.14)]
				if k >= 0: d.merge({"st": 2, "tumble": nm, "out": true, "sway": Vector2.ZERO, "twist": 0.0}, true)
				f.pose(d, pace / 60.0)
				for b: String in PARTS:
					var g: Transform3D = f.global_transform * (f._now[f._id[b]] as Transform3D); var r := g.basis.get_rotation_quaternion()
					if at.has(b):
						var step: Vector3 = g.origin - at[b]; var dq := r * (q[b] as Quaternion).inverse(); dq = dq if dq.w >= 0.0 else -dq; var rot := Vector3(dq.x, dq.y, dq.z) * 2.0
						if k > 1 and v.has(b):
							if step.dot(v[b]) < 0.0 and minf(step.length(), (v[b] as Vector3).length()) > 0.004: hops[b] = hops.get(b, 0) + 1
							if rot.dot(w[b]) < 0.0 and minf(rot.length(), (w[b] as Vector3).length()) > 0.035: turns[b] = turns.get(b, 0) + 1
							var jerk: float = (step - v[b]).length()
							if jerk > worst: worst = jerk; worst_at = "%s %d %s picture %d" % [nm, n, b, k]
							if rot.length() > fast: fast = rot.length(); fast_at = "%s %d %s picture %d" % [nm, n, b, k]
						v[b] = step; w[b] = rot
					at[b] = g.origin; q[b] = r
			f.queue_free()
	var a := 0; for b: String in hops: a += hops[b]
	var c := 0; for b: String in turns: c += turns[b]
	print("back and forth: %.1f a fall %s" % [a / float(falls), hops]); print("turning back and forth: %.1f a fall %s" % [c / float(falls), turns])
	print("biggest change of speed between two pictures: %.1f cm (%s); biggest turn: %.0f degrees (%s)" % [worst * 100, worst_at, rad_to_deg(fast), fast_at])
	var good: bool = a <= falls * 0.5 and c <= falls * 0.5 and worst < 0.06 and rad_to_deg(fast) < 28.0
	print("LIMP TWITCH: ", "ALL PASSED" if good else "FAILED"); quit(int(not good))
