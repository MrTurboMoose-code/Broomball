class_name Intro
extends Cutscene
## The start of the game, seen by a goalie: somebody runs in alone, winds up, shoots from just past the blue line, the ball comes straight at you and the title
## smashes into it (playtest, R48). Any press skips it. The run and the swing are the real ones. Seconds, metres and sizes: "intro" in data/cutscenes.json.

var _n: Dictionary = Cutscene.num.intro
var _g: Sim                              # a rink of their own, for one player and a ball
var _him: Actor
var _tick := 0.0
var _was: Array = [Vector3.ZERO, Vector3.ZERO]      # where they and the ball were a step ago: everything is drawn in between, or it shakes in slow motion
var _hit := -1.0                         # seconds since the broom hit the ball, real time
var _wound := 0                          # how long they've been winding up (ticks)
var _struck := Vector3.ZERO                # where it was hit
var _slam := -1.0                        # seconds since the title started coming
var _met := false                        # they've hit each other
var _page: CanvasLayer
var _words: Label
var _flash: ColorRect
var _dark: ColorRect
var _first: TextureRect                    # what was there while the game loaded: this comes up out of it
var _near := 0.05


func open(m: Node3D, _what: String, _called: String, _cup_game: bool, _call := {}) -> void:
	main = m
	kind = "intro"
	shots = [["run", 99.0]]
	shot = 0
	for a: Actor in main.actors + main.keepers:
		a.visible = false
		a.ring.visible = false
		a.calm()
	for x: Node3D in [main.land_ring, main.aim_mark] + main.aim_marks:
		x.visible = false
	main.broken.visible = false
	if main.officials:
		main.officials.visible = false
	_g = Sim.new(main.defaults, 11)
	_g.goalies.clear()
	var p := _g.runners[0]
	_him = main.actors[0]
	p.hand = -1.0 if _him.fig.person.get("shoots", "R") == "L" else 1.0      # or the body swings one way and the ball is on the other side (R48)
	p.pos = Vector2(_n.start, 0.25)
	p.face = 0.0
	p.vel = Vector2(6.0, 0.0)
	_g.bpos = Vector3(p.pos.x + 0.9, _g.n("ball_radius"), p.pos.y + 0.4 * p.hand)
	_g.bvel = Vector3(6.0, 0, 0)
	p._gain(_g, "broom")
	_him.visible = true
	_near = main.cam.near
	main.ball.visible = true
	_page = CanvasLayer.new()
	_page.layer = 20
	add_child(_page)
	_dark = _cover(Color(0.03, 0.045, 0.08, 1.0))
	_first = TextureRect.new()
	_first.texture = load("res://assets/splash.png")
	_first.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_first.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_first.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_first.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page.add_child(_first)
	_words = Label.new()
	_words.text = main.text.title
	_words.add_theme_font_override("font", Style.font("big"))
	_words.add_theme_font_size_override("font_size", int(_n.title_size))
	_words.add_theme_color_override("font_color", Style.PAPER)
	_words.add_theme_color_override("font_outline_color", Style.INK)
	_words.add_theme_constant_override("outline_size", int(_n.title_edge))
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_words.visible = false
	_page.add_child(_words)
	_flash = _cover(Color(1, 1, 1, 0))
	main.sounds.cheer(0.5)
	_run(0.0, 0.0)


func _cover(c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page.add_child(r)
	return r


func close() -> void:
	main.cam.near = _near
	main.cam.h_offset = 0.0
	main.cam.v_offset = 0.0
	main.ball.scale = Vector3.ONE
	main.ball.visible = true
	main.ball_shadow.visible = true
	if main.officials:
		main.officials.visible = true
	_him.calm()
	_him.fig.start_over()
	_first.queue_free()
	_words.queue_free()                      # the menu comes up out of the dark
	_flash.queue_free()
	remove_child(_page)
	main.add_child(_page)
	var fade := _page.create_tween()
	fade.tween_property(_dark, "color:a", 0.0, float(_n.fade_in)).from(maxf(_dark.color.a, 0.6))
	fade.tween_callback(_page.queue_free)
	queue_free()


## One frame. True when it's all over.
func step(dt: float) -> bool:
	dt = minf(dt, 0.05)                      # the first pictures take long to make: nobody may miss the run for it
	all_t += dt
	if _hit >= 0.0:
		_hit += dt
	if _slam >= 0.0:
		_slam += dt
	_run(dt, 0.0)
	return _slam > float(_n.stay)


func _run(dt: float, _k: float) -> void:
	var p := _g.runners[0]
	var slow := lerpf(1.0, float(_n.slow), smoothstep(6.0, 26.0, float(_wound))) if _hit < 0.0 else lerpf(float(_n.slow), 1.0, clampf(_hit * 2.0, 0.0, 1.0))
	_tick += dt * slow / Sim.DT
	while _tick >= 1.0:
		_tick -= 1.0
		_him.remember(p)
		_was = [Vector3(p.pos.x, 0, p.pos.y), _g.bpos]
		var i := SimInput.new()
		i.side = p.hand
		i.has_point = true
		i.point = Vector3(Rink.GOAL_X, 1.0, 0)
		i.sprint = true
		if _hit < 0.0:
			i.move = Vector2(1, 0)
			if p.pos.x > float(_n.windup):
				_wound += 1
				i.windup = _wound <= int(_n.hold)
				i.release_shot = _wound == int(_n.hold) + 1
		if _hit >= 0.0:                      # that ball has gone: nobody gets a new one
			_g.dead_t = 9.0
		_g.step(i)
		_him.tick(_g, p, Sim.DT)
		if _hit < 0.0 and _wound > int(_n.hold) and not p.has_ball and p.swing_kind == "":
			_hit = 0.0
			_struck = _g.bpos
			main.sounds.play("strike", 1.0)
	var eye := Vector3(float(_n.eye[0]), float(_n.eye[1]) + sin(all_t * 2.1) * 0.02, sin(all_t * 1.3) * 0.06)
	var b: Vector3 = (_was[1] as Vector3).lerp(_g.bpos, clampf(_tick, 0.0, 1.0))
	var at_him: Vector3 = (_was[0] as Vector3).lerp(Vector3(p.pos.x, 0, p.pos.y), clampf(_tick, 0.0, 1.0))
	var fov := float(_n.fov)                 # eyes on them alone, and wide open once it comes
	var sees := lerpf(float(_n.fov_far), fov, smoothstep(0.0, 1.0, clampf(_hit / float(_n.flight), 0.0, 1.0)))
	if _hit >= 0.0:                          # straight at you: quick at first, and then it hangs there
		var full: float = 0.0876 / (float(_n.fill) * tan(deg_to_rad(fov * 0.5)))
		var at := clampf(_hit / float(_n.flight), 0.0, 1.0)
		var end := eye - Vector3(full, 0, 0)
		b = _struck.lerp(end, at)
		b.y += sin(at * PI) * 0.35
		if at >= 1.0:
			b = end
		if _slam < 0.0 and _hit > float(_n.flight) - float(_n.crash):      # on its way while the ball is: they meet
			_slam = 0.0
		if _slam >= 0.0:                     # knocked back by the title
			var met := _slam - float(_n.crash)
			if met >= 0.0 and not _met:
				_met = true
				_crash()
			b.x -= full * float(_n.back) * (1.0 - exp(-maxf(met, 0.0) * 16.0))
	main.ball.position = b
	main.ball_mesh.rotate(Vector3(0.25, 0.35, 1.0).normalized(), dt * (9.0 if _hit < 0.0 or _hit < float(_n.flight) else 1.1))
	if _slam >= 0.0:                         # squashed for a moment
		var s := exp(-maxf(_slam - float(_n.crash), 0.0) * 11.0) * cos((_slam - float(_n.crash)) * 38.0) * 0.16 * float(_met)
		main.ball.scale = Vector3(1.0 - s, 1.0 + s * 0.6, 1.0 + s * 0.6)
	main.ball_shadow.visible = b.x < 24.0
	main.ball_shadow.position = Vector3(b.x, 0.012, b.z)
	_him.show_runner(_g, p, (_was[1] as Vector3).lerp(_g.bpos, clampf(_tick, 0.0, 1.0)), clampf(_tick, 0.0, 1.0), dt * slow)
	_him.ring.visible = false
	main.cam.fov = sees
	main.cam.position = eye
	main.cam.near = clampf((eye.distance_to(b) - 0.2) * 0.5, float(_n.near[0]), float(_n.near[1]))      # as far off as the ball lets it: phones can't tell the signs from the boards otherwise (R48)
	main.cam.look_at(Vector3(at_him.x, 0.95, at_him.z * 0.5) if _hit < 0.0 else Vector3(lerpf(at_him.x, 0.0, minf(_hit, 1.0)), lerpf(0.95, eye.y, clampf(_hit / float(_n.flight), 0.0, 1.0)), 0.0), Vector3.UP)
	_first.modulate.a = 1.0 - smoothstep(0.0, float(_n.fade_in), all_t)
	_dark.color.a = 0.0
	if _slam >= 0.0:
		var hard := exp(-maxf(_slam - float(_n.crash), 0.0) * 7.0) * float(_met)
		main.cam.h_offset = sin(_slam * 71.0) * 0.006 * hard
		main.cam.v_offset = cos(_slam * 83.0) * 0.006 * hard
		var in_t := clampf(_slam / float(_n.crash), 0.0, 1.0)
		_words.visible = true
		_words.pivot_offset = _words.size * 0.5
		_words.scale = Vector2.ONE * (lerpf(float(_n.big), 1.0, in_t) if in_t < 1.0 else 1.0 + sin((_slam - float(_n.crash)) * 34.0) * 0.05 * exp(-(_slam - float(_n.crash)) * 9.0) + _slam * 0.012)
		_words.modulate.a = 0.35 + 0.65 * in_t
		_words.position = Vector2(sin(_slam * 67.0), cos(_slam * 59.0)) * 14.0 * hard * float(in_t >= 1.0)
		_flash.color.a = 0.75 * exp(-maxf(_slam - float(_n.crash), 0.0) * 12.0) * float(in_t >= 1.0)
		var out := smoothstep(float(_n.stay) - float(_n.fade_out), float(_n.stay), _slam)
		if out > 0.0:
			_dark.color.a = out
			_words.modulate.a = 1.0 - out


## The music starts with the title.
func slammed() -> bool:
	return _met


func _crash() -> void:
	for nm: String in ["hit", "board", "crack"]:
		main.sounds.play(nm, 1.0)
	main.sounds.cheer(1.0)
