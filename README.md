# Get It? (prototype)

The first playable arena from the game plan: one character (the **Batter**), five enemy types, seven waves. Everything is drawn with code (shapes and glow), so there are no art files yet.

## Run it
Open Godot, choose **Import**, and select `project.godot` in this folder. Then press **F5**.
From a terminal: `flatpak run org.godotengine.Godot --path ~/Godot/get-it`

## Controls
| Input | Action |
|---|---|
| WASD | Move (faster out of combat, slower once a wave starts) |
| Mouse | Aim |
| LMB / J | 3-hit bat combo (finisher staggers and knocks back) |
| RMB / K (hold, release) | Baseball. Holding shows an aim laser and charges the throw; a full charge pierces |
| Space / Shift | Slide (dodge with invulnerability, passes through enemies) |
| Q | Overclock when the meter is full (more damage, speed, and faster cooldowns for 6s) |
| R | Restart |

## Testing flags
Pass these after `--` to skip ahead: `--wave=5` starts at wave 5, and `--god` makes you unable to die.
```
flatpak run org.godotengine.Godot --path ~/Godot/get-it -- --wave=4 --god
```

## Where things live
- `scripts/main.gd`: wave list, spawning, input bindings, glow setup
- `scripts/player.gd`: Batter kit; all tuning numbers are constants at the top
- `scripts/main.gd` also holds the wave list (`waves`): each wave is `{kind: count}`
- `scripts/enemy.gd`: base class for all enemies (damage, stagger, death, auras, drawing helpers)
- `scripts/enemies/`: one file per enemy
  - `grunt.gd`: default melee. Follows Officer orders when commanded (it shows a yellow stripe)
  - `brute.gd`: elite melee with a telegraphed slam, plus a charge every 30s (crashing into a wall stuns him and he takes 1.5x damage)
  - `protector.gd`: halves damage to nearby allies and runs from you
  - `officer.gd`: summons Grunts, orders them to surround you, then shouts CHARGE
  - `prowler.gd`: cloaked (heat-haze warp), circles to your back, glints, then pounces
- `shaders/cloak.gdshader`: the Prowler's warp effect
- `scripts/baseball.gd`, `scripts/fx.gd`, `scripts/hud.gd`, `scripts/arena.gd`

## Not built yet
Co-op, other characters, the skill tree and chromebucks (parts are counted but not spent),
projectile deflect (there are no enemy projectiles yet), and art.
