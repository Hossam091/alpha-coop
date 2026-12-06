extends CanvasLayer
## Pixel-art backdrop for the side view: one painted place, tiled by mirroring.
##
## The picture is 1600x900, drawn at 0.72 so it fills the 1152x648 screen exactly.
## It is mirrored next to itself, which makes the join seamless no matter what is
## at the edge, and the pair is repeated so the background can scroll at 1:1 with
## the ground and never show a gap.
##
## Each place has its walkable surface at a different height in its own picture,
## so the image is shifted vertically until that surface sits on GROUND_LINE.
## A view keeps two of these and ramps the top one's alpha to crossfade places.

const SCREEN_W: float = 1152.0
const SCREEN_H: float = 648.0
const GROUND_LINE: float = 474.0
## The picture is scaled up just enough to reach the bottom of the screen from
## wherever its ground line is, so no place ever leaves a gap under the floor.
const MIN_SCALE: float = SCREEN_W / 1600.0

const PlaceArt = preload("res://scripts/place_art.gd")

var place: int = 0

var _root: Node2D = null
var _scale: float = MIN_SCALE
var _tile: float = SCREEN_W * 2.0

func _ready() -> void:
	_build()

func set_place(index: int) -> void:
	if index == place and _root != null:
		return
	place = index
	_build()

## 0 = invisible, 1 = solid. Used to crossfade one place into the next.
func set_alpha(alpha: float) -> void:
	if _root != null:
		_root.modulate.a = clampf(alpha, 0.0, 1.0)

func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_root = Node2D.new()
	_root.name = "Root"
	add_child(_root)

	var info: Dictionary = PlaceArt.data(place)
	var tex: Texture2D = PlaceArt.texture(place)
	var ground_px: float = float(info["ground"])
	var below: float = PlaceArt.IMAGE_HEIGHT - ground_px
	_scale = maxf(MIN_SCALE, (SCREEN_H - GROUND_LINE) / below)
	_scale = maxf(_scale, SCREEN_W / PlaceArt.IMAGE_WIDTH)
	var img_w: float = PlaceArt.IMAGE_WIDTH * _scale
	var offset_y: float = GROUND_LINE - ground_px * _scale
	_tile = img_w * 2.0

	# three mirrored pairs cover the screen at any scroll offset
	for k in [-1, 0, 1]:
		var base_x: float = float(k) * _tile
		_image(tex, base_x, offset_y, false, img_w)
		_image(tex, base_x + img_w, offset_y, true, img_w)
	update_view(0.0, 1.0)

func _image(tex: Texture2D, x: float, y: float, mirrored: bool, width: float) -> void:
	var node := TextureRect.new()
	node.texture = tex
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_SCALE
	node.position = Vector2(x, y)
	node.size = Vector2(width, PlaceArt.IMAGE_HEIGHT * _scale)
	if mirrored:
		node.flip_h = true
	_root.add_child(node)

## Called by the view every frame with the camera it is following. The picture
## scrolls with the world at 1:1 so the floor does not slide under the player.
func update_view(cam_x: float, _zoom: float) -> void:
	if _root == null:
		return
	_root.position.x = -fposmod(cam_x, _tile)
