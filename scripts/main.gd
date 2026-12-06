extends Node2D
## Runs one game: the path, the waves, the goal, the HUD and the game-over screen.

const CREATURE_SCENE: PackedScene = preload("res://scenes/creature.tscn")

var _path: PackedVector2Array = PackedVector2Array([
	Vector2(576, -40),
	Vector2(576, 150),
	Vector2(380, 250),
	Vector2(380, 420),
	Vector2(576, 500),
	Vector2(576, 645),
])

var goal_max_hp: int = 100
var goal_hp: int = 100
var score: int = 0
var wave: int = 1

var _pending_spawns: int = 0
var _spawn_timer: float = 0.0
var _spawn_interval: float = 0.9
var _wave_break: float = 1.6
var _game_over: bool = false

@onready var _creatures: Node2D = $Creatures
@onready var _wave_label: Label = $HUD/WaveLabel
@onready var _score_label: Label = $HUD/ScoreLabel
@onready var _hp_label: Label = $HUD/HpLabel
@onready var _hp_bar: ColorRect = $HUD/HpBar
@onready var _game_over_panel: ColorRect = $HUD/GameOver
@onready var _game_over_stats: Label = $HUD/GameOver/Stats


func _ready() -> void:
	randomize()
	_update_hud()
	_start_wave()


func _process(delta: float) -> void:
	if _game_over:
		if Input.is_key_pressed(KEY_R):
			get_tree().paused = false
			get_tree().reload_current_scene()
		return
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
			_start_wave()


func _start_wave() -> void:
	_pending_spawns = 3 + wave * 2
	_spawn_interval = maxf(0.35, 0.95 - float(wave) * 0.06)
	_spawn_timer = 0.4
	_update_hud()


func _spawn_creature() -> void:
	_pending_spawns -= 1
	var creature = CREATURE_SCENE.instantiate()
	creature.position = _path[0] + Vector2(randf_range(-26.0, 26.0), 0.0)
	creature.setup(_path, _pick_kind())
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
	_update_hud()


func _on_creature_reached_goal(creature) -> void:
	goal_hp = maxi(0, goal_hp - int(creature.goal_damage))
	_update_hud()
	if goal_hp <= 0:
		_end_game()


func _end_game() -> void:
	if _game_over:
		return
	_game_over = true
	_game_over_stats.text = "Score %d     Wave %d" % [score, wave]
	_game_over_panel.visible = true
	get_tree().paused = true


func _update_hud() -> void:
	_wave_label.text = "Wave %d" % wave
	_score_label.text = "Score %d" % score
	_hp_label.text = "Goal %d / %d" % [goal_hp, goal_max_hp]
	_hp_bar.scale.x = float(goal_hp) / float(goal_max_hp)
