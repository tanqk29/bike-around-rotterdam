# Rules for AI assistants

- Engine: **Godot 4.8**, Forward+, typed GDScript. Never use Godot 3 syntax.
- The owner is new to coding. Explain changes in plain language, keep scripts
  short, and prefer simple solutions over clever ones.
- Private hobby project, not for sale. The mood is **chill**: no harsh timers, no
  game over, falls are rare and quickly over.
- Target hardware: GTX 1650 (4 GB VRAM), 8 GB RAM. Goal: never under 30 FPS on a
  1440p screen, and about 45 on average (measured: 36 to 64). The 3D picture is drawn smaller (67%) and
  sharpened with FSR. Measure with `tools/tests/perf.gd` after every change to the look.
- Only one AI edits this project at a time: Claude writes code, Gemini explains
  and researches. Gemini saves its results in `tools/gemini` and changes nothing else.
- 1 unit = 1 metre. Forward is -Z. Put values worth tuning in `@export` variables.
- Numbers that differ per bike belong in `BikeStats`, not in `bike.gd`.
- Bike models need these nodes: `RearWheel`, `Steering` (local Y = steering axis),
  `Steering/FrontWheel`, `Steering/GripLeft`, `Steering/GripRight`, `Crank`,
  `Crank/PedalLeft`, `Crank/PedalRight`, `SeatPoint`, `FoodPoint` (anywhere).
- The city (`city/`) is made by the scripts in `tools/city`. Never edit it by hand:
  change the scripts and build again (see README). Things on squares and quays are in
  `tools/city/squares.gd`: ask `_is_free` or `_is_clear` first, then `_take` the spot.
- Brick streets come from `city/surface.png` (value 6), through `City.is_brick()`.
- Look: realism in the mood of the game Stray, as far as the laptop allows. Two kinds of
  weather, `weather/sunset.tres` (sunset after rain) and `weather/neon_night.tres` (rainy
  neon night), and `scripts/weather.gd` slides between them. Wet ground, warm windows, haze.
- The sun keeps `light_angular_distance = 0`: any more, and it shines through buildings. Lamps keep
  `light_specular = 0`: any more, and puddles show white balls.
- `_scatter` in `build_city.gd` puts small things in groups. Hiding is measured from the middle of a
  group, so many small groups cost memory and few big ones make things vanish close by.
- `night`, `rain` and `wetness` are global shader numbers (0 to 1) that all materials use.
- Riding around freely is the main thing. Kapsalon delivery is always optional.
- Look and feel to aim for: photorealism like a modern Tony Hawk's Pro Skater. Prefer real photos and real models
  over painted ones, but ask the owner before downloading: name, source, licence and size.
- People are in `people/looks`, made by `tools/people/build_people.gd` from Microsoft Rocketbox. The crowd moves with a
  picture of bone positions (`people/human.gdshaderinc`); a `Person` has a real skeleton. Never edit them by hand.
- Behind windows you see photos of 3D rooms (`tools/city/rooms.gd`), placed by `room()` in `wall.gdshader`.
- In first person the collar is pulled shut (`Person.close_collar`). Cutting it off leaves holes in the shoulder.
- Nothing parked may stand on a walking route: `in_the_way` in `prepare.py` removes it.
- Physics layers: 1 = world, 2 = bike, 3 = ragdoll.

## Current milestone: 3, Rotterdam in first person

Real map of the centre, first-person riding, walking, bike lock and theft, optional
kapsalon, places to find, people on the pavements, sound, weather.

Not yet, until the owner asks: driving traffic, theft at customers' doors.

Credits that must stay in the menu: OpenStreetMap contributors (ODbL), 3D BAG by
TU Delft and 3DGI (CC BY 4.0), and Microsoft Rocketbox (MIT). Poly Haven (CC0) is there as a thank you.
