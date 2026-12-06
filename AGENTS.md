# Rules for coding agents

- Godot 4.x only. Write GDScript 4 syntax. Never use Godot 3 patterns: no yield, no old-style onready var x = get_node(), no Spatial, no connect("signal", self, "method").
- Write .tscn and .tres files in the Godot 4 scene/resource text format. They must load without errors.
- Project structure: scenes go in scenes/, scripts go in scripts/. Art is generated in code or kept as plain resources (assets/ for sprites), so nothing is missing.
- World and authority logic lives in world.gd. Each screen is one view with one camera. No split screen.
- Do not change the background and ground art style. It is approved.
- Verify every change before committing: import headless, run a long frame test, and look at rendered frames. State plainly what was not verified.
- Do not add features that were not asked for.
