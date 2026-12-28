class_name PhoneFilm
extends Node
## A video file on an Android phone (playtest, R41): while a highlight plays, its picture and sound go to the video maker that's in every phone (MediaCodec), and the
## .mp4 ends up in the gallery under Movies/Broomball. Needs no permission and nothing extra in the app. Android 10 or newer.

const TALL := 720
const EVERY := 1.0 / 31.0                  # at most 30 pictures a second
const FILE := "user://film.mp4"
const SETTLE := 4                          # frames until the highlight is really what comes out: the picture is one or two behind the game
const BUS := 0                             # everything you hear goes through this one
var rolling := false
var failed := ""                           # what went wrong, for the log
var uri: Object                            # the finished video, for the phone's player
var size := Vector2i(1280, TALL)
var pictures := 0
var on_picture := Callable()               # tests look at the pictures without a phone
var _pack: SubViewport
var _ear: AudioEffectCapture
var _began := 0                            # microseconds
var _ready_at := 0                         # how many frames the game has to have drawn first
var _next := 0.0
var _heard := 0                            # sound so far, in samples
var _waiting := 0                          # pictures still on their way from the graphics chip
var _video: Dictionary = {}                # codec, info, track
var _sound: Dictionary = {}
var _muxer: Object
var _muxing := false
var _held: Array = []                      # what came out before the file could start: [which, bytes, time, flags]
var _flags: Object                         # Java's way to read one number out of a BufferInfo
var _took: Object
var _when: Object


static func there() -> bool:
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"):
		return false
	var v: Object = JavaClassWrapper.wrap("android.os.Build$VERSION")
	return v != null and int(v.SDK_INT) >= 29


## The picture starts coming in. False if this phone can't do it.
func start() -> bool:
	stop_all()
	failed = ""
	uri = null
	pictures = 0
	_heard = 0
	_waiting = 0
	_next = 0.0
	var seen := get_viewport().get_texture().get_size()
	size = Vector2i(clampi(roundi(TALL * seen.x / seen.y / 64.0) * 64, 960, 1920), TALL)
	if not on_picture.is_valid() and not _open_codecs():
		stop_all()
		return false
	_pack = SubViewport.new()
	_pack.size = Vector2i(size.x / 4, size.y * 3 / 2)
	_pack.disable_3d = true
	_pack.transparent_bg = true
	_pack.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var all := ColorRect.new()
	all.size = _pack.size
	var m := ShaderMaterial.new()
	m.shader = load("res://view/shaders/film_pack.gdshader")
	m.set_shader_parameter("screen", get_viewport().get_texture())
	m.set_shader_parameter("size", Vector2(size))
	all.material = m
	_pack.add_child(all)
	add_child(_pack)
	_ear = AudioEffectCapture.new()
	_ear.buffer_length = 1.0
	AudioServer.add_bus_effect(BUS, _ear)
	rolling = true
	_began = 0
	_ready_at = Engine.get_frames_drawn() + SETTLE
	return true


func _process(dt: float) -> void:
	if not rolling:
		return
	if Engine.get_frames_drawn() < _ready_at:  # what's in the picture now is still from before: the menu (playtest, R43)
		return
	if _began == 0:
		_began = Time.get_ticks_usec()
		_ear.clear_buffer()
	_next -= dt
	if _next <= 0.0 and _waiting < 3:
		_next = maxf(_next + EVERY, -EVERY)
		_take(Time.get_ticks_usec() - _began)
	_hear()
	if not on_picture.is_valid():
		_drain(_video)
		_drain(_sound)
		if JavaClassWrapper.get_exception() != null:
			failed = "the video maker stopped"
	if failed != "":
		push_warning("Video: " + failed)
		stop_all()


## One picture out of the graphics chip. With Vulkan it arrives a moment later, so nothing has to wait for it.
func _take(at: int) -> void:
	var rd := RenderingServer.get_rendering_device()
	if rd:
		var tex := RenderingServer.texture_get_rd_texture(_pack.get_texture().get_rid())
		_waiting += 1
		if rd.texture_get_data_async(tex, 0, _got.bind(at)) != OK:
			_waiting -= 1
			_got_now(_pack.get_texture().get_image().get_data(), at)
	else:
		_got_now(_pack.get_texture().get_image().get_data(), at)


func _got(data: PackedByteArray, at: int) -> void:
	_waiting = maxi(_waiting - 1, 0)
	if rolling:
		_got_now(data, at)


func _got_now(data: PackedByteArray, at: int) -> void:
	if data.size() != size.x * size.y * 3 / 2:
		failed = "a picture of %d bytes" % data.size()
		return
	pictures += 1
	if on_picture.is_valid():
		on_picture.call(data, at)
		return
	var c: Object = _video.codec
	var k := int(c.dequeueInputBuffer(0))
	if k < 0:                                  # it can't keep up: this one is left out
		return
	var b: Object = c.getInputBuffer(k)
	b.clear()
	var row := size.x * size.y
	if int(_video.tall) == size.y:
		_put(b, data)
	else:                                      # some want room between the brightness and the colour
		_put(b, data.slice(0, row))
		b.position(size.x * int(_video.tall))
		_put(b, data.slice(row))
	c.queueInputBuffer(k, 0, size.x * int(_video.tall) + row / 2, at, 0)


func _hear() -> void:
	var n := _ear.get_frames_available()
	var rate := AudioServer.get_mix_rate()     # a slow phone loses some sound: then the rest still comes at the right time
	var due := int((Time.get_ticks_usec() - _began) * rate / 1000000.0) - n
	if due - _heard > int(rate * 0.12):
		_heard = due
	while n > 0:
		var some := mini(n, 1024)
		n -= some
		var from := _ear.get_buffer(some)
		var out := PackedByteArray()
		out.resize(some * 4)
		for i in some:
			var v := from[i]
			out.encode_s16(i * 4, int(clampf(v.x, -1.0, 1.0) * 32767.0))
			out.encode_s16(i * 4 + 2, int(clampf(v.y, -1.0, 1.0) * 32767.0))
		var at := int(_heard * 1000000.0 / AudioServer.get_mix_rate())
		_heard += some
		if on_picture.is_valid():
			continue
		var c: Object = _sound.codec
		var k := int(c.dequeueInputBuffer(2000))
		if k >= 0:
			var b: Object = c.getInputBuffer(k)
			b.clear()
			_put(b, out)
			c.queueInputBuffer(k, 0, out.size(), at, 0)


# ---------------------------------------------------------------- Android's side
func _open_codecs() -> bool:
	var codecs: Object = JavaClassWrapper.wrap("android.media.MediaCodec")
	var formats: Object = JavaClassWrapper.wrap("android.media.MediaFormat")
	var infos: Object = JavaClassWrapper.wrap("android.media.MediaCodec$BufferInfo")
	var muxers: Object = JavaClassWrapper.wrap("android.media.MediaMuxer")
	var classes: Object = JavaClassWrapper.wrap("java.lang.Class")
	if codecs == null or formats == null or infos == null or muxers == null or classes == null:
		failed = "no video maker"
		return false
	var about: Object = classes.forName("android.media.MediaCodec$BufferInfo")
	_flags = about.getField("flags")
	_took = about.getField("size")
	_when = about.getField("presentationTimeUs")
	var f: Object = formats.createVideoFormat("video/avc", size.x, size.y)
	for k: Array in [["color-format", 21], ["bitrate", 9000000], ["frame-rate", 30], ["i-frame-interval", 1], ["color-standard", 1], ["color-range", 2], ["color-transfer", 3]]:
		f.setInteger(k[0], k[1])
	var s: Object = formats.createAudioFormat("audio/mp4a-latm", int(AudioServer.get_mix_rate()), 2)
	for k: Array in [["aac-profile", 2], ["bitrate", 160000], ["max-input-size", 16384]]:
		s.setInteger(k[0], k[1])
	_video = {"codec": codecs.createEncoderByType("video/avc"), "info": _info(), "track": -1, "tall": size.y, "done": false}
	_sound = {"codec": codecs.createEncoderByType("audio/mp4a-latm"), "info": _info(), "track": -1, "done": false}
	if _wrong("making them") or _video.codec == null or _sound.codec == null:
		return false
	_video.codec.configure(f, null, null, 1)
	_sound.codec.configure(s, null, null, 1)
	if _wrong("setting them up"):
		return false
	_video.codec.start()
	_sound.codec.start()
	var way: Object = _video.codec.getInputFormat()
	if way != null and way.containsKey("slice-height"):
		_video.tall = maxi(int(way.getInteger("slice-height")), size.y)
	if way != null and way.containsKey("stride") and int(way.getInteger("stride")) > size.x:
		failed = "rows of %d" % int(way.getInteger("stride"))
		return false
	_muxer = muxers.MediaMuxer(ProjectSettings.globalize_path(FILE), 0)
	return not _wrong("starting") and _muxer != null


## Written out in full: Godot only finds the version of put with three arguments.
func _put(b: Object, what: PackedByteArray) -> void:
	b.put(what, 0, what.size())


## A class inside another one: Godot calls its maker by the whole last part of the name.
func _info() -> Object:
	return JavaClassWrapper.wrap("android.media.MediaCodec$BufferInfo").call("MediaCodec$BufferInfo")


func _wrong(where: String) -> bool:
	var e: Object = JavaClassWrapper.get_exception()
	if e != null:
		failed = "%s: %s" % [where, str(e.toString())]
		push_warning("Video: " + failed)
	return e != null


## What the video maker has finished goes into the file. Both have to say what they'll send before the file can start.
func _drain(d: Dictionary) -> void:
	while not d.done:
		var k := int(d.codec.dequeueOutputBuffer(d.info, 0))
		if k == -2:
			d.track = int(_muxer.addTrack(d.codec.getOutputFormat()))
			if int(_video.track) >= 0 and int(_sound.track) >= 0:
				_muxer.start()
				_muxing = true
			continue
		if k < 0:
			return
		var flags := int(_flags.getInt(d.info))
		if flags & 4:
			d.done = true
		if int(_took.getInt(d.info)) > 0 and not flags & 2:      # 2: what the file already knows from the format
			if not _muxing:                                      # the other one isn't ready: let this wait in its buffer
				_held.append([d, k, d.info])
				d.info = _info()
				if _held.size() > 40:
					failed = "one of the two never started"
				continue
			_flush()
			_muxer.writeSampleData(d.track, d.codec.getOutputBuffer(k), d.info)
		d.codec.releaseOutputBuffer(k, false)


func _flush() -> void:
	for h: Array in _held:
		_muxer.writeSampleData(h[0].track, h[0].codec.getOutputBuffer(h[1]), h[2])
		h[0].codec.releaseOutputBuffer(h[1], false)
	_held.clear()


## The highlight is over: finish the file and put it in the gallery. True if there's a video.
func finish(title: String) -> bool:
	if not rolling:
		return false
	rolling = false
	var ok := true
	for d: Dictionary in [_video, _sound]:
		var k := int(d.codec.dequeueInputBuffer(200000))
		if k < 0:
			ok = false
			continue
		d.codec.queueInputBuffer(k, 0, 0, Time.get_ticks_usec() - _began, 4)
	var until := Time.get_ticks_msec() + 3000
	while ok and not (_video.done and _sound.done) and Time.get_ticks_msec() < until:
		_drain(_video)
		_drain(_sound)
		OS.delay_msec(2)
	ok = ok and _muxing and _video.done and pictures > 5
	if ok:
		_flush()
		_muxer.stop()
		_muxing = false
	ok = ok and not _wrong("finishing")
	stop_all()
	ok = ok and _to_gallery(title)
	DirAccess.remove_absolute(FILE)
	return ok


func stop_all() -> void:
	rolling = false
	if _pack:
		_pack.queue_free()
		_pack = null
	if _ear:
		for k in range(AudioServer.get_bus_effect_count(BUS) - 1, -1, -1):
			if AudioServer.get_bus_effect(BUS, k) == _ear:
				AudioServer.remove_bus_effect(BUS, k)
		_ear = null
	for d: Dictionary in [_video, _sound]:
		if d.get("codec") != null:
			d.codec.release()
	if _muxer != null:
		_muxer.release()
	_video = {}
	_sound = {}
	_muxer = null
	_muxing = false
	_held.clear()
	if OS.get_name() == "Android":
		JavaClassWrapper.get_exception()             # whatever is left of a try that went wrong


func _to_gallery(title: String) -> bool:
	var act: Object = Engine.get_singleton("AndroidRuntime").getActivity()
	var what: Object = JavaClassWrapper.wrap("android.content.ContentValues").ContentValues()
	what.put("_display_name", title.validate_filename() + ".mp4")
	what.put("mime_type", "video/mp4")
	what.put("relative_path", "Movies/Broomball")
	var where: Object = JavaClassWrapper.wrap("android.provider.MediaStore$Video$Media").getContentUri("external_primary")
	var box: Object = act.getContentResolver()
	var to: Object = box.insert(where, what)
	if _wrong("the gallery") or to == null:
		return false
	var out: Object = box.openOutputStream(to)
	var f := FileAccess.open(FILE, FileAccess.READ)
	if _wrong("the gallery") or out == null or f == null:
		return false
	while f.get_position() < f.get_length():
		var some := f.get_buffer(262144)
		out.write(some, 0, some.size())
	out.close()
	if _wrong("writing it"):
		return false
	uri = to
	return true


## In the phone's own video player.
static func show(video: Object) -> void:
	var act: Object = Engine.get_singleton("AndroidRuntime").getActivity()
	var go: Object = JavaClassWrapper.wrap("android.content.Intent").Intent("android.intent.action.VIEW")
	go.setDataAndType(video, "video/mp4")
	go.addFlags(1)
	act.startActivity(go)
	JavaClassWrapper.get_exception()
