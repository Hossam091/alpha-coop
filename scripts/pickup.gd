extends Node2D

const Sfx = preload("res://scripts/audio.gd")
## A small heart dropped by some defeated monsters. Walk over it to heal.

const HEAL_AMOUNT: int = 25
const LIFETIME: float = 15.0

var _age: float = 0.0

func _ready() -> void:
	add_to_group("pickups")

func _physics_process(delta: float) -> void:
	_age += delta
	position.y = -18.0 + sin(_age * 4.0) * 3.0
	if _age > LIFETIME:
		queue_free()
		return
	queue_redraw()
	for p in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(p) and not p.down and p.health < p.max_health and absf(p.position.x - position.x) < 34.0:
			p.heal(HEAL_AMOUNT)
			Sfx.play_sound("pickup", 1.0, -4.0)
			queue_free()
			return

func _draw() -> void:
	# A pixel heart, 7x6 blocks of 3px.
	var rows: Array = ["0110110", "1111111", "1111111", "0111110", "0011100", "0001000"]
	if _age > LIFETIME - 3.0 and int(_age * 6.0) % 2 == 0:
		return
	for y in rows.size():
		for x in 7:
			if rows[y][x] == "1":
				draw_rect(Rect2((x - 3.5) * 3.0, (y - 3.0) * 3.0, 3.0, 3.0), Color(0.9, 0.15, 0.2))
	draw_rect(Rect2(-7.5, -7.5, 3.0, 3.0), Color(1.0, 0.7, 0.7))
