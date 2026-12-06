extends Node2D
## One player character in the shared world. Moves left and right only, attacks
## in the direction it faces, and has health. At zero health the player is down.
##
## Input note: _read_move() and _read_attack() are the only place this script
## touches a keyboard. For per-device co-op those two functions become "read the
## input the owning device sent", and the rest of the character stays the same.

signal health_changed(player_index: int, hp: int, max_hp: int)
signal downed(player_index: int)

const TEXTURES: Array = [
	preload("res://assets/player1.png"),
	preload("res://assets/player2.png"),
]

@export var player_index: int = 1
@export var speed: float = 230.0
@export var attack_cooldown: float = 0.33
@export var attack_range: float = 110.0
@export var attack_damage: int = 15
@export var max_health: int = 100
@export var min_x: float = 70.0

var health: int = 100
var down: bool = false
var _facing: int = 1
var _cooldown: float = 0.0
var _slash_time: float = 0.0
var _hurt_flash: float = 0.0
var _invulnerable: float = 0.0

@onready var _sprite: Sprite2D = $Sprite
@onready var _slash: Polygon2D = $Slash

func _ready() -> void:
	health = max_health
	_sprite.texture = TEXTURES[clampi(player_index - 1, 0, TEXTURES.size() - 1)]
	_slash.visible = false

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
		_sprite.modulate = Color(0.45, 0.45, 0.5, 0.7)
		_sprite.rotation = deg_to_rad(-80.0 * float(_facing))
		downed.emit(player_index)

func _physics_process(delta: float) -> void:
	if down:
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	_invulnerable = maxf(0.0, _invulnerable - delta)
	if _hurt_flash > 0.0:
		_hurt_flash = maxf(0.0, _hurt_flash - delta)
		_sprite.modulate = Color(2.2, 0.8, 0.8, 1.0)
	else:
		_sprite.modulate = Color(1, 1, 1, 1)
	var dir: int = _read_move()
	if dir != 0:
		_facing = dir
		_sprite.flip_h = dir < 0
		_sprite.offset.x = -18.0
		position.x = maxf(min_x, position.x + float(dir) * speed * delta)
	if _read_attack() and _cooldown <= 0.0:
		_attack()
	_update_slash(delta)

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

func _attack() -> void:
	_cooldown = attack_cooldown
	_slash_time = 0.12
	_slash.visible = true
	_slash.scale.x = float(_facing)
	for creature in get_tree().get_nodes_in_group("creatures"):
		if not is_instance_valid(creature):
			continue
		var dx: float = creature.position.x - position.x
		if absf(dx) > attack_range:
			continue
		if absf(dx) > 0.5 and signf(dx) != float(_facing):
			continue
		if creature.has_method("take_damage"):
			creature.take_damage(attack_damage)

func _update_slash(delta: float) -> void:
	if _slash_time > 0.0:
		_slash_time -= delta
		if _slash_time <= 0.0:
			_slash.visible = false
