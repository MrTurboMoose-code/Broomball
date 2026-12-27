extends SceneTree
## Film strips of sliding to a stop, with the game's own movement. Rows: turning straight back, half back, letting go, turning back with the ball. tests/g.sh skid.gd: shots/skid.png
const STILL := {"face": 0.0, "vel": Vector2.ZERO, "st": 0, "ball": null, "windup": 0.0, "golf": false, "swing": "", "age": 9.0, "delay": 0.1, "push": 0.0, "has": false, "side": 1.0, "rise": false,
	"hop": 0.0, "hit": false, "high": null, "limb": Vector2.ZERO}
const AT := [-3, 3, 8, 14, 20, 28, 36, 44, 52, 60, 70, 85]
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	await process_frame
	root.size = Vector2i(400, 260)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.45, 0.52, 0.62)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.85, 0.9, 1); e.environment.ambient_light_energy = 0.45; root.add_child(e)
	var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-80, 20, 0); s.shadow_enabled = true; root.add_child(s)
	var fl := Node3D.new(); root.add_child(fl); Shapes.add(fl, Shapes.box(Vector3(90, 0.02, 60)), Shapes.mat(Color(0.75, 0.8, 0.86), 0.4), Vector3(0, -0.01, 0))
	var c := Camera3D.new(); root.add_child(c); c.make_current(); c.fov = 30
	var o := Image.create_empty(300 * AT.size(), 195 * 4, false, Image.FORMAT_RGB8)
	for row in 4:
		var g := Sim.new(Sim.load_balance(), 3); g.rpos = Vector2(-12, 0); g.bpos = Vector3(-11.2, 0.073, 0.3) if row == 3 else Vector3(20, 0.073, 9)
		var p: Runner = g.runners[0]
		var f := Figure.new(); f.person = {"name": "A B", "number": 5 + row, "shoots": "R", "height": 178, "weight": 82, "body": "f" if row == 1 else "m"}
		f.called = "A B"; f.number = 5 + row; f.team_short = "THR"; f.shirt = [Color("d9a400"), Color("7fc4ff"), Color("c3282d"), Color("1a9c8b")][row]; root.add_child(f)
		for n in range(-110, 90):
			var i := SimInput.new(); i.sprint = true; i.move = Vector2(1, 0)
			if n >= 0: i.move = [Vector2(-1, 0), Vector2.from_angle(2.356), Vector2.ZERO, Vector2(-1, 0)][row]; i.sprint = row != 2
			g.step(i)
			var d := STILL.duplicate(); d.vel = p.vel; d.pos = p.pos; d.face = p.face; d.skid = p.skid; d.has = p.has_ball; d.side = p.side
			if p.has_ball: d.ball = Vector3(cos(-p.face) * (g.bpos.x - p.pos.x) - sin(-p.face) * (g.bpos.z - p.pos.y), g.bpos.y, sin(-p.face) * (g.bpos.x - p.pos.x) + cos(-p.face) * (g.bpos.z - p.pos.y))
			f.pose(d, 1.0 / 60.0)
			var k := AT.find(n)
			if k >= 0:
				c.look_at_from_position(Vector3(p.pos.x, 1.3, p.pos.y + 5.8), Vector3(p.pos.x, 0.85, p.pos.y))
				await process_frame; await RenderingServer.frame_post_draw
				var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(300, 195, Image.INTERPOLATE_LANCZOS)
				o.blit_rect(im, Rect2i(0, 0, 300, 195), Vector2i(k * 300, row * 195))
		f.queue_free()
	o.save_png("res://shots/skid.png")
	quit()
