extends Node2D
## A boss. Bigger than anything in a wave, with its own health bar, two phases,
## and attacks that telegraph before they land.
##
## Art: the boss is an oversized, recoloured copy of one of ALPHA's own sheets
## (the skeleton), so it reads as his art rather than a placeholder shape. If he
## draws a dedicated boss sheet, dropping it at ART_PATH uses it instead, at
## BOSS_HEIGHT tall, and none of the fight logic below changes.
##
## Telegraphing is done with the body and the ground, not a coloured disc: it
## rears back into its wind-up pose and a shadow gathers where the fist will land.

const Sfx = preload("res://scripts/audio.gd")
const ARROW_SCRIPT = preload("res://scripts/arrow.gd")
const MonsterArt = preload("res://scripts/monster_art.gd")

signal died(boss)
signal health_changed(hp: int, max_hp: int)
signal phase_changed(phase: int)

const ART_PATH: String = "res://art/boss.png"
const BOSS_HEIGHT: float = 250.0
const ART_NAME: String = "skeleton"
const BASE_SCALE: float = 3.1
const RAGE_SCALE: float = 3.4
const TINT: Color = Color(1.12, 0.60, 0.68)
const TINT_RAGE: Color = Color(1.35, 0.42, 0.38)

const WALK_SPEED: float = 66.0
const WALK_SPEED_RAGE: float = 104.0
const SLAM_REACH: float = 168.0
const SLAM_DAMAGE: int = 18
const TELEGRAPH: float = 0.85
const TELEGRAPH_RAGE: float = 0.45
const RECOVER: float = 0.75
const ENTRANCE_TIME: float = 1.7
const CONTACT_DAMAGE: int = 10
const DUST_TIME: float = 0.45

var players: Array = []
var max_health: int = 700
var health: int = 700
var score_value: int = 500
var phase: int = 1

var _state: String = "entrance"
var _timer: float = 0.0
var _facing: float = -1.0
var _flash: float = 0.0
var _t: float = 0.0
var _slam_x: float = 0.0
var _entrance_from: float = 0.0
var _entrance_to: float = 0.0
var _sprite: Node2D = null
var _finished: bool = false
var _fade: float = 0.0
var _squash: float = 0.0
var _dust: float = 0.0
var _pose: float = 0.0

func setup(health_scale: float = 1.0) -> void:
	max_health = int(round(700.0 * health_scale))
	health = max_health

func _ready() -> void:
	add_to_group("bosses")
	if ResourceLoader.exists(ART_PATH):
		var still := Sprite2D.new()
		still.texture = load(ART_PATH)
		var h: float = float(still.texture.get_height())
		if h > 0.0:
			still.scale = Vector2.ONE * (BOSS_HEIGHT / h)
		still.centered = false
		still.offset = Vector2(-still.texture.get_width() * still.scale.x * 0.5, -BOSS_HEIGHT)
		still.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(still)
		_sprite = still
	else:
		var anim := AnimatedSprite2D.new()
		anim.sprite_frames = MonsterArt.get_frames(ART_NAME, {})
		anim.centered = false
		anim.offset = -MonsterArt.anchor(ART_NAME)
		anim.scale = Vector2.ONE * BASE_SCALE
		anim.self_modulate = TINT
		anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		anim.play("idle")
		add_child(anim)
		_sprite = anim
	_entrance_from = position.x
	_entrance_to = position.x - 520.0
	_timer = ENTRANCE_TIME
	Sfx.play_sound("boss", 0.85, -2.0)
	health_changed.emit(health, max_health)

func _nearest_player() -> Node2D:
	var best: Node2D = null
	var best_d: float = INF
	for p in players:
		if is_instance_valid(p) and not p.down:
			var d: float = absf(p.position.x - position.x)
			if d < best_d:
				best_d = d
				best = p
	return best

func _physics_process(delta: float) -> void:
	_t += delta
	if _finished:
		_fade += delta
		modulate = Color(1, 1, 1, clampf(1.0 - _fade / 0.9, 0.0, 1.0))
		if _fade >= 0.9:
			queue_free()
		return
	_flash = maxf(0.0, _flash - delta)
	modulate = Color(2.2, 0.8, 0.8) if _flash > 0.0 else Color(1, 1, 1)
	_dust = maxf(0.0, _dust - delta)
	_squash = maxf(0.0, _squash - delta * 5.5)
	queue_redraw()
	match _state:
		"entrance":
			_timer -= delta
			var k: float = clampf(1.0 - _timer / ENTRANCE_TIME, 0.0, 1.0)
			position.x = lerpf(_entrance_from, _entrance_to, k * k)
			if _timer <= 0.0:
				_state = "idle"
				_timer = 0.6
				_dust = DUST_TIME
		"idle":
			_walk(delta)
		"telegraph":
			_timer -= delta
			if _timer <= 0.0:
				_land_slam()
		"recover":
			_timer -= delta
			if _timer <= 0.0:
				_state = "idle"
				_timer = 0.5
		"volley":
			_timer -= delta
			if _timer <= 0.0:
				_fire_volley()
				_state = "recover"
				_timer = RECOVER
	_pose_body(delta)

## The body tells the story: rear back during the wind-up, snap down on the slam.
func _pose_body(delta: float) -> void:
	if _sprite == null:
		return
	var want: float = 0.0
	if _state == "telegraph":
		var full: float = TELEGRAPH_RAGE if phase >= 2 else TELEGRAPH
		want = clampf(1.0 - _timer / full, 0.0, 1.0)
	_pose = lerpf(_pose, want, minf(1.0, delta * 14.0))
	var base: float = RAGE_SCALE if phase >= 2 else BASE_SCALE
	var squash_y: float = 1.0 - 0.20 * _squash
	var squash_x: float = 1.0 + 0.14 * _squash
	_sprite.scale = Vector2(base * squash_x, base * squash_y)
	_sprite.position = Vector2(0.0, -26.0 * _pose + 6.0 * _squash)
	if _sprite is AnimatedSprite2D:
		(_sprite as AnimatedSprite2D).rotation = -0.28 * _facing * _pose
		_sprite.scale.x *= _facing
		_animate()

func _animate() -> void:
	var anim := _sprite as AnimatedSprite2D
	if anim == null or anim.sprite_frames == null:
		return
	var want: String = "idle"
	if _finished:
		want = "dead"
	elif _state == "telegraph":
		want = "windup"
	elif _state == "volley" or _state == "recover":
		want = "shoot"
	elif _state == "idle" or _state == "entrance":
		want = "move"
	if anim.animation != want and anim.sprite_frames.has_animation(want):
		anim.play(want)

func _walk(delta: float) -> void:
	var target := _nearest_player()
	if target == null:
		return
	var dx: float = target.position.x - position.x
	_facing = 1.0 if dx >= 0.0 else -1.0
	var speed: float = WALK_SPEED_RAGE if phase >= 2 else WALK_SPEED
	if absf(dx) > SLAM_REACH * 0.72:
		position.x += signf(dx) * speed * delta
	_timer -= delta
	if absf(dx) < SLAM_REACH and _timer <= 0.0:
		_slam_x = position.x + _facing * 90.0
		_state = "telegraph"
		_timer = TELEGRAPH_RAGE if phase >= 2 else TELEGRAPH
		Sfx.play_sound("charge", 0.7, -6.0)
	elif _timer <= 0.0 and phase >= 2:
		# Phase two adds a ranged volley to the slam, so the fight changes shape
		# rather than just getting faster.
		_state = "volley"
		_timer = 0.35
		Sfx.play_sound("charge", 1.15, -8.0)

func _land_slam() -> void:
	_state = "recover"
	_timer = RECOVER
	_squash = 1.0
	_dust = DUST_TIME
	Sfx.play_sound("hit_heavy", 0.55, 0.0)
	for p in players:
		if is_instance_valid(p) and not p.down and absf(p.position.x - _slam_x) < SLAM_REACH:
			p.take_damage(SLAM_DAMAGE)
	# Phase two slams twice: the second one reaches wider than the first.
	if phase >= 2:
		for p in players:
			if is_instance_valid(p) and not p.down and absf(p.position.x - _slam_x) < SLAM_REACH * 1.6:
				p.take_damage(CONTACT_DAMAGE)

func _fire_volley() -> void:
	var target := _nearest_player()
	if target == null:
		return
	for i in 3:
		var arrow := Node2D.new()
		arrow.set_script(ARROW_SCRIPT)
		arrow.position = Vector2(position.x + _facing * 60.0, -150.0 + float(i) * 34.0)
		arrow.direction = _facing
		arrow.damage = 8
		get_parent().add_child(arrow)
	Sfx.play_sound("beam", 0.7, -4.0)

func take_damage(amount: int, silent: bool = false) -> void:
	if _finished or _state == "entrance":
		return
	health = maxi(0, health - amount)
	_flash = 0.1
	health_changed.emit(health, max_health)
	if phase == 1 and health <= max_health / 2:
		phase = 2
		phase_changed.emit(phase)
		if _sprite != null and _sprite is AnimatedSprite2D:
			(_sprite as AnimatedSprite2D).self_modulate = TINT_RAGE
		Sfx.play_sound("boss", 1.15, -1.0)
	if health <= 0:
		_finished = true
		_dust = DUST_TIME
		remove_from_group("bosses")
		if not silent:
			Sfx.play_sound("death", 0.7, 0.0)
		died.emit(self)

func health_fraction() -> float:
	return float(health) / float(max(1, max_health))

## Only the ground is drawn: a shadow under the boss, the shadow gathering where
## the slam will land, and the dust it kicks up. No coloured disc.
func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.30))
	draw_circle(Vector2(0, 0), 62.0, Color(0, 0, 0, 0.32))
	if _state == "telegraph":
		var full: float = TELEGRAPH_RAGE if phase >= 2 else TELEGRAPH
		var k: float = clampf(1.0 - _timer / full, 0.0, 1.0)
		draw_circle(Vector2(_slam_x - position.x, 0), 30.0 + 40.0 * k, Color(0, 0, 0, 0.22 + 0.38 * k))
	if _dust > 0.0:
		var d: float = 1.0 - _dust / DUST_TIME
		for i in 6:
			var side: float = -1.0 if i < 3 else 1.0
			var spread: float = (1.0 + float(i % 3)) * 30.0 * d
			var at := Vector2(_slam_x - position.x + side * spread, -3.0)
			draw_circle(at, 10.0 + 12.0 * d, Color(0.88, 0.80, 0.66, 0.45 * (1.0 - d)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 1.0))
