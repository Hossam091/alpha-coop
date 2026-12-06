extends Node2D
## Light weather over the backdrop: embers rising in the lava, snow falling in
## the snow, rain falling in the storm. Only the backdrop owns one of these, so it
## is drawn once per screen, never per player.

const W: float = 1152.0
const H: float = 648.0

var kind: int = 0
var tint: Color = Color(1, 1, 1)

var _pos: Array = []
var _speed: Array = []
var _size: Array = []

func setup(new_kind: int, color: Color) -> void:
	kind = new_kind
	tint = color
	_pos.clear()
	_speed.clear()
	_size.clear()
	if kind == 0:
		queue_redraw()
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var count: int = 70 if kind == 1 else (60 if kind == 2 else 90)
	for i in count:
		_pos.append(Vector2(rng.randf_range(0.0, W), rng.randf_range(0.0, H)))
		if kind == 1:
			_speed.append(Vector2(rng.randf_range(-8.0, 8.0), rng.randf_range(-46.0, -18.0)))
			_size.append(4.0 * float(rng.randi_range(1, 2)))
		elif kind == 2:
			_speed.append(Vector2(rng.randf_range(-10.0, 10.0), rng.randf_range(22.0, 52.0)))
			_size.append(4.0)
		else:
			_speed.append(Vector2(rng.randf_range(-90.0, -40.0), rng.randf_range(520.0, 760.0)))
			_size.append(12.0)

func _process(delta: float) -> void:
	if kind == 0:
		return
	for i in _pos.size():
		var p: Vector2 = _pos[i]
		var v: Vector2 = _speed[i]
		p += v * delta
		if p.y < -20.0:
			p = Vector2(fposmod(p.x, W), H + 10.0)
		elif p.y > H + 20.0:
			p = Vector2(fposmod(p.x, W), -10.0)
		if p.x < -10.0:
			p.x += W
		elif p.x > W + 10.0:
			p.x -= W
		_pos[i] = p
	queue_redraw()

func _draw() -> void:
	if kind == 0:
		return
	for i in _pos.size():
		var p: Vector2 = _pos[i]
		var s: float = _size[i]
		if kind == 1:
			draw_rect(Rect2(p.x, p.y, s, s), tint)
		elif kind == 2:
			draw_rect(Rect2(p.x, p.y, s, s), tint)
		else:
			draw_rect(Rect2(p.x, p.y, 1.0, s), Color(tint.r, tint.g, tint.b, 0.55))
