extends "res://tests/phone.gd"
## Which way do shots go when you slide on Shoot? -s tests/phone_aim.gd -- --no-settings --phone
func _go() -> void:
	if not look:
		root.mode = Window.MODE_WINDOWED; root.size = Vector2i(1560, 720)
	await ticks(5)
	t = main.hud.touch
	main.opt.contact = "none"; main.opt.replay = false
	main.start_game()
	var g: Sim = main.sim
	g.m.r.break_chance = 0.0
	finger(9, Vector2(700, 300), true); await ticks(2); finger(9, Vector2(700, 300), false)
	var right := 0
	for k in 16:
		var way := 1.0 if k % 2 == 0 else -1.0
		var tapped := k % 4 >= 2
		var p: Runner = await give()
		finger(3, at("shoot"), true); await ticks(2); slide(3, at("shoot") + Vector2(85 * way, -30)); await ticks(2 if tapped else 26)
		finger(3, at("shoot"), false)
		await saw("strike"); await ticks(1)
		var when := (27.0 * p.att - g.bpos.x) / g.bvel.x if absf(g.bvel.x) > 1.0 else 0.0
		var z: float = (g.bpos.z + g.bvel.z * when) * main.flip * way
		right += int(z > 0.0)
		print("%s slide %s: %.2f m that way at the line, from %s" % ["tap " if tapped else "hold", "right" if way > 0 else "left", z, g.bpos.snappedf(0.1)])
		g.m.score = [0, 0]
	check("shots go the way you slide", right >= 12, "%d of 16" % right)
	quit(int(bad > 0))
