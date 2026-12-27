extends SceneTree
## Tries goalie settings and prints how often each shot scores: godot --headless --path . -s tests/tune_goalie.gd -- goalie_dash=3.4 goalie_leg=0.9
func _init() -> void:
	var b := Sim.load_balance()
	for a in OS.get_cmdline_user_args(): b[a.get_slice("=", 0)] = float(a.get_slice("=", 1))
	var line := " ".join(OS.get_cmdline_user_args()) + "\n     "
	for q: Array in [["wrist",21.0,0.0],["wrist",21.0,5.0],["wrist",23.5,0.0],["half",17.0,0.0],["full",17.0,0.0],["full",9.0,0.0],["full",0.0,0.0],["golf",17.0,0.0],["golf",9.0,0.0],["flip",22.5,0.0]]:
		var got := 0; var down := 0; var dive := 0
		for s in 200:
			var g := Sim.new(b, s*13+1)
			g.runners[0].golf_style = q[0] == "golf"; g.rpos = Vector2(q[1], q[2]); g.bpos = Vector3(q[1]+.8, .073, q[2]+.3)
			var i := SimInput.new()
			for k in 18: g.step(i)
			i.aim = [Vector2(1,1),Vector2(1,-1),Vector2(-.3,1),Vector2(-.3,-1)][s%4]
			if q[0] in ["half","full","golf"]:
				i.windup = true
				for k in (18 if q[0]=="half" else 36 if q[0]=="full" else 60): g.step(i)
				i.windup = false; i.release_shot = true
			elif q[0]=="wrist": i.wrist = true
			else: i.flip_power = .5
			g.step(i); i = SimInput.new()
			var most := 0
			for k in 100:
				g.step(i)
				most = maxi(most, g.goalies[0].st if g.goalies[0].st < 3 else 0)
				if g.goals>0: got+=1; break
				if g.last_touch == "goalie": break
			down += int(most == 1); dive += int(most == 2)
		line += "  %s@%d,%d:%d%% (knees %d dive %d)" % [q[0],27-q[1],q[2],got/2,down/2,dive/2]
	print(line)
	quit()
