extends Node2D
## A placeholder monster. It walks toward the nearest living player and bites
## when close. Three kinds differ only in numbers and colour, so real art can
## replace them.

signal died(creature)

const KIND_DATA: Array = [
	{"name": "slime", "color": Color(0.35, 0.78, 0.4), "health": 30, "speed": 64.0, "damage": 8, "score": 10, "scale": 1.5},
	{"name": "bat", "color": Color(0.62, 0.45, 0.85), "health": 18, "speed": 110.0, "damage": 6, "score": 15, "scale": 1.2},
	{"name": "goblin", "color": Color(0.72, 0.52, 0.3), "health": 50, "speed": 50.0, "damage": 14, "score": 20, "scale": 1.75},
]

const ATTACK_REACH: float = 52.0
const ATTACK_INTERVAL: float = 0.9

var kind: int = 0
var max_health: int = 30
var health: int = 30
var move_speed: float = 64.0
var attack_damage: int = 8
var score_value: int = 10
var _size: float = 1.5

var _finished: bool = false
var _flash: float = 0.0
var _bob: float = 0.0
var _attack_timer: float = 0.4

@onready var _body: Polygon2D = $Body

## health_scale and speed_scale make later waves harder.
func setup(creature_kind: int, health_scale: float = 1.0, speed_scale: float = 1.0) -> void:
	kind = clampi(creature_kind, 0, KIND_DATA.size() - 1)
	var data: Dictionary = KIND_DATA[kind]
	max_health = int(round(float(data["health"]) * health_scale))
	health = max_health
	move_speed = float(data["speed"]) * speed_scale
	attack_damage = int(data["damage"])
	score_value = int(data["score"])
	_size = float(data["scale"])
	scale = Vector2.ONE * _size

func _ready() -> void:
	if not is_in_group("creatures"):
		add_to_group("creatures")
	_body.color = KIND_DATA[kind]["color"]

func _nearest_player() -> Node2D:
	var best: Node2D = null
	var best_d: float = INF
	for p in get_tree().get_nodes_in_group("players"):
		if not is_instance_valid(p) or p.down:
			continue
		var d: float = absf(p.position.x - position.x)
		if d < best_d:
			best_d = d
			best = p
	return best

func _physics_process(delta: float) -> void:
	if _finished:
		return
	_bob += delta * 7.0
	_body.position.y = sin(_bob) * 2.0
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		_body.modulate = Color(2.4, 0.9, 0.9, 1.0)
	else:
		_body.modulate = Color(1, 1, 1, 1)
	var target: Node2D = _nearest_player()
	if target == null:
		return
	var dx: float = target.position.x - position.x
	scale.x = _size * (1.0 if dx >= 0.0 else -1.0)
	_attack_timer = maxf(0.0, _attack_timer - delta)
	if absf(dx) > ATTACK_REACH:
		position.x += signf(dx) * move_speed * delta
	elif _attack_timer <= 0.0:
		_attack_timer = ATTACK_INTERVAL
		target.take_damage(attack_damage)

func take_damage(amount: int) -> void:
	if _finished:
		return
	health -= amount
	_flash = 0.12
	if health <= 0:
		_finished = true
		died.emit(self)
		queue_free()
