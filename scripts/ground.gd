extends Node2D
## Endless side-view ground, drawn as flat pixel art.
##
## Top to bottom: a bright edge band, a light band with blades, a deeper band with
## little dashes, then a brick base with mortar lines and the odd inset square.
## Every strip is built the same way on a 256 px segment whose pattern divides
## exactly, so neighbouring segments line up and the endless scroll shows no seam.
##
## Colours come from scripts/environments.gd. The top band also changes shape:
## a hot rim in the lava, a snow cap in the snow.

const SEGMENT_WIDTH: float = 256.0
const GROUND_HEIGHT: float = 340.0
const PS: float = 4.0

const EDGE_H: float = 8.0
const GRASS_LIGHT_Y: float = 8.0
const GRASS_LIGHT_H: float = 18.0
const GRASS_BODY_Y: float = 26.0
const GRASS_BODY_H: float = 24.0
const BRICK_Y: float = 50.0

const ROW_H: float = 24.0
const FACE_H: float = 20.0
const PITCH: float = 64.0
const FACE_W: float = 58.0

const TOP_PLAIN: int = 0
const TOP_HOT: int = 1
const TOP_SNOW: int = 2

const Environments = preload("res://scripts/environments.gd")

var environment: int = 0
var _pal: Dictionary = Environments.palette(0)
var _top: int = TOP_PLAIN
var _segments: Dictionary = {}

func set_environment(id: int) -> void:
	if id == environment and not _segments.is_empty():
		return
	environment = id
	_pal = Environments.palette(id)
	match id:
		Environments.LAVA:
			_top = TOP_HOT
		Environments.SNOW:
			_top = TOP_SNOW
		_:
			_top = TOP_PLAIN
	for node in _segments.values():
		if is_instance_valid(node):
			remove_child(node)
			node.queue_free()
	_segments.clear()

## 0 = invisible, 1 = solid, so the world can crossfade one ground into the next.
func set_alpha(alpha: float) -> void:
	modulate.a = clampf(alpha, 0.0, 1.0)

func set_range(left: float, right: float) -> void:
	if right <= left:
		return
	var first: int = int(floor(left / SEGMENT_WIDTH)) - 1
	var last: int = int(floor(right / SEGMENT_WIDTH)) + 1
	if last - first > 60:
		return
	for index in range(first, last + 1):
		if not _segments.has(index):
			_segments[index] = _make_segment(index)
	var stale: Array = []
	for index in _segments.keys():
		if index < first - 2 or index > last + 2:
			stale.append(index)
	for index in stale:
		var node: Node = _segments[index]
		_segments.erase(index)
		if is_instance_valid(node):
			node.queue_free()

func segment_count() -> int:
	return _segments.size()

func covered_range() -> Vector2:
	if _segments.is_empty():
		return Vector2.ZERO
	var keys: Array = _segments.keys()
	keys.sort()
	return Vector2(float(keys[0]) * SEGMENT_WIDTH, float(keys[keys.size() - 1] + 1) * SEGMENT_WIDTH)

func _rect(parent: Node2D, x: float, y: float, w: float, h: float, color: Color) -> Polygon2D:
	var poly := Polygon2D.new()
	poly.color = color
	poly.polygon = PackedVector2Array([
		Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h),
	])
	parent.add_child(poly)
	return poly

func _make_segment(index: int) -> Node2D:
	var segment := Node2D.new()
	segment.name = "Segment%d" % index
	segment.position = Vector2(float(index) * SEGMENT_WIDTH, 0.0)

	var rng := RandomNumberGenerator.new()
	rng.seed = index * 7919 + 13

	# the top band: bright edge, light band, deeper band
	_rect(segment, 0.0, 0.0, SEGMENT_WIDTH, EDGE_H, _pal["grass_edge"])
	if _top == TOP_SNOW:
		var lip_x: float = 0.0
		while lip_x < SEGMENT_WIDTH:
			var w: float = 4.0 * float(rng.randi_range(2, 4))
			var h: float = 4.0 * float(rng.randi_range(1, 2))
			_rect(segment, lip_x, -h, w, h, _pal["grass_edge"])
			lip_x += w
	elif _top == TOP_HOT:
		_rect(segment, 0.0, 0.0, SEGMENT_WIDTH, PS, _pal["speck"])
	_rect(segment, 0.0, GRASS_LIGHT_Y, SEGMENT_WIDTH, GRASS_LIGHT_H, _pal["grass_light"])
	_rect(segment, 0.0, GRASS_BODY_Y, SEGMENT_WIDTH, GRASS_BODY_H, _pal["grass_body"])

	# little blades standing in the light band
	for i in 9:
		var bx: float = round(rng.randf_range(4.0, SEGMENT_WIDTH - 8.0) / PS) * PS
		var bh: float = 4.0 * float(rng.randi_range(1, 3))
		_rect(segment, bx, GRASS_LIGHT_Y + 12.0 - bh, PS, bh, _pal["blade"])

	# tufts poking up above the edge into the field
	for i in 4:
		var tx0: float = round(rng.randf_range(6.0, SEGMENT_WIDTH - 10.0) / PS) * PS
		var th0: float = 4.0 * float(rng.randi_range(1, 2))
		_rect(segment, tx0, -th0, PS, th0, _pal["blade"])

	# light dashes in the deeper band
	for i in 7:
		var sx: float = round(rng.randf_range(4.0, SEGMENT_WIDTH - 8.0) / PS) * PS
		var sy: float = round(rng.randf_range(GRASS_BODY_Y + 6.0, GRASS_BODY_Y + GRASS_BODY_H - 8.0) / PS) * PS
		_rect(segment, sx, sy, PS * 2.0, PS, _pal["speck"])

	# brick base: mortar field, then brick faces
	var brick_h: float = GROUND_HEIGHT - BRICK_Y
	_rect(segment, 0.0, BRICK_Y, SEGMENT_WIDTH, brick_h, _pal["mortar"])

	var rows: int = int(ceil(brick_h / ROW_H))
	for r in range(rows):
		var y: float = BRICK_Y + float(r) * ROW_H
		var row_face: float = minf(FACE_H, GROUND_HEIGHT - y)
		if row_face <= 0.0:
			continue
		if r == 0:
			for c in range(8):
				var tx: float = float(c) * 32.0
				_rect(segment, tx, y, 20.0, row_face, _pal["brick"])
				_rect(segment, tx, y, 20.0, PS, _pal["brick_hi"])
			continue
		var offset: float = 0.0 if r % 2 == 0 else PITCH * 0.5
		for c in range(-1, 5):
			var bx2: float = offset + float(c) * PITCH
			if bx2 >= SEGMENT_WIDTH:
				continue
			_rect(segment, bx2, y, FACE_W, row_face, _pal["brick"])
			_rect(segment, bx2, y, FACE_W, PS, _pal["brick_hi"])
			if (r * 3 + c * 7) % 5 == 0 and row_face >= FACE_H:
				var mx: float = bx2 + (FACE_W - 16.0) * 0.5
				var my: float = y + (FACE_H - 12.0) * 0.5
				_rect(segment, mx, my, 16.0, PS, _pal["brick_dark"])
				_rect(segment, mx, my + 8.0, 16.0, PS, _pal["brick_dark"])
				_rect(segment, mx, my, PS, 12.0, _pal["brick_dark"])
				_rect(segment, mx + 12.0, my, PS, 12.0, _pal["brick_dark"])

	add_child(segment)
	return segment
