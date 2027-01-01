extends SceneTree
## Close-up pictures of every move (needs a window), or "contact": measures how well the broom stays on the ball (no window).
## godot --path . --windowed --resolution 1600x900 -s tests/moves.gd -- --no-settings pics
var main: Node3D
var mode := ""
var k := 0
var sc := 0
var i := SimInput.new()
var shots: Array[Image] = []
var gaps := {"jogging": [], "sprinting": [], "weaving": []}
var cut := 0
var hits := {}
const SCENES := ["jog", "sprint", "wrist", "drive", "golf", "scoop", "knees", "dive", "air", "push"]
const SNAPS := {"jog": [40, 46, 52, 58], "sprint": [50, 58, 66, 74], "wrist": [30, 32, 34, 40], "drive": [22, 48, 56, 64], "golf": [40, 70, 80, 96],
	"scoop": [30, 34, 37, 46], "knees": [28, 38, 56, 62], "dive": [18, 34, 60, 86], "air": [70, 74, 78, 90], "push": [8, 14, 20, 30]}


func _initialize() -> void:
	mode = OS.get_cmdline_user_args()[-1]
	main = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	main.start_practice.call_deferred()
	main.scripted = func(_g: Sim) -> SimInput: return i
	physics_frame.connect(_tick)


func setup(nm: String) -> void:
	var g := Sim.new(main.balance, 5)
	if "contact" in OS.get_cmdline_user_args():                  # as in a game: the broom stays on the ball. From side to side has its own test, weave.gd
		g.t = g.t.duplicate(); g.t.weave_from = 99.0
	main.sim = g
	main._swing = ""
	g.rpos = Vector2(4, 0); g.bpos = Vector3(4.8, 0.073, 0.3); g.golf_style = nm == "golf"
	if nm == "air": g.rpos = Vector2(-4, 0); g.feed(true)
	if nm == "push": g.rpos = Vector2(4, 12.1); g.bpos = Vector3(4, 0.073, 11.5)
	if nm == "dive": g.bpos = Vector3(7.9, 0.073, 0.7); g.bvel = Vector3(1.5, 0, 0.3)
	main._remember()
	main._look = Vector3(g.rpos.x + 4, 0, g.rpos.y * 0.7)
	i = SimInput.new()


func act(nm: String) -> void:
	i.wrist = false; i.release_shot = false; i.flip_power = -1.0; i.dive = false; i.pass_power = -1.0
	var g: Sim = main.sim
	match nm:
		"jog": i.move = Vector2(1, 0.3 * sin(k * 0.06))
		"sprint": i.move = Vector2(1, 0.15); i.sprint = true
		"wrist": i.wrist = k == 29
		"drive": i.windup = k > 15 and k < 50; i.release_shot = k == 50
		"golf": i.windup = k > 15 and k < 72; i.release_shot = k == 72
		"scoop": i.flip_power = 0.3 if k == 28 else -1.0
		"knees": i.move = Vector2(1, 0) if k < 22 else Vector2.ZERO; i.knee = k > 22 and k < 58
		"dive": i.move = Vector2(1, 0) if k < 20 else Vector2.ZERO; i.sprint = true; i.dive = k == 14
		"air":
			i.move = ((g.landing() - Vector2(0.6, 0)) - g.rpos).limit_length(1.0)
			i.wrist = g.bpos.y < 1.6 and g.bvel.y < 0 and g.swing_kind == "" and g.last_touch == ""
		"push": i.move = Vector2(0.3, -1) if k > 6 else Vector2.ZERO; i.sprint = true


func _tick() -> void:
	if main.mode != "practice": return
	if mode == "contact":
		_contact()
		return
	if "wide" in OS.get_cmdline_user_args() and k == 60 and sc == 1:
		_full()
	var nm: String = SCENES[sc]
	if k == 0: setup(nm)
	act(nm)
	if "side" in OS.get_cmdline_user_args(): _side()
	k += 1
	if k in SNAPS[nm]: grab()
	if k > SNAPS[nm][3] + 6:
		k = 0; sc += 1
		if sc >= SCENES.size():
			var w := 330; var h := 250
			var o := Image.create(w * 8, h * 5, false, Image.FORMAT_RGB8)
			for n in shots.size():
				o.blit_rect(shots[n], Rect2i(0, 0, w, h), Vector2i((n % 8) * w, (n / 8) * h))
			o.save_png("res://shots/moves.png"); quit()


var side_cam: Camera3D
func _side() -> void:                 # look from beside the player instead
	if side_cam == null:
		side_cam = Camera3D.new(); side_cam.fov = 40.0; root.add_child(side_cam); side_cam.make_current()
	var at: Vector3 = main.runner.position + Vector3(0.8, 0.9, 0)
	var way := 1.0 if at.z < 8.0 else -1.0
	side_cam.look_at_from_position(at + Vector3(0.6, 1.6, 7.5 * way), at)


func _full() -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/wide.png")


func grab() -> void:
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	var c: Camera3D = side_cam if side_cam else main.cam
	var sc2 := Vector2(im.get_size()) / root.get_visible_rect().size
	var p := c.unproject_position(main.runner.position + Vector3(0.7, 0.8, 0)) * sc2
	var s := Vector2i(165 * 2, 125 * 2)
	if side_cam:
		s *= 2
	var at := Vector2i(p) - s / 2
	var part := im.get_region(Rect2i(at.clamp(Vector2i.ZERO, im.get_size() - s), s))
	part.resize(330, 250, Image.INTERPOLATE_LANCZOS)
	shots.append(part)


func _contact() -> void:
	var g: Sim = main.sim
	var phase := k / 240
	var nm: String = ["jogging", "sprinting", "weaving"][mini(phase, 2)]
	if phase >= 3:
		_strikes()
		return
	if k % 240 == 0:
		setup("jog"); g.rpos.x = -24; g.bpos.x = -23.2; main._remember()
	i.move = Vector2(1, 0 if nm != "weaving" else 0.7 * sin(k * 0.07)); i.sprint = nm == "sprinting"
	if k % 240 > 40 and g.has_ball:
		var gap: float = main.runner.touch_gap
		if gap < 8.0: gaps[nm].append(gap)
		if gap < -0.03 and g.last_touch != "goalie": cut += 1      # one that has just come back off the goalie doesn't count
	k += 1


## Every swing: how close does the broom head get to the ball as it's hit?
func _strikes() -> void:
	var names := ["wrist", "drive", "golf", "scoop", "air", "knees"]
	var j := k - 720
	var nm: String = names[mini(j / 140, 5)]
	if j % 140 == 0:
		if j >= 840: _report(); return
		setup(nm)
	var keep := k
	k = j % 140
	act(nm)
	k = keep + 1
	var g: Sim = main.sim
	var swinging: bool = main._swing != "" and main._age < g.runners[0].swing_delay(main._swing) + 0.05
	if nm == "knees": swinging = g.st == Sim.St.KNEES
	if nm == "knees":                            # there it's one moment: the last picture before the ball flies
		if swinging and not g.runners[0].knee_struck: hits[nm] = main.runner.touch_gap
	elif swinging: hits[nm] = minf(hits.get(nm, 9.0), main.runner.touch_gap)


func _report() -> void:
	var fails := 0
	for nm: String in ["wrist", "drive", "golf", "scoop", "air", "knees"]:
		var gap: float = hits.get(nm, 9.0)
		var good := gap < 0.06 and gap > -0.06
		if not good: fails += 1
		print("%s  %s: broom gets to %.0f cm from the ball as it's hit" % ["ok  " if good else "FAIL", nm, gap * 100.0])
	for nm: String in gaps:
		var a: Array = gaps[nm]
		a.sort()
		var on := a.filter(func(x: float) -> bool: return x < 0.05).size() * 100 / maxi(a.size(), 1)
		var ok: bool = on >= (90 if nm != "sprinting" else 20)
		if not ok: fails += 1
		print("%s  broom on the ball while %s: %d%% of the time, middle gap %.0f cm, biggest %.0f cm" % ["ok  " if ok else "FAIL", nm, on, a[a.size() / 2] * 100.0, a[-1] * 100.0])
	print("%s  broom cutting into the ball: %d frames" % ["ok  " if cut == 0 else "FAIL", cut])
	fails += int(cut > 0)
	print("CONTACT: ", "ALL PASSED" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)
