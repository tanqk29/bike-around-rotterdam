# Rotterdam E-Bike (working title)

A chill game about delivering kapsalon by e-bike in Rotterdam. A private hobby
project, not for sale.

**Now testing:** is delivering food by bike fun, with a grey-box city?

## Run it

1. Open `Godot_v4.8-stable_win64.exe`, click **Import**, and choose `project.godot`.
2. Press **F5** to play and **F8** to stop.

| Action | Keyboard | Controller |
|---|---|---|
| Pedal | W / Up | Right trigger |
| Brake, then walk backwards | S / Down | Left trigger |
| Steer | A D / Left Right | Left stick |
| Swap bike (when stopped) | Tab | X |
| Back to the road | R | Y |

## How to play

Follow the yellow arrow to the shop and stop inside the ring. Then bring the
kapsalon to the customer and stop in their ring. You always get paid; the tip
depends on how warm and tidy the food still is. Brick quays are shortcuts, but they
shake the food and have less grip than the red road.

## What is where

| File | What it does |
|---|---|
| `scenes/main.tscn` | The game: world, bike, camera, shop, customers, on-screen text |
| `scenes/world.tscn` | Road, bridge, water and buildings |
| `scenes/bike.tscn` | The bike's body and the rider |
| `scenes/bikes/` | The 3D models: Lemon and Fatbike |
| `bikes/` | The numbers that make each bike different |
| `scripts/bike.gd` | Speed, balance, grip and crashing |
| `scripts/bike_stats.gd` | The list of numbers a bike has |
| `scripts/person.gd` | A simple human: joints and ragdoll |
| `scripts/rider.gd` | Puts that human on the bike |
| `scripts/delivery.gd` | Orders, customers and pay |
| `scripts/kapsalon.gd` | Cooling down and getting messy |
| `scripts/hud.gd` | Text and bars on the screen |
| `scripts/chase_camera.gd` | The camera that follows the bike |
| `scripts/roadside.gd` | Lamp posts and centre line along the road |
| `scripts/main.gd` | Start, getting up after a fall, swapping bikes |

## Things to try

- **More or less falling:** open `bike.tscn`, click **Bike**, and change
  **Balance Help** (1 = very forgiving, 0 = you will fall).
- **A different feel per bike:** open `bikes/lemon.tres` or `bikes/fatbike.tres`.
- **New customers:** open `main.tscn`, find **Delivery > Customers**, and copy a
  marker. Its name is the customer's name.
- **Pay and tips:** click **Delivery** in `main.tscn`.
