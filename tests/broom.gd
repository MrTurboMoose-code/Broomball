extends SceneTree
## Does anybody's broom jump? Watches a real game and measures how far the broom head and the grip move from one picture to the next, seen from the player.
## godot --headless --fixed-fps 60 --path . -s tests/broom.gd -- --no-settings [seconds=30] [seed=5]
const FAST := 0.24            # metres in a sixtieth of a second, when nobody's swinging
var main: Node3D
var secs := 30.0
var sd := 5
var was := {}
var count := {}
var most := {}
var seen := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seconds="): secs = float(a.substr(8))
		if a.begins_with("seed="): sd = int(a.substr(5))
	main = (load("res://view/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_go.call_deferred()


func _note(k: String, by: float) -> void:
	count[k] = count.get(k, 0) + 1
	most[k] = maxf(most.get(k, 0.0), by)


func _go() -> void:
	await process_frame
	seed(sd)                                          # which fall or dive somebody does is picked at random
	main.opt.replay = false
	main.begin(main.rules.duplicate(), main.teams[sd % 8], main.teams[(sd + 1) % 8], [], "medium", sd)
	main.mode = "demo"
	var n := 0; var jumps := 0; var backs := 0
	while n < secs * 60.0:
		await process_frame
		n += 1
		for a: Actor in main.actors:
			if not a.visible or a.last.is_empty() or a.last.has("vault"): was.erase(a); continue
			var f := a.fig; var l := a.last
			var tip: Vector3 = f._head.transform.origin * f._size
			var butt: Vector3 = (f._shaft.transform.origin - f._shaft.transform.basis.y * 0.5) * f._size
			var swinging: bool = l.swing != "" and l.swing != "kick" or l.windup > 0.0
			var now := {"tip": tip, "butt": butt, "ball": l.ball != null, "has": l.has, "st": l.st, "swinging": swinging, "swing": l.swing, "move": Vector3.ZERO, "walls": f._walls, "near": f.beside.size(), "raw": l.ball, "face": l.face, "pos": l.pos, "at": n, "placed": f.placed}
			if was.has(a):
				var o: Dictionary = was[a]
				seen += 1
				now.move = tip - o.tip
				if tip == o.tip and butt == o.butt: now.at = o.at                       # far from the camera they're only posed every few frames
				var by := maxf((tip - o.tip).length(), (butt - o.butt).length()) / maxf(n - o.at, 1)
				if (l.pos - o.pos).length() > 2.0 or f.placed != o.placed: was[a] = now; continue             # put on a face-off spot
				if not swinging and not o.swinging and l.st != 3:
					var why := "st %d->%d" % [o.st, l.st]
					why += "" if o.ball == now.ball else (" ball shows up" if now.ball else " ball goes")
					why += "" if o.has == now.has else (" gets it" if now.has else " loses it")
					if o.ball and now.ball: why += " ball moved %.1f" % snappedf((l.ball - o.raw).length(), 0.1)
					if absf(wrapf(l.face - o.face, -PI, PI)) > 0.15: why += " spun"
					if now.walls: why += " walls"
					if now.near > 0: why += " people"
					if by > FAST: jumps += 1; _note("JUMP  " + why, by)
					elif now.move.dot(o.move) < 0.0 and now.move.length() > 0.07 and o.move.length() > 0.07: backs += 1; _note("SHAKE " + why, minf(now.move.length(), o.move.length()))
			was[a] = now
	var ks := count.keys(); ks.sort_custom(func(x: String, y: String) -> bool: return count[x] > count[y])
	for k: String in ks.slice(0, 26 if "show" in OS.get_cmdline_user_args() else 5): print("   %4d  up to %.2f m  %s" % [count[k], most[k], k])
	var per := 600.0 / maxf(seen, 1) * 60.0 / 60.0
	print("BROOM  jumps %.2f, shakes %.2f for each player in 10 seconds (%d, %d)" % [jumps * per, backs * per, jumps, backs])
	var ok: bool = jumps * per < 1.8 and most.values().max() < 0.75
	print("BROOM: ", "ALL PASSED" if ok else "TOO JUMPY"); quit(0 if ok else 1)
