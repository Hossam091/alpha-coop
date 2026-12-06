extends Node2D
## Endless side-view ground.
## Keeps a strip of identical, deterministic segments covering the range the view
## asked for. Because every segment is drawn the same way and they sit exactly
## next to each other, scrolling shows no seams and no gaps, and there is no end.

const SEGMENT_WIDTH: float = 256.0
const GROUND_HEIGHT: float = 340.0

var _segments: Dictionary = {}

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

func _make_segment(index: int) -> Node2D:
	var segment := Node2D.new()
	segment.name = "Segment%d" % index
	segment.position = Vector2(float(index) * SEGMENT_WIDTH, 0.0)

	var dirt := Polygon2D.new()
	dirt.color = Color(0.55, 0.36, 0.2)
	dirt.polygon = PackedVector2Array([
		Vector2(0, 0), Vector2(SEGMENT_WIDTH, 0),
		Vector2(SEGMENT_WIDTH, GROUND_HEIGHT), Vector2(0, GROUND_HEIGHT),
	])
	segment.add_child(dirt)

	var grass := Polygon2D.new()
	grass.color = Color(0.36, 0.74, 0.22)
	grass.polygon = PackedVector2Array([
		Vector2(0, 0), Vector2(SEGMENT_WIDTH, 0),
		Vector2(SEGMENT_WIDTH, 26), Vector2(0, 26),
	])
	segment.add_child(grass)

	var edge := Polygon2D.new()
	edge.color = Color(0.5, 0.88, 0.32)
	edge.polygon = PackedVector2Array([
		Vector2(0, 0), Vector2(SEGMENT_WIDTH, 0),
		Vector2(SEGMENT_WIDTH, 5), Vector2(0, 5),
	])
	segment.add_child(edge)

	var seam := Polygon2D.new()
	seam.color = Color(0.24, 0.55, 0.15)
	seam.polygon = PackedVector2Array([
		Vector2(0, 26), Vector2(SEGMENT_WIDTH, 26),
		Vector2(SEGMENT_WIDTH, 32), Vector2(0, 32),
	])
	segment.add_child(seam)

	var rng := RandomNumberGenerator.new()
	rng.seed = index * 7919 + 13
	for i in 5:
		var px: float = rng.randf_range(16.0, SEGMENT_WIDTH - 16.0)
		var py: float = rng.randf_range(50.0, 190.0)
		var spot := Polygon2D.new()
		spot.color = Color(0.46, 0.29, 0.16)
		spot.polygon = PackedVector2Array([
			Vector2(px - 9.0, py), Vector2(px, py - 5.0), Vector2(px + 9.0, py), Vector2(px, py + 5.0),
		])
		segment.add_child(spot)

	add_child(segment)
	return segment
