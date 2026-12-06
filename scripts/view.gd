extends Node2D
## VIEW LAYER - one of these per device.
##
## Holds only what one screen needs: one camera (its own player or players) and
## the HUD. It reads the world's state and pushes the visible range back so the
## world knows how much endless ground to keep built. It never changes game rules.
##
## Per-device co-op: each phone gets world state + exactly one of these, bound to
## its own player index. Local co-op uses one view bound to both indices, which is
## why it is a test harness and not the product.

var world: Node = null
var follow_indices: Array[int] = []
var _bound: bool = false

@onready var _camera: Camera2D = $Camera
@onready var _backdrop: CanvasLayer = $Backdrop
@onready var _wave_label: Label = $HUD/WaveLabel
@onready var _score_label: Label = $HUD/ScoreLabel
@onready var _hp_label: Label = $HUD/HpLabel
@onready var _hp_bar: ColorRect = $HUD/HpBar
@onready var _mode_label: Label = $HUD/ModeLabel
@onready var _game_over_panel: ColorRect = $HUD/GameOver
@onready var _game_over_stats: Label = $HUD/GameOver/Stats

func bind(world_node: Node, indices: Array) -> void:
	world = world_node
	follow_indices.clear()
	for index in indices:
		follow_indices.append(int(index))
	if not _bound:
		world.score_changed.connect(_on_score_changed)
		world.player_health_changed.connect(_on_player_health_changed)
		world.wave_changed.connect(_on_wave_changed)
		_bound = true
	_camera.snap_to(_target_points())
	if _backdrop != null:
		_backdrop.update_view(_camera.position.x, _camera.zoom.x)
	_mode_label.text = "Single player" if follow_indices.size() == 1 else "Local co-op (test)"
	_on_score_changed(world.score)
	_refresh_health()
	_on_wave_changed(world.wave)
	hide_game_over()

func show_game_over(score: int, wave: int) -> void:
	_game_over_stats.text = "Score %d     Wave %d" % [score, wave]
	_game_over_panel.visible = true

func hide_game_over() -> void:
	_game_over_panel.visible = false

func _process(delta: float) -> void:
	if world == null:
		return
	var points: Array = _target_points()
	if points.is_empty():
		return
	_camera.follow_points(points, delta)
	world.set_view_bounds(_camera.visible_left(), _camera.visible_right())
	if _backdrop != null:
		_backdrop.update_view(_camera.position.x, _camera.zoom.x)

func _target_points() -> Array:
	var points: Array = []
	if world == null:
		return points
	for index in follow_indices:
		if index >= 0 and index < world.players.size():
			var player = world.players[index]
			if is_instance_valid(player):
				points.append(player.position)
	return points

func _on_score_changed(score: int) -> void:
	_score_label.text = "Score %d" % score

func _on_player_health_changed(_player_index: int, _hp: int, _max_hp: int) -> void:
	_refresh_health()

## Shows health for the players this view follows: one number each, one bar for
## their combined health.
func _refresh_health() -> void:
	var total: int = 0
	var total_max: int = 0
	var parts: Array = []
	for index in follow_indices:
		if index >= 0 and index < world.players.size():
			var player = world.players[index]
			if is_instance_valid(player):
				total += player.health
				total_max += player.max_health
				parts.append("P%d %d" % [player.player_index, player.health])
	if total_max <= 0:
		return
	_hp_label.text = "Health  " + "   ".join(parts) if parts.size() > 1 else "Health %d / %d" % [total, total_max]
	_hp_bar.scale.x = float(total) / float(total_max)

func _on_wave_changed(wave: int) -> void:
	_wave_label.text = "Wave %d" % wave
