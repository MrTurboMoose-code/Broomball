class_name Filming
extends Node
## A kept highlight as a video file (playtest, R39). On Android it plays once while the phone makes the video (view/phone_film.gd, R41). On Windows a second copy of the game, off the screen, plays it and films itself (Godot's movie maker), and
## Windows makes the .mp4 (data/make_mp4.txt). Nothing to install. It lands in Videos\Broomball.

signal changed                             # what to show for a highlight is different now

var main: Node3D
var busy := ""                             # the highlight being filmed (what name_of says)
var done := {}                             # highlight -> its video, or "" if that didn't work
var _pid := -1
var _step := 0                             # 1 filming, 2 making the .mp4
var _to := ""
var _title := ""
var _t := 0.0
var _videos := {}                          # highlight -> where Android keeps it
var phone: PhoneFilm                       # on Android


static func can() -> bool:
	return OS.get_name() == "Windows" or PhoneFilm.there()


func _tmp(what: String) -> String:
	return main.folder() + "/film/" + what


## The same highlight from another angle is another video.
static func name_of(file: String, angle: int) -> String:
	return file if angle == 0 else "%s#%d" % [file, angle]


func start(k: Dictionary, angle := 0) -> void:
	if busy != "":
		return
	busy = name_of(k.file, angle)
	done.erase(busy)
	_title = "Broomball %s %s" % [k.date, " ".join((k.name as String).split(" ", false))]
	if angle > 0:
		_title += " " + main.menu.angle_word(angle)
	if PhoneFilm.there():
		_on_phone(k.file, angle)
		return
	DirAccess.make_dir_recursive_absolute(_tmp("").trim_suffix("/"))
	for f: String in ["film.avi", "film.mp4"]:
		DirAccess.remove_absolute(_tmp(f))
	var args: PackedStringArray = []
	if OS.has_feature("editor"):
		args = ["--path", ProjectSettings.globalize_path("res://")]
	args.append_array(["--write-movie", _tmp("film.avi"), "--fixed-fps", "60", "--disable-vsync", "--windowed", "--resolution", "1280x720", "--position", "%d,%d" % [-4000, -3000], "--", "--film=" + k.file, "--angle=%d" % angle])
	if not main.save_settings:
		args.append("--no-settings")
	_step = 1
	_t = 0.0
	_pid = OS.create_process(OS.get_executable_path(), args)
	if _pid <= 0:
		_over("")
	changed.emit()


## It plays right here, once, and that's what gets filmed.
func _on_phone(file: String, angle: int) -> void:
	if phone == null:
		phone = PhoneFilm.new()
		add_child(phone)
	AudioServer.set_bus_mute(0, false)              # turned off, nothing would reach the video
	main.watch_kept(file, angle)
	if main.mode != "kept" or not phone.start():
		if main.mode == "kept":
			main._stop_replay()                 # and the button says Try Again
		else:
			over_on_phone(true)


## The highlight on the phone has ended, or somebody stopped it.
func over_on_phone(whole: bool) -> void:
	var ok := whole and phone != null and phone.finish(_title)
	if phone:
		phone.stop_all()
	main.sounds.set_volume(main.opt.volume, main.opt.crowd)
	if whole:
		if ok:
			_videos[busy] = phone.uri
		_over("phone" if ok else "")
	else:
		busy = ""
		changed.emit()


func on_phone() -> bool:
	return busy != "" and _pid < 0


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and on_phone():      # off to another app: there'd be a hole in it
		main.skip_reel()


func _process(dt: float) -> void:
	if busy == "" or on_phone():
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
	if _videos.has(file):
		PhoneFilm.show(_videos[file])
		return
	OS.shell_show_in_file_manager(str(done[file]).replace("/", "\\"))


func _exit_tree() -> void:
	if busy != "" and OS.is_process_running(_pid):
		OS.kill(_pid)


static func angle() -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--angle="):
			return clampi(a.substr(8).to_int(), 0, Highlights.ALL)
	return 0


## This copy of the game is only here to film: which highlight, or "".
static func filming() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--film="):
			return a.substr(7).get_file()
	return ""
