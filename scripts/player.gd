extends Node2D
## One player character in the shared world. Moves left and right only, attacks
## in the direction it faces, and has health. At zero health the player is down.
##
## Animation states (AnimatedSprite2D + SpriteFrames built from the sprite atlas):
## idle, walk, run, attack, kick, special, charge, dead.
## Moves: attack punches (powered: punch then kick, double damage), special is a
## beam, holding charge fills a meter and then powers the player for a while.
##
## Input note: the _read_* functions are the only place this script touches a
## keyboard. For per-device co-op they become "read the input the owning device
## sent", and the rest of the character stays the same.

signal health_changed(player_index: int, hp: int, max_hp: int)
signal downed(player_index: int)

const FRAME_DATA = preload("res://scripts/player_frames.gd")
const ATLAS_DATA: Array = [
	preload("res://scripts/player_atlas1.gd"),
	preload("res://scripts/player_atlas2.gd"),
]
## The decoded atlas textures are shared by every player of the same index.
static var _atlas_cache: Dictionary = {}
## Frames per second for each animation, and whether it loops.
const ANIMS: Dictionary = {
	"idle": [2.0, true],
	"walk": [8.0, true],
	"run": [14.0, true],
	"attack": [1.0, false],
	"kick": [1.0, false],
	"special": [1.0, false],
	"charge": [4.0, false],
	"dead": [1.0, false],
}

@export var player_index: int = 1
@export var speed: float = 230.0
@export var attack_cooldown: float = 0.33
@export var attack_range: float = 110.0
@export var attack_damage: int = 15
@export var max_health: int = 100
@export var min_x: float = 70.0
@export var charge_seconds: float = 1.5
@export var powered_seconds: float = 8.0
@export var powered_damage_multiplier: float = 2.0
@export var special_damage: int = 40
@export var special_range: float = 340.0
@export var special_cooldown: float = 3.0
## Seconds of continuous movement before the walk turns into a run.
@export var run_after: float = 0.6

var health: int = 100
var down: bool = false
var charge: float = 0.0
var powered: float = 0.0
var _facing: int = 1
var _cooldown: float = 0.0
var _special_cooldown: float = 0.0
var _special_time: float = 0.0
var _swing_time: float = 0.0
var _swing_anim: String = "attack"
var _next_kick: bool = false
var _moving_for: float = 0.0
var _hurt_flash: float = 0.0
var _invulnerable: float = 0.0
var _pulse: float = 0.0

@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _slash: Polygon2D = $Slash

func _ready() -> void:
	health = max_health
	_build_frames()
	_sprite.offset = -FRAME_DATA.ANCHOR
	_slash.visible = false
	_play("idle")

func _build_frames() -> void:
	var atlas: Texture2D = _get_atlas(clampi(player_index - 1, 0, ATLAS_DATA.size() - 1))
	var cell: Vector2 = FRAME_DATA.CELL_SIZE
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for anim_name in ANIMS.keys():
		frames.add_animation(anim_name)
		frames.set_animation_speed(anim_name, ANIMS[anim_name][0])
		frames.set_animation_loop(anim_name, ANIMS[anim_name][1])
		for row in FRAME_DATA.FRAMES[anim_name]:
			var tex := AtlasTexture.new()
			tex.atlas = atlas
			tex.region = Rect2(row[0], row[1], row[2], row[3])
			# The margin puts the cropped frame back inside the full cell, so the
			# feet stay on one baseline and the body on one centre line.
			tex.margin = Rect2(row[4], row[5], cell.x - row[2], cell.y - row[3])
			frames.add_frame(anim_name, tex)
	_sprite.sprite_frames = frames

## The sprite atlas PNGs are stored as base64 text in scripts/player_atlas*.gd and
## decoded here once, with no filtering, so the pixel art stays sharp.
static func _get_atlas(index: int) -> Texture2D:
	if _atlas_cache.has(index):
		return _atlas_cache[index]
	var image := Image.new()
	var error: int = image.load_png_from_buffer(Marshalls.base64_to_raw(ATLAS_DATA[index].B64))
	if error != OK:
		push_error("player atlas %d failed to decode" % index)
	var texture := ImageTexture.create_from_image(image)
	_atlas_cache[index] = texture
	return texture

func _play(anim_name: String) -> void:
	if _sprite.animation != anim_name or not _sprite.is_playing():
		_sprite.play(anim_name)

func take_damage(amount: int) -> void:
	if down or _invulnerable > 0.0:
		return
	health = maxi(0, health - amount)
	_hurt_flash = 0.15
	_invulnerable = 0.35
	health_changed.emit(player_index, health, max_health)
	if health <= 0:
		down = true
		_slash.visible = false
		charge = 0.0
		powered = 0.0
		_sprite.modulate = Color(0.7, 0.7, 0.75, 1.0)
		_play("dead")
		downed.emit(player_index)
		queue_redraw()

func heal(amount: int) -> void:
	if down or health >= max_health:
		return
	health = mini(max_health, health + amount)
	health_changed.emit(player_index, health, max_health)

func _physics_process(delta: float) -> void:
	if down:
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	_special_cooldown = maxf(0.0, _special_cooldown - delta)
	_invulnerable = maxf(0.0, _invulnerable - delta)
	_swing_time = maxf(0.0, _swing_time - delta)
	_special_time = maxf(0.0, _special_time - delta)
	if powered > 0.0:
		powered = maxf(0.0, powered - delta)
	var charging: bool = _read_charge() and _special_time <= 0.0
	var busy: bool = _swing_time > 0.0 or _special_time > 0.0
	_update_charge(charging, delta)
	var dir: int = 0
	if not charging:
		dir = _read_move()
	if dir != 0:
		_facing = dir
		_sprite.scale.x = float(dir)
		_moving_for += delta
		var ramp: float = 0.55 if _moving_for < run_after else 1.0
		position.x = maxf(min_x, position.x + float(dir) * speed * ramp * delta)
	else:
		_moving_for = 0.0
	if not charging and _read_special() and _special_cooldown <= 0.0 and _special_time <= 0.0:
		_special()
	elif not charging and _read_attack() and _cooldown <= 0.0 and not busy:
		_attack()
	_update_slash()
	_update_animation(charging, dir)
	_update_tint(delta)

func _update_charge(charging: bool, delta: float) -> void:
	if charging:
		if charge < 1.0:
			charge = minf(1.0, charge + delta / charge_seconds)
			if charge >= 1.0:
				powered = powered_seconds
				_next_kick = false
	else:
		if charge < 1.0:
			charge = 0.0
		elif powered <= 0.0:
			charge = 0.0
	queue_redraw()

func _update_animation(charging: bool, dir: int) -> void:
	if _special_time > 0.0:
		_play("special")
	elif _swing_time > 0.0:
		_play(_swing_anim)
	elif charging:
		var frame_count: int = _sprite.sprite_frames.get_frame_count("charge")
		var index: int = mini(int(charge * float(frame_count)), frame_count - 1)
		if _sprite.animation != "charge":
			_sprite.animation = "charge"
		_sprite.pause()
		_sprite.frame = index
	elif dir != 0:
		_play("walk" if _moving_for < run_after else "run")
	else:
		_play("idle")

func _update_tint(delta: float) -> void:
	_pulse += delta * 9.0
	if _hurt_flash > 0.0:
		_hurt_flash = maxf(0.0, _hurt_flash - delta)
		_sprite.modulate = Color(2.2, 0.8, 0.8, 1.0)
	elif powered > 0.0:
		var glow: float = 0.15 * (0.5 + 0.5 * sin(_pulse))
		_sprite.modulate = Color(1.0 + glow, 1.0 + glow, 1.0 + glow * 2.0, 1.0)
	else:
		_sprite.modulate = Color(1, 1, 1, 1)

func _draw() -> void:
	if down:
		return
	# Power timer bar over the head: fills while charging, drains while powered.
	var fraction: float = 0.0
	var color := Color(0.5, 0.85, 1.0, 0.9)
	if powered > 0.0:
		fraction = powered / powered_seconds
		color = Color(1.0, 0.9, 0.35, 0.95)
	elif charge > 0.0:
		fraction = charge
	if fraction > 0.0:
		draw_rect(Rect2(-22, -118, 44, 5), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(-21, -117, 42.0 * fraction, 3), color)

func _read_move() -> int:
	if player_index == 1:
		if Input.is_key_pressed(KEY_A):
			return -1
		if Input.is_key_pressed(KEY_D):
			return 1
		return 0
	if Input.is_key_pressed(KEY_LEFT):
		return -1
	if Input.is_key_pressed(KEY_RIGHT):
		return 1
	return 0

func _read_attack() -> bool:
	if player_index == 1:
		return Input.is_key_pressed(KEY_SPACE)
	return Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER) or Input.is_key_pressed(KEY_SLASH)

func _read_special() -> bool:
	if player_index == 1:
		return Input.is_key_pressed(KEY_E)
	return Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_PERIOD)

func _read_charge() -> bool:
	if player_index == 1:
		return Input.is_key_pressed(KEY_Q)
	return Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_COMMA)

func _damage_multiplier() -> float:
	return powered_damage_multiplier if powered > 0.0 else 1.0

func _attack() -> void:
	_cooldown = attack_cooldown
	_swing_time = 0.2
	if powered > 0.0:
		# Powered strike: a punch, then a kick, then a punch again.
		_swing_anim = "kick" if _next_kick else "attack"
		_next_kick = not _next_kick
	else:
		_swing_anim = "attack"
	_slash.visible = true
	_slash.scale.x = float(_facing)
	_hit_creatures(attack_range, int(round(float(attack_damage) * _damage_multiplier())))

func _special() -> void:
	_special_cooldown = special_cooldown
	_special_time = 0.5
	_slash.visible = false
	_hit_creatures(special_range, int(round(float(special_damage) * _damage_multiplier())))

func _hit_creatures(reach: float, damage: int) -> void:
	for creature in get_tree().get_nodes_in_group("creatures"):
		if not is_instance_valid(creature):
			continue
		var dx: float = creature.position.x - position.x
		if absf(dx) > reach:
			continue
		if absf(dx) > 0.5 and signf(dx) != float(_facing):
			continue
		if creature.has_method("take_damage"):
			creature.take_damage(damage)

func _update_slash() -> void:
	if _swing_time <= 0.0:
		_slash.visible = false
