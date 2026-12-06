extends Node2D
## AUTHORITY LAYER - the shared world.
##
## This node owns everything that is true for every player: the ground, the goal,
## the players, the creatures, the waves, the score. It has no camera, no HUD and
## no idea how many screens are looking at it. It is told which range is visible
## and it keeps that range built; it exposes state and signals that views read.
##
## For per-device co-op later, one of these runs as the host/authority and every
## client keeps a copy that is driven by snapshot(). Nothing here has to move.

signal score_changed(score: int)
signal goal_changed(hp: int, max_hp: int)
signal wave_changed(wave: int)
signal game_over(score: int, wave: int)

const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")
const CREATURE_SCENE: PackedScene = preload("res://scenes/creature.tscn")
const PLAYER_COLORS: Array = [Color(0.85, 0.25, 0.2), Color(0.25, 0.45, 0.9)]

const GOAL_X: float = 0.0
const PLAYER_MIN_X: float = 70.0
const SPAWN_AHEAD: float = 700.0
const SPAWN_MIN_X: float = 520.0
const PLAYER_START_X: float = 260.0

var mode: int = 1
var running: bool = false
var score: int = 0
var wave: int = 1
var goal_max_hp: int = 100
var goal_hp: int = 100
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
	goal_max_hp = 100
	goal_hp = 100
	for i in mode:
		var player = PLAYER_SCENE.instantiate()
		player.player_index = i + 1
		player.hair_color = PLAYER_COLORS[i]
		player.min_x = PLAYER_MIN_X
		player.scale = Vector2(1.6, 1.6)
		player.position = Vector2(PLAYER_START_X + float(i) * 110.0, 0.0)
		_player_root.add_child(player)
		players.append(player)
	score_changed.emit(score)
	goal_changed.emit(goal_hp, goal_max_hp)
	wave_changed.emit(wave)
	_start_wave()

func stop() -> void:
	running = false
	for creature in _creatures.get_children():
		creature.queue_free()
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
			player_states.append({"index": player.player_index, "x": player.position.x})
	var creature_states: Array = []
	for creature in _creatures.get_children():
		if is_instance_valid(creature):
			creature_states.append({"kind": creature.kind, "x": creature.position.x, "hp": creature.health})
	return {
		"mode": mode,
		"wave": wave,
		"score": score,
		"goal_hp": goal_hp,
		"goal_max_hp": goal_max_hp,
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
	_pending_spawns = 3 + wave * 2
	_spawn_interval = maxf(0.35, 0.95 - float(wave) * 0.06)
	_spawn_timer = 0.4

func _spawn_creature() -> void:
	_pending_spawns -= 1
	var rightmost: float = GOAL_X
	for player in players:
		if is_instance_valid(player):
			rightmost = maxf(rightmost, player.position.x)
	var creature = CREATURE_SCENE.instantiate()
	creature.position = Vector2(maxf(rightmost + SPAWN_AHEAD, SPAWN_MIN_X), 0.0)
	creature.setup(_pick_kind(), GOAL_X)
	creature.died.connect(_on_creature_died)
	creature.reached_goal.connect(_on_creature_reached_goal)
	_creatures.add_child(creature)

func _pick_kind() -> int:
	if wave <= 1:
		return 0
	var roll: float = randf()
	if wave == 2:
		return 1 if roll < 0.35 else 0
	if roll < 0.45:
		return 0
	if roll < 0.75:
		return 1
	return 2

func _on_creature_died(creature) -> void:
	score += int(creature.score_value)
	score_changed.emit(score)

func _on_creature_reached_goal(creature) -> void:
	goal_hp = maxi(0, goal_hp - int(creature.goal_damage))
	goal_changed.emit(goal_hp, goal_max_hp)
	if goal_hp <= 0 and running:
		running = false
		game_over.emit(score, wave)
