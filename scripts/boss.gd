extends Node2D
## A boss. Bigger than anything in a wave, with its own health bar, two phases,
## and attacks that telegraph before they land.
##
## Art: if a boss sheet exists at ART_PATH it is used as-is (a Sprite2D scaled to
## BOSS_HEIGHT); otherwise the boss draws itself from primitives below. Dropping
## ALPHA's own boss art in at that path replaces the look without touching any of
## the fight logic.

const Sfx = preload("res://scripts/audio.gd")
const ARROW_SCRIPT = preload("res://scripts/arrow.gd")

signal died(boss)
signal health_changed(hp: int, max_hp: int)
signal phase_changed(phase: int)

const ART_PATH: String = "res://art/boss.png"
const BOSS_HEIGHT: float = 250.0

const WALK_SPEED: float = 66.0
const WALK_SPEED_RAGE: float = 104.0
const SLAM_REACH: float = 168.0
const SLAM_DAMAGE: int = 18
const TELEGRAPH: float = 0.85
const TELEGRAPH_RAGE: float = 0.45
const RECOVER: float = 0.75
const ENTRANCE_TIME: float = 1.7
const CONTACT_DAMAGE: int = 10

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
var _sprite: Sprite2D = null
var _finished: bool = false
var _fade: float = 0.0

func setup(health_scale: float = 1.0) -> void:
	max_health = int(round(700.0 * health_scale))
	health = max_health

func _ready() -> void:
	add_to_group("bosses")
	# The drop-in slot: ALPHA's boss sheet, if he draws one.
	if ResourceLoader.exists(ART_PATH):
		_sprite = Sprite2D.new()
		_sprite.texture = load(ART_PATH)
		var h: float = float(_sprite.texture.get_height())
		if h > 0.0:
			_sprite.scale = Vector2.ONE * (BOSS_HEIGHT / h)
		_sprite.centered = false
		_sprite.offset = Vector2(-_sprite.texture.get_width() * _sprite.scale.x * 0.5, -BOSS_HEIGHT)
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_sprite)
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
	queue_redraw()
	match _state:
		"entrance":
			_timer -= delta
			var k: float = clampf(1.0 - _timer / ENTRANCE_TIME, 0.0, 1.0)
			position.x = lerpf(_entrance_from, _entrance_to, k * k)
			if _timer <= 0.0:
				_state = "idle"
				_timer = 0.6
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
	Sfx.play_sound("hit_heavy", 0.55, 0.0)
	for p in players:
		if is_instance_valid(p) and not p.down and absf(p.position.x - _slam_x) < SLAM_REACH:
			p.take_damage(SLAM_DAMAGE)
	# A second ring of damage in phase two, wider than the first.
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
		Sfx.play_sound("boss", 1.15, -1.0)
	if health <= 0:
		_finished = true
		remove_from_group("bosses")
		if not silent:
			Sfx.play_sound("death", 0.7, 0.0)
		died.emit(self)

func health_fraction() -> float:
	return float(health) / float(max(1, max_health))

func _draw() -> void:
	if _sprite != null:
		return
	var c: Color = Color(0.42, 0.12, 0.32) if phase == 1 else Color(0.62, 0.1, 0.16)
	var dark: Color = Color(0.16, 0.05, 0.13) if phase == 1 else Color(0.24, 0.03, 0.07)
	# body: a wide slab on legs, deliberately not a round slime
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 1.0))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-78, 0), Vector2(-70, -120), Vector2(-40, -176), Vector2(40, -176),
		Vector2(70, -120), Vector2(78, 0), Vector2(46, 0), Vector2(30, -96),
		Vector2(-30, -96), Vector2(-46, 0)]), c)
	# shoulders and arms
	draw_rect(Rect2(-104, -168, 34, 96), dark)
	draw_rect(Rect2(70, -168, 34, 96), dark)
	# horns
	draw_colored_polygon(PackedVector2Array([Vector2(-34, -172), Vector2(-52, -238), Vector2(-10, -186)]), dark)
	draw_colored_polygon(PackedVector2Array([Vector2(34, -172), Vector2(52, -238), Vector2(10, -186)]), dark)
	# head
	draw_rect(Rect2(-38, -216, 76, 52), dark)
	# eyes, brighter in phase two
	var eye: Color = Color(1.0, 0.35, 0.15) if phase == 1 else Color(1.0, 0.95, 0.55)
	draw_rect(Rect2(-26, -198, 18, 10), eye)
	draw_rect(Rect2(8, -198, 18, 10), eye)
	# a chest core that reads as the weak point
	draw_circle(Vector2(0, -132), 20.0, eye)
	# telegraph: the ground it is about to hit
	if _state == "telegraph":
		var k: float = 1.0 - clampf(_timer / (TELEGRAPH_RAGE if phase >= 2 else TELEGRAPH), 0.0, 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.35))
		draw_circle(Vector2(_slam_x - position.x, 0), SLAM_REACH * (0.5 + 0.5 * k), Color(1.0, 0.2, 0.2, 0.18 + 0.3 * k))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 1.0))
