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
var _next_environment: int = 0
var follow_indices: Array[int] = []
var _bound: bool = false

@onready var _camera: Camera2D = $Camera
@onready var _backdrop: CanvasLayer = $Backdrop
@onready var _backdrop_next: CanvasLayer = $Backdrop2
@onready var _wave_label: Label = $HUD/WaveLabel
@onready var _score_label: Label = $HUD/ScoreLabel
@onready var _hp_label: Label = $HUD/HpLabel
@onready var _hp_bar: ColorRect = $HUD/HpBar
@onready var _mode_label: Label = $HUD/ModeLabel
@onready var _controls_label: Label = $HUD/ControlsLabel
@onready var _combo_pips: Control = $HUD/ComboPips
@onready var _game_over_panel: ColorRect = $HUD/GameOver
@onready var _game_over_stats: Label = $HUD/GameOver/Stats

## The boss bar is built in code so a boss can be added to the world without a
## scene change: a backing, a fill, and a name line above it.
## Which build this window is running. If the game feels wrong, this line says
## whether the fix is actually in the copy he launched.
const BUILD: String = "2026-12-07d"
var _build_label: Label = null
var _boss_root: Control = null
var _boss_fill: ColorRect = null
var _boss_name: Label = null
const BOSS_BAR_WIDTH: float = 620.0

func bind(world_node: Node, indices: Array) -> void:
	world = world_node
	follow_indices.clear()
	for index in indices:
		follow_indices.append(int(index))
	if not _bound:
		world.score_changed.connect(_on_score_changed)
		world.player_health_changed.connect(_on_player_health_changed)
		world.wave_changed.connect(_on_wave_changed)
		world.environment_changed.connect(_on_environment_changed)
		world.blend_changed.connect(_on_blend_changed)
		if world.has_signal("boss_changed"):
			world.boss_changed.connect(_on_boss_changed)
		_bound = true
	_build_boss_bar()
	_build_build_label()
	_camera.snap_to(_target_points())
	if _backdrop != null:
		_backdrop.set_place(world.environment)
		_backdrop.set_alpha(1.0)
		_backdrop.update_view(_camera.position.x, _camera.zoom.x)
	if _backdrop_next != null:
		_backdrop_next.set_alpha(0.0)
	_mode_label.text = "Single player" if follow_indices.size() == 1 else "Local co-op (test)"
	_apply_hud_ink()
	_on_score_changed(world.score)
	_refresh_health()
	_on_wave_changed(world.wave)
	hide_game_over()

func _build_build_label() -> void:
	if _build_label != null:
		return
	_build_label = Label.new()
	_build_label.text = "build " + BUILD
	_build_label.position = Vector2(1152.0 - 210.0, 60.0)
	_build_label.add_theme_color_override("font_color", Color(0.98, 0.92, 0.86, 0.8))
	_build_label.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.08))
	_build_label.add_theme_constant_override("outline_size", 4)
	_build_label.add_theme_font_size_override("font_size", 14)
	_build_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$HUD.add_child(_build_label)

func _build_boss_bar() -> void:
	if _boss_root != null:
		return
	var hud: Node = $HUD
	_boss_root = Control.new()
	_boss_root.visible = false
	_boss_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_boss_root)
	var back := ColorRect.new()
	back.color = Color(0.05, 0.03, 0.05, 0.78)
	back.position = Vector2(1152.0 * 0.5 - BOSS_BAR_WIDTH * 0.5 - 3.0, 40.0)
	back.size = Vector2(BOSS_BAR_WIDTH + 6.0, 20.0)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_root.add_child(back)
	_boss_fill = ColorRect.new()
	_boss_fill.color = Color(0.86, 0.16, 0.22, 1.0)
	_boss_fill.position = Vector2(1152.0 * 0.5 - BOSS_BAR_WIDTH * 0.5, 43.0)
	_boss_fill.size = Vector2(BOSS_BAR_WIDTH, 14.0)
	_boss_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_root.add_child(_boss_fill)
	_boss_name = Label.new()
	_boss_name.text = "BOSS"
	_boss_name.position = Vector2(1152.0 * 0.5 - BOSS_BAR_WIDTH * 0.5, 16.0)
	_boss_name.add_theme_color_override("font_color", Color(0.98, 0.9, 0.86))
	_boss_name.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.08))
	_boss_name.add_theme_constant_override("outline_size", 5)
	_boss_name.add_theme_font_size_override("font_size", 20)
	_boss_root.add_child(_boss_name)

func _on_boss_changed(active: bool, hp: int, max_hp: int, phase: int) -> void:
	_build_boss_bar()
	_boss_root.visible = active
	if not active:
		return
	var k: float = clampf(float(hp) / float(max(1, max_hp)), 0.0, 1.0)
	_boss_fill.size.x = BOSS_BAR_WIDTH * k
	_boss_fill.color = Color(0.86, 0.16, 0.22) if phase < 2 else Color(1.0, 0.55, 0.12)
	_boss_name.text = "BOSS" if phase < 2 else "BOSS - ENRAGED"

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
	if _combo_pips != null:
		_combo_pips.players = _followed_players()
	world.set_view_bounds(_camera.visible_left(), _camera.visible_right())
	if _backdrop != null:
		_backdrop.update_view(_camera.position.x, _camera.zoom.x)
	if _backdrop_next != null:
		_backdrop_next.update_view(_camera.position.x, _camera.zoom.x)

## The player nodes this screen follows, for the chain pips.
func _followed_players() -> Array:
	var list: Array = []
	if world == null:
		return list
	for index in follow_indices:
		if index >= 0 and index < world.players.size():
			var player = world.players[index]
			if is_instance_valid(player):
				list.append(player)
	return list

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

const HUD_LIGHT: Color = Color(0.95, 0.94, 0.91)
const HUD_OUTLINE: Color = Color(0.05, 0.05, 0.08, 0.85)
const HUD_OUTLINE_SIZE: int = 4

## A second backdrop is stacked over the first and its alpha is ramped from 0 to
## 1, so one place dissolves into the next and the scene never goes dark.
func _on_environment_changed(environment: int) -> void:
	_next_environment = environment
	if _backdrop_next != null:
		_backdrop_next.set_place(environment)
		_backdrop_next.set_alpha(0.0)
	_apply_hud_ink()

## One ink everywhere: pale letters with a dark rim read on every place, from the
## bright desert sky to the near-black cave. Applied at bind as well, so the very
## first place is not left with the scene's default colours.
func _apply_hud_ink() -> void:
	for label in [_wave_label, _score_label, _hp_label, _mode_label, _controls_label, _game_over_stats]:
		label.add_theme_color_override("font_color", HUD_LIGHT)
		label.add_theme_color_override("font_outline_color", HUD_OUTLINE)
		label.add_theme_constant_override("outline_size", HUD_OUTLINE_SIZE)

## Ramps the overlay. At the end the base takes over the new place, so the next
## transition starts from a clean pair again.
func _on_blend_changed(alpha: float) -> void:
	if _backdrop_next == null:
		return
	if alpha >= 0.999:
		if _backdrop != null:
			_backdrop.set_place(_next_environment)
			_backdrop.set_alpha(1.0)
		_backdrop_next.set_alpha(0.0)
	else:
		_backdrop_next.set_alpha(alpha)
