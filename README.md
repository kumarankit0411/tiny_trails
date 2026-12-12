# Hanle — ADV Motorcycle Slice

A playable, low-poly Himalayan ADV vertical slice for Godot 4.7.
Ride a fictional **Kestrel 230** through a stylized **Hanle, Changthang** — prayer flags, a tea stall, horses, a camp, and the observatory on the hill.

This is a vertical slice, not a finished game. The goal is to prove the feel and the place: a short, self-contained patch you can ride around, photograph, and refuel at.

![Hanle overview](Art/hanle_overview.png)

![Hanle start](Art/hanle_start.png)

![Hanle photo mode](Art/hanle_photo.png)

## Run

1. Open this folder in **Godot 4.7.x** (the project uses the Forward+ renderer).
2. Press **F5**. The main scene is `Scenes/Hanle.tscn`.
3. Or from a terminal:

```bash
godot --path .
```

The old prototype scene is still at `Scenes/Main.tscn`; it is not the main scene anymore.

## Controls

| Input | Action |
| --- | --- |
| W / ↑ | Throttle |
| S / ↓ | Brake / reverse |
| A / D or ← / → | Steer |
| P | Toggle photo mode |
| Mouse drag / scroll | Orbit / zoom in photo mode |
| F | Capture a clean PNG |
| Esc | Exit photo mode |
| R | Reset bike to spawn |
| E | Refuel at the tea stall |

Gamepad: A accelerate, B brake, X interact, Back photo mode, RB capture, Y reset.

## What is in the slice

- Procedural **760 m faceted Hanle basin** with a braided river, a ring of snow-capped mountains, and a hill for the observatory.
- A winding **road** with shoulders, worn centre dashes, and reflector marker posts.
- **Village** of flat-roofed houses, stupas, and prayer flags.
- **Tea stall** with a warm lamp and a working refuel interaction.
- **Camp** with tents, a campfire, seats, and prayer flags.
- **Hanle Observatory** with domes and solar panels on the hill.
- **Horses** grazing around the village, the camp, and the road.
- **Road signs** for Hanle, Pangong, and Umling La.
- **Rideable low-poly ADV bike and rider**: acceleration, braking, reverse, speed-sensitive steering, slope alignment, visual lean, spinning wheels, **working front fork and rear coil-over suspension**, fuel drain, gear display.
- **Chase camera** with smoothing, speed FOV, and terrain collision avoidance.
- **Photo mode** with orbit/zoom and clean screenshot capture.
- **HUD** with place card, speed, gear, fuel, controls, refuel prompt, and photo overlay.
- Golden-hour sky, distance fog, shadows, and flat-colour low-poly materials.

## The bike

The bike is a deliberately generic dual-sport called the **Kestrel 230**. It does not use Kawasaki branding, badges, or downloaded assets.

The hero model is authored in Blender and exported with its full armature to `Assets/Models/Bike/kestrel230.glb`. `Scripts/bike_builder.gd` loads the rig, and `Scripts/bike_controller.gd` drives its bones every frame:

- `handle_main` steers the whole front end: fork, fender, headlight, screen, handguards and mirrors.
- `shock_f` slides the fork lowers for front suspension travel.
- `shock_r` swings the rear arm, chain and wheel, and compresses the skinned coil spring and telescoping damper.
- `wheel_f` / `wheel_r` spin on their axles.

Load is taken from the terrain slope, braking dive and throttle squat, so the suspension visibly works while riding. The livery is white with blue fenders, handguard trim and pannier lids; the rider is built into the same rig. A primitive build remains in `bike_builder.gd` as a safe fallback.

![Kestrel 230](Art/kestrel_side.png)

## Project layout

```
Scenes/
  Hanle.tscn          # main scene (world builder root)
  Bike.tscn           # CharacterBody3D + capsule, builds visuals at runtime
  Main.tscn           # old prototype, preserved
Scripts/
  world_builder.gd    # assembles terrain, road, village, camp, observatory, bike, camera, HUD
  terrain.gd          # Hanle height field, mesh, colours, collision
  road.gd             # curve-based road ribbon, shoulders, dashes, marker posts
  lowpoly.gd          # reusable low-poly prop builders
  bike_builder.gd     # loads the rigged Kestrel 230 GLB (procedural fallback)
  bike_controller.gd  # arcade controller, bone steering and suspension
  ride_camera.gd      # chase camera + photo mode + PNG capture
  hud.gd              # HUD and prompts
  input_setup.gd      # runtime input action registration
  horse.gd            # idle horse animation
Assets/
  Models/Bike/kestrel230.glb  # Blender-authored bike, rider and suspension rig
Art/
  hanle_start.png     # preview
  hanle_photo.png     # clean in-game photo
  kestrel_side.png    # Kestrel 230 side view
```

## Photo capture

Photos are saved as PNGs to:

```
user://screenshots/hanle_<timestamp>.png
```

On macOS that is:

```
~/Library/Application Support/Godot/app_userdata/adv-camp-slice/screenshots/
```

The HUD hides itself for the capture, so the PNG is clean.

## Known limitations / next steps

- The rider is a static rigged mesh with no animation; there is no audio yet.
- Weather is clear golden hour only; rain/snow/dust and time of day are not implemented yet.
- Maintenance is not modelled yet. Fuel is a simple drain + refuel loop.
- Only one patch exists. The next patches are **Gata Loops** and **Pangong**.
- The bike has no engine sound or crash state yet.
- The old prototype in `Scenes/Main.tscn` is untouched and still uses its own scripts.
