extends RefCounted
## The look of each place the waves happen in: sky, clouds, mountains, hills,
## ground colours, prop colours and weather. One palette drives the backdrop,
## the ground and the props, so a whole environment swaps together.

const DAY: int = 0
const LAVA: int = 1
const SNOW: int = 2
const STORM: int = 3
const ALL: Array = [DAY, LAVA, SNOW, STORM]

const WEATHER_NONE: int = 0
const WEATHER_EMBERS: int = 1
const WEATHER_SNOW: int = 2
const WEATHER_RAIN: int = 3

static func palette(id: int) -> Dictionary:
	match id:
		LAVA:
			return {
				"name": "lava",
				"sky_top": Color(0.263, 0.075, 0.114), "sky_mid": Color(0.588, 0.129, 0.098),
				"cream": Color(0.949, 0.412, 0.106),
				"cloud": Color(0.749, 0.196, 0.106), "cloud_hi": Color(0.910, 0.325, 0.122),
				"mount": Color(0.353, 0.114, 0.086), "mount2": Color(0.443, 0.145, 0.098),
				"hill_far": Color(0.478, 0.137, 0.078), "hill_mid": Color(0.588, 0.180, 0.075),
				"hill_near": Color(0.678, 0.220, 0.086),
				"grass_edge": Color(1.000, 0.541, 0.169), "grass_light": Color(0.231, 0.137, 0.125),
				"grass_body": Color(0.165, 0.102, 0.094),
				"blade": Color(1.000, 0.416, 0.118), "speck": Color(1.000, 0.635, 0.290),
				"brick": Color(0.231, 0.165, 0.149), "brick_hi": Color(0.333, 0.208, 0.176),
				"brick_dark": Color(0.133, 0.086, 0.078), "mortar": Color(0.102, 0.071, 0.063),
				"trunk": Color(0.165, 0.102, 0.086), "trunk_dark": Color(0.106, 0.063, 0.055),
				"leaves": [Color(0.290, 0.118, 0.086), Color(0.478, 0.145, 0.075), Color(0.761, 0.290, 0.094), Color(0.353, 0.145, 0.110)],
				"bush": Color(0.353, 0.125, 0.098), "bush_hi": Color(0.761, 0.290, 0.094),
				"weather": WEATHER_EMBERS, "weather_color": Color(1.000, 0.667, 0.235), "dark": true,
			}
		SNOW:
			return {
				"name": "snow",
				"sky_top": Color(0.494, 0.608, 0.831), "sky_mid": Color(0.686, 0.769, 0.910),
				"cream": Color(0.839, 0.886, 0.949),
				"cloud": Color(0.918, 0.945, 0.984), "cloud_hi": Color(0.976, 0.988, 1.000),
				"mount": Color(0.561, 0.663, 0.839), "mount2": Color(0.667, 0.757, 0.902),
				"hill_far": Color(0.776, 0.839, 0.933), "hill_mid": Color(0.714, 0.784, 0.902),
				"hill_near": Color(0.902, 0.937, 0.976),
				"grass_edge": Color(0.949, 0.973, 1.000), "grass_light": Color(0.863, 0.906, 0.965),
				"grass_body": Color(0.765, 0.831, 0.925),
				"blade": Color(0.616, 0.702, 0.835), "speck": Color(0.988, 0.996, 1.000),
				"brick": Color(0.541, 0.416, 0.353), "brick_hi": Color(0.639, 0.494, 0.427),
				"brick_dark": Color(0.443, 0.325, 0.275), "mortar": Color(0.376, 0.271, 0.235),
				"trunk": Color(0.420, 0.290, 0.220), "trunk_dark": Color(0.353, 0.235, 0.180),
				"leaves": [Color(0.910, 0.941, 0.980), Color(0.776, 0.839, 0.933), Color(0.686, 0.769, 0.910), Color(0.976, 0.988, 1.000)],
				"bush": Color(0.776, 0.839, 0.933), "bush_hi": Color(0.976, 0.988, 1.000),
				"weather": WEATHER_SNOW, "weather_color": Color(0.976, 0.988, 1.000), "dark": false,
			}
		STORM:
			return {
				"name": "storm",
				"sky_top": Color(0.235, 0.290, 0.388), "sky_mid": Color(0.333, 0.384, 0.486),
				"cream": Color(0.431, 0.478, 0.557),
				"cloud": Color(0.361, 0.416, 0.510), "cloud_hi": Color(0.486, 0.541, 0.627),
				"mount": Color(0.290, 0.353, 0.333), "mount2": Color(0.345, 0.416, 0.388),
				"hill_far": Color(0.361, 0.541, 0.369), "hill_mid": Color(0.306, 0.478, 0.322),
				"hill_near": Color(0.255, 0.420, 0.286),
				"grass_edge": Color(0.498, 0.659, 0.361), "grass_light": Color(0.431, 0.604, 0.329),
				"grass_body": Color(0.361, 0.522, 0.314),
				"blade": Color(0.306, 0.451, 0.271), "speck": Color(0.659, 0.788, 0.494),
				"brick": Color(0.420, 0.290, 0.243), "brick_hi": Color(0.490, 0.353, 0.290),
				"brick_dark": Color(0.290, 0.196, 0.169), "mortar": Color(0.227, 0.165, 0.145),
				"trunk": Color(0.290, 0.196, 0.157), "trunk_dark": Color(0.227, 0.149, 0.122),
				"leaves": [Color(0.306, 0.478, 0.322), Color(0.243, 0.396, 0.275), Color(0.361, 0.541, 0.369), Color(0.275, 0.431, 0.290)],
				"bush": Color(0.275, 0.431, 0.290), "bush_hi": Color(0.498, 0.659, 0.361),
				"weather": WEATHER_RAIN, "weather_color": Color(0.812, 0.871, 0.937), "dark": true,
			}
	return {
		"name": "day",
		"sky_top": Color(0.780, 0.863, 0.843), "sky_mid": Color(0.831, 0.871, 0.835),
		"cream": Color(0.957, 0.878, 0.784),
		"cloud": Color(0.961, 0.902, 0.827), "cloud_hi": Color(0.976, 0.933, 0.867),
		"mount": Color(0.706, 0.765, 0.757), "mount2": Color(0.788, 0.827, 0.816),
		"hill_far": Color(0.796, 0.851, 0.749), "hill_mid": Color(0.757, 0.820, 0.714),
		"hill_near": Color(0.710, 0.784, 0.667),
		"grass_edge": Color(0.843, 0.859, 0.620), "grass_light": Color(0.796, 0.843, 0.663),
		"grass_body": Color(0.682, 0.784, 0.596),
		"blade": Color(0.612, 0.714, 0.573), "speck": Color(0.855, 0.878, 0.659),
		"brick": Color(0.784, 0.557, 0.439), "brick_hi": Color(0.886, 0.663, 0.545),
		"brick_dark": Color(0.643, 0.424, 0.357), "mortar": Color(0.584, 0.388, 0.345),
		"trunk": Color(0.725, 0.478, 0.353), "trunk_dark": Color(0.627, 0.396, 0.298),
		"leaves": [Color(0.690, 0.769, 0.671), Color(0.804, 0.773, 0.620), Color(0.910, 0.784, 0.667), Color(0.816, 0.863, 0.588)],
		"bush": Color(0.722, 0.792, 0.647), "bush_hi": Color(0.827, 0.867, 0.647),
		"weather": WEATHER_NONE, "weather_color": Color(1, 1, 1), "dark": false,
	}

static func name_of(id: int) -> String:
	return String(palette(id)["name"])
