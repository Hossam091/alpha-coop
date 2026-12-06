extends Node2D

const Sfx = preload("res://scripts/audio.gd")
## An arrow shot by a skeleton archer. Flies straight and hurts the first living
## player it reaches.

var direction: float = 1.0
var damage: int = 7
var speed: float = 420.0
var _travelled: float = 0.0

func _ready() -> void:
	add_to_group("projectiles")
	scale.x = direction

func _physics_process(delta: float) -> void:
	var step: float = direction * speed * delta
	position.x += step
	_travelled += absf(step)
	for p in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(p) and not p.down and absf(p.position.x - position.x) < 16.0:
			p.take_damage(damage)
			Sfx.play_sound("arrow_hit", randf_range(0.95, 1.05), -6.0)
			queue_free()
			return
	if _travelled > 900.0:
		queue_free()

## Drawn facing right; the node's scale.x flips it to the flight direction.
func _draw() -> void:
	draw_rect(Rect2(-20.0, -3.0, 8.0, 6.0), Color(0.92, 0.92, 0.86))
	draw_rect(Rect2(-18.0, -1.5, 32.0, 3.0), Color(0.42, 0.27, 0.14))
	draw_rect(Rect2(-18.0, -1.5, 32.0, 1.0), Color(0.68, 0.5, 0.3))
	draw_colored_polygon(PackedVector2Array([Vector2(12.0, -5.0), Vector2(21.0, 0.0), Vector2(12.0, 5.0)]), Color(0.78, 0.8, 0.82))
