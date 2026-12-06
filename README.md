# Alpha Co-op

A two-player co-op game, side view: characters run left and right along one endless
green path, fighting creatures that hunt them down. Each player has health; when it hits zero they are down.

This round rebuilt the game from the top-down prototype into a side-view world with an
endless path, single-player and local two-player modes, and a code layout ready for
per-device co-op later.

## Requirements

- Godot 4.x. Built and tested with **Godot 4.7.2 stable** (GDScript, Compatibility renderer).
- Nothing else. The ground, the hills and the HUD are drawn from
  `Polygon2D` / `ColorRect` shapes. The players are pixel sprites in `assets/` (`player1.png`, and `player2.png`, a blue recolour), drawn with nearest-neighbour filtering.

## How to open it

1. Get Godot 4.x from https://godotengine.org/download (the standard build, not the .NET one).
2. Open Godot, then in the Project Manager choose **Import**, pick the `project.godot`
   file in this folder, and press **Import & Edit**.
3. Press **F5** (or the Play button in the top right) to run it.

If Godot offers to convert the project from 4.3, say yes. The project text is marked 4.3
because that is the oldest version it works on; it was tested on 4.7.2.

## Controls

At the start screen:

| Key | Mode |
|---|---|
| `1` | Single player |
| `2` | Two players on one keyboard (local test mode) |

In game:

| | Move | Attack | Beam | Charge (hold) |
|---|---|---|---|---|
| Player 1 (red hair) | `A` / `D` | `Space` | `E` | `Q` |
| Player 2 (blue hair) | `Left` / `Right` | `Enter` (or `/`) | `Shift` (or `.`) | `Ctrl` (or `,`) |

Holding the move key walks, then runs after 0.6s. Holding charge fills a meter in 1.5s
(release early and it cancels). When full, the player is powered for 8s: attacks do double
damage and alternate punch and kick. The bar over the head shows the charge, then the power left.

`R` restarts after the game-over screen. `M` goes back to the mode select.

## What is playable

- Side view, camera follows the players. Free left/right movement, no jumping.
- An endless flat green path: identical ground segments are built around the camera as
  it moves, so it scrolls forever with no seams, no gaps, no pits and no platforms.
- Creatures come in from the right along the path, walk to the nearest living player and bite. Later waves are bigger, tougher and faster.
  Three placeholder kinds: slime (30 HP, slow), bat (18 HP, fast), goblin (50 HP, tanky).
- Animated characters (idle, walk, run, punch, kick, beam, charge, knockdown) cut from six sprite sheets into atlases stored as base64 text in `scripts/player_atlas1.gd` and `scripts/player_atlas2.gd` (the web editor cannot upload binary files; decoded at runtime). Frame table is `scripts/player_frames.gd`.
- Melee attack with a visible swing arc, a 0.33s cooldown and 100px reach.
- Players have 100 HP. HUD shows wave, score and player health. Game over when the player (single player) or both players (two player) are down. R restarts.
- Single player and local two-player. In local two-player the camera frames both players
  and zooms out a little when they spread apart.

## What is stubbed on purpose

- No networking yet: two players share one keyboard on one screen, and that mode is a
  local test harness, not the product.
- No healing, no pickups, the death pose is a single knockdown frame.
- No sound, no menu art, no pause, no save. Placeholder shapes, no sprite art, no animation.

## How the code is split (this is the part that matters for per-device co-op)

The game is deliberately in two halves, and the halves do not know about each other's screens.

```
scenes/main.tscn   session: mode select, owns World + View, wires them together
scenes/world.tscn  World  = the shared world, the authority
scenes/view.tscn   View   = one screen: one camera + the HUD + the backdrop
```

**`scripts/world.gd` (authority layer).** Owns everything that is true for every player:
the ground, the players (with health), the creatures, the waves, the score.
It has no camera and no HUD, and it does not know how many screens are looking at it. It
exposes state through signals (`score_changed`, `player_health_changed`, `wave_changed`,
`game_over`) and through `snapshot()`, a plain dictionary of wave, score, player HP, player
positions and creature positions.

**`scripts/view.gd` + `scripts/camera.gd` (view layer).** One of these per screen. It holds
one camera and the HUD, follows the player indices it was given, reads the world's signals,
and pushes its visible left/right range back into the world so the world knows how much
endless ground to keep built. It never changes a game rule.

**Why that matters.** Per-device co-op is then a wiring change, not a rewrite:

1. One device runs `World` as the authority (a host, or later a small server) and
   broadcasts `snapshot()` plus events.
2. Every device runs one `View`, bound to its own player index only, and applies the
   incoming snapshot to its local copy of the world state.
3. Each device's camera follows only its own player, full screen. No split screen.

The only place a player touches a keyboard is `_read_move()` / `_read_attack()` in
`scripts/player.gd`. For networking those two functions become "read the input this
device sent", and the character logic stays as it is. The world is not inside any
player's scene, so nothing has to move out of a player node later.

## Project structure

```
project.godot
scenes/
  main.tscn      session + mode select screen
  world.tscn     shared world: ground, creatures, players
  view.tscn      one screen: camera, HUD, sky/hills backdrop
  player.tscn    one player (tinted red or blue from world.gd)
  creature.tscn  one creature (colour and stats come from its kind)
scripts/
  main.gd        mode select, start/restart, game-over wiring
  world.gd       authority: players, waves, spawning, game over, ground window, snapshot
  view.gd        one screen's camera + HUD, reports the visible range
  camera.gd      follow, fixed height, zoom to fit local players
  ground.gd      endless ground segments
  player.gd      left/right movement, attack
  creature.gd    chasing the nearest player, biting, taking damage, dying
```

## Where to change things

- **Creature stats**: `KIND_DATA` at the top of `scripts/creature.gd` (health, speed,
  bite damage, score, colour, size).
- **Wave size and pacing**: `_start_wave()` and `_pick_kind()` in `scripts/world.gd`.
- **Where creatures spawn**: `SPAWN_AHEAD` / `SPAWN_MIN_X` in `scripts/world.gd` (they
  spawn this far to the right of the rightmost player).
- **Player feel**: select `Player1`/`Player2` in the running game or edit the exports in
  `scripts/player.gd` (speed, attack damage, range, cooldown).
- **Ground look**: `scripts/ground.gd` draws one segment: dirt body, grass strip, lighter
  top lip, darker seam line, a few specks. Change the colours and thicknesses there.
- **Backdrop**: `scenes/view.tscn`, the `Backdrop` CanvasLayer (sky is the project's
  clear colour in `project.godot`; sun, clouds and two hill bands are polygons).
- **Art**: each character is `Polygon2D` shapes under `Art` (players) or `Body` (creatures).
  Swap in a `Sprite2D` and the scripts keep working.

## Next steps (not built)

1. Creature contact damage and player health, so the players can actually lose.
2. A hit animation and a death effect.
3. Real sprite art replacing the placeholder shapes.
4. Per-device co-op over the network, using the World/View split above.
