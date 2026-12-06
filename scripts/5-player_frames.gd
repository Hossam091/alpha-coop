extends RefCounted
## Frame table for assets/player1.png and assets/player2.png (generated from the
## six sprite sheets). Each row is [x, y, w, h, offset_x, offset_y] inside a
## 360x170 cell whose anchor (feet baseline, body centre) is (100, 150).

const CELL_SIZE := Vector2(360, 170)
const ANCHOR := Vector2(100, 150)

const FRAMES := {
	"idle": [[0, 0, 36, 99, 81, 51], [37, 0, 36, 99, 81, 50]],
	"walk": [[74, 0, 46, 94, 74, 56], [121, 0, 34, 98, 82, 53], [156, 0, 46, 94, 74, 57], [203, 0, 35, 97, 81, 54]],
	"attack": [[239, 0, 60, 89, 73, 61]],
	"kick": [[300, 0, 42, 87, 77, 63]],
	"special": [[343, 0, 97, 79, 76, 71]],
	"dead": [[441, 0, 52, 62, 73, 88]],
	"charge": [[494, 0, 37, 101, 81, 49], [532, 0, 45, 79, 75, 71], [578, 0, 44, 79, 77, 70], [623, 0, 44, 88, 76, 62], [668, 0, 46, 103, 75, 47], [715, 0, 60, 108, 68, 42]],
	"run": [[776, 0, 66, 95, 68, 55], [843, 0, 71, 93, 55, 57], [915, 0, 73, 94, 67, 56], [0, 109, 66, 99, 58, 51], [67, 109, 59, 98, 61, 49], [127, 109, 70, 95, 60, 55]],
}
