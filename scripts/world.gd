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

const PICKUP_SCRIPT = preload("res://scripts/pickup.gd")
## Share of kills that drop a health pickup.
const PICKUP_CHANCE: float = 0.3
const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")
const CREATURE_SCENE: PackedScene = preload("res://scenes/creature.tscn")

const PLAYER_MIN_X: float = 70.0
const SPAWN_AHEAD: float = 700.0
const SPAWN_MIN_X: float = 520.0
const PLAYER_START_X: float = 260.0

var mode: int = 1
var running: bool = false
var score: int = 0
var wave: int = 1
var players: Array[Node2D] = []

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
	for creature in _creatures.get_children():
		creature.queue_free()
	for extra in get_tree().get_nodes_in_group("pickups") + get_tree().get_nodes_in_group("projectiles"):
		extra.queue_free()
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
	if _pending_spawns > 0:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_timer = _spawn_interval
			_spawn_creature()
		return
	if _creatures.get_child_count() == 0:
		_wave_break -= delta
		if _wave_break <= 0.0:
			_wave_break = 1.6
			wave += 1
			wave_changed.emit(wave)
			_start_wave()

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
	_ground.set_range(left, right)
	if _props != null:
		_props.set_range(left, right)

func _start_wave() -> void:
	_pending_spawns = 6 + wave * 3
	_spawn_interval = maxf(0.25, 0.7 - float(wave) * 0.05)
	_spawn_timer = 0.4

func _spawn_creature() -> void:
	_pending_spawns -= 1
	var rightmost: float = 0.0
	for player in players:
		if is_instance_valid(player):
			rightmost = maxf(rightmost, player.position.x)
	var creature = CREATURE_SCENE.instantiate()
	creature.position = Vector2(maxf(rightmost + SPAWN_AHEAD, SPAWN_MIN_X), 0.0)
	creature.setup(_pick_kind(), 1.0 + 0.12 * float(wave - 1), minf(1.0 + 0.04 * float(wave - 1), 1.6))
	creature.died.connect(_on_creature_died)
	_creatures.add_child(creature)

func _pick_kind() -> int:
	if wave <= 1:
		return 0
	return 1 if randf() < 0.35 else 0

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
		game_over.emit(score, wave)
