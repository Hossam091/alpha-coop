extends Node2D
## AUTHORITY LAYER - the shared world.
##
## This node owns everything that is true for every player: the ground,
## the players, the creatures, the waves, the score. It has no camera, no HUD and
## no idea how many screens are looking at it. It is told which range is visible
## and it keeps that range built; it exposes state and signals that views read.
##
## For per-device co-op later, one of these runs as the host/authority and every
## client keeps a copy that is driven by snapshot(). Nothing here has to move.

signal score_changed(score: int)
signal player_health_changed(player_index: int, hp: int, max_hp: int)
signal wave_changed(wave: int)
signal game_over(score: int, wave: int)
## active, health, max health, phase. The view draws the boss bar from this.
signal boss_changed(active: bool, hp: int, max_hp: int, phase: int)
const Sfx = preload("res://scripts/audio.gd")

signal environment_changed(environment: int)
## 0 = old place, 1 = new place. Views ramp their second backdrop with this.
signal blend_changed(alpha: float)

const PICKUP_SCRIPT = preload("res://scripts/pickup.gd")
const PlaceArt = preload("res://scripts/place_art.gd")
## Share of kills that drop a health pickup.
const PICKUP_CHANCE: float = 0.3
const GROUND_SCRIPT = preload("res://scripts/ground.gd")
const PROPS_SCRIPT = preload("res://scripts/props.gd")
const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")
const CREATURE_SCENE: PackedScene = preload("res://scenes/creature.tscn")

const PLAYER_MIN_X: float = 70.0
const SPAWN_AHEAD: float = 700.0
const SPAWN_MIN_X: float = 520.0
const PLAYER_START_X: float = 260.0

## Wave transition: the next place is drawn over the current one and its alpha is
## ramped up, so the scene dissolves from one to the other and never goes dark.
const BLEND_TIME: float = 0.6

## Enemies in the first wave, and how many more each wave after it.
const WAVE_BASE_ENEMIES: int = 100
const WAVE_ENEMY_STEP: int = 40
## Every fifth wave is a boss instead of a crowd.
const BOSS_EVERY: int = 5
const BOSS_SCRIPT = preload("res://scripts/boss.gd")

var mode: int = 1
var running: bool = false
var environment: int = 0
## 0 = fully the old place, 1 = fully the new one, during a wave change.
var blend: float = 0.0
var _blending: bool = false
var _next_env: int = 0
var _ground_next: Node2D = null
var _props_next: Node2D = null
var _env_bag: Array = []
var score: int = 0
var wave: int = 1
var players: Array[Node2D] = []
var boss: Node2D = null

var _pending_spawns: int = 0
var _spawn_timer: float = 0.0
var _spawn_interval: float = 0.9
var _wave_break: float = 1.6
var _view_left: float = -900.0
var _view_right: float = 900.0
var _view_set: bool = false

@onready var _ground: Node2D = $Ground
@onready var _props: Node2D = $Props
@onready var _creatures: Node2D = $Creatures
@onready var _player_root: Node2D = $Players

func start(mode_choice: int) -> void:
	stop()
	mode = clampi(mode_choice, 1, 2)
	running = true
	Sfx.set_voice_active(true)
	score = 0
	wave = 1
	for i in mode:
		var player = PLAYER_SCENE.instantiate()
		player.player_index = i + 1
		player.min_x = PLAYER_MIN_X
		player.position = Vector2(PLAYER_START_X + float(i) * 110.0, 0.0)
		_player_root.add_child(player)
		players.append(player)
		player.health_changed.connect(_on_player_health_changed)
		player.downed.connect(_on_player_downed)
	score_changed.emit(score)
	wave_changed.emit(wave)
	_start_wave()

func stop() -> void:
	running = false
	Sfx.set_voice_active(false)
	for creature in _creatures.get_children():
		creature.queue_free()
	for extra in get_tree().get_nodes_in_group("pickups") + get_tree().get_nodes_in_group("projectiles"):
		extra.queue_free()
	boss = null
	boss_changed.emit(false, 0, 0, 1)
	for player in players:
		if is_instance_valid(player):
			player.queue_free()
	players.clear()
	_pending_spawns = 0

func restart() -> void:
	var current_mode: int = mode
	start(current_mode)

## A view tells the world which slice of the endless path it is looking at.
func set_view_bounds(left: float, right: float) -> void:
	_view_left = left
	_view_right = right
	_view_set = true

## Flat state for a future network layer: a host would broadcast this and a
## client would apply it. Unused by the local build.
func snapshot() -> Dictionary:
	var player_states: Array = []
	for player in players:
		if is_instance_valid(player):
			player_states.append({"index": player.player_index, "x": player.position.x, "hp": player.health})
	var creature_states: Array = []
	for creature in _creatures.get_children():
		if is_instance_valid(creature):
			creature_states.append({"kind": creature.kind, "x": creature.position.x, "hp": creature.health})
	return {
		"mode": mode,
		"wave": wave,
		"score": score,
		"players": player_states,
		"creatures": creature_states,
	}

func _process(delta: float) -> void:
	if not running:
		return
	_keep_ground()
	_update_blend(delta)
	if _pending_spawns > 0:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_timer = _spawn_interval
			_spawn_creature()
		return
	if not _blending and _creatures.get_child_count() == 0:
		_begin_blend()

## Starts the dissolve: the next place is built on top at alpha 0.
func _begin_blend() -> void:
	_next_env = _next_environment()
	_blending = true
	blend = 0.0
	if not _ground.visible:
		# the painted places carry their own ground and props
		Sfx.set_mood(_next_env)
		environment_changed.emit(_next_env)
		blend_changed.emit(0.0)
		return
	_ground_next = _make_layer(GROUND_SCRIPT)
	_ground_next.name = "GroundNext"
	_ground_next.set_environment(_next_env)
	_ground_next.set_alpha(0.0)
	add_child(_ground_next)
	_props_next = _make_layer(PROPS_SCRIPT)
	_props_next.name = "PropsNext"
	_props_next.set_environment(_next_env)
	_props_next.set_alpha(0.0)
	add_child(_props_next)
	_keep_ground()
	environment_changed.emit(_next_env)
	blend_changed.emit(0.0)

func _make_layer(script: Script) -> Node2D:
	var node := Node2D.new()
	node.set_script(script)
	return node

func _update_blend(delta: float) -> void:
	if not _blending:
		return
	blend = clampf(blend + delta / BLEND_TIME, 0.0, 1.0)
	if _ground_next != null:
		_ground_next.set_alpha(blend)
	if _props_next != null:
		_props_next.set_alpha(blend)
	blend_changed.emit(blend)
	if blend >= 1.0:
		_finish_blend()

func _finish_blend() -> void:
	environment = _next_env
	if _ground.visible:
		_ground.set_environment(environment)
		_ground.set_alpha(1.0)
		if _props != null:
			_props.set_environment(environment)
			_props.set_alpha(1.0)
	if _ground_next != null:
		_ground_next.queue_free()
		_ground_next = null
	if _props_next != null:
		_props_next.queue_free()
		_props_next = null
	_blending = false
	blend = 0.0
	wave += 1
	wave_changed.emit(wave)
	_start_wave()

## Never the same place twice in a row, and never a fixed 1-2-3-4 loop: the bag
## is shuffled every time it runs out.
func _next_environment() -> int:
	if _env_bag.is_empty():
		_env_bag = PlaceArt.ALL.duplicate()
		for i in range(_env_bag.size() - 1, 0, -1):
			var j: int = randi() % (i + 1)
			var tmp = _env_bag[i]
			_env_bag[i] = _env_bag[j]
			_env_bag[j] = tmp
		if _env_bag[0] == environment:
			var swap_with: int = 1 + (randi() % (_env_bag.size() - 1))
			var tmp2 = _env_bag[0]
			_env_bag[0] = _env_bag[swap_with]
			_env_bag[swap_with] = tmp2
	return _env_bag.pop_front()

## Puts a place on screen straight away, no dissolve. Used at start and by tests.
func _apply_environment(id: int) -> void:
	environment = id
	if _ground.visible:
		_ground.set_environment(id)
		if _props != null:
			_props.set_environment(id)
	Sfx.set_mood(id)
	environment_changed.emit(id)
	# 1.0 hands the new place straight to the base layer: no dissolve to sit through.
	blend_changed.emit(1.0)

func _keep_ground() -> void:
	var left: float = _view_left
	var right: float = _view_right
	if not _view_set:
		left = -900.0
		right = 900.0
		for player in players:
			if is_instance_valid(player):
				left = minf(left, player.position.x - 900.0)
				right = maxf(right, player.position.x + 900.0)
	if _ground.visible:
		_ground.set_range(left, right)
	if _props != null and _props.visible:
		_props.set_range(left, right)
	if _ground_next != null:
		_ground_next.set_range(left, right)
	if _props_next != null:
		_props_next.set_range(left, right)

func _start_wave() -> void:
	Sfx.play_sound("wave", 1.0, -6.0)
	if wave % BOSS_EVERY == 0:
		_start_boss_wave()
		return
	_pending_spawns = WAVE_BASE_ENEMIES + WAVE_ENEMY_STEP * (wave - 1)
	_spawn_interval = maxf(0.05, 0.11 - 0.004 * float(wave))
	_spawn_timer = 0.4

## A boss wave: no ordinary spawning at all until it is dead. The boss is the
## only thing in the arena, so the fight reads as a fight and not a crowd.
func _start_boss_wave() -> void:
	_pending_spawns = 0
	var rightmost: float = 0.0
	for player in players:
		if is_instance_valid(player):
			rightmost = maxf(rightmost, player.position.x)
	var node: Node2D = Node2D.new()
	node.set_script(BOSS_SCRIPT)
	node.position = Vector2(maxf(rightmost + SPAWN_AHEAD, SPAWN_MIN_X), 0.0)
	node.players = players
	node.setup(1.0 + 0.35 * float(wave / BOSS_EVERY - 1))
	node.died.connect(_on_boss_died)
	node.health_changed.connect(_on_boss_health_changed)
	node.phase_changed.connect(_on_boss_phase_changed)
	boss = node
	_creatures.add_child(node)
	boss_changed.emit(true, node.health, node.max_health, node.phase)

func _on_boss_health_changed(hp: int, max_hp: int) -> void:
	if boss != null:
		boss_changed.emit(true, hp, max_hp, boss.phase)

func _on_boss_phase_changed(phase: int) -> void:
	if boss != null:
		boss_changed.emit(true, boss.health, boss.max_health, phase)

## The reward for killing one: a pile of health, a big score, and the arena goes
## quiet for a moment before the next wave.
func _on_boss_died(node) -> void:
	score += int(node.score_value)
	score_changed.emit(score)
	for i in 3:
		var pickup := Node2D.new()
		pickup.set_script(PICKUP_SCRIPT)
		pickup.position = Vector2(node.position.x - 60.0 + float(i) * 60.0, 0.0)
		add_child(pickup)
	boss = null
	boss_changed.emit(false, 0, 0, 1)

func _spawn_creature() -> void:
	_pending_spawns -= 1
	var rightmost: float = 0.0
	for player in players:
		if is_instance_valid(player):
			rightmost = maxf(rightmost, player.position.x)
	var creature = CREATURE_SCENE.instantiate()
	creature.position = Vector2(maxf(rightmost + SPAWN_AHEAD, SPAWN_MIN_X), 0.0)
	creature.setup(_pick_kind(), 1.0 + 0.05 * float(wave - 1), minf(1.0 + 0.03 * float(wave - 1), 1.35))
	creature.players = players
	creature.died.connect(_on_creature_died)
	_creatures.add_child(creature)

## Kind mix opens up with the waves: the four new ones arrive between wave 3 and
## wave 6, and the brute only starts showing up after the first boss.
func _pick_kind() -> int:
	if wave <= 1:
		return 0
	var roll: float = randf()
	if wave <= 2:
		return 1 if roll < 0.3 else 0
	if wave <= 4:
		if roll < 0.18:
			return 2
		if roll < 0.34:
			return 1
		return 0
	if wave <= 7:
		if roll < 0.14:
			return 2
		if roll < 0.28:
			return 3
		if roll < 0.42:
			return 5
		if roll < 0.56:
			return 1
		return 0
	if roll < 0.13:
		return 4
	if roll < 0.26:
		return 2
	if roll < 0.39:
		return 3
	if roll < 0.52:
		return 5
	if roll < 0.65:
		return 1
	return 0

func _on_creature_died(creature) -> void:
	score += int(creature.score_value)
	score_changed.emit(score)
	if randf() < PICKUP_CHANCE:
		var pickup := Node2D.new()
		pickup.set_script(PICKUP_SCRIPT)
		pickup.position = Vector2(creature.position.x, 0.0)
		add_child(pickup)

func _on_player_health_changed(player_index: int, hp: int, max_hp: int) -> void:
	player_health_changed.emit(player_index, hp, max_hp)

func _on_player_downed(_player_index: int) -> void:
	for player in players:
		if is_instance_valid(player) and not player.down:
			return
	if running:
		running = false
		Sfx.set_voice_active(false)
		game_over.emit(score, wave)
