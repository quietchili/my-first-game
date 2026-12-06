# My First Game — Game Design Document

## Concept
A first-person 3D game made in Godot 4.7. We're starting very small and building up one piece at a time.

## Current State (v0.8)
- The player stands in a closed box room (100m × 100m, 20m tall).
- Every surface is white with black grid lines (1 square = 1 meter).
- The lines should feel like real paint in the room: each is 1.2 cm wide in the world and
  follows true perspective (thick up close, thinner far away), with no artificial fading.
- Design goal: **immersion**. The room should feel like a real place you're standing in.
- The player can look around, walk and jump.

## Controls
| Action       | Input                       |
|--------------|-----------------------------|
| Look around  | Mouse                       |
| Move         | W / A / S / D               |
| Jump         | Space                       |
| Fireball     | Q                           |
| Free mouse   | Esc                         |
| Grab mouse   | Click in the window         |
| FPS counter  | F3 (show/hide)              |

## Player
- Size: capsule, 1.8m tall, 0.4m radius. Eyes at 1.6m.
- Walk speed: 5 m/s, with smooth speed-up (25 m/s²) and slow-down (35 m/s²). A little air steering.
- Jump: 5 m/s upward (about 1.3m high with default gravity). One jump per press.
  - Coyote time (0.1s): you can still jump just after stepping off an edge.
  - Jump buffer (0.12s): pressing jump just before landing still counts.
- Camera: first person, 75° field of view
  - Head bob: gentle up/down and side-to-side sway in rhythm with footsteps (~1.8 steps/sec).
  - Landing dip: the head dips and springs back on landing; harder landings dip more.

## Mechanics (experimental)
We're trying out different mechanics to see what's fun.

### Fireball (Q)
- Thrown from "hand" position (a bit right of and below the eyes), aimed so it lands exactly
  where the crosshair dot points.
- Hold Q to keep throwing (about 8 per second). Flies at 32 m/s in a straight line, no gravity.
- While flying: glowing core with a soft orange halo, lights up its surroundings, leaves a trail
  of rising embers that fade to smoke, and crackles (3D positional sound).
- On impact: bright flash, burst of sparks bouncing off the surface, deep boom.
- Leaves a scorch mark on the surface it hit. The mark glows hot and cools to black over 3s.
  Marks stay; only the 60 most recent are kept.
- Light budget (for performance): at most 3 fireballs and 2 impact flashes light up the room at
  once. Extra fireballs still glow but don't light the walls.

## Sound
- Footsteps: soft thuds in sync with the head bob, with random pitch/volume variation.
- Jump push-off and landing thuds (landing gets louder with fall speed).
- Fireball: "fwoosh" on throw, looping crackle while flying, boom on impact.
- All sounds are generated in code (no audio files yet).
- Room echo: reverb on all sound to match the big hard-walled room.

## World
- One room: floor, 4 walls, ceiling. You can't leave.
- Lighting: one angled "sun" light (lights the room evenly at any size) plus soft white ambient light.
- Corner shadows: soft darkening where surfaces meet (deeper where three meet). Faked in the
  grid shader using the room's known edges, so it works on any graphics card.
- No glow effect (too expensive here). Fireballs fake it with a halo sprite.

## HUD
- A tiny dark dot in the center of the screen for aiming.
- FPS counter in the top-left corner (F3 to show/hide; hidden by default).

## Project Files
| File             | What it does                                         |
|------------------|------------------------------------------------------|
| `project.godot`  | Project settings (name, window size, start scene)    |
| `main.tscn`      | The starting scene                                   |
| `main.gd`        | Builds the room, lights and player when the game starts |
| `player.gd`      | Player movement, jumping and mouse look              |
| `grid.gdshader`  | Draws the grid on the walls                           |
| `fireball.gd`    | Fireball flight, impact flash, sparks and boom        |
| `scorch_mark.gd` | Burn marks left on surfaces                           |
| `sfx.gd`         | All sound effects, generated from code                |

## Tech Notes
- The dev machine's GPU (Intel HD 4600) can't run Godot's full "Forward+" renderer, so Godot
  automatically falls back to the **Compatibility** renderer. Features that don't work there:
  Decal nodes, screen-space ambient occlusion (SSAO). Build effects that work in Compatibility mode.
- The project is set to use the Compatibility renderer directly (`project.godot`).
- Scorch marks are flat textured quads stuck to surfaces (not Decals) for this reason.
- Performance rules for this renderer (measured on the dev laptop, 1366×768):
  - **Every light redraws each object it touches.** So the room is drawn in ~20m tiles, lights
    are budgeted, and scorch-mark soot is "unshaded" (ignores lights).
  - **Glow is very expensive** (about halved the frame rate). Fake it with sprites instead.
  - **Lowering render resolution (3D scale) made it slower**, not faster. Don't use it.
  - Results: idle ~150 FPS, rapid-fire ~95 FPS (was ~105 idle / ~55 rapid-fire up close).

## Ideas for Later
- Objects in the room for a sense of scale (pillars, doorways)
- Decide what the player *does* here (explore? puzzles? parkour? mood: calm or unsettling?)

## Change Log
- **2026-12-06 — v0.1:** Project created. First-person player that can move and jump inside a grid-lined box.
- **2026-12-06 — v0.2:** White walls with a black grid (was dark with glowing cyan). Room enlarged from 20×20×8m to 50×50×12m.
- **2026-12-06 — v0.2.1:** Thinner grid lines (line width 2% → 0.8% → 0.3% of a square).
- **2026-12-06 — v0.3:** Grid lines much thinner (0.15% of a square) and light gray instead of black. Lines fade with distance. Room enlarged to 100×100×20m. Ceiling lamp replaced with an angled sun light.
- **2026-12-06 — v0.3.1:** Grid now visible across the whole room (fade distance 10–60m → 20–250m).
- **2026-12-06 — v0.4:** Grid reworked to look like real painted lines: black, 1.2 cm wide in world space, true perspective, distance fade removed. Goal is immersion.
- **2026-12-06 — v0.5:** Added ambient occlusion (soft corner shadows) for a more solid, real-feeling room.
- **2026-12-06 — v0.6:** Movement feel: smooth acceleration, head bob, landing dip, coyote time, jump buffer. Footstep/jump/landing sounds and room reverb. Project put under git.
- **2026-12-06 — v0.7:** Fireball mechanic (Q) with trail, light, sparks, scorch marks and sounds. Crosshair dot. Glow re-enabled for bright effects only.
- **2026-12-06 — v0.7.1:** Scorch marks fixed (rebuilt as flat stickers; Decals don't work in Compatibility renderer). Hold Q for rapid fire (~8/sec). Fireballs faster (22 → 32 m/s).
- **2026-12-06 — v0.8:** Performance pass for the laptop: glow off (fireball halo sprite instead), room drawn in tiles, light budget, cheaper scorch marks, lighter ember trails, Compatibility renderer set directly. Fake corner shadows in the grid shader. Fireballs thrown from hand position. F3 FPS counter.
