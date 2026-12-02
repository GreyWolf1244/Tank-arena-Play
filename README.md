# Tank Arena

A browser game made in Godot 4.7: drive a futuristic, brightly colored tank in a 5v5 arena against bots.
High-action shooter meets tank game, with World of Tanks Blitz style armor.

**Play:** https://greywolf1244.github.io/Tank-arena-Play/ (built automatically from `main` by GitHub Actions)

## Main menu

Pick one of the five tanks and a mode: **Zone Control** (hold the center, first to 100) or **Team Deathmatch** (first team to 12 kills). Both are 5v5 with bots; your four teammates drive the other tanks.

## Controls
| Input | Action |
|---|---|
| W / S | Forward / reverse |
| A / D | Turn hull |
| Mouse | Aim. The turret turns toward your aim at its own traverse speed, so it lags a moment |
| LMB | Fire |
| RMB (hold) | First-person gunner sight with sci-fi reticle. Mouse wheel changes zoom |
| Mouse wheel | Camera distance (third person) |
| F | Ability (when the charge ring is full) |
| Esc | Release mouse |
| Q | Back to the main menu (while the mouse is released) |

The **gun marker** circle shows where the barrel really points. Its size is your current accuracy
(it closes while you hold still) and its color is your penetration chance on the armor under it:
green = penetrates, yellow = maybe, red = won't, cyan = ricochet angle.

## Armor model
- Every plate has a thickness in mm (see `data/tanks/*.tres`).
- Effective armor = thickness / cos(impact angle), so angling your tank matters.
- Shell penetration rolls +-5% against effective armor; damage rolls +-25%.
- Impacts over 70 degrees ricochet, unless the shell overmatches (caliber more than 3x the plate).
- Armor plates are separate from the visual model, so better models can be dropped in later.

## Project layout
```
scenes/main.tscn            entry scene (practice range for now)
scripts/main.gd             spawns arena, player, targets, HUD
scripts/tank/               Tank, TankData, TankIntent, ArmorZone, ArmorMath
scripts/controllers/        PlayerController (bots will plug in the same way)
scripts/camera/             third-person + gunner sight camera
scripts/weapons/shell.gd    ray-cast shells with armor rules
scripts/ui/hud.gd           reticles, gun marker, HP, reload, callouts
scripts/controllers/bot_controller.gd  bot AI (fills the same TankIntent as the player)
scripts/game/match_state.gd zone control, score, timer, kill feed, restart
scripts/world/arena.gd      daylight stadium: concrete field, cover, grandstands, partial roof
textures/                   baked ground, concrete, container and crowd textures (no custom shaders)
tools/gen_textures.py       regenerates textures/ (pip install numpy pillow)
data/tanks/                 one .tres per tank: every stat lives here
tests/                      headless smoke test and a screenshot tool
audio/SOURCES.md            every sound's source and license
```

## Running locally
Open the folder in Godot 4.7 and press Play. Headless armor test:
`godot --headless --path . res://tests/smoke_test.tscn`
Headless bot match: `godot --headless --path . res://tests/bot_sim.tscn`

## Milestones
1. ~~Setup: project, repo, web build~~
2. ~~Prototype: driving, third-person camera, turret lag, firing, gunner sight~~ (plus first cut of 3)
3. ~~Armor and damage: zones, angles, pen, ricochet, overmatch, death, respawn~~
4. ~~Bots: full 5v5 (Capture, Roam, Support, Fight, Retreat states; grid pathfinding around cover)~~ plus a first cut of zone control from 6
5. ~~Abilities: one active (F, charges over time and from damage) + one passive per tank~~
6. Match mode, HUD, garage / tank select, end screen
7. Art and audio pass
8. Polish and publish
