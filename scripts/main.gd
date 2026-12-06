extends Node
## SESSION LAYER: mode select, and it owns the two halves of the game.
##   World = the shared authority (players, creatures, goal, waves, ground).
##   View  = one screen's camera and HUD, pointed at the world.
## Starting a mode builds the players in the world and binds the view to them.
## Restarting reuses the same world and view, so nothing gets rebuilt or rewired.

@onready var world: Node2D = $World
@onready var view: Node2D = $View
@onready var _select: CanvasLayer = $Select

var mode: int = 1
var playing: bool = false
var over: bool = false

func _ready() -> void:
	get_tree().paused = false
	view.visible = false
	view.hide_game_over()
	world.game_over.connect(_on_game_over)
	_select.visible = true

func _process(_delta: float) -> void:
	if not playing:
		if Input.is_key_pressed(KEY_1):
			_start(1)
		elif Input.is_key_pressed(KEY_2):
			_start(2)
		return
	if Input.is_key_pressed(KEY_M):
		get_tree().paused = false
		get_tree().reload_current_scene()
		return
	if over and Input.is_key_pressed(KEY_R):
		get_tree().paused = false
		over = false
		world.restart()
		view.hide_game_over()

func _start(mode_choice: int) -> void:
	mode = mode_choice
	playing = true
	over = false
	_select.visible = false
	view.visible = true
	world.start(mode)
	var indices: Array = []
	for i in mode:
		indices.append(i)
	view.bind(world, indices)

func _on_game_over(score: int, wave: int) -> void:
	over = true
	view.show_game_over(score, wave)
	get_tree().paused = true
