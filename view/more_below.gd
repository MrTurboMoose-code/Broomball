class_name MoreBelow
extends Control
## On a list that's longer than its place: it fades out where it goes on, with an arrow that moves that way (playtest, R48: "a bit more clear that a menu can scroll").

const FADE := 64.0                       # how high the fading edge is
const LEAST := 6.0                       # this little to go doesn't count
var up := 0.0                            # how clear each of them is now, 0 to 1
var down := 0.0
var _t := 0.0


static func on(roll: ScrollContainer) -> void:
	if roll.has_meta("more"):
		return
	var m := MoreBelow.new()
	m.top_level = true                   # over the list, not in it
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.focus_mode = Control.FOCUS_NONE
	roll.set_meta("more", m)
	roll.add_child(m)


## How much there is above and below what you see (pixels).
static func hidden(roll: ScrollContainer) -> Vector2:
	var bar := roll.get_v_scroll_bar()
	return Vector2(bar.value, maxf(bar.max_value - bar.page - bar.value, 0.0))


func _process(dt: float) -> void:
	var roll: ScrollContainer = get_parent()
	global_position = roll.global_position
	size = roll.size
	_t += dt
	var to := hidden(roll)
	up = move_toward(up, float(to.x > LEAST), dt * 6.0)
	down = move_toward(down, float(to.y > LEAST), dt * 6.0)
	queue_redraw()


func _draw() -> void:
	var bob := absf(sin(_t * 3.2)) * 7.0
	if up > 0.0:
		_edge(0.0, 1.0, up, bob)
	if down > 0.0:
		_edge(size.y, -1.0, down, bob)


func _edge(y: float, way: float, a: float, bob: float) -> void:
	var dark := Color(Style.INK, 0.94 * a)
	var none := Color(Style.INK, 0.0)
	draw_polygon([Vector2(0, y), Vector2(size.x, y), Vector2(size.x, y + FADE * way), Vector2(0, y + FADE * way)], [dark, dark, none, none])
	var c := Vector2(size.x * 0.5, y + (20.0 - bob) * way)
	draw_polyline([c + Vector2(-22, 12.0 * way), c, c + Vector2(22, 12.0 * way)], Color(Style.HOT, a), 7.0, true)
