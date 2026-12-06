extends Camera2D
## A player's own camera. Follows the middle of the player(s) it was given,
## keeps a fixed height, and zooms out a little when two local players spread
## apart. It only reads positions; it never moves anything.

@export var fixed_y: float = -150.0
@export var smooth: float = 8.0
@export var min_zoom: float = 0.78
@export var fit_margin: float = 700.0

func _ready() -> void:
	position.y = fixed_y
	enabled = true

func snap_to(points: Array) -> void:
	var middle: Vector2 = _midpoint(points)
	position = Vector2(middle.x, fixed_y)
	_apply_zoom(points, 1.0, true)

func follow_points(points: Array, delta: float) -> void:
	var middle: Vector2 = _midpoint(points)
	var wanted := Vector2(middle.x, fixed_y)
	position = position.lerp(wanted, clampf(smooth * delta, 0.0, 1.0))
	_apply_zoom(points, delta, false)

func visible_left() -> float:
	return position.x - visible_half_width() - 120.0

func visible_right() -> float:
	return position.x + visible_half_width() + 120.0

func visible_half_width() -> float:
	var width: float = get_viewport_rect().size.x
	return (width / maxf(zoom.x, 0.01)) * 0.5

func _midpoint(points: Array) -> Vector2:
	if points.is_empty():
		return Vector2.ZERO
	var total := Vector2.ZERO
	for point in points:
		total += point
	return total / float(points.size())

func _apply_zoom(points: Array, delta: float, instant: bool) -> void:
	var width: float = get_viewport_rect().size.x
	var spread: float = 0.0
	if points.size() > 1:
		var min_x: float = INF
		var max_x: float = -INF
		for point in points:
			min_x = minf(min_x, point.x)
			max_x = maxf(max_x, point.x)
		spread = max_x - min_x
	var wanted: float = clampf(width / maxf(spread + fit_margin, width), min_zoom, 1.0)
	var z: float = wanted if instant else lerpf(zoom.x, wanted, clampf(4.0 * delta, 0.0, 1.0))
	zoom = Vector2(z, z)
