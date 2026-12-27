extends SceneTree
## A film strip of a goalie: every row is one thing they do, left to right in time. tests/g.sh keeper.gd  -> shots/keeper.png
## Without a window it measures how much they move while waiting, and that nothing jumps.
const ROWS := ["ready", "sidestep", "arm save", "glove save", "drop and up", "block up close", "at the post", "dive and up", "far away"]


func state(row: String, t: float) -> Dictionary:
	var d := {"pos": Vector2.ZERO, "face": 0.0, "vel": Vector2.ZERO, "st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.0, "push": 0.0, "has": false, "side": 1.0,
		"rise": false, "hop": 0.0, "hit": false, "high": null, "look": Vector3(6, 0.1, sin(t * 1.3) * 2.0), "cheer": 0.0, "limb": Vector2.ZERO, "keep": {"st": 0, "way": 0.0, "grab": null, "throw": 9.0}}
	match row:
		"sidestep": d.vel = Vector2(0, 1.8)
		"arm save": d.limb = Vector2(0.55, 0.4) * clampf((t - 0.2) * 9.0, 0.0, 1.0) * clampf((1.0 - t) * 6.0, 0.0, 1.0)
		"drop and up": d.keep = {"st": 0 if t < 0.2 else (1 if t < 0.9 else (4 if t < 1.35 else 0)), "way": 1.0, "grab": null, "throw": 9.0}
		"dive and up": d.keep = {"st": 0 if t < 0.2 else (2 if t < 1.0 else (4 if t < 1.45 else 0)), "way": -1.0, "grab": null, "throw": 9.0}
		"glove save": d.limb = Vector2(-0.6, 0.35) * clampf((t - 0.2) * 9.0, 0.0, 1.0) * clampf((1.0 - t) * 6.0, 0.0, 1.0)
		"block up close":
			var on := clampf((t - 0.25) * 9.0, 0.0, 1.0) * clampf((1.6 - t) * 2.4, 0.0, 1.0)
			d.look = Vector3(2.2, 0.1, sin(t * 2.0)); d.keep = keep(on, {"wide": clampf(t * 4.0, 0.0, 1.0) * clampf((1.8 - t) * 4.0, 0.0, 1.0), "kick": clampf((t - 0.9) * 8.0, 0.0, 1.0) * on})
		"at the post":
			var on := clampf((t - 0.2) * 4.0, 0.0, 1.0) * clampf((1.8 - t) * 4.0, 0.0, 1.0)
			d.look = Vector3(0.6, 0.1, 3.0); d.keep = keep(0.0, {"post": on})
		"far away": d.look = Vector3(45, 0, 3)
	return d


func keep(down: float, more: Dictionary) -> Dictionary:
	var k := {"st": int(down > 0.0), "way": 0.0, "grab": null, "throw": 9.0, "knees": down, "kick": 0.0, "dive": 0.0, "cover": 0.0, "post": 0.0, "wide": 0.0, "alert": 1.0}
	k.merge(more, true)
	return k


func _initialize() -> void:
	_go.call_deferred()


func made(at: Vector3) -> Figure:
	var hold := Node3D.new(); hold.position = at; hold.rotation.y = -PI * 0.5; root.add_child(hold)
	var f := Figure.new(); f.is_goalie = true; f.number = 30; f.called = "Dueck"; f.shirt = Color("#c3282d"); f.trim = Color("#22191a"); f.team_short = "RCR"
	hold.add_child(f)
	return f


func _go() -> void:
	await process_frame
	if DisplayServer.get_name() != "headless":
		var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.62, 0.68, 0.75); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color.WHITE; env.ambient_light_energy = 0.7
		var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
		var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 30, 0); sun.shadow_enabled = true; root.add_child(sun)
		var front := not "back" in OS.get_cmdline_user_args()
		var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 14.6; root.add_child(cam)
		cam.look_at_from_position(Vector3(8.3, 13, 26) if front else Vector3(8.3, 13, -10), Vector3(8.3, 0, 9.6) if front else Vector3(8.3, 0, 9.6)); cam.make_current()
		for r in ROWS.size():
			for c in 8:
				var f := made(Vector3(c * 2.4, 0, r * 2.35))
				var upto := 0.1 + c * 0.25
				var t := 0.0
				while t < upto + 1.5:      # settle first
					f.pose(state(ROWS[r], maxf(t - 1.5, 0.0)), 1.0 / 60.0); t += 1.0 / 60.0
				f.position = Vector3.ZERO
		for k in 10: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://shots/keeper.png")
		quit(); return
	var bad := 0
	for row: String in ROWS:
		var f := made(Vector3.ZERO); var lo := {}; var hi := {}; var was := {}; var jump := 0.0; var jw := ""; var sunk := 0.0
		for k in 60 * 9:
			var t := k / 60.0
			f.pose(state(row, fposmod(t, 2.2) if row not in ["ready", "sidestep", "far away"] else t), 1.0 / 60.0)
			for b: String in ["pelvis", "head", "hand_l", "hand_r", "foot_l", "foot_r"]:
				var p: Vector3 = f._now[f._id[b]].origin
				if k > 60:
					lo[b] = (lo.get(b, p) as Vector3).min(p); hi[b] = (hi.get(b, p) as Vector3).max(p)
					if was[b].distance_to(p) > jump: jump = was[b].distance_to(p); jw = "%s at %.2f" % [b, fposmod(t, 2.2)]
				was[b] = p
			var low := f.lowest()
			for b: String in low: sunk = minf(sunk, low[b])
		var line := "%-12s" % row
		for b: String in lo: line += "  %s %3.0f" % [b, (hi[b] as Vector3).distance_to(lo[b]) * 100.0]
		var ok: bool = jump < 0.32 and sunk > -0.03 and (hi.pelvis - lo.pelvis).length() > 0.02
		bad += int(not ok)
		print("%s  %s cm of movement   biggest step %.0f cm (%s)  into the ice %.1f cm" % ["ok  " if ok else "FAIL", line, jump * 100.0, jw, -sunk * 100.0])
	print("KEEPER: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad)
	quit(int(bad > 0))
