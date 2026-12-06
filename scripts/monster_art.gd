extends RefCounted
## Registry of the monster sprite atlases. Each art module is a base64 PNG plus a
## frame table (generated from the sprite sheets). SpriteFrames are built once per
## monster and shared by every instance.

const ART: Dictionary = {
	"slime": preload("res://scripts/monster_slime.gd"),
	"skeleton": preload("res://scripts/monster_skeleton.gd"),
}

static var _cache: Dictionary = {}

## speeds: animation name -> [frames per second, loops]. Unlisted animations play at 8 fps, looping.
static func get_frames(art_name: String, speeds: Dictionary) -> SpriteFrames:
	if _cache.has(art_name):
		return _cache[art_name]
	var art = ART[art_name]
	var image := Image.new()
	if image.load_png_from_buffer(Marshalls.base64_to_raw(art.B64)) != OK:
		push_error("monster atlas %s failed to decode" % art_name)
	var atlas := ImageTexture.create_from_image(image)
	var cell: Vector2 = art.CELL_SIZE
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for anim_name in art.FRAMES.keys():
		var setting: Array = speeds.get(anim_name, [8.0, true])
		frames.add_animation(anim_name)
		frames.set_animation_speed(anim_name, setting[0])
		frames.set_animation_loop(anim_name, setting[1])
		for row in art.FRAMES[anim_name]:
			var tex := AtlasTexture.new()
			tex.atlas = atlas
			tex.region = Rect2(row[0], row[1], row[2], row[3])
			tex.margin = Rect2(row[4], row[5], cell.x - row[2], cell.y - row[3])
			frames.add_frame(anim_name, tex)
	_cache[art_name] = frames
	return frames

static func anchor(art_name: String) -> Vector2:
	return ART[art_name].ANCHOR
