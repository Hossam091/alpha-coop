extends Node2D
## A placeholder monster walking left along the endless path toward the goal.
## Three kinds differ only in numbers and colour, so real art can replace them.

signal died(creature)
signal reached_goal(creature)

const KIND_DATA: Array = [
	{"name": "slime", "color": Color(0.35, 0.78, 0.4), "health": 30, "speed": 58.0, "damage": 10, "score": 10, "scale": 1.5},
	{"name": "bat", "color": Color(0.62, 0.45, 0.85), "health": 18, "speed": 96.0, "damage": 8, "score": 15, "scale": 1.2},
	{"name": "goblin", "color": Color(0.72, 0.52, 0.3), "health": 50, "speed": 42.0, "damage": 15, "score": 20, "scale": 1.75},
]

var kind: int = 0
var max_health: int = 30
var health: int = 30
var move_speed: float = 58.0
var goal_damage: int = 10
var score_value: int = 10
var goal_x: float = 0.0

var _finished: bool = false
var _flash: float = 0.0
var _bob: float = 0.0

@onready var _body: Polygon2D = $Body

func setup(creature_kind: int, target_goal_x: float) -> void:
	kind = clampi(creature_kind, 0, KIND_DATA.size() - 1)
	goal_x = target_goal_x
	var data: Dictionary = KIND_DATA[kind]
	max_health = int(data["health"])
	health = max_health
	move_speed = float(data["speed"])
	goal_damage = int(data["damage"])
	score_value = int(data["score"])
	scale = Vector2.ONE * float(data["scale"])

func _ready() -> void:
	if not is_in_group("creatures"):
		add_to_group("creatures")
	_body.color = KIND_DATA[kind]["color"]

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
	position.x -= move_speed * delta
	if position.x <= goal_x + 44.0:
		_finished = true
		reached_goal.emit(self)
		queue_free()

func take_damage(amount: int) -> void:
	if _finished:
		return
	health -= amount
	_flash = 0.12
	if health <= 0:
		_finished = true
		died.emit(self)
		queue_free()
