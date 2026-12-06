extends RefCounted
## The painted places the waves happen in. Each one is a full 1600x900 picture
## that already contains sky, scenery, props and the brick base, so the backdrop
## just draws it and the world keeps its own procedural ground switched off.
##
## "ground" is the y of the walkable surface inside the picture, measured from
## the top. The backdrop uses it to put every place's floor on the same screen
## line, so the player and the monsters stand at the same height everywhere.

const IMAGE_WIDTH: float = 1600.0
const IMAGE_HEIGHT: float = 900.0

const PLACES: Array = [
	{"name": "desert", "path": "res://art/places/desert.png", "ground": 680.0},
	{"name": "forest", "path": "res://art/places/forest.png", "ground": 688.0},
	{"name": "cave", "path": "res://art/places/cave.png", "ground": 688.0},
	{"name": "graveyard", "path": "res://art/places/graveyard.png", "ground": 652.0},
	{"name": "void", "path": "res://art/places/void.png", "ground": 676.0},
]

const ALL: Array = [0, 1, 2, 3, 4]

static func count() -> int:
	return PLACES.size()

static func data(index: int) -> Dictionary:
	return PLACES[clampi(index, 0, PLACES.size() - 1)]

static func name_of(index: int) -> String:
	return String(data(index)["name"])

static func texture(index: int) -> Texture2D:
	return load(String(data(index)["path"]))
