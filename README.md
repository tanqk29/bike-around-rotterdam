# Rotterdam E-Bike (working title)

A chill first-person bike ride through the real centre of Rotterdam. The weather slowly
changes between **sunset after rain** and a **rainy neon night**. Deliver a kapsalon when you feel like it, or just look
around. A private hobby project, not for sale.

## Run it

1. Open `Godot_v4.8-stable_win64.exe`, click **Import**, and choose `project.godot`.
2. Press **F5** to play and **F8** to stop. The game fills the whole screen; **Esc** opens
   the menu, where you find **Quit**.

| Action | Keyboard and mouse | Controller |
|---|---|---|
| Pedal, or walk | W | Right trigger |
| Brake, or walk back | S | Left trigger |
| Steer, or choose an answer | A D | Left stick |
| Look around | Mouse | Right stick |
| Get off, get on, order, answer | E | A |
| Bell | B | B |
| Look from behind the bike | V | Press right stick |
| Swap bike (when standing still) | Tab | X |
| Back to the road | R | Y |
| Walk faster | Shift | Press left stick |
| Take a photo | P | D-pad up |
| Menu: city map, finds, settings | Esc | Start |

## How to play

- **Ride around.** Green dots on the map are 30 places to find. Click anywhere on the
  city map in the menu to start riding there.
- **Kapsalon, if you want.** Amber dots are shops. Stop there, press E to get off, and
  decide: lock your bike (safe, but a smaller tip) or leave it (it may be stolen, and a
  new one costs 5 euros). The question tells you how risky it is. Somebody in a hoodie
  next to the racks is a bad sign.
- **Weather.** It changes by itself every few minutes. In the menu, under Settings, you can
  also choose one kind and keep it.
- You cannot lose. Falling, swimming and theft are quickly over.

## What is where

| File | What it does |
|---|---|
| `scenes/main.tscn` | The game: city, bike, you, cameras, light, shops |
| `scenes/hud.tscn`, `scenes/menu.tscn` | Text on the screen, and the menu |
| `scripts/main.gd` | Start, getting back on the road, swapping bikes, cameras |
| `scripts/bike.gd`, `scripts/bike_stats.gd` | Speed, balance and grip, and the numbers per bike |
| `bikes/` | Those numbers for the Lemon and the Fatbike |
| `scripts/first_person.gd`, `scripts/chase_camera.gd` | The two cameras |
| `scripts/walker.gd` | You, on foot |
| `scripts/parking.gd` | Getting off and on, locking, theft |
| `scripts/delivery.gd`, `scripts/kapsalon.gd`, `scripts/kapsalon_dish.gd` | Orders, customers, pay, and the food itself |
| `scripts/finds.gd` | The places to find, and their facts |
| `scripts/lines.gd` | Everything people say |
| `scripts/weather.gd`, `scripts/mood.gd` | The weather, and what one kind of weather consists of |
| `weather/` | The two moods: all their colours and amounts |
| `scripts/street_lights.gd` | The few real lights that hop to the lamps near you |
| `scripts/crowd.gd` | People on the pavements: 19 looks, and how they walk |
| `scripts/person.gd`, `scripts/rider.gd` | Bodies that can take any pose |
| `people/looks/` | The 21 realistic people. Made by `tools/people`, not by hand |
| `scripts/city.gd` | Street names, brick streets, nearest road |
| `scripts/hud.gd`, `scripts/round_map.gd`, `scripts/bar.gd`, `scripts/menu.gd` | The screen |
| `scripts/sounds.gd`, `scripts/save_game.gd` | Sound, and remembering your progress |
| `tools/city/squares.gd` | Markets, tram stops, bike racks, benches and quay lamps |
| `tools/city/details.gd` | Tree grates, fallen leaves, café lights, street name signs, waste containers |
| `tools/city/clutter.gd` | Bins, bags, boxes, flower pots, sign boards, litter, road signs, tram wires |
| `tools/city/car.gd`, `tools/city/tree.gd`, `tools/city/parked_bike.gd` | The shapes of parked cars, trees and parked bikes |
| `tools/city/rooms.gd` | Builds 48 small rooms and photographs them. You see those photos behind the windows |
| `city/` | The finished city. Made by `tools/city`, not by hand |

## Things to try

- **The atmosphere:** double-click `weather/sunset.tres` or `weather/neon_night.tres` and
  change a colour, the mist, the rain or the glow.
- **How fast the weather changes:** in `main.tscn`, click **Weather**.
- **Too slow, or not sharp enough?** Move **Sharpness** in the menu, under Settings.
- **More or less falling:** open `bike.tscn`, click **Bike**, change **Balance Help**.
- **Theft:** in `main.tscn`, click **Parking**. All chances and costs are there.
- **Pay and tips:** in `main.tscn`, click **Delivery**.
- **Busier streets:** click **Crowd**, change **People Per Look**. **At Posts** is how many
  of them sell or shop at a market, or wait for the tram.
- **Café lights in more streets:** add a street name to `CAFE_STREETS` in `tools/city/details.gd`, and build the city again.
- **More markets:** copy a line of `MARKETS` in `tools/city/squares.gd`, and build the city again.
- **Another jacket for yourself:** in `scripts/person.gd`, change `look` to a folder name from `people/looks`.
- **Where you look:** click **FirstPerson**, change **Look Down** or **Fov**.
- **New lines or places:** open `scripts/lines.gd` or `scripts/finds.gd` and copy a line.

## Building the city again

Only needed after changing something in `tools/city`. In Git Bash, from this folder:

```
python tools/city/download.py tools/_work/data
python tools/city/prepare.py tools/_work/data
python tools/city/surfaces.py tools/_work/tex
python tools/city/textures.py tools/_work/tex
python tools/city/get_photos.py tools/_work/photos
python tools/city/photos.py tools/_work/photos tools/_work/tex
godot --path . --script tools/city/rooms.gd -- tools/_work/tex
godot --path . --script tools/city/build_city.gd -- tools/_work/data/out tools/_work/tex tools/city
```

Keep this order: `photos.py` replaces painted surfaces by photos, and `rooms.gd` uses them.
The two `get_` and `download` scripts are only needed once.

The people are only needed again if you want other ones. This downloads about 1.4 GB:

```
python tools/people/get_people.py tools/_work/people3d
godot --path . --script tools/people/build_people.gd -- tools/_work/people3d
```

`tools/tests` has the automatic test rides. `tools/_work` can always be deleted.

## Credits

- Streets, trees and lamps: (c) OpenStreetMap contributors, ODbL.
- Buildings: 3D BAG by TU Delft and 3DGI, CC BY 4.0, simplified.
- People: Microsoft Rocketbox, (c) 2020 Microsoft, MIT licence (`people/LICENSE-rocketbox.md`).
- Photos of bricks, concrete, pavement, asphalt, bark and the evening sky: Poly Haven, CC0.
- Lines and place ideas: researched with Gemini. Idea from BikeNYC. The look is
  inspired by the game Stray.
