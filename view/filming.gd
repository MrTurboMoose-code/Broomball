class_name Filming
extends Node
## A kept highlight as a video file (playtest, R39). Windows only: a second copy of the game, off the screen, plays it and films itself (Godot's movie maker), and
## Windows makes the .mp4 (data/make_mp4.txt). Nothing to install. It lands in Videos\Broomball.

signal changed                             # what to show for a highlight is different now

var main: Node3D
var busy := ""                             # the highlight being filmed
var done := {}                             # highlight -> its video, or "" if that didn't work
var _pid := -1
var _step := 0                             # 1 filming, 2 making the .mp4
var _to := ""
var _title := ""
var _t := 0.0


static func can() -> bool:
	return OS.get_name() == "Windows"


func _tmp(what: String) -> String:
	return main.folder() + "/film/" + what


func start(k: Dictionary) -> void:
	if busy != "":
		return
	busy = k.file
	done.erase(busy)
	_title = "Broomball %s %s" % [k.date, " ".join((k.name as String).split(" ", false))]
	DirAccess.make_dir_recursive_absolute(_tmp("").trim_suffix("/"))
	for f: String in ["film.avi", "film.mp4"]:
		DirAccess.remove_absolute(_tmp(f))
	var args: PackedStringArray = []
	if OS.has_feature("editor"):
		args = ["--path", ProjectSettings.globalize_path("res://")]
	args.append_array(["--write-movie", _tmp("film.avi"), "--fixed-fps", "60", "--disable-vsync", "--windowed", "--resolution", "1280x720", "--position", "%d,%d" % [-4000, -3000], "--", "--film=" + busy])
	if not main.save_settings:
		args.append("--no-settings")
	_step = 1
	_t = 0.0
	_pid = OS.create_process(OS.get_executable_path(), args)
	if _pid <= 0:
		_over("")
	changed.emit()


func _process(dt: float) -> void:
	if busy == "":
		return
	_t += dt
	if OS.is_process_running(_pid) and _t < 600.0:
		return
	if OS.is_process_running(_pid):
		OS.kill(_pid)
		_over("")
	elif _step == 1:
		if not FileAccess.file_exists(_tmp("film.avi")):
			_over("")
			return
		_step = 2
		var how := FileAccess.open(_tmp("make_mp4.ps1"), FileAccess.WRITE)
		how.store_string(FileAccess.get_file_as_string("res://data/make_mp4.txt"))
		how.close()
		_pid = OS.create_process("powershell.exe", ["-NoProfile", "-WindowStyle", "Hidden", "-ExecutionPolicy", "Bypass", "-File", _tmp("make_mp4.ps1"), _tmp("film.avi"), _tmp("film.mp4")])
	else:                                      # no .mp4: then the film as it is, it only takes more room
		var f := FileAccess.open(_tmp("film.mp4"), FileAccess.READ)
		var made := f != null and f.get_length() > 20000
		f = null
		_over(_put(_tmp("film.mp4" if made else "film.avi")))


## Into the Videos folder, under a name nothing else has.
func _put(from: String) -> String:
	var dir := OS.get_system_dir(OS.SYSTEM_DIR_MOVIES).replace("\\", "/")
	dir = (dir if dir != "" else main.folder() as String) + "/Broomball"
	DirAccess.make_dir_recursive_absolute(dir)
	var nm := _title.validate_filename()
	var n := 1
	_to = "%s/%s.%s" % [dir, nm, from.get_extension()]
	while FileAccess.file_exists(_to):
		n += 1
		_to = "%s/%s %d.%s" % [dir, nm, n, from.get_extension()]
	return _to if DirAccess.rename_absolute(from, _to) == OK or DirAccess.copy_absolute(from, _to) == OK else ""


func _over(at: String) -> void:
	done[busy] = at
	busy = ""
	_step = 0
	for f: String in ["film.avi", "film.mp4", "make_mp4.ps1"]:
		DirAccess.remove_absolute(_tmp(f))
	changed.emit()


func show(file: String) -> void:
	OS.shell_show_in_file_manager(str(done[file]).replace("/", "\\"))


func _exit_tree() -> void:
	if busy != "" and OS.is_process_running(_pid):
		OS.kill(_pid)


## This copy of the game is only here to film: which highlight, or "".
static func filming() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--film="):
			return a.substr(7).get_file()
	return ""
