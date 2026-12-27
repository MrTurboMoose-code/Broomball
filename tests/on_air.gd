extends SceneTree
## A film of the game with its sound, to hear the announcer in it: tests/on_air.sh [secs=60] [how=all] [seed=1]
var main: Node3D
var n := 0
func arg(k: String, other: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return other
func _initialize() -> void:
	main = (load("res://view/main.tscn") as PackedScene).instantiate(); root.add_child(main); _go.call_deferred()
func _go() -> void:
	for k in 3: await process_frame
	seed(int(arg("seed", "1"))); main.save_settings = false; main.opt.announcer = arg("how", "all"); main.announcer.set_how(main.opt.announcer); main.announcer.logging = true
	var r: Dictionary = main.rules.duplicate(); r.real_minutes_per_half = 2.0
	main.begin(r, main.teams[int(arg("home", "0"))], main.teams[int(arg("away", "3"))], [], "medium", int(arg("seed", "1")))
	for k in int(float(arg("secs", "60")) * 60.0): await process_frame
	for s: Dictionary in main.announcer.said: print("%6.1f  %s%s" % [s.t, Announcer.words(s.id), "  --" if s.get("cut", false) else ""])
	quit()
