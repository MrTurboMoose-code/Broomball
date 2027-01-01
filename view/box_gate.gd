class_name BoxGate
extends Node3D
## The door in the boards at one penalty box. Whoever is on their way through calls hold() every frame; it shuts by itself behind them.
## The hole and the door itself are made in tools/blender/arena.py.

static var HINGE_Z := -12.635:
	get: return -Rink.HALF_WID - 0.135
const WIDE := 1.52                       # how far it opens (radians)
const QUICK := 3.4                       # how fast, as a share of that a second
var open := 0.0                          # 0 shut, 1 wide open
var moved := ""                          # "opens" or "shuts", for one frame, for the sound
var _side: float
var _hold := 0.0


func _init(side: float) -> void:
	_side = side
	position = Vector3(side * Rink.BOX_GATE.x, 0.0, HINGE_Z)


func add_part(mi: MeshInstance3D) -> void:
	mi.get_parent().remove_child(mi)
	mi.owner = null
	add_child(mi)
	mi.position = -position


func hold() -> void:
	_hold = 0.2


## For a new game: shut, whatever it was doing.
func shut() -> void:
	_hold = 0.0
	open = 0.0
	rotation.y = 0.0


func _process(dt: float) -> void:
	_hold -= dt
	var was := open
	open = move_toward(open, 1.0 if _hold > 0.0 else 0.0, dt * QUICK)
	moved = "opens" if was <= 0.0 and open > 0.0 else ("shuts" if was > 0.0 and open <= 0.0 else "")
	if open != was:
		rotation.y = _side * WIDE * smoothstep(0.0, 1.0, open)
