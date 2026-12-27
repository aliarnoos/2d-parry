# Parry Testbed

A LÖVE 11.x parry-and-dodge combat testbed, built to the spec in
`Experimental Testbed Game Design Specification (Sekiro-Style Parry & Dodge).md`.
Sections 1–4 are implemented: a fixed 120 Hz simulation, the arena and viewport,
player mechanics, and the boss's four attacks with a sequencer.

## Run

    love .

## Controls

| Action  | Keyboard + Mouse                 | Xbox controller   |
|---------|----------------------------------|-------------------|
| Move    | A / D or arrow keys              | Left stick / d-pad |
| Deflect (hold to guard) | Right mouse, K or Shift | LB         |
| Attack / deathblow | Left mouse or J       | RB                |
| Dodge   | Space, L, or middle/side mouse   | B                 |
| Jump (over the boss) | W or up arrow  | A                 |
| Restart trial | R                          | Start             |
| Switch sequencer mode | M                  | Back / View       |

F1 shows the controls, F2 turns the music on or off, F3 shows the debug overlay, F11 switches between fullscreen (the default) and a resizable window and Esc returns to the menu (Esc in the menu quits).

## Main menu

The menu opens before each fight. Use up/down to choose and left/right to change (d-pad, left stick
and mouse also work). **Parry window** sets the full window (40 to 2000 ms), centred on the impact; repeated
presses shrink it in the same proportions as the 150/110/80 ms default. Set **After fight** to
*Next trial* to run trials back to back without returning to the menu. Defaults are in
`src/config.lua` and settings reset when the game closes.

## Layout

- `src/config.lua`: every tunable (windows, timings, X parries, reach, seed)
- `src/attacks.lua`: ATK-01..04 as data (pose steps + impact markers)
- `src/clock.lua`: fixed-step sim clock; inputs are timestamped on the same timeline
- `src/input.lua`: keyboard / mouse / gamepad, timestamped press + release queue
- `src/game.lua`: impact resolution (parry, guard, dodge, hit) and trial reset
- `src/player.lua`, `src/boss.lua`, `src/sequencer.lua`, `src/hud.lua`, `src/fx.lua`, `src/audio.lua`
- `src/pixel.lua`, `src/rig.lua`: palette-based sprite rasteriser and pose helpers
- `src/boss_art.lua`, `src/player_art.lua`: sprites, key poses, smears (visual only, no effect on the simulation)
- `src/arena.lua`, `src/font.lua`: static courtyard backdrop and 5x7 pixel font
- `src/music.lua`: synthesised background loop (volume and on/off in `src/config.lua`)
- `src/menu.lua`: main menu
- `src/events.lua`: hook points (`windup_start`, `impact_resolved`, `trial_start/end`) for haptics and telemetry

## Package

    zip -r game.love . -x '.git/*' '*.love'
