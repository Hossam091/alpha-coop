extends Control
## The hit chain on the HUD: three punch pips, then three kick pips, for every
## player this screen follows. A pip fills as the hit lands; when all six are
## full the row pulses, which is the sign that the finisher is armed.
##
## It only reads the players, it never changes anything in the world.

const PIP_SIZE: Vector2 = Vector2(22.0, 12.0)
const PIP_GAP: float = 6.0
const GROUP_GAP: float = 12.0
const ROW_HEIGHT: float = 26.0
const PUNCH_COLOR: Color = Color(0.96, 0.84, 0.42)
const KICK_COLOR: Color = Color(0.52, 0.82, 0.96)
const EMPTY_FILL: Color = Color(0.06, 0.06, 0.09, 0.55)
const EMPTY_EDGE: Color = Color(1.0, 1.0, 1.0, 0.22)

var players: Array = []
var _pulse: float = 0.0

func _process(delta: float) -> void:
	_pulse += delta
	queue_redraw()

func _draw() -> void:
	var y: float = 0.0
	for player in players:
		if not is_instance_valid(player):
			continue
		_draw_row(player, y)
		y += ROW_HEIGHT

func _draw_row(player: Node, y: float) -> void:
	var punch: int = int(player.punch_chain)
	var kick: int = int(player.kick_chain)
	var ready: bool = bool(player.finisher_ready)
	var x: float = 0.0
	for i in 3:
		_draw_pip(Vector2(x, y), i < punch, PUNCH_COLOR, ready)
		x += PIP_SIZE.x + PIP_GAP
	x += GROUP_GAP
	for i in 3:
		_draw_pip(Vector2(x, y), i < kick, KICK_COLOR, ready)
		x += PIP_SIZE.x + PIP_GAP

func _draw_pip(pos: Vector2, filled: bool, colour: Color, ready: bool) -> void:
	var rect := Rect2(pos, PIP_SIZE)
	if filled:
		draw_rect(rect, colour)
		draw_rect(rect, Color(0.05, 0.05, 0.08, 0.8), false, 1.0)
	else:
		draw_rect(rect, EMPTY_FILL)
		draw_rect(rect, EMPTY_EDGE, false, 1.0)
	if ready:
		var glow: float = 0.30 + 0.45 * absf(sin(_pulse * 6.0))
		draw_rect(Rect2(pos - Vector2(2.0, 2.0), PIP_SIZE + Vector2(4.0, 4.0)), Color(1.0, 1.0, 1.0, glow), false, 2.0)
