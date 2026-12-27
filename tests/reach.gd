extends SceneTree
## Can the broom get to the ball everywhere the game lets somebody touch it? A map of the gap (cm) for a ball held at each spot round one player, once they've had half a second.
## The furthest corners behind them stay a hand short: they would have to turn round. tests/h.sh reach.gd [show]
const STILL := {"vel": Vector2.ZERO, "st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.1, "push": 0.0, "has": true, "side": 1.0, "rise": false, "hop": 0.0, "hit": false, "high": null, "limb": Vector2.ZERO, "look": Vector3(1, 0.1, 0), "meets": true}
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	var bad := 0; var all := 0
	var speeds := [0.0, 5.0]; var show := "show" in OS.get_cmdline_user_args()
	for speed: float in speeds:
		for hand: String in ["R", "L"]:
			if show: print("speed %.0f, shoots %s     off by (degrees, + is to the right):" % [speed, hand])
			for far: float in [0.5, 0.8, 1.1, 1.3, 1.5, 1.7]:
				var line := "  %.1f m: " % far
				for deg in range(-150, 181, 30):
					var way := Vector2.from_angle(deg_to_rad(deg)) * far
					if way.distance_to(Vector2(0.6, 0)) > 1.12 and way.length() > 1.33: line += "    ."; continue
					var f := Figure.new(); f.person = {"shoots": hand, "height": 178, "weight": 80}; root.add_child(f)
					var d := STILL.duplicate(); d.face = 0.0; d.vel = Vector2(speed, 0); d.ball = Vector3(way.x, 0.073, way.y); d.look = d.ball
					var gap := 0.0; var pos := Vector2(-10, 0)
					for k in 60:
						pos += d.vel / 60.0; d.pos = pos; f.pose(d, 1.0 / 60.0)
						if k >= 48: gap += f.touch_gap / 12.0
					line += " %4.0f" % (gap * 100.0); all += 1; bad += int(gap > 0.12)
					f.queue_free()
				if show: print(line)
			await process_frame
	print("%s  spots the broom can't get to: %d of %d" % ["ok  " if bad * 6 < all else "FAIL", bad, all])
	print("REACH: ", "ALL PASSED" if bad * 6 < all else "FAILED"); quit(int(bad * 6 >= all))
