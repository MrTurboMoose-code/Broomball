class_name PhoneSpeed
extends RefCounted
## What only Android itself knows or can do: how much memory the phone has, and keeping its processor awake during a game.

var _session: Object
var _began := 0


static func _there() -> bool:
	return OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime")


## The phone's memory in bytes. Godot doesn't know it on Android. -1 = no idea.
static func memory() -> int:
	if not _there():
		return -1
	var system: Object = JavaClassWrapper.wrap("android.system.Os")
	var pages: int = system.sysconf(98)                    # _SC_PHYS_PAGES, and _SC_PAGESIZE
	var each: int = system.sysconf(39)
	return pages * each if JavaClassWrapper.get_exception() == null and pages > 0 and each > 0 else -1


## Tells Android how long a picture may take (ms), so it doesn't let the processor doze off in the middle of a game. Needs Android 12; older ones just go without.
func start(target: float) -> void:
	if _session or not _there() or int(JavaClassWrapper.wrap("android.os.Build$VERSION").SDK_INT) < 31:
		return
	var hints: Object = Engine.get_singleton("AndroidRuntime").getActivity().getSystemService("performance_hint")
	if hints:
		_session = hints.createHintSession(PackedInt32Array([int(JavaClassWrapper.wrap("android.os.Process").myTid())]), int(target * 1e6))
	if JavaClassWrapper.get_exception() != null:
		_session = null


func stop() -> void:
	if _session:
		_session.close()
		_session = null
	_began = 0


func picture_begins() -> void:
	_began = Time.get_ticks_usec()


func picture_done() -> void:
	if _session and _began > 0:
		_session.reportActualWorkDuration(maxi(Time.get_ticks_usec() - _began, 1) * 1000)
	_began = 0
