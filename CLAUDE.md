# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

A LÖVE 11.x (LuaJIT) Sekiro-style parry/dodge game that serves as an HCI research testbed for measuring input timing error. Timing accuracy and trial-to-trial reproducibility are therefore requirements, not polish.

`Experimental Testbed Game Design Specification (Sekiro-Style Parry & Dodge).md` is the source of truth. `§n.n` references in code comments point to its sections. Sections 1–4 are implemented; haptic conditions (§5) and telemetry (§6) are not, beyond the event hooks described below.

## Commands

    love .                                                          # run
    for f in *.lua src/*.lua; do luajit -bl "$f" >/dev/null || echo "FAIL $f"; done   # syntax check
    zip -r game.love . -x '.git/*' '*.love'                         # package

There is no test suite or linter config. Use `luajit`, not `lua`, for checks: the code relies on Lua 5.1 features such as global `unpack`.

In game: F3 toggles the debug overlay (states, current deflect window, outcome counts), M switches sequencer mode, R restarts the trial.

## Architecture

**One timeline.** `src/clock.lua` runs the simulation at a fixed 120 Hz. `Clock.now` is simulation time in ms; `Clock.real()` is wall time on that same timeline, with stalls longer than `max_lag_ms` skipped. Times are absolute sim ms throughout, and gameplay must never use frame dt. In signatures, `T` is the current tick time, `t` is an exact (sub-tick) input timestamp, and `Timp` is the exact scheduled impact time. The `dt` passed to `update` is in seconds.

**Input.** LÖVE callbacks push events stamped with `Clock.real()` onto a queue, and `Game:tick` drains those due by `T`. Judge timing with the stamped `t`, not `T`. Guard-held state comes from the same press/release stream; only movement is polled. System keys (restart, mode, quit, F-keys) are handled in `main.lua` and bypass the queue.

**Impact resolution** spans `boss.lua`, `game.lua` and `player.lua`:

1. `Boss:update` calls `Game:onImpact` when an attack's impact is due.
2. It checks, in order: range/facing, dodge i-frames, perilous (cannot be parried or guarded), parry, late press, guard. The parry window is centred on `Timp`, so a press counts within ± half the window.
3. If the player has not defended, the impact is stored in `self.pending` for `LATE_MS` (half the widest window), since a parry may still arrive after the impact. `Game:checkLatePress` or the deadline in `Game:tick` settles it.
4. Every path ends in `Game:resolve`, which computes signed error (negative = early) and spam count, then emits `impact_resolved`.

The parry window narrows with rapid presses (`Player:nextTier`, `config.deflect.tiers`). `config.parries_to_kill` parries stagger the boss, and only an attack during the stagger wins the trial; ordinary attacks do no damage.

**Attacks are data.** `src/attacks.lua` defines each attack as ordered pose steps plus zero-duration `impact` markers; impact offsets and total length are precomputed from them at load. The boss code is generic over these. `src/sequencer.lua` picks the next attack, either from a Latin square (row chosen by participant number) or a seeded weighted bag. Its 4x4 square assumes exactly four attacks. Restarting a trial does not reset the sequence; changing mode does.

**Event bus.** `src/events.lua` documents the emitted events and payloads. Nothing subscribes yet; haptics and telemetry are meant to attach here with `Events.on` rather than be wired into gameplay code.

**Rendering.** The world is drawn to a 480x270 canvas and integer-upscaled (`src/display.lua`). `HUD.drawWorld` draws in virtual pixels on the canvas; `HUD.drawOverlay` draws text at native resolution afterwards, using `Display.toScreen`.

## Constraints

- Tunables belong in `src/config.lua`, except attack timings, damage and poses, which live in `src/attacks.lua`.
- Keep randomness that affects gameplay on the sequencer's seeded generator. Visual effects use their own (`FX.rng`) so they cannot alter the simulation.
- Spark lifetimes are capped at 120 ms (§2.2) and the trial reset must stay under 200 ms (§3.3).
- There are no asset files: audio is synthesised in `src/audio.lua` and graphics are drawn from primitives.
- Controls are listed in both `README.md` and the help text in `src/hud.lua`; update both when bindings in `src/input.lua` or `main.lua` change.
