extends Node2D
## One of the two co-op players. Both players share this script and are told
## apart by player_index: 1 = WASD + Space, 2 = arrow keys + Enter/Slash.

@export var player_index: int = 1
@export var speed: float = 230.0
@export var attack_cooldown: float = 0.33
@export var attack_range: float = 82.0
@export var attack_damage: int = 15
@export var hair_color: Color = Color(0.85, 0.25, 0.2)

var _facing: Vector2 = Vector2.DOWN
var _cooldown: float = 0.0
var _slash_time: float = 0.0

@onready var _hair: Polygon2D = $Hair
@onready var _slash: Polygon2D = $Slash


func _ready() -> void:
	_hair.color = hair_color
	_slash.visible = false


func _physics_process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	var dir: Vector2 = _read_move()
	if dir != Vector2.ZERO:
		_facing = dir.normalized()
		position += _facing * speed * delta
		position.x = clampf(position.x, 18.0, 1134.0)
		position.y = clampf(position.y, 18.0, 630.0)
	if _read_attack() and _cooldown <= 0.0:
		_attack()
	_update_slash(delta)


func _read_move() -> Vector2:
	var dir: Vector2 = Vector2.ZERO
	if player_index == 1:
		if Input.is_key_pressed(KEY_A):
			dir.x -= 1.0
		if Input.is_key_pressed(KEY_D):
			dir.x += 1.0
		if Input.is_key_pressed(KEY_W):
			dir.y -= 1.0
		if Input.is_key_pressed(KEY_S):
			dir.y += 1.0
	else:
		if Input.is_key_pressed(KEY_LEFT):
			dir.x -= 1.0
		if Input.is_key_pressed(KEY_RIGHT):
			dir.x += 1.0
		if Input.is_key_pressed(KEY_UP):
			dir.y -= 1.0
		if Input.is_key_pressed(KEY_DOWN):
			dir.y += 1.0
	return dir


func _read_attack() -> bool:
	if player_index == 1:
		return Input.is_key_pressed(KEY_SPACE)
	return Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER) or Input.is_key_pressed(KEY_SLASH)


func _attack() -> void:
	_cooldown = attack_cooldown
	_slash_time = 0.12
	_slash.visible = true
	_slash.rotation = _facing.angle()
	for creature in get_tree().get_nodes_in_group("creatures"):
		if not is_instance_valid(creature):
			continue
		var to_creature: Vector2 = creature.global_position - global_position
		var distance: float = to_creature.length()
		if distance > attack_range:
			continue
		if distance > 0.5 and _facing.dot(to_creature.normalized()) < -0.1:
			continue
		if creature.has_method("take_damage"):
			creature.take_damage(attack_damage)


func _update_slash(delta: float) -> void:
	if _slash_time > 0.0:
		_slash_time -= delta
		if _slash_time <= 0.0:
			_slash.visible = false
