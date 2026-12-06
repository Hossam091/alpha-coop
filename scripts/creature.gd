extends Node2D

## A monster. It walks toward the nearest living player and attacks. Behaviour
## depends on the kind: melee monsters bite up close, archers stop at a distance
## and shoot arrows. Art comes from scripts/monster_art.gd.

const Sfx = preload("res://scripts/audio.gd")

signal died(creature)

const MonsterArt = preload("res://scripts/monster_art.gd")
const ARROW_SCRIPT = preload("res://scripts/arrow.gd")

## kind index -> data. "behavior" is "melee" or "ranged".
## tint and scale are how the four new kinds borrow his slime and archer art for
## now: a jumper is a small pale-blue slime, a brute a big violet one, a charger a
## red archer, a flyer a small green one. The behaviour is what tells them apart.
const KIND_DATA: Array = [
	{"name": "slime", "art": "slime", "behavior": "melee", "health": 18, "speed": 64.0, "damage": 4, "score": 10, "reach": 40.0, "tint": Color(1, 1, 1), "scale": 1.0},
	{"name": "archer", "art": "skeleton", "behavior": "ranged", "health": 14, "speed": 56.0, "damage": 4, "score": 20, "reach": 52.0, "range": 340.0, "tint": Color(1, 1, 1), "scale": 1.0},
	{"name": "jumper", "art": "slime", "behavior": "jump", "health": 22, "speed": 70.0, "damage": 6, "score": 25, "reach": 46.0, "tint": Color(0.62, 0.9, 1.75), "scale": 0.85},
	{"name": "charger", "art": "skeleton", "behavior": "charge", "health": 30, "speed": 46.0, "damage": 8, "score": 35, "reach": 54.0, "sight": 420.0, "dash_speed": 330.0, "tint": Color(1.75, 0.55, 0.5), "scale": 1.05},
	{"name": "brute", "art": "slime", "behavior": "brute", "health": 120, "speed": 34.0, "damage": 14, "score": 60, "reach": 66.0, "shove": 130.0, "tint": Color(0.72, 0.5, 0.95), "scale": 1.7},
	{"name": "flyer", "art": "skeleton", "behavior": "fly", "health": 24, "speed": 96.0, "damage": 5, "score": 30, "reach": 40.0, "height": 104.0, "tint": Color(0.55, 1.6, 0.85), "scale": 0.8},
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
## Vertical offset of the art off the ground: the jumper's arc and the flyer's
## hover. The node itself stays on the ground line so the wave logic and the
## players' hit checks keep working in one dimension.
var _lift: float = 0.0
var _jump_air: float = 0.0
var _jump_vx: float = 0.0
var _jump_vy: float = 0.0
var _dash: float = 0.0
var _dash_dir: float = 1.0
var _fly_t: float = 0.0
var _tint: Color = Color(1, 1, 1)
var _body_scale: float = 1.0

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
	_tint = data.get("tint", Color(1, 1, 1))
	_body_scale = float(data.get("scale", 1.0))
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
	if _sprite.sprite_frames == null:
		return
	# A borrowed art sheet may not have every animation a behaviour asks for
	# (the slime has no windup, for instance), so fall back to idle.
	if not _sprite.sprite_frames.has_animation(anim_name):
		anim_name = "idle"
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
		_sprite.modulate = _tint
	_hurt_time = maxf(0.0, _hurt_time - delta)
	_attack_anim = maxf(0.0, _attack_anim - delta)
	_shoot_anim = maxf(0.0, _shoot_anim - delta)
	var target: Node2D = _nearest_player()
	if target == null:
		_play("idle")
		return
	var dx: float = target.position.x - position.x
	_facing = 1.0 if dx >= 0.0 else -1.0
	_sprite.scale = Vector2(_body_scale * _facing, _body_scale)
	_sprite.position.y = -_lift
	_attack_timer = maxf(0.0, _attack_timer - delta)
	var data: Dictionary = KIND_DATA[kind]
	match String(data["behavior"]):
		"ranged":
			_act_ranged(delta, dx, target, float(data["range"]))
		"jump":
			_act_jump(delta, dx, target)
		"charge":
			_act_charge(delta, dx, target, float(data["sight"]), float(data["dash_speed"]))
		"brute":
			_act_brute(delta, dx, target, float(data["shove"]))
		"fly":
			_act_fly(delta, dx, target, float(data["height"]))
		_:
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

## Jumper: crouches, then throws itself at the player in an arc. It is in the air
## half the time, which is the tell - a slime that leaves the ground.
func _act_jump(delta: float, dx: float, target: Node2D) -> void:
	if _jump_air > 0.0:
		_jump_air = maxf(0.0, _jump_air - delta)
		position.x += _jump_vx * delta
		_lift = maxf(0.0, _lift + _jump_vy * delta)
		_jump_vy -= 1500.0 * delta
		if _lift <= 0.0:
			_lift = 0.0
			_jump_air = 0.0
			if absf(target.position.x - position.x) < reach:
				target.take_damage(attack_damage)
		_animate("move")
		return
	if _windup > 0.0:
		_windup = maxf(0.0, _windup - delta)
		_play("attack")
		if _windup <= 0.0:
			_jump_air = 0.62
			_jump_vx = clampf(dx / 0.62, -320.0, 320.0)
			_jump_vy = 560.0
		return
	if _attack_timer <= 0.0:
		_attack_timer = 1.5
		_windup = 0.3
		return
	if absf(dx) > 260.0:
		position.x += signf(dx) * move_speed * delta
	_animate("move" if absf(dx) > 260.0 else "idle")

## Charger: walks slowly until the player is in its sight, then plants, winds up
## with an audible tell, and sprints flat out in a straight line.
func _act_charge(delta: float, dx: float, target: Node2D, sight: float, dash_speed: float) -> void:
	if _dash > 0.0:
		_dash = maxf(0.0, _dash - delta)
		position.x += _dash_dir * dash_speed * delta
		_animate("move")
		if _attack_timer <= 0.0 and absf(target.position.x - position.x) < reach:
			_attack_timer = 0.8
			target.take_damage(attack_damage)
		if _dash <= 0.0:
			_attack_timer = maxf(_attack_timer, 1.1)
		return
	if _windup > 0.0:
		_windup = maxf(0.0, _windup - delta)
		_play("windup")
		if _windup <= 0.0:
			_dash = 0.7
			_dash_dir = signf(dx)
		return
	if absf(dx) > reach:
		position.x += signf(dx) * move_speed * delta
		_animate("move")
		if absf(dx) < sight and _attack_timer <= 0.0:
			_attack_timer = 2.4
			_windup = 0.45
			Sfx.play_sound("charge", 1.25, -11.0)
		return
	if _attack_timer <= 0.0:
		_attack_timer = ATTACK_INTERVAL
		target.take_damage(attack_damage)
	_animate("idle")

## Brute: slow, soaks damage, and its hit is a shove - it throws the player back
## instead of just chipping health.
func _act_brute(delta: float, dx: float, target: Node2D, shove: float) -> void:
	if _windup > 0.0:
		_windup = maxf(0.0, _windup - delta)
		_play("attack")
		if _windup <= 0.0:
			if absf(target.position.x - position.x) < reach + 26.0:
				target.take_damage(attack_damage)
				target.position.x = maxf(70.0, target.position.x + signf(target.position.x - position.x) * shove)
				Sfx.play_sound("hit_heavy", 0.72, -4.0)
		return
	if absf(dx) > reach:
		position.x += signf(dx) * move_speed * delta
		_animate("move")
	elif _attack_timer <= 0.0:
		_attack_timer = 2.4
		_windup = 0.6
	else:
		_animate("idle")

## Flyer: off the ground on its own hover, straight over the top of the crowd,
## and it dives onto the player from above.
func _act_fly(delta: float, dx: float, target: Node2D, height: float) -> void:
	_fly_t += delta
	var bob: float = sin(_fly_t * 2.6) * 12.0
	if absf(dx) > reach:
		_lift = height + bob
		position.x += signf(dx) * move_speed * delta
		_animate("move")
		return
	if _attack_timer <= 0.0:
		_attack_timer = 1.3
		target.take_damage(attack_damage)
		_lift = height * 0.35
		_play("attack")
		return
	_lift = lerpf(_lift, height + bob, clampf(delta * 3.0, 0.0, 1.0))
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
