extends SceneTree
## Your own recordings are found and take the place of the built-in ones; every name in SOUNDS.md is real. godot --headless --path . -s tests/own_sounds.gd
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	var s := Sounds.new(); root.add_child(s); await process_frame
	var at := OS.get_user_data_dir() + "/try_sounds"; DirAccess.make_dir_recursive_absolute(at)
	var wav := AudioStreamWAV.new(); wav.format = AudioStreamWAV.FORMAT_16_BITS; wav.mix_rate = 22050
	var raw := PackedByteArray(); raw.resize(22050); wav.data = raw
	var files := ["Board.wav", "board_2.wav", "nonsense.wav", "crowd.wav"]
	for f: String in files: wav.save_to_wav(at + "/" + f)
	var bad := 0
	var was: int = s._streams.board.size(); var tap: int = s._streams.tap.size()
	s.own_sounds(at + "/nothing here"); bad += int(s._streams.board.size() != was)
	s.own_sounds(at)
	bad += int(s._streams.board.size() != 2) + int(s._streams.tap.size() != tap) + int(s._streams.has("nonsense")) + int(s._crowd.stream.loop_end != 11025)
	for f: String in files: DirAccess.remove_absolute(at + "/" + f)
	DirAccess.remove_absolute(at)
	var listed := FileAccess.get_file_as_string("res://SOUNDS.md")
	for nm in Sounds.NAMES + (["crowd", "arena"] as Array[String]):
		if not listed.contains("| `%s` |" % nm): print("FAIL  not in SOUNDS.md: ", nm); bad += 1
	print("OWN SOUNDS: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))
