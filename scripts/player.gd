extends Node2D
## One player character in the shared world. Moves left and right only, and
## attacks in the direction it faces.
##
## Input note: _read_move() and _read_attack() are the only place this script
## touches a keyboard. For per-device co-op those two functions become "read the
## input the owning device sent", and the rest of the character stays the same.

@export var player_index: int = 1
@export var speed: float = 230.0
@export var attack_cooldown: float = 0.33
@export var attack_range: float = 100.0
@export var attack_damage: int = 15
@export var hair_color: Color = Color(0.85, 0.25, 0.2)
@export var min_x: float = 70.0

var _facing: int = 1
var _cooldown: float = 0.0
var _slash_time: float = 0.0
var _walk: float = 0.0

@onready var _art: Node2D = $Art
@onready var _body: Polygon2D = $Art/Body
@onready var _hair: Polygon2D = $Art/Hair
@onready var _slash: Polygon2D = $Slash

func _ready() -> void:
	_hair.color = hair_color
	_slash.visible = false

func _physics_process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	var dir: int = _read_move()
	if dir != 0:
		_facing = dir
		_art.scale.x = float(dir)
		position.x = maxf(min_x, position.x + float(dir) * speed * delta)
		_walk += delta * 11.0
		_body.position.y = sin(_walk) * 1.6
	else:
		_walk = 0.0
		_body.position.y = 0.0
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
