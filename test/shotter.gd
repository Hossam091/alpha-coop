extends SceneTree

var _main: Node = null
var _frame: int = 0
var _out: String = "/tmp/acshots/"

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)

func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 4:
		_main.call("_start", 1)
	if _frame == 36:
		_shot("a_sideview")
	if _frame == 38:
		var world: Node = _main.get_node("World")
		var view: Node = _main.get_node("View")
		for p in world.players:
			if is_instance_valid(p):
				p.position.x = 3600.0 + p.position.x * 0.0
		view.get_node("Camera").position.x = 3600.0
	if _frame == 60:
		_shot("b_scrolled")
	if _frame == 62:
		_main.call("_start", 2)
	if _frame == 96:
		_shot("c_two_players")
	if _frame == 98:
		var world2: Node = _main.get_node("World")
		for p in world2.players:
			if is_instance_valid(p):
				p.position.x = 3584.0
		_main.get_node("View/Camera").position.x = 3584.0
	if _frame == 120:
		_shot("d_seam")
	if _frame >= 124:
		quit()
	return false

func _shot(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	img.save_png(_out + name + ".png")
	print("SHOT ", _out, name, ".png ", img.get_width(), "x", img.get_height())
