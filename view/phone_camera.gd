class_name PhoneCamera
extends RefCounted
## Asks the phone's own camera app for one photo. The game never uses the camera itself, so it needs no permission for it.
## The photo lands in a file of the game's own, and is thrown away as soon as it's been read.

const FILE := "user://camera.jpg"
const CODE := 4107                               # any number: tells Android an answer is wanted
var waiting := false
var _next := 0.0
var _size := 0


static func there() -> bool:
	return OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime")


static func tidy() -> void:
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)


## False if there's no camera app, or it won't open.
func ask() -> bool:
	tidy()
	waiting = false
	if not there():
		return false
	var act: Object = Engine.get_singleton("AndroidRuntime").getActivity()
	var file_class: Object = JavaClassWrapper.wrap("java.io.File")
	var share: Object = JavaClassWrapper.wrap("androidx.core.content.FileProvider")
	var intent_class: Object = JavaClassWrapper.wrap("android.content.Intent")
	var clip: Object = JavaClassWrapper.wrap("android.content.ClipData")
	if act == null or file_class == null or share == null or intent_class == null or clip == null:
		return false
	var file: Object = file_class.File(ProjectSettings.globalize_path(FILE))
	var uri: Object = share.getUriForFile(act, str(act.getPackageName()) + ".fileprovider", file)
	if uri == null or JavaClassWrapper.get_exception() != null:
		return false
	var ask_for: Object = intent_class.Intent("android.media.action.IMAGE_CAPTURE")
	ask_for.putExtra("output", uri)
	ask_for.setClipData(clip.newRawUri("", uri))
	ask_for.addFlags(3)                          # the camera may read and write that one file
	ask_for.putExtra("android.intent.extras.CAMERA_FACING", 1)               # the front camera, on phones that listen to this
	ask_for.putExtra("android.intent.extra.USE_FRONT_CAMERA", true)
	act.startActivityForResult(ask_for, CODE)
	waiting = JavaClassWrapper.get_exception() == null
	_next = 0.0
	_size = 0
	return waiting


## Has the photo arrived? True once, when the whole file is there.
func came(dt: float) -> bool:
	_next -= dt
	if not waiting or _next > 0.0:
		return false
	_next = 0.25
	var f := FileAccess.open(FILE, FileAccess.READ)
	var now := f.get_length() if f else 0
	var done := now > 0 and now == _size
	_size = now
	if done:
		waiting = false
	return done
