# Rules for AI assistants

- Engine: **Godot 4.8**, Forward+, typed GDScript. Never use Godot 3 syntax.
- The owner is new to coding. Explain changes in plain language, keep scripts
  short, and prefer simple solutions over clever ones.
- Private hobby project, not for sale. The mood is **chill**: no harsh timers, no
  game over, falls are rare and quickly over.
- Target hardware: GTX 1650 (4 GB VRAM), 8 GB RAM. Goal: 1080p at 60 FPS.
- Only one AI edits this project at a time: Claude writes code, Gemini explains
  and researches.
- 1 unit = 1 metre. Forward is -Z. Put values worth tuning in `@export` variables.
- Numbers that differ per bike belong in `BikeStats`, not in `bike.gd`.
- Bike models need these nodes: `RearWheel`, `Steering` (local Y = steering axis),
  `Steering/FrontWheel`, `Steering/GripLeft`, `Steering/GripRight`, `Crank`,
  `Crank/PedalLeft`, `Crank/PedalRight`, `SeatPoint`, `FoodPoint` (anywhere).
- Ground that counts as bricks is in the group `bricks`.
- Physics layers: 1 = world, 2 = bike, 3 = ragdoll.

## Current milestone: 2, the delivery loop

Goal: picking up and delivering kapsalon is fun in the grey-box city. Until the
owner says so, do not add textures, real map data or traffic.

Next: a hand-built 30 x 30 m beauty corner along the loop.
