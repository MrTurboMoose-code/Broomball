extends SceneTree
## Real shots at a goalie, filmed from in front: every row is one shot, left to right in time around the save. tests/g.sh saves.gd [step=5] [seed=1] [dives]  -> shots/saves.png   dives = only dives and slides, feet first
## Without a window it measures how lively the goalie is: how far the hands and feet go, in shots and after saves, and that nothing jumps or sinks into the ice.
const SHOTS: Array = [["high, glove side", 0.60, 1.25], ["high, broom side", -0.60, 1.25], ["middle", -0.35, 0.95], ["low corner", 0.92, 0.12], ["other low corner", -0.92, 0.12], ["low, near him", 0.35, 0.10], ["far post", 1.0, 0.45], ["other far post", -1.0, 0.45]]
const COLS := 9
var bad := 0


func check(what: String, ok: bool, more := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, more]); bad += int(not ok)


func _initialize() -> void: _go.call_deferred()


## Goes on with the same shot until the goalie gets it. Returns the moments, one for each tick: {g: the goalie's picture, b: the ball, hit: ticks since the save}
func film(k: Actor, shot: Array, sd: int, speed: float) -> Array:
	var g := Sim.new(Sim.load_balance(), sd); var from := Vector2(16.5, float(shot[1]) * -2.0); var out := []; var hit := -1
	g.rpos = Vector2(-20, 0)
	var goalie := g.goalies[0]
	for t in 200:
		k.remember_goalie(goalie)
		if t < 50: g.bpos = Vector3(from.x, 0.073, from.y); g.bvel = Vector3.ZERO
		if t == 50:
			g.bvel = g.velocity_to(g.bpos, Vector3(27.0, shot[2], shot[1]), speed); g.last_by = 0; g.last_team = 0; g.last_touch = "broom"; g.shot_away(g.runners[0])
		g.step(SimInput.new())
		if k.has_method("saves"): k.call("saves", g.events, goalie, g.bpos)
		if t > 50 and hit < 0 and g.last_touch == "goalie": hit = t
		out.append({"g": k.picture_goalie(goalie, g.bpos, 1.0), "b": g.bpos, "hit": t - hit if hit >= 0 else -99})
		if g.goals > 0 or hit >= 0 and t > hit + 75: break
	return out


## The first try of this shot that ends in a save, made that way if it matters.
func saved(k: Actor, shot: Array, sd: int, how := -1) -> Array:
	for n in 30 if how < 0 else 120:
		var f := film(k, shot, sd * 100 + n, 17.0 + n % 5)
		if f.back().hit > 0 and (how < 0 or f.any(func(m: Dictionary) -> bool: return m.hit == 0 and m.g.keep.st == how)): return f
	return []


func _go() -> void:
	await process_frame
	var step := 5; var sd := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("step="): step = int(a.substr(5))
		if a.begins_with("seed="): sd = int(a.substr(5))
	var k := Actor.new(Color("#c3282d"), Color("#22191a"), 30, true); root.add_child(k); k.fig.team_short = "RCR"; k.push_t = 9.0      # not in the middle of a throw
	if DisplayServer.get_name() == "headless": measure(k); return
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.62, 0.68, 0.76)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.85, 0.9, 1); e.environment.ambient_light_energy = 0.6; root.add_child(e)
	var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-50, -40, 0); s.light_energy = 1.4; s.shadow_enabled = true; root.add_child(s)
	Shapes.add(k, Shapes.box(Vector3(14, 0.02, 14)), Shapes.mat(Color(0.85, 0.89, 0.93), 0.3), Vector3(26, -0.01, 0))
	for z: float in [-1.0, 1.0]: Shapes.add(k, Shapes.box(Vector3(0.06, 1.4, 0.06)), Shapes.mat(Color(0.8, 0.1, 0.1), 0.5), Vector3(27.0, 0.7, z * 1.05))
	Shapes.add(k, Shapes.box(Vector3(0.06, 0.06, 2.1)), Shapes.mat(Color(0.8, 0.1, 0.1), 0.5), Vector3(27.0, 1.4, 0))
	var ball := Shapes.add(k, Shapes.ball(0.08), Shapes.mat(Color(1.0, 0.45, 0.1), 0.6))
	var cam := Camera3D.new(); cam.fov = 26; root.add_child(cam); cam.make_current(); cam.look_at_from_position(Vector3(20.3, 1.9, 1.6), Vector3(26.4, 0.72, 0))
	var w := 300; var h := 230; var sheet := Image.create(COLS * w, SHOTS.size() * h, false, Image.FORMAT_RGB8)
	for r in SHOTS.size():
		var dives := "dives" in OS.get_cmdline_user_args()
		var f := saved(k, SHOTS[r] if not dives else SHOTS[3 + r % 2], sd + (r / 4) * 3, -1 if not dives else [Goalie.DIVE, Goalie.DIVE, Goalie.STACK, Goalie.STACK][r % 4]); var at := 0
		if f.is_empty(): print("never saved: ", SHOTS[r][0]); continue
		for n in f.size(): if f[n].hit == 0: at = n
		var c := 0; k.fig._start_over()
		for n in f.size():
			k.fig.pose(f[n].g, 1.0 / 60.0); ball.position = f[n].b
			if c < COLS and n == at + (c - 3) * step:
				await process_frame; await RenderingServer.frame_post_draw
				var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); var q := im.get_height(); var wide := q * w / h; im = im.get_region(Rect2i((im.get_width() - wide) / 2, 0, wide, q)); im.resize(w, h, Image.INTERPOLATE_LANCZOS)
				sheet.blit_rect(im, Rect2i(0, 0, w, h), Vector2i(c * w, r * h)); c += 1
	sheet.save_png("res://shots/saves.png"); quit()


func measure(k: Actor) -> void:
	var far_sum := 0.0
	for shot: Array in SHOTS:
		var most := {"hand_l": 0.0, "hand_r": 0.0, "foot_l": 0.0, "foot_r": 0.0}; var after := 0.0; var jump := 0.0; var jump_at := ""; var sunk := 0.0; var count := 0
		for sd in 4:
			var f := saved(k, shot, sd + 1)
			if f.is_empty(): continue
			count += 1; k.fig._start_over(); var was := {}
			for m: Dictionary in f:
				k.fig.pose(m.g, 1.0 / 60.0)
				var hips: Vector3 = k.fig._now[k.fig._id["pelvis"]].origin
				for b: String in most:
					var p: Vector3 = k.fig._now[k.fig._id[b]].origin
					if was.has(b):
						var go := p.distance_to(was[b])
						if go > jump: jump = go; jump_at = "%s %d ticks after" % [b, m.hit]
						if m.hit >= 0 and m.hit < 40 and b.begins_with("hand"): after += go
					was[b] = p; most[b] = maxf(most[b], p.distance_to(hips))
				var low := k.fig.lowest()
				for b: String in low: sunk = minf(sunk, low[b])
		after /= maxf(count * 2.0, 1.0); far_sum += after
		check(shot[0], count > 0 and jump < 0.40 and sunk > -0.04, "furthest from the hips: %s   hands go %.1f m after a save   biggest step %.0f cm (%s)   into the ice %.1f cm" % [most.values().map(func(x: float) -> float: return snappedf(x, 0.01)), after, jump * 100.0, jump_at, -sunk * 100.0])
	check("the hands carry on after a save", far_sum / SHOTS.size() > 1.2, "%.2f m each" % (far_sum / SHOTS.size()))      # 1.3 before R30: they hang on to more of them now, with quiet hands
	print("SAVES: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
