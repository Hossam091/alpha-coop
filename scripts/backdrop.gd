extends CanvasLayer
## Pixel-art backdrop for the side view.
##
## Sky gradient, flat pixel clouds, a blue-grey mountain range and rolling green
## hills. Every layer is drawn once over a TILE-wide strip and repeated, so the
## endless scroll never shows a seam, and each layer slides at its own speed
## (parallax) as the camera moves.

const TILE: float = 1152.0
const PS: float = 4.0
const GROUND_LINE: float = 474.0

const SKY_TOP: Color = Color(0.780, 0.863, 0.843)
const SKY_MID: Color = Color(0.831, 0.871, 0.835)
const CREAM: Color = Color(0.957, 0.878, 0.784)
const CLOUD: Color = Color(0.961, 0.902, 0.827)
const MOUNT: Color = Color(0.706, 0.765, 0.757)
const MOUNT_2: Color = Color(0.788, 0.827, 0.816)
const HILL_FAR: Color = Color(0.796, 0.851, 0.749)
const HILL_MID: Color = Color(0.757, 0.820, 0.714)
const HILL_NEAR: Color = Color(0.710, 0.784, 0.667)

var _parallax: Node2D = null
var _layers: Array = []
var _cloud_layer: Node2D = null
var _drift: float = 0.0

func _ready() -> void:
	_build_sky()
	_parallax = Node2D.new()
	_parallax.name = "Parallax"
	add_child(_parallax)
	_build_mountains()
	_build_hills()
	_build_clouds()

func _process(delta: float) -> void:
	_drift += delta * 4.0

## Called by the view every frame with the camera it is following.
func update_view(cam_x: float, zoom: float) -> void:
	if _parallax == null:
		return
	_parallax.scale = Vector2(zoom, zoom)
	_parallax.position = Vector2(576.0 * (1.0 - zoom), 324.0 * (1.0 - zoom))
	for entry in _layers:
		var node: Node2D = entry[0]
		var factor: float = entry[1]
		node.position.x = -fposmod(cam_x * factor, TILE)
	if _cloud_layer != null:
		_cloud_layer.position.x = -fposmod(cam_x * 0.07 + _drift, TILE)

func _build_sky() -> void:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.38, 0.60, 1.0])
	grad.colors = PackedColorArray([SKY_TOP, SKY_MID, CREAM, CREAM])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 8
	tex.height = 160
	tex.fill_from = Vector2(0.0, 0.0)
	tex.fill_to = Vector2(0.0, 1.0)
	var sky := TextureRect.new()
	sky.name = "Sky"
	sky.texture = tex
	sky.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sky.position = Vector2.ZERO
	sky.size = Vector2(TILE, 648.0)
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(sky)

func _new_layer(factor: float) -> Node2D:
	var layer := Node2D.new()
	_parallax.add_child(layer)
	_layers.append([layer, factor])
	for k in 3:
		var copy := Node2D.new()
		copy.position.x = float(k - 1) * TILE
		layer.add_child(copy)
	return layer

func _build_mountains() -> void:
	var layer := _new_layer(0.14)
	var peaks: Array = [
		Vector2(0.0, 344.0), Vector2(230.0, 284.0), Vector2(470.0, 332.0),
		Vector2(700.0, 270.0), Vector2(940.0, 336.0), Vector2(1152.0, 344.0),
	]
	for copy in layer.get_children():
		_ridge(copy, MOUNT, 430.0, peaks)

func _shift_peaks(peaks: Array, dx: float, dy: float) -> Array:
	var out: Array = []
	for p in peaks:
		out.append(Vector2(fposmod(p.x + dx, TILE), p.y + dy))
	return out

func _ridge(node: Node2D, color: Color, base_y: float, peaks: Array) -> void:
	var pts := PackedVector2Array()
	var x := 0.0
	while x <= TILE + 0.01:
		var y: float = _ridge_height(peaks, x)
		y = round(y / PS) * PS
		pts.append(Vector2(x, y))
		x += PS
	pts.append(Vector2(TILE, base_y + 260.0))
	pts.append(Vector2(0.0, base_y + 260.0))
	var poly := Polygon2D.new()
	poly.color = color
	poly.polygon = pts
	node.add_child(poly)

func _ridge_height(peaks: Array, x: float) -> float:
	var prev: Vector2 = peaks[0]
	for i in range(1, peaks.size()):
		var next: Vector2 = peaks[i]
		if x <= next.x:
			var span: float = maxf(next.x - prev.x, 0.001)
			var t: float = clampf((x - prev.x) / span, 0.0, 1.0)
			return lerpf(prev.y, next.y, t)
		prev = next
	return peaks[peaks.size() - 1].y

func _build_hills() -> void:
	var far := _new_layer(0.30)
	for copy in far.get_children():
		_hills(copy, HILL_FAR, 474.0, [[58.0, 1.0, 0.6], [26.0, 2.0, 2.1], [10.0, 3.0, 4.0]], 392.0)
	var near := _new_layer(0.52)
	for copy in near.get_children():
		_hills(copy, HILL_MID, 474.0, [[30.0, 1.0, 3.2], [14.0, 2.0, 0.4], [7.0, 4.0, 1.3]], 436.0)
	var front := _new_layer(0.78)
	for copy in front.get_children():
		_hills(copy, HILL_NEAR, 474.0, [[14.0, 2.0, 1.7], [7.0, 3.0, 5.2]], 456.0)

func _hills(node: Node2D, color: Color, base_y: float, waves: Array, mid_y: float) -> void:
	var pts := PackedVector2Array()
	var x := 0.0
	while x <= TILE + 0.01:
		var h: float = 0.0
		for w in waves:
			h += float(w[0]) * sin(TAU * float(w[1]) * x / TILE + float(w[2]))
		var y: float = round((mid_y - h) / PS) * PS
		pts.append(Vector2(x, y))
		x += PS
	pts.append(Vector2(TILE, base_y + 200.0))
	pts.append(Vector2(0.0, base_y + 200.0))
	var poly := Polygon2D.new()
	poly.color = color
	poly.polygon = pts
	node.add_child(poly)

func _build_clouds() -> void:
	var layer := Node2D.new()
	_parallax.add_child(layer)
	_cloud_layer = layer
	for k in 3:
		var copy := Node2D.new()
		copy.position.x = float(k - 1) * TILE
		layer.add_child(copy)
		_cloud(copy, 170.0, 104.0, 1.15)
		_cloud(copy, 560.0, 186.0, 0.8)
		_cloud(copy, 830.0, 126.0, 0.95)
		_cloud(copy, 1080.0, 214.0, 0.62)

func _cloud(node: Node2D, cx: float, cy: float, s: float) -> void:
	var parts: Array = [
		[0.0, 0.0, 74.0, 15.0],
		[-52.0, 6.0, 46.0, 11.0],
		[54.0, 5.0, 42.0, 10.0],
		[-18.0, -9.0, 36.0, 11.0],
	]
	for p in parts:
		_blob(node, cx + float(p[0]) * s, cy + float(p[1]) * s, float(p[2]) * s, float(p[3]) * s, CLOUD)

func _blob(node: Node2D, cx: float, cy: float, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	var steps := 44
	for i in steps:
		var a: float = TAU * float(i) / float(steps)
		var px: float = round((cx + cos(a) * rx) / PS) * PS
		var py: float = round((cy + sin(a) * ry) / PS) * PS
		pts.append(Vector2(px, py))
	var poly := Polygon2D.new()
	poly.color = color
	poly.polygon = pts
	node.add_child(poly)
