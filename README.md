# Rotterdam E-Bike (working title)

Milestone 1: a grey-box ride. The question it answers: **is riding this bike
pleasant for five minutes, with no art at all?**

## Run it

1. Unzip Godot 4.8 and open `Godot_v4.8-stable_win64.exe`.
2. Click **Import**, choose `project.godot` in this folder, and open it.
3. Press **F5** to play and **F8** to stop.

| Action | Keyboard | Controller |
|---|---|---|
| Pedal | W / Up | Right trigger |
| Brake, then back up | S / Down | Left trigger |
| Steer | A D / Left Right | Left stick |
| Back to the road | R | Y |

## What is where

| File | What it does |
|---|---|
| `scenes/main.tscn` | The game: world + bike + camera + light + on-screen text |
| `scenes/world.tscn` | Road, bridge, water and buildings |
| `scenes/bike.tscn` | The bike model and its collision shape |
| `scripts/bike.gd` | Speed, steering and lean |
| `scripts/chase_camera.gd` | The camera that follows the bike |
| `scripts/roadside.gd` | Lamp posts and centre line, placed along the road |
| `scripts/main.gd` | Start position, reset and speed display |

## Things to try

- **Change the feel:** open `bike.tscn`, click **Bike**, and move the sliders in
  the Inspector. Start with Steer Response, Cornering Grip and Max Speed.
- **Change the camera:** open `main.tscn` and click **ChaseCamera**.
- **Reshape the road:** open `world.tscn`, click **LoopPath**, and drag its points.
  The road, posts and centre line follow. The bridge railings have their own path,
  **BridgeRailPath**.
