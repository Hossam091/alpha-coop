extends Node2D

const Sfx = preload("res://scripts/audio.gd")
## The beam a player's third beam punch fires out of the fist. Flies straight,
## passes through everything it touches, and hurts each creature once.

var direction: float = 1.0
var damage: int = 18
var speed: float = 760.0
var _travelled: float = 0.0
var _hit: Array = []

func _ready() -> void:
	add_to_group("projectiles")
	scale.x = direction

func _physics_process(delta: float) -> void:
	var step: float = direction * speed * delta
	position.x += step
	_travelled += absf(step)
	for creature in get_tree().get_nodes_in_group("creatures"):
		if not is_instance_valid(creature) or _hit.has(creature):
			continue
		if absf(creature.position.x - position.x) < 30.0 and absf(creature.position.y - position.y) < 90.0:
			_hit.append(creature)
			creature.take_damage(damage, true)
			Sfx.play_sound("hit_heavy", randf_range(0.95, 1.05), -6.0)
	if _travelled > 760.0:
		queue_free()

## Drawn facing right; the node's scale.x flips it to the flight direction.
func _draw() -> void:
	# Thick enough to read at the game's pixel scale against pale sand: a wide soft
	# halo, a bright cyan body, and a white core down the middle.
	draw_rect(Rect2(-56.0, -13.0, 112.0, 26.0), Color(0.30, 0.80, 1.0, 0.20))
	draw_rect(Rect2(-50.0, -9.0, 100.0, 18.0), Color(0.42, 0.90, 1.0, 0.55))
	draw_rect(Rect2(-44.0, -5.5, 88.0, 11.0), Color(0.72, 0.97, 1.0, 0.85))
	draw_rect(Rect2(-38.0, -2.5, 76.0, 5.0), Color(1.0, 1.0, 1.0, 0.98))
	draw_circle(Vector2(34.0, 0.0), 16.0, Color(0.55, 0.93, 1.0, 0.35))
	draw_circle(Vector2(34.0, 0.0), 8.0, Color(1.0, 1.0, 1.0, 0.95))
