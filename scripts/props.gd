extends Node2D
## Scattered pixel-art props along the endless path: round pastel trees, low
## speckled bushes and small wooden crates. Placement is deterministic per cell,
## so scrolling back shows exactly the same props and nothing pops in or out.

const CELL: float = 132.0
const PS: float = 4.0

const TRUNK: Color = Color(0.725, 0.478, 0.353)
const TRUNK_DARK: Color = Color(0.627, 0.396, 0.298)
const LEAF_SAGE: Color = Color(0.690, 0.769, 0.671)
const LEAF_KHAKI: Color = Color(0.804, 0.773, 0.620)
const LEAF_PEACH: Color = Color(0.910, 0.784, 0.667)
const LEAF_LIGHT: Color = Color(0.816, 0.863, 0.588)
const BUSH: Color = Color(0.722, 0.792, 0.647)
const BUSH_HI: Color = Color(0.827, 0.867, 0.647)
const CRATE: Color = Color(0.784, 0.557, 0.439)
const CRATE_HI: Color = Color(0.886, 0.663, 0.545)
const CRATE_DARK: Color = Color(0.584, 0.388, 0.345)

var _cells: Dictionary = {}

func set_range(left: float, right: float) -> void:
	if right <= left:
		return
	var first: int = int(floor(left / CELL)) - 1
	var last: int = int(floor(right / CELL)) + 1
	if last - first > 80:
		return
	for index in range(first, last + 1):
		if not _cells.has(index):
			var node: Node2D = _make_prop(index)
			if node != null:
				_cells[index] = node
	var stale: Array = []
	for index in _cells.keys():
		if index < first - 2 or index > last + 2:
			stale.append(index)
	for index in stale:
		var node: Node2D = _cells[index]
		_cells.erase(index)
		if is_instance_valid(node):
			node.queue_free()

func prop_count() -> int:
	return _cells.size()

func _make_prop(index: int) -> Node2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = index * 104729 + 7
	var roll: float = rng.randf()
	var kind: int = 0
	if roll < 0.34:
		kind = 1
	elif roll < 0.60:
		kind = 2
	elif roll < 0.74:
		kind = 3
	else:
		return null
	var node := Node2D.new()
	node.name = "Prop%d" % index
	node.position = Vector2(float(index) * CELL + rng.randf_range(18.0, CELL - 18.0), 0.0)
	if kind == 1:
		_tree(node, rng.randf_range(0.85, 1.35), rng.randi_range(0, 2))
	elif kind == 2:
		_bush(node, rng.randf_range(0.8, 1.3))
	else:
		_crate(node, rng.randf_range(0.8, 1.1))
	add_child(node)
	return node

func _rect(parent: Node2D, x: float, y: float, w: float, h: float, color: Color) -> void:
	var poly := Polygon2D.new()
	poly.color = color
	poly.polygon = PackedVector2Array([
		Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h),
	])
	parent.add_child(poly)

func _blob(parent: Node2D, cx: float, cy: float, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	var steps := 40
	for i in steps:
		var a: float = TAU * float(i) / float(steps)
		var px: float = round((cx + cos(a) * rx) / PS) * PS
		var py: float = round((cy + sin(a) * ry) / PS) * PS
		pts.append(Vector2(px, py))
	var poly := Polygon2D.new()
	poly.color = color
	poly.polygon = pts
	parent.add_child(poly)

func _tree(node: Node2D, s: float, variant: int) -> void:
	var trunk_w: float = round(10.0 * s / PS) * PS
	var trunk_h: float = round(38.0 * s / PS) * PS
	_rect(node, -trunk_w * 0.5, -trunk_h, trunk_w, trunk_h, TRUNK)
	_rect(node, -trunk_w * 0.5, -PS * 2.0, trunk_w, PS * 2.0, TRUNK_DARK)
	_rect(node, -trunk_w * 0.5 + trunk_w * 0.5 - PS * 0.5, -trunk_h, PS, trunk_h * 0.6, TRUNK_DARK)
	var palette: Array = [LEAF_SAGE, LEAF_KHAKI, LEAF_PEACH, LEAF_LIGHT]
	if variant == 1:
		palette = [LEAF_SAGE, LEAF_KHAKI, LEAF_LIGHT, LEAF_LIGHT]
	elif variant == 2:
		palette = [LEAF_KHAKI, LEAF_SAGE, LEAF_PEACH, LEAF_KHAKI]
	var base_y: float = -trunk_h
	for i in 4:
		var rx: float = round((34.0 - float(i) * 5.0) * s / PS) * PS
		var ry: float = round((19.0 - float(i) * 3.0) * s / PS) * PS
		var cy: float = base_y - float(i) * round(15.0 * s / PS) * PS
		_blob(node, 0.0, cy, rx, ry, palette[i])

func _bush(node: Node2D, s: float) -> void:
	var w: float = round(30.0 * s / PS) * PS
	var h: float = round(16.0 * s / PS) * PS
	_blob(node, 0.0, -h * 0.55, w, h, BUSH)
	_blob(node, -w * 0.55, -h * 0.35, w * 0.55, h * 0.62, BUSH)
	_blob(node, w * 0.5, -h * 0.4, w * 0.5, h * 0.58, BUSH)
	for i in 5:
		var sx: float = round((-w + float(i) * w * 0.45) / PS) * PS
		_rect(node, sx, -h * 0.75, PS, PS, BUSH_HI)

func _crate(node: Node2D, s: float) -> void:
	var side: float = round(40.0 * s / PS) * PS
	_rect(node, -side * 0.5, -side, side, side, CRATE)
	_rect(node, -side * 0.5, -side, side, PS, CRATE_HI)
	_rect(node, -side * 0.5, -side, PS, side, CRATE_DARK)
	_rect(node, side * 0.5 - PS, -side, PS, side, CRATE_DARK)
	_rect(node, -side * 0.5, -PS, side, PS, CRATE_DARK)
	_rect(node, -side * 0.25, -side * 0.75, side * 0.5, PS, CRATE_DARK)
	_rect(node, -side * 0.25, -side * 0.4, side * 0.5, PS, CRATE_DARK)
