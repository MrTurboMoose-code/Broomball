extends SceneTree
## Does everybody keep their head? Goalies and players through every state, with the ball anywhere: the head has to be in one piece, above the chest and turning like a neck can.
## godot --headless --path . -s tests/heads.gd
const STEP := 1.0 / 60.0
var bad := 0
func _initialize() -> void: _go.call_deferred()
func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)
func _turned(a: Basis, b: Basis) -> float:
	return rad_to_deg(a.get_rotation_quaternion().angle_to(b.get_rotation_quaternion()))
func _go() -> void:
	for goalie: bool in [true, false]:
		var f := Figure.new(); f.is_goalie = goalie; f.number = 1; root.add_child(f)
		await process_frame
		var rng := RandomNumberGenerator.new(); rng.seed = 7
		var worst := [0.0, ""]; var jump := [0.0, ""]; var low := [9.0, ""]; var broken := ""; var was := Basis.IDENTITY; var n := 0; var put := 0
		var states: Array = [0, 1, 2, 3, 4]
		for turn in 160:
			var st: int = states[turn % states.size()]; var slump: float = [0.0, 1.0, rng.randf()][turn / states.size() % 3]; var way := [-1.0, 1.0][rng.randi() % 2] as float
			var look := Vector3(rng.randf_range(-2, 9), rng.randf_range(0, 2.3), rng.randf_range(-5, 5)); var to := Vector3(rng.randf_range(-2, 9), rng.randf_range(0, 2.3), rng.randf_range(-5, 5))
			var limb := Vector2(rng.randf_range(-0.8, 0.8), rng.randf_range(0, 1.6)); var held := rng.randf() < 0.4
			for k in 40:
				var at := look.lerp(to, k / 40.0)
				var d := {"pos": Vector2.ZERO, "face": 0.0, "vel": Vector2.ZERO, "st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.0, "push": 0.0, "has": false, "side": way if goalie else 1.0, "rise": false,
					"hop": 0.0, "hit": false, "high": null, "look": at, "cheer": 0.0, "limb": limb}
				if goalie: d.keep = {"st": st, "way": way, "grab": Vector3(0.5, 0.1, 0.1) if held else null, "throw": 9.0, "slump": slump}
				else: d.merge({"st": st, "fall": limb.x * 3.0, "kind": turn % 6, "dive": turn % 3 == 0, "glum": slump > 0.5}, true)
				f.pose(d, STEP); n += 1
				var tag := "state %d, slump %.1f, held %s, ball at %.1v" % [st, slump, held, at]
				var head: Transform3D = f._now[f._id["head"]]; var hb := f._spin("head"); var chest := f._spin("spine_03")
				for i in f._sent: if not (f._now[i] as Transform3D).is_finite(): broken = tag + " " + f._sk.get_bone_name(i)
				for w: Variant in f._mimic._had.values(): if not is_finite(w): broken = tag + " face"
				var bend := _turned(chest, hb)
				if bend > worst[0]: worst = [bend, tag]
				if put == f.placed and n > 60:      # not when they've been stood up somewhere new
					var moved := _turned(was, hb)
					if moved > jump[0]: jump = [moved, tag]
				was = hb; put = f.placed
				if k > 25 and head.origin.y < low[0]: low = [head.origin.y, tag]
		var who := "goalie" if goalie else "player"
		check("%s: nothing's broken" % who, broken == "", broken)
		check("%s: the neck bends no further than a neck can" % who, worst[0] < 78.0, "%.0f degrees, %s" % worst)
		check("%s: the head never snaps round" % who, jump[0] < 30.0, "%.0f degrees in one frame, %s" % jump)
		check("%s: the head stays above the ice" % who, low[0] > 0.08, "%.2f m, %s" % low)
		f.queue_free()
	print("HEADS: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
