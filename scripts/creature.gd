extends Node2D
## A placeholder monster walking down the single path toward the goal.
## Three kinds only differ in numbers and colour so they are easy to replace
## with real art later.

signal died(creature)
signal reached_goal(creature)

const KIND_DATA: Array = [
	{"name": "slime", "color": Color(0.35, 0.78, 0.4), "health": 30, "speed": 58.0, "damage": 10, "score": 10, "scale": 1.0},
	{"name": "bat", "color": Color(0.62, 0.45, 0.85), "health": 18, "speed": 96.0, "damage": 8, "score": 15, "scale": 0.8},
	{"name": "goblin", "color": Color(0.72, 0.52, 0.3), "health": 50, "speed": 42.0, "damage": 15, "score": 20, "scale": 1.15},
]

var kind: int = 0
var max_health: int = 30
var health: int = 30
var move_speed: float = 58.0
var goal_damage: int = 10
var score_value: int = 10
var path_points: PackedVector2Array = PackedVector2Array()

var _index: int = 0
var _finished: bool = false
var _flash: float = 0.0
var _bob: float = 0.0

@onready var _body: Polygon2D = $Body


func _ready() -> void:
	if not is_in_group("creatures"):
		add_to_group("creatures")
	_apply_kind()


func setup(points: PackedVector2Array, creature_kind: int) -> void:
	path_points = points
	kind = clampi(creature_kind, 0, KIND_DATA.size() - 1)
	var data: Dictionary = KIND_DATA[kind]
	max_health = int(data["health"])
	health = max_health
	move_speed = float(data["speed"])
	goal_damage = int(data["damage"])
	score_value = int(data["score"])
	scale = Vector2.ONE * float(data["scale"])


func _apply_kind() -> void:
	var data: Dictionary = KIND_DATA[kind]
	_body.color = data["color"]
	scale = Vector2.ONE * float(data["scale"])


func _physics_process(delta: float) -> void:
	if _finished:
		return
	_bob += delta * 6.0
	_body.position.y = sin(_bob) * 1.5
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		_body.modulate = Color(2.4, 0.9, 0.9, 1.0)
	else:
		_body.modulate = Color(1, 1, 1, 1)
	if path_points.is_empty():
		return
	if _index >= path_points.size():
		_finish_reached()
		return
	var target: Vector2 = path_points[_index]
	var to_target: Vector2 = target - position
	var step: float = move_speed * delta
	if to_target.length() <= maxf(4.0, step):
		position = target
		_index += 1
		return
	position += to_target.normalized() * step


func take_damage(amount: int) -> void:
	if _finished:
		return
	health -= amount
	_flash = 0.12
	if health <= 0:
		_finished = true
		died.emit(self)
		queue_free()


func _finish_reached() -> void:
	_finished = true
	reached_goal.emit(self)
	queue_free()
