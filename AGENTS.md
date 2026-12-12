# adv-camp-slice — Project Guide for AI Agents

Cozy low-poly Himalayan adventure biking game built in **Godot 4.7 (Forward+)** with **Jolt Physics**.

## Engine & Entry Point
- **Godot Version:** 4.7.2 (`Forward Plus`, `Jolt Physics`, 1920×1080 `canvas_items` / `expand`)
- **Local Godot Binary:** `/Users/ankitk/Downloads/Godot.app/Contents/MacOS/Godot`
- **Main Scene:** `res://Scenes/Hanle.tscn` (root runs `Scripts/world_builder.gd`, which extends `GameSession` with `initial_location_id = "hanle"`)
- **Bike Scene:** `res://Scenes/Bike.tscn` (`BikeController`)
- **Architecture:** Hybrid — terrain heightfields, roads, scatter, weather, audio, and shaders are procedural GDScript; prefer reusable `.tscn` prefabs in `Prefabs/` and `Scenes/` for new hero landmarks and UI screens.

## Core Architecture
- **Session & Regions:**
  - `Scripts/Core/game_session.gd` — Location-agnostic coordinator spawning `WorldRegion`, `BikeController`, `RideCamera`, `HUD`, `AtmosphereController`, `SnowModeController`, `SnowTrail`, `LuggageManager`, `CampManager`, and `SoundscapeManager`.
  - `Scripts/Core/location_definition.gd` & `location_registry.gd` — Metadata registry for playable regions (`hanle`, upcoming `spiti`).
  - `Scripts/Core/world_region.gd` — Base contract (`build_region`, `get_terrain_height`, `sample_surface`, `set_snow_cover`, `set_water_wake`, `get_river_proximity`, spawn/refuel/camp/landmark queries).
  - `Scripts/Regions/hanle_region.gd` — Hanle, Changthang (Ladakh, 4,500 m) implementation with IAO Observatory, Hanle Monastery, village, tea stall, braided river, and wildlife.
- **Surfaces & Weather:**
  - `Scripts/Core/surface_sample.gd` — Unified surface contract (`ROAD`, `DIRT`, `GRAVEL`, `WATER`, `PACKED_SNOW`, `DEEP_SNOW`) driving grip, drag, speed cap, steer gain, lateral slip, and foley.
  - `Scripts/Core/atmosphere_controller.gd` — Time-of-day presets (`morning`, `golden_hour`, `dusk`, `night`) + Hanle starry sky shader (`Scripts/Shaders/hanle_sky.gdshader`).
  - `Scripts/Core/snow_mode_controller.gd` & `snow_trail.gd` — High-pass snow cover, snowfall particles, and dynamic tire-track ribbon.
- **Bikes, Rider & Camp:**
  - `Scripts/Core/bike_definition.gd`, `bike_registry.gd`, `bike_rig_adapter.gd`, `Scripts/bike_builder.gd`, `Scripts/bike_controller.gd` — Data-driven bikes (`kestrel_230` via GLB, `sherpa_450` procedural homage) with suspension, 3D live `SubViewport` dashboard (`bike_dashboard.gd`), and hot-swap (`Tab`).
  - `Scripts/Core/rider_pose_controller.gd` & `rider_gear_manager.gd` — Procedural lean/steer/foot-down posture (drift-free additive bone offsets) + `BoneAttachment3D` modular helmets, beanie, scarf, daypack, gloves, boots.
  - `Scripts/Core/luggage_manager.gd` & `camp_manager.gd` — Removable saddlebags (`B`) and pitch-anywhere tent + bonfire + Relax Mode (`K`, `E` to stoke).
  - `Scripts/Core/soundscape_manager.gd` — Reactive thumper engines, surface foley, wind, campfire crackle, and Relax Mode pad (auto-prefers drop-in `res://Audio/*.ogg`, falls back to cached procedural `AudioStreamWAV`).

## Key 3D Assets
- `Assets/Models/Bike/kestrel230.glb` — Rigged 5-bone bike (`handle_main`, `shock_f`, `shock_r`, `wheel_f`, `wheel_r`); dedicated meshes `DashScreen_GEO`, `ADV_Pannier_L/R`, `ADV_PannierLid_L/R`, `ADV_Windscreen`, `ADV_HeadlightLens`, `Rider_GEO` (hidden).
- `Assets/Models/Rider/rider.glb` — `HumanArmature` skeleton (`Head`, `Neck`, `Torso`, `Abdomen`, `Hips`, `Shoulder.L/R`, `UpperArm.L/R`, `LowerArm.L/R`, `Palm.L/R`, `Fingers.L/R`, `UpperLeg.L/R`, `LowerLeg.L/R`, `Foot.L/R`); clips `Ride`, `FootDown`; materials `Skin`, `Eyes`, `Hair`, `Shirt`, `Pants`.

## Art Direction & Coding Rules
- **Cozy Storybook Visual Unity:** All world props, buildings, camp items, and bike/rider parts must use `LowPoly.cozy_toon_material()` / `LowPoly.material()` (`Scripts/Shaders/cozy_toon.gdshader` + scale-invariant `cozy_outline.gdshader`) for soft 2-tone cel lighting and thin warm-charcoal outlines.
- **Shader Lighting:** Always branch on `LIGHT_IS_DIRECTIONAL` in custom `light()` functions so point/spot lights (campfires, lanterns, headlight) attenuate smoothly to zero.
- **Strict GDScript Typing:** Never use `:=` on untyped `Variant` expressions (e.g., `for x in [...]` without explicit element type, or return values of dynamic `Node3D` method calls). Explicitly type variables (`var y: float = float(...)`, `for side: String in ["L", "R"]:`).
- **Keep Existing Comments & `.uid` Files:** Do not delete Godot-generated `.uid` files or unrelated docstrings.

## Runtime Controls (`Scripts/input_setup.gd`)
`WASD` ride · `C` camera (Rider / Follow / Cockpit) · `Tab` bike · `G` gear · `B` saddlebags · `K` camp · `E` interact / stoke fire · `N` snow mode · `T` time of day · `M` mute · `P` photo mode (`F` capture) · `R` reset
