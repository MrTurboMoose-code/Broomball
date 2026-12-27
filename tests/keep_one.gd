extends "res://tests/best.gd"
## Makes one kept highlight, to try things with: a goal, home team h, away team a, in a rink. Only writes where LOCALAPPDATA has "throwaway" in it.
## LOCALAPPDATA=.../throwaway godot --headless --fixed-fps 60 --path . -s tests/keep_one.gd -- --no-settings --best h=8 a=11 place=stclaude
func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(k + "="): return a.get_slice("=", 1)
	return d
func _go() -> void:
	if not "throwaway" in OS.get_environment("LOCALAPPDATA"): print("not into a real folder"); quit(1); return
	main.save_settings = false; main.opt.replay = false; main.opt.scenes = false; seed(7)
	for k in 5: await process_frame
	main.opt.team = int(arg("h", "8")); main.opt.foe = int(arg("a", "11")); main.opt.place = arg("place", "arena"); main.start_game(); main.menu.close()
	for k in 60: await physics_frame
	await score(0)
	for k in 400:
		await physics_frame
		if not main.best.clips.is_empty(): break
	for c: Dictionary in main.best.clips:
		if c.kind == "goal": main.save_settings = true; print("kept: ", main.best.keep(c), "  ", main.best.words(c)); main.save_settings = false; break
	print(main.best.folder(), " ", main.best.kept().size()); quit()
