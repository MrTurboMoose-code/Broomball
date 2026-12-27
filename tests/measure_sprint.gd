extends SceneTree
## How sprinting with the ball holds up: single cuts, and a hard slalom.
func _init() -> void:
	var bal := Sim.load_balance()
	for deg: float in [30.0, 45.0, 60.0, 90.0]:
		var lost := 0; var slip := 0
		for s in 60:
			var g := Sim.new(bal, s*19+2)
			g.rpos = Vector2(-20,-3); g.bpos = Vector3(-19.2,.073,-2.7)
			var i := SimInput.new(); i.sprint = true; i.move = Vector2(1,0)
			for k in 70 + s % 24: g.step(i)
			i.move = Vector2.from_angle(deg_to_rad(deg if s % 2 == 0 else -deg))
			for k in 70: g.step(i)
			if g.st != 0: slip += 1
			elif not g.has_ball: lost += 1
		print("sprint cut %d degrees: ball lost %d%%, slipped %d%%" % [deg, lost*100/60, slip*100/60])
	var times := []; var slips := 0
	for s in 40:
		var g := Sim.new(bal, s*19+2)
		g.rpos = Vector2(-26,0); g.bpos = Vector3(-25.2,.073,.3)
		for k in 360:
			var i := SimInput.new(); i.move = Vector2(1, .8*sin(k*.07+s)); i.sprint = true
			g.step(i)
			if k > 40 and not g.has_ball:
				times.append(snappedf(k/60.0,.1)); slips += int(g.st != 0); break
	times.sort()
	print("hard slalom lasts: shortest %s, middle %s, longest %s s; ended by a slip %d of 40" % [times[0], times[times.size()/2], times[-1], slips])
	quit()
