extends Node2D

## A monster. It walks toward the nearest living player and attacks. Behaviour
## depends on the kind: melee monsters bite up close, archers stop at a distance
## and shoot arrows. Art comes from scripts/monster_art.gd.

const Sfx = preload("res://scripts/audio.gd")

signal died(creature)

const MonsterArt = preload("res://scripts/monster_art.gd")
const ARROW_SCRIPT = preload("res://scripts/arrow.gd")

## kind index -> data. "behavior" is "melee" or "ranged".
const KIND_DATA: Array = [
	{"name": "slime", "art": "slime", "behavior": "melee", "health": 18, "speed": 64.0, "damage": 4, "score": 10, "reach": 40.0},
	{"name": "skeleton", "art": "skeleton", "behavior": "ranged", "health": 14, "speed": 56.0, "damage": 4, "score": 20, "reach": 52.0, "range": 340.0},
]

const ANIM_SPEEDS: Dictionary = {
	"idle": [4.0, true],
	"move": [6.0, true],
	"attack": [1.0, false],
	"hurt": [1.0, false],
	"windup": [1.0, false],
	"shoot": [1.0, false],
	"dead": [1.0, false],
}

const ATTACK_INTERVAL: float = 0.9
const SHOOT_INTERVAL: float = 2.2

## The world's player list, handed over at spawn so a crowd of monsters does not
## each ask the scene tree for it every frame.
var players: Array = []
var kind: int = 0
var max_health: int = 30
var health: int = 30
var move_speed: float = 64.0
var attack_damage: int = 8
var score_value: int = 10
var reach: float = 40.0

var _finished: bool = false
var _flash: float = 0.0
var _hurt_time: float = 0.0
var _attack_timer: float = 0.4
var _attack_anim: float = 0.0
var _windup: float = 0.0
var _shoot_anim: float = 0.0
var _fade: float = 0.0
var _facing: float = 1.0

@onready var _sprite: AnimatedSprite2D = $Sprite

## health_scale and speed_scale make later waves harder.
func setup(creature_kind: int, health_scale: float = 1.0, speed_scale: float = 1.0) -> void:
	kind = clampi(creature_kind, 0, KIND_DATA.size() - 1)
	var data: Dictionary = KIND_DATA[kind]
	max_health = int(round(float(data["health"]) * health_scale))
	health = max_health
	move_speed = float(data["speed"]) * speed_scale
	attack_damage = int(data["damage"])
	score_value = int(data["score"])
	reach = float(data["reach"])
	_apply_art()

func _ready() -> void:
	if not is_in_group("creatures"):
		add_to_group("creatures")
	_apply_art()

## Called from setup() as well, because a scene added to the tree has already run
## _ready() by the time the world tells it which kind it is.
func _apply_art() -> void:
	if _sprite == null:
		return
	var art_name: String = KIND_DATA[kind]["art"]
	_sprite.sprite_frames = MonsterArt.get_frames(art_name, ANIM_SPEEDS)
	_sprite.offset = -MonsterArt.anchor(art_name)
	_sprite.play("idle")

func _nearest_player() -> Node2D:
	var best: Node2D = null
	var best_d: float = INF
	var candidates: Array = players if not players.is_empty() else get_tree().get_nodes_in_group("players")
	for p in candidates:
		if not is_instance_valid(p) or p.down:
			continue
		var d: float = absf(p.position.x - position.x)
		if d < best_d:
			best_d = d
			best = p
	return best

func _play(anim_name: String) -> void:
	if _sprite.animation != anim_name or not _sprite.is_playing():
		_sprite.play(anim_name)

func _physics_process(delta: float) -> void:
	if _finished:
		_fade_out(delta)
		return
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		_sprite.modulate = Color(2.4, 0.9, 0.9, 1.0)
	else:
		_sprite.modulate = Color(1, 1, 1, 1)
	_hurt_time = maxf(0.0, _hurt_time - delta)
	_attack_anim = maxf(0.0, _attack_anim - delta)
	_shoot_anim = maxf(0.0, _shoot_anim - delta)
	var target: Node2D = _nearest_player()
	if target == null:
		_play("idle")
		return
	var dx: float = target.position.x - position.x
	_facing = 1.0 if dx >= 0.0 else -1.0
	_sprite.scale.x = _facing
	_attack_timer = maxf(0.0, _attack_timer - delta)
	var data: Dictionary = KIND_DATA[kind]
	if data["behavior"] == "ranged":
		_act_ranged(delta, dx, target, float(data["range"]))
	else:
		_act_melee(delta, dx, target)

func _act_melee(delta: float, dx: float, target: Node2D) -> void:
	if absf(dx) > reach:
		position.x += signf(dx) * move_speed * delta
		_animate("move")
	else:
		if _attack_timer <= 0.0:
			_attack_timer = ATTACK_INTERVAL
			_attack_anim = 0.3
			target.take_damage(attack_damage)
		_animate("idle")

func _act_ranged(delta: float, dx: float, target: Node2D, shoot_range: float) -> void:
	if _windup > 0.0:
		_windup -= delta
		_play("windup")
		if _windup <= 0.0:
			_shoot(target)
		return
	if _shoot_anim > 0.0:
		_play("shoot")
		return
	if absf(dx) > shoot_range:
		position.x += signf(dx) * move_speed * delta
		_animate("move")
	else:
		_animate("idle")
		if _attack_timer <= 0.0:
			_attack_timer = SHOOT_INTERVAL
			_windup = 0.5

func _shoot(_target: Node2D) -> void:
	_shoot_anim = 0.3
	var arrow := Node2D.new()
	arrow.set_script(ARROW_SCRIPT)
	arrow.position = Vector2(position.x + _facing * 30.0, position.y - 62.0)
	arrow.direction = _facing
	arrow.damage = attack_damage
	get_parent().get_parent().add_child(arrow)

func _animate(base: String) -> void:
	if _hurt_time > 0.0 and _sprite.sprite_frames.has_animation("hurt"):
		_play("hurt")
	elif _attack_anim > 0.0 and _sprite.sprite_frames.has_animation("attack"):
		_play("attack")
	else:
		_play(base)

func _fade_out(delta: float) -> void:
	_fade += delta
	if _fade > 0.5:
		_sprite.modulate = Color(1, 1, 1, clampf(1.0 - (_fade - 0.5) / 0.5, 0.0, 1.0))
	if _fade >= 1.0:
		queue_free()

## `silent` is for a hit the attacker already voices itself (the player's own
## punch and finisher sounds), so two impacts do not land on the same frame.
func take_damage(amount: int, silent: bool = false) -> void:
	if _finished:
		return
	health -= amount
	_flash = 0.12
	_hurt_time = 0.18
	if health <= 0:
		_finished = true
		remove_from_group("creatures")
		_play("dead")
		if not silent:
			Sfx.play_sound("scream", randf_range(0.82, 1.12), -8.0)
		died.emit(self)
	else:
		if not silent:
			Sfx.play_sound("hit", randf_range(0.88, 1.1), -6.0)
