# Alpha Co-op

A first playable slice of the two-player co-op game: two characters on one keyboard,
one path, creatures walking down it toward a goal you have to defend.

## Requirements

- Godot 4.x. Built and tested with **Godot 4.7.2 stable** (GDScript, Compatibility renderer).
- Nothing else. Every character and creature is drawn from `Polygon2D` / `ColorRect`
  shapes, so there are no image files to lose or miss.

## How to open it

1. Get Godot 4.x from https://godotengine.org/download (the standard build, not the .NET one).
2. Open Godot, then in the Project Manager choose **Import**, pick the `project.godot`
   file in this folder, and press **Import & Edit**.
3. Press **F5** (or the Play button in the top right) to run it.

If Godot offers to convert the project from 4.3, say yes. The project text is marked 4.3
because that is the oldest version it works on; it was tested on 4.7.2.

## Controls

| | Move | Attack |
|---|---|---|
| Player 1 (red hair) | `W` `A` `S` `D` | `Space` |
| Player 2 (blue hair) | Arrow keys | `Enter` (or `/`) |

`R` restarts after the game-over screen.

## What is playable in this slice

- Two players, 8-direction movement, a melee swing with a short cooldown and a visible arc.
- One winding path. Creatures spawn at the top and walk it toward the goal at the bottom.
- Three placeholder creatures: slime (30 HP, slow), bat (18 HP, fast), goblin (50 HP, tanky).
  Every creature that reaches the goal damages it, and the goal bar drops.
- Wave counter, score, goal health bar, and a game-over screen with restart.

## What is stubbed on purpose

- No online or Bluetooth play yet. Both players share one keyboard.
- No player health and no player death: creatures walk past you, only the goal can lose.
- No sound, no menu, no pause, no save.
- Placeholder shapes only: no sprite art, no animation, no particle effects.

## Project structure

```
project.godot
scenes/
  main.tscn      the arena: background, path, goal, both players, HUD, game-over screen
  player.tscn    one player (each instance is tinted red or blue from main.tscn)
  creature.tscn  one creature (colour and stats come from its kind)
scripts/
  main.gd        waves, spawning, goal damage, HUD, game over, restart
  player.gd      movement and attack
  creature.gd    walking the path, taking damage, dying
```

## Where to change things

- **Creature stats**: `KIND_DATA` at the top of `scripts/creature.gd`
  (health, speed, goal damage, score, colour, size).
- **Wave size and pacing**: `_start_wave()` and `_pick_kind()` in `scripts/main.gd`.
- **Player feel**: select `Player1` or `Player2` in `main.tscn` and edit speed, attack
  damage, attack range and cooldown in the Inspector.
- **The path**: `_path` in `scripts/main.gd` and the `Path` Line2D points in `main.tscn`
  (keep the two in sync).
- **Art**: every character is a `Polygon2D` named `Body` (plus `Hair` and eyes). Swap a
  polygon for a `Sprite2D` and the scripts keep working.

## Next steps (not built)

1. Creature contact damage and player health, so the players can actually lose.
2. A hit animation and a death effect, so fighting feels less flat.
3. Real sprite art replacing the placeholder shapes.
4. Only after that: a second path or splitting creatures, then co-op over the network
   (Godot's built-in multiplayer) instead of one keyboard.
