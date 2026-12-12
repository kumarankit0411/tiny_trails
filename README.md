# Tiny Trails

A cozy, Studio Ghibli-inspired low-poly all-terrain adventure motorbike game built in **Godot 4.7 (Forward+ / Jolt Physics)**.

Ride low-poly ADV and dual-sport motorcycles across iconic real-world high-altitude landscapes — from the vast **Hanle Basin, Nurbu La, and Umling La (19,024 ft)** in Ladakh to **Spiti Valley** — with working suspension, dynamic surfaces (tarmac, gravel, river crossings, and snow), pitch-anywhere campfire camping under starry skies, and zero-stress exploration.

![Tiny Trails — Riding into Hanle Valley](Art/Screenshots/hero_hanle_valley.png)

## Gallery

| Sherpa 450 & Cozy ADV Rider | Cozy Hanle Tea House & Village |
| :---: | :---: |
| ![Sherpa 450 close-up](Art/Screenshots/himmy450_closeup.png) | ![Hanle Tea House & Village](Art/Screenshots/tea_house_village.png) |

| High-Pass Snow Mode at Dusk | Pitch-Anywhere Camp Under Hanle Stars |
| :---: | :---: |
| ![High-Pass Snow Mode](Art/Screenshots/snow_mode_hanle.png) | ![Starry Night Campfire](Art/Screenshots/camp_starry_night.png) |

## Key Features

- **Real-World Himalayan Regions (4.8 km+ Open Terrain):**
  - **Hanle → Nurbu La → Chisumle → Umling La → Demchok** (Ladakh, 4,290 m – 5,798 m) with Hanle Village, Tea House, Hanle Monastery turnoff, MACE 21m Telescope, Mt. Saraswati Observatory, Changthang river crossing, Chisumle Steel Arch Bridge, and Umling La Pass.
  - **Spiti Valley** (`L` to switch regions) featuring Key Monastery, Chicham Bridge, and sweeping Himalayan gorges.
- **Playable ADV & Dual-Sport Bikes (`Tab` to swap):**
  - **Sherpa 450** (segmented Himalayan 450 homage with animated front/rear suspension, spinning spoked wheels, disc brakes, moving drive chain, and live 3D SubViewport dashboard).
  - **Kestrel 230** (lightweight dual-sport ADV with rigged forks, swingarm, and removable panniers).
- **Cozy Rider & Modular Gear (`G` to cycle gear, `B` for saddlebags):**
  - Natural ADV touring posture with hands stitched to steering bars, body lean on corners, and left boot planting cleanly onto the ground when stopped.
  - Modular helmets (ADV helmet + goggles, retro open-face, warm beanie), scarf, jacket, gloves, boots, and removable saddlebags that affect bike weight and handling.
- **Pitch-Anywhere Camp & Relax Mode (`K` to camp, `E` to stoke fire):**
  - Pull off onto any flat spot with your saddlebags to park the bike on its kickstand, unload luggage, pitch a glowing expedition tent, light a crackling bonfire, and unwind under Hanle's starry night sky.
- **Dynamic Surfaces, Weather & Time of Day:**
  - Unified multi-surface physics (`ROAD`, `DIRT`, `GRAVEL`, `WATER`, `PACKED_SNOW`, `DEEP_SNOW`) with water splash fans, dust plumes, and dynamic tire tracks in snow.
  - **High-Pass Snow Mode (`N`)** with progressive snow accumulation, snowfall particles, and screen frost vignette.
  - **Time-of-Day Cycle (`T`)** across Morning, Golden Hour, Dusk, and Starry Night with automatic bike headlight.
- **Reactive Procedural Audio (`M` to mute):**
  - RPM-linked single-cylinder thumper engine, surface foley, mountain wind, campfire crackle, and Relax Mode ambient pad.

## Running the Project

1. Install **Godot 4.7.x** (Forward+ renderer with Jolt Physics).
2. Open this repository in Godot and press **F5** (main scene: `Scenes/Hanle.tscn`), or run from terminal:

```bash
godot --path .
```

## Controls

| Key | Action |
| --- | --- |
| `W / A / S / D` or Arrow Keys | Ride, steer & brake |
| Mouse Drag | 360° orbit camera view |
| `C` | Cycle camera (Rider / Follow / Handlebar) |
| `Tab` | Hot-swap bike (`Sherpa 450` / `Kestrel 230`) |
| `G` | Cycle rider gear & helmets |
| `B` | Load / unload saddlebags |
| `K` | Pitch / pack up camp (Relax Mode) |
| `E` | Interact (refuel & chai at Tea House / stoke bonfire) |
| `N` | Cycle High-Pass Snow Mode |
| `T` | Cycle Time of Day (Morning / Golden Hour / Dusk / Night) |
| `L` | Switch playable region (Hanle / Spiti) |
| `P` / `F` | Toggle Photo Mode / capture clean PNG |
| `M` | Mute / unmute audio |
| `R` | Reset bike |

## Project Structure

```text
Scenes/
  Hanle.tscn                # Main playable scene (GameSession -> HanleRegion)
  Bike.tscn                 # CharacterBody3D bike controller with capsule collider
Prefabs/                    # Reusable hero landmark scenes
Scripts/
  Core/                     # GameSession, bikes, rider pose/gear, camp, weather, audio, junctions, validator
  Regions/                  # HanleRegion & SpitiRegion implementations
  Shaders/                  # Cozy cel-toon, outlines, terrain, roads, junctions, water, clouds, sky & stars
Assets/Models/              # Blender-authored bikes, rigged rider, helmets, props & landmarks
Art/
  Screenshots/              # Clean 1920x1080 in-game captures
  Textures/Ghibli/          # Hand-painted gouache textures
Data/                       # GPS-verified route & road surface profile data
```

## License

This project is licensed under the **MIT License** — see [LICENSE](LICENSE) for details.
