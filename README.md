# KASARGI

Godot 4.5.1 project for the KASARGI open-world mobile game.

## Current status

This repository contains a playable vertical slice, not a finished AAA game. It includes a main menu with New Game/Continue, a 4500×4500 m (20.25 km²) game-scaled regional map, a dense original city core, an irregular road graph vectorized from the supplied reference image, five water bodies, five real nearby settlement names, animated clothed humanoid player and NPCs, 64 ambient/quest pedestrians and 64 vehicles at full density, a main quest chain, five branching side quests, dialogue, four 3D interiors, configurable touch controls, a minimap, a full-screen pan/zoom map, functional graphics/audio/camera/gameplay settings, save/load and synthesized audio.

The city core uses OpenStreetMap data for Kasargi near Chelyabinsk for road corridors, water bodies and attribution. `tools/generate_city_layout.py` smooths core centerlines with centripetal Catmull-Rom curves and generates deterministic roadside lots. `tools/extract_reference_map.py` vectorizes the user-supplied reference roads, water contours and settlement labels at 2.7 game units per source pixel; the regional scale is 1.5× larger than the previous layout while the detailed core stays fixed. `tools/generate_regional_layout.py` clips reference geometry only inside the detailed core, places 364 buildings along the resulting road graph, and generates five villages, 2,736 trees and a 257×257 terrain heightfield with flattened road/building pads and a water bed. The regional interpretation is not a navigation map or survey elevation model.

Buildings are original procedural GLB assets from `tools/generate_kasargi_assets.py`, including houses, cottages, apartments, shops, villas and Soviet-style panel blocks. Each lot stores its footprint, yaw, native bounds, entrance, asphalt setback and minimum gap; runtime collision boxes use those same dimensions. Road surfaces are continuous indexed ribbon meshes with intersection pads and follow the terrain heightfield. Recessed transparent windows have geometric interior rooms behind them for real parallax. PBR materials and procedural normal detail improve surfaces; desktop uses Forward+ and Android mobile uses GL Compatibility. Buildings and vehicles switch to lightweight LOD geometry at distance. The forest uses spatial chunks with shared MultiMesh trunk/crown pools and fixed instance transforms, so detail/LOD changes do not duplicate GLB scenes or rebuild every matrix. Original broadleaf, pine and birch detail/LOD pairs from `tools/generate_tree_assets.py` share native bounds, silhouettes and materials while reducing tessellation. Distant NPC animators are throttled, ambient vehicle spotlights/shadows are disabled, and graphics draw ranges are quality-presets.

Pedestrians are restricted to generated safe zones and validated patrol segments that avoid roads, buildings, water and the fountain; ambient traffic follows sampled core/reference road polylines. Water uses dense tessellation, multi-frequency vertex waves, animated normal/ripple detail and matching physical surface height, with buoyancy/drag and no shoreline collision barriers. Vehicles support throttle/brake controls, dynamic collision dimensions, headlights and a speedometer. Impacts use a capped world-space SoftBody3D effect for one body surface plus rigid instances for the remaining surfaces and their original materials; a lossless all-surface fallback is used when the soft-body budget is exhausted. Camera modes include first/third person on foot and hood/third person in vehicles.

The visual style remains stylized low-poly: photorealistic AAA art, a full campaign, production-scale optimization and device-tested performance are not claimed.

## Run

Open the project in Godot 4.5.1 or newer and run `scenes/main_menu.tscn`.

Desktop controls:

- WASD or arrow keys: move
- Shift: run
- Mouse drag: rotate camera
- E or Enter: interact
- F: enter/exit a vehicle
- C: cycle camera mode
- Space: brake in a vehicle
- Escape: pause
- F5/F9: save/load

Touch controls are provided by the on-screen joystick and buttons. Camera rotation uses screen drag. The minimap is a player-centered 1800 m local view; tap it to open the full-screen map of the entire region, then drag to pan, use the wheel or a pinch gesture to zoom, and use **К игроку** to recenter. The pause/settings menu can change button layout (right, left or centered), button size and opacity, camera/pause button visibility and speedometer visibility.

The project is configured for landscape Android play with an expanding stretch aspect ratio.

## Regenerate the world

```bash
python3 tools/generate_kasargi_assets.py
python3 tools/generate_world.py
```

`tools/generate_world.py` runs the core generator, reference vectorizer, original tree generator and regional generator in order. The generated files are `assets/data/kasargi_core_layout.json`, `assets/data/kasargi_reference.json`, `assets/kasargi-trees/` and `assets/data/kasargi_layout.json`. The reference PNG is stored in `assets/data/` for reproducibility.

## Project structure

- `scenes/`: main menu, main, player, NPC, vehicle, building and HUD scenes
- `scripts/`: world generation, road geometry, pedestrian safety, materials, LOD, dynamic water, player, camera, NPCs, vehicles, quests, UI, audio and settings
- `tools/`: reproducible original asset, core layout and regional layout generators
- `assets/kasargi-original/`: original building assets, manifest and CC0 license
- `assets/kasargi-trees/`: original matched tree detail/LOD assets, manifest and CC0 license
- `assets/data/`: OSM source data, reference vector data, core/regional layouts, terrain and geographic attribution
- `assets/kenney/`: CC0 models and original license files
- `assets/quaternius/`: CC0 humanoid characters, animation library and realistic vehicles
- `assets/audio/`: original synthesized audio cues
- `tests/`: gameplay, map, story, layout and regional mechanics tests
- `export_presets.cfg`: Android ARM64 export preset
- `dist/KASARGI.apk`: signed debug APK when included in a delivery

## Validation

```bash
godot --headless --path . --editor --quit
godot --headless --path . --script res://tests/smoke_test.gd
godot --headless --path . --script res://tests/map_controls_test.gd
godot --headless --path . --script res://tests/continue_test.gd
godot --headless --path . --script res://tests/story_settings_test.gd
godot --headless --path . --script res://tests/city_layout_test.gd
godot --headless --path . --script res://tests/region_gameplay_test.gd
godot --headless --path . --script res://tests/reference_world_test.gd
```

The smoke test checks world/player creation, skeletal animation, movement, the complete Aina quest chain, save/load, the side quest, cafe entrance/exit and vehicle enter/exit/driving. The map/control test checks landscape settings, northern quest locations, wide roads, model facing, W/A/S/D directions, camera-relative movement, joystick input, vehicle steering, and full-screen map opening/panning/zooming. The continue test checks save restoration, main-menu save detection, and menu settings. The story/settings test checks all five branching quests and their proximity objectives, four interiors, OSM attribution, realistic vehicle models and wheel nodes, separate audio buses, HUD scaling, camera inversion, density settings, and actual outfit/hair skeleton animation. The layout test checks smooth-road/ribbon geometry, exact footprint collisions, original asset bounds, geometric parallax structure, culling collision state, and NPC/zone road safety. The regional test checks the 20.25 km² map, reference roads/villages/forest, panel blocks, animated water, SoftBody/lossless vehicle impact, headlights, speedometer, camera modes, configurable buttons and LOD switching. The reference-world test additionally checks the 257×257 heightfield and its physics collision, increased regional scale, irregular reference roads, batched chunk tree LOD, full/low population density, dense water meshes and terrain traversal.

Headless tests verify structure, geometry, gameplay logic, animation, settings and packaging; they do not verify visual appearance, renderer-specific shader appearance or Android device performance.

## Android build

Android export requires Godot 4.5.1 export templates, Java 17, Android platform-tools and build-tools. ETC2/ASTC texture compression is enabled in `project.godot` because Godot's headless Android exporter requires it. The Android mobile renderer remains GL Compatibility for device compatibility.

```bash
godot --headless --path . --export-release Android build/KASARGI-unsigned.apk
apksigner sign --ks debug.keystore --ks-pass pass:android --key-pass pass:android \
  --out dist/KASARGI.apk build/KASARGI-unsigned.apk
apksigner verify --verbose dist/KASARGI.apk
```

The included APK is signed with a debug certificate and is intended for installation/testing, not public distribution.
